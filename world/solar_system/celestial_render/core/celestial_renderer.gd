class_name CelestialRenderer
extends Node3D
## The 3D celestial renderer (Planets team, #165; Luke's Unified Celestial Rendering proposal,
## Stages 1-2). A second way to draw the sky next to the wall screen's OrbitView, which stays
## as it is. It is handed an existing Body tree (MapScreen.system_body, or any hand-built one)
## and never generates, edits or stores anything on it.
##
## Each frame: RenderSpace says where every body is (real orbits, squeezed per RenderContext),
## OrbitPathRenderer keeps the 3D orbit lines in place, and each body's BodyVisualInstance is
## moved there, redrawn at its true pixel size and lit by its handler.
##
## Tree (built by build_default_nodes(); saved inside celestial_system_view.tscn):
##   CelestialRenderer
##     SystemPivot   (Node3D: the display plane; turned by RenderContext.plane_turn_deg)
##       Orbits      (OrbitPathRenderer)
##       Bodies      (Node3D: one BodyVisualInstance per drawn Body)
##
##   renderer.show_system(system_body, context, system_seed)

signal system_shown

@export_group("Context")
## How the system is presented (layout, scale, time, billboards, orbit style). Edit the .tres
## or swap it; call apply_context() after changing it from code.
@export var context: RenderContext

@export_group("Limits")
## Bodies bigger than this on screen (px) are hidden (the camera is inside or right next to them).
@export var max_body_px := 600

## The tree being drawn and the Body at the centre of the view (context.scope_id or the root).
var root_body: Body
var scope: Body
## Seeds the star's look (the same system seed the wall screen's sun uses).
var system_seed := 0
## Simulation time (seconds) shown now.
var time := 0.0
var registry := VisualRegistry.default_registry()
var space: RenderSpace

var _instances := {}     # Body -> BodyVisualInstance
var _entries: Array = [] # [Body, parent Body, depth] for every drawn body under the scope
var _star: Body
var _frame := RenderFrame.new()

@onready var _pivot: Node3D = get_node_or_null(^"SystemPivot")
@onready var _orbits: OrbitPathRenderer = get_node_or_null(^"SystemPivot/Orbits")
@onready var _bodies: Node3D = get_node_or_null(^"SystemPivot/Bodies")


func _ready() -> void:
	if _pivot == null:
		build_default_nodes()
		_pivot = $SystemPivot
		_orbits = $SystemPivot/Orbits
		_bodies = $SystemPivot/Bodies
	if context == null:
		context = RenderContext.new()
	space = RenderSpace.new(context)


## Draws [param root] (a Body tree that already exists). [param p_context] null = keep the
## current one. Rebuilds the body visuals; orbit paths come from the cache where they can.
func show_system(root: Body, p_context: RenderContext = null, p_seed := 0) -> void:
	root_body = root
	system_seed = p_seed if p_seed != 0 else (root.body_seed if root else 0)
	if p_context:
		context = p_context
	if space == null:
		space = RenderSpace.new(context)
	time = context.presentation_time
	_rebuild()
	system_shown.emit()


## Re-reads [member context] (layout, scale, billboards, orbit style...). Keeps the visuals.
func apply_context() -> void:
	if space == null:
		return
	space.set_context(context)
	if scope == null or (context.scope_id != &"" and scope.id != context.scope_id):
		_rebuild()
		return
	_pivot.basis = context.plane_basis()
	for inst in _instances.values():
		inst.set_billboard(context.billboard)
	_orbits.sync(_entries, space)
	if context.simulation == RenderContext.Simulation.STATIC_PRESENTATION:
		time = context.presentation_time


## The scope's star (the one lighting the planets), or null.
func star_body() -> Body:
	return _star


func instance_for(body: Body) -> BodyVisualInstance:
	return _instances.get(body)


## Every drawn Body (not the organizational scope itself).
func drawn_bodies() -> Array:
	return _instances.keys()


## The Body drawn nearest to screen point [param pos] within its radius (+ slack px), or null.
func body_at(pos: Vector2, slack := 3.0) -> Body:
	var best: Body = null
	var best_depth := INF
	for body in _instances:
		var inst: BodyVisualInstance = _instances[body]
		if inst.visible and inst.screen_pos.distance_to(pos) <= inst.diameter_px * 0.5 + slack and inst.depth < best_depth:
			best = body
			best_depth = inst.depth
	return best


func _process(delta: float) -> void:
	if context == null or scope == null:
		return
	if context.simulation == RenderContext.Simulation.INTERACTIVE_SIMULATION:
		time += delta * context.time_scale
	else:
		time = context.presentation_time
	update_frame()


func _rebuild() -> void:
	for inst in _instances.values():
		inst.handler.release_visual(inst)
	_instances.clear()
	_entries.clear()
	_star = null
	if root_body == null:
		_orbits.clear()
		return
	scope = root_body.find(context.scope_id) if context.scope_id != &"" else root_body
	if scope == null:
		scope = root_body
	space.set_context(context)
	_pivot.basis = context.plane_basis()
	_collect(scope, 0)
	if scope.is_physical():
		_add(scope)
	for entry in _entries:
		_add(entry[0])
	_orbits.sync(_orbits_entries(), space)
	update_frame()


