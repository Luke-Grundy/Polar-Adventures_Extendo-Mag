class_name BodyRenderer
extends Node2D
## Draws a Body tree from above (Planets team): one BodyVisual per Body under the "Bodies"
## holder, placed by PositionCalculator + ScaleManager for [member level], updated each frame.
## Rendering only: it reads Bodies and never generates or edits them.
##
## The wall screen (OrbitView) is the game's real renderer and still draws through
## CelestialBridge; this one shows any level (galaxy, any star system) for the bench scene
## (celestial_preview.tscn) and tests, and is where OrbitView's per-body code moves next.

## Which ScaleLevel (data/scale/<level>.tres) squeezes sizes and distances.
@export var level: StringName = &"system"
@export_group("View")
## Screen px per view unit (top-down; 1 = the wall screen's system scale).
@export var px_per_unit := 1.0
## If > 0, show_body() sets px_per_unit so the farthest direct child sits this many px out.
@export var fit_radius_px := 0.0
## Simulation seconds per real second. 0 = frozen.
@export var time_scale := 1.0
## Deepest level drawn below the shown body (-1 = all).
@export var max_depth := -1
@export_group("")

var root: Body
var scales: ScaleManager
var time := 0.0
var _visuals: Dictionary = {}
var _holder: Node2D


## Show [param body] and everything under it (clears what was shown before).
func show_body(body: Body) -> void:
	clear()
	root = body
	scales = CelestialBridge.scale_manager(level)
	if body == null:
		return
	body.walk(func(b: Body, depth: int) -> void:
		if max_depth >= 0 and depth > max_depth:
			return
		var v := BodyVisual.new()
		v.setup(b)
		_visuals[b.id] = v
		_bodies_holder().add_child(v))
	if fit_radius_px > 0.0:
		var spots := scales.display_positions(body, time)
		var far := 0.0
		for c in body.children:
			far = maxf(far, (spots[c.id] as Vector3).length())
		if far > 0.0:
			px_per_unit = fit_radius_px / far
	update_visuals(time)


func clear() -> void:
	for v in _visuals.values():
		v.free()
	_visuals.clear()
	root = null


## Re-place and re-size every visual for simulation time [param t].
func update_visuals(t: float) -> void:
	if root == null:
		return
	var spots := scales.display_positions(root, t)
	for id in _visuals:
		var v: BodyVisual = _visuals[id]
		var s: Vector3 = spots.get(id, Vector3.ZERO)
		v.position = (Vector2(s.x, s.z) * px_per_unit).round()
		v.set_diameter(roundi(scales.display_diameter(v.body) * px_per_unit))
		# lower on screen (bigger z) on top; always above 0 so nothing slips behind a backdrop
		v.z_index = 1001 + clampi(roundi(s.z * px_per_unit), -1000, 1000)


func _process(delta: float) -> void:
	if root and time_scale != 0.0:
		time += delta * time_scale
		update_visuals(time)


func visual_for(body_id: StringName) -> BodyVisual:
	return _visuals.get(body_id, null)


func visuals() -> Array:
	return _visuals.values()


func visual_count() -> int:
	return _visuals.size()


func _bodies_holder() -> Node2D:
	if _holder == null:
		_holder = get_node_or_null("Bodies")
	if _holder == null:
		_holder = Node2D.new()
		_holder.name = "Bodies"
		add_child(_holder)
	return _holder