func _collect(parent: Body, depth: int) -> void:
	if depth >= context.scope_depth:
		return
	for c in parent.children:
		_entries.append([c, parent, depth])
		_collect(c, depth + 1)


func _add(body: Body) -> void:
	var handler := registry.handler_for(body)
	if handler == null:
		return
	var inst := handler.create_visual(body, self)
	inst.set_billboard(context.billboard)
	_bodies.add_child(inst)
	_instances[body] = inst
	if _star == null and handler is StarVisualHandler:
		_star = body


## Bodies that get an orbit line: everything moving round something.
func _orbits_entries() -> Array:
	var out: Array = []
	for e in _entries:
		var o: Orbit = (e[0] as Body).orbit
		if o and o.semi_major_axis_km > 0.0 and o.model != Orbit.Model.FIXED:
			out.append(e)
	return out


## Places everything for [member time] and the current camera. Called every frame; tests call it
## directly after moving the camera.
func update_frame() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null or scope == null:
		return
	var spots := space.positions(scope, time)
	# orbit lines: centred on their reference point, fading away from their body
	var centres := {}
	var offsets := {}
	for e in _entries:
		var body: Body = e[0]
		var parent: Body = e[1]
		var here: Vector3 = spots.get(body.id, Vector3.ZERO)
		var centre: Vector3 = spots.get(parent.id, Vector3.ZERO)
		if body.orbit and body.orbit.around != &"":
			centre += space.group_offset(parent.find_group(body.orbit.around), e[2], time, parent)
		centres[body] = centre
		offsets[body] = here - centre
	_orbits.place(centres, offsets)

	var vp_h := float(get_viewport().get_visible_rect().size.y)
	var cam_xf := cam.global_transform
	_frame.context = context
	_frame.camera_position = cam_xf.origin
	_frame.camera_right = cam_xf.basis.x
	_frame.camera_up = cam_xf.basis.y
	var settings := StarVisualHandler._settings()
	_frame.classic_light = settings != null and settings.get_value(&"planet_light_mode") == 1
	_frame.rim_light = settings == null or bool(settings.get_value(&"planet_rim_light"))
	_frame.has_star = false
	# the star first, so the planets can be lit from it this same frame
	var order: Array = _instances.keys()
	if _star:
		order.erase(_star)
		order.push_front(_star)
	for body in order:
		var inst: BodyVisualInstance = _instances[body]
		var local: Vector3 = spots.get(body.id, Vector3.ZERO)
		var world := _pivot.global_transform * local
		var depth := -(cam_xf.affine_inverse() * world).z
		if depth <= cam.near:
			inst.visible = false
			continue
		var px_per_unit := _px_per_unit(cam, depth, vp_h)
		var px := maxi(context.min_body_px, roundi(space.diameter(body) * px_per_unit))
		inst.visible = px <= max_body_px
		if not inst.visible:
			continue
		inst.set_diameter_px(px)
		inst.set_texel_size(1.0 / px_per_unit)
		# snap so the canvas's texel edges sit on screen pixel edges
		var screen := cam.unproject_position(world)
		var half := Vector2(inst.canvas_px, inst.canvas_px) * 0.5
		var snapped := (screen - half).round() + half
		inst.global_position = cam.project_position(snapped, depth)
		inst.screen_pos = snapped
		inst.depth = depth
		_orient(inst, cam_xf)
		if body == _star:
			_frame.has_star = true
			_frame.star_world = inst.global_position
			_frame.star_screen = snapped
			_frame.star_radius_px = px * 0.5
			_frame.star_depth = depth
		inst.handler.update_visual(inst, _frame)


## Screen px per view unit at [param depth] (perspective) or everywhere (orthogonal).
static func _px_per_unit(cam: Camera3D, depth: float, vp_h: float) -> float:
	if cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
		return vp_h / maxf(0.001, cam.size)
	var focal := vp_h * 0.5 / tan(deg_to_rad(cam.fov) * 0.5)
	return focal / depth


## ORBIT_PLANE_ALIGNED: stand up on the display plane, turned round its normal to the camera.
## FIXED_ORIENTATION: face the display plane's +z. CAMERA_FACING is Sprite3D's own billboard.
func _orient(inst: BodyVisualInstance, cam_xf: Transform3D) -> void:
	match context.billboard:
		RenderContext.Billboard.ORBIT_PLANE_ALIGNED:
			var up := _pivot.global_basis.y.normalized()
			var to_cam := cam_xf.origin - inst.global_position
			to_cam -= up * to_cam.dot(up)
			if to_cam.length() > 0.001:
				inst.global_basis = Basis.looking_at(-to_cam.normalized(), up)
		RenderContext.Billboard.FIXED_ORIENTATION:
			inst.global_basis = _pivot.global_basis


## Saved node tree (see class doc). Used when the renderer is made without its scene.
func build_default_nodes() -> void:
	var pivot := Node3D.new()
	pivot.name = "SystemPivot"
	add_child(pivot)
	var orbits := OrbitPathRenderer.new()
	orbits.name = "Orbits"
	pivot.add_child(orbits)
	var bodies := Node3D.new()
	bodies.name = "Bodies"
	pivot.add_child(bodies)
