class_name PlanetGlobe
extends Node2D
## A pixel-art planet built from real 3D spheres, for the wall screen's planet zoom.
## Drop it into any Node2D like a sprite: it is centred on its position.
##
## Why 3D: PlanetSprite (pixel_planet.gdshader) fakes a sphere on a flat square. That works
## for small icons, but it is a canvas_item shader and cannot wrap a 3D mesh. Here each layer
## is its own sphere, so you can toggle them in the remote tree while the game runs.
##
## Tree after setup():
##   PlanetGlobe (Node2D)
##     Viewport (SubViewport: own 3D world, renders at `diameter` px, transparent)
##       Camera (Camera3D, orthographic, looking down -Z at the globe)
##       Sun (DirectionalLight3D)
##       Environment (WorldEnvironment: no sky, no ambient, no tonemap)
##       Globe (Node3D: face() / spinning rotate this)
##         Surface     (MeshInstance3D, globe_surface.gdshader)
##         Atmosphere  (MeshInstance3D, globe_atmosphere.gdshader: rim glow + clouds)
##         Grid        (MeshInstance3D, globe_grid.gdshader: lon/lat lines)
##       FlightPath (Node3D, set_flight_path(): dotted arc + rocket flying down to a spot)
##         Dots   (MultiMeshInstance3D)
##         Rocket (Node3D: body, nose, fins, flame)
##     Display (Sprite2D showing the Viewport, nearest filtering)
##
## Usage:
##   var globe := PlanetGlobe.new()
##   globe.setup(planet, 210)
##   globe.position = Vector2(200, 150)
##   add_child(globe)
##   globe.face(region.lon, region.lat)

const SURFACE_SHADER := preload("res://world/solar_system/globe/globe_surface.gdshader")
const ATMOSPHERE_SHADER := preload("res://world/solar_system/globe/globe_atmosphere.gdshader")
const GRID_SHADER := preload("res://world/solar_system/globe/globe_grid.gdshader")
const MARKER_COLOR := Color("f2d16b")
const FLIGHT_SHADER := preload("res://world/solar_system/globe/globe_flight.gdshader")
const OUTLINE_SHADER := preload("res://world/solar_system/globe/globe_outline.gdshader")

@export_group("Size")
## Atmosphere sphere radius, relative to the surface (1.0). Also sets how much space is
## left around the planet in the viewport.
@export var atmosphere_scale := 1.08
## Room around the planet in the viewport, in planet radii (the flight path flies out here).
@export var view_scale := 1.7
## Grid sphere radius, relative to the surface. Raised a little off the ground (Luke, Dec 15),
## and drawn after the atmosphere so the lines sit over the clouds.
@export var grid_scale := 1.03
## Grid line opacity when fully shown (0..1). Luke, Dec 15: more see-through than the old 0.6.
@export_range(0.0, 1.0) var grid_alpha := 0.3
## Render at diameter / pixel_size and scale up by pixel_size: 2 = chunkier pixels.
@export_range(1, 4) var pixel_size := 1
## Sphere smoothness. Higher = rounder edge at big sizes.
@export var mesh_segments := 96

@export_group("Motion")
## Radians per second while spinning (the planet's own rotation speed).
@export var spin_speed := 0.15
## Mouse drag (Luke, Dec 15): dragging sideways spins the planet about its axis faster, slower
## or backwards. After letting go the spin glides back to spin_speed; higher = quicker return.
@export var spin_return := 0.8
## Fastest a drag can fling the spin (radians per second, either way).
@export var spin_max := 4.0

@export_group("Spin axis")
## Axial tilt (Luke, Dec 15): how far the spin axis leans from straight up, in degrees.
## setup() copies it from the planet (seeded per planet, see PlanetInfo.axial_tilt_deg).
@export_range(0.0, 90.0) var axial_tilt_deg := 23.4
## Which way the axis leans: 0 = toward screen right, 90 = toward the camera, 180 = left.
@export_range(-180.0, 180.0) var axial_tilt_toward_deg := 20.0

@export_group("3D view")
## Right-drag turns the whole planet in any direction (a trackball) on top of its spin, which
## keeps animating underneath. Radians of turn per screen px of drag, relative to the radius.
@export var view_drag_gain := 1.0
## 0 = the planet stays where you leave it; > 0 = it glides back to the normal view after you
## let go (higher = quicker).
@export var view_return := 0.0

@export_group("Light")
## Screen direction the light comes from, like PlanetSprite (x right, y down).
@export var light_dir := Vector2(-0.6, -0.4)
## How much the light comes from the viewer's side: 0 = side-lit half moon, 1 = mostly lit.
@export var light_depth := 0.25
@export var light_bands := 5
@export var dither := true

@export_group("Terrain detail")
## Earth-like surface map detail follows the camera (Luke, Dec 15): the map is rebuilt so it
## has about this many texels per screen pixel round the equator (1 = one texel per pixel at
## the centre of the disc). Widths are powers of two, between these limits.
@export_range(0.25, 2.0) var surface_texels_per_px := 1.0
@export var surface_min_width := 256
@export var surface_max_width := 2048

@export_group("Atmosphere")
## 0 = clear sky. Earth-like planets only.
@export_range(0.0, 1.0) var cloud_cover := 0.6

@export_group("Flight path")
## The rocket stays put at this point of the path (0 = start in orbit, 1 = landing spot);
## the dots march past it towards the landing spot, which reads as the rocket moving.
@export_range(0.0, 1.0) var rocket_at := 0.2
## How fast the dots march towards the landing spot, in dot spacings per second.
@export var dot_march_speed := 2.5
## Where the path starts, as a screen direction from the landing spot (x right, y down)
## and a height above the surface in planet radii.
@export var flight_start_dir := Vector2(-1.0, 0.1)
@export var flight_start_height := 0.4
## How far round the planet the path travels (radians of arc).
@export var flight_arc := 0.9
## Number of dots along the path, and the size of each dot in screen pixels.
@export var flight_dots := 34
@export var flight_dot_px := 2.0
## Rocket length in screen pixels.
@export var rocket_px := 24.0
## Two-tone outline round the rocket so it reads against both the planet and dark space:
## a dark inner line, then a light outer line (each this many screen px thick).
@export var rocket_outline_color := Color("10141f")
@export var rocket_rim_color := Color("ffe9b0")
@export var rocket_outline_px := 1.0
@export var flight_color := Color("ffe9b0")   # paler than the grid so the path stands out

var planet: PlanetInfo
var diameter: int = 210

var _viewport: SubViewport
var _camera: Camera3D
var _sun: DirectionalLight3D
var _globe: Node3D
var _surface: MeshInstance3D
var _atmosphere: MeshInstance3D
var _grid: MeshInstance3D
var _display: Sprite2D
var _rim: PlanetRimLight       # rim light / eclipse corona over the display

var _lon := 0.0
var _lat := 0.0
var _spinning := true
var _spin_velocity := 0.15     # current spin (radians/s); eases back to spin_speed
var _dragging := false
var _drag_velocity := 0.0      # smoothed spin the mouse is giving while held
var _drag_step := 0.0          # radians dragged since last frame
var _view := Quaternion.IDENTITY   # right-drag 3D view turn, applied on top of tilt and spin
var _view_dragging := false
var _flight: Node3D            # FlightPath node, null until set_flight_path(true, ...)
var _flight_dots: MultiMeshInstance3D
var _rocket: Node3D
var _flight_lonlat := Vector2.ZERO
var _flight_time := 0.0
var _surface_width := 0             # width of the surface map on the globe now (0 = not Earth-like)
var _surface_wanted := 0            # width being built on a worker thread

## Surface maps by "planet id:width", shared by every globe. Built on the WorkerThreadPool so
## the screen never stalls (1024 wide takes about a second).
static var _detail_maps := {}
static var _detail_tasks := {}      # key -> WorkerThreadPool task id
static var _detail_mutex := Mutex.new()


# --- Building ----------------------------------------------------------------------------------

## Build the globe for `p_planet`, `p_diameter` screen pixels across (the surface, not the
## atmosphere). Call before or after adding to the tree.
func setup(p_planet: PlanetInfo, p_diameter: int) -> void:
	planet = p_planet
	diameter = p_diameter
	axial_tilt_deg = planet.axial_tilt_deg
	axial_tilt_toward_deg = planet.axial_tilt_toward_deg
	VisualTuning.attach(self, &"globe")   # Settings > Visuals sliders
	for child in get_children():
		child.free()
	@warning_ignore("integer_division")
	var render_diameter := maxi(8, diameter / pixel_size)
	var vp_px := _even(ceili(render_diameter * maxf(atmosphere_scale, view_scale)) + 2)

	_viewport = _build_viewport(vp_px)
	_camera = _build_camera(vp_px, render_diameter)
	_sun = _build_sun()
	_viewport.add_child(_camera)
	_viewport.add_child(_sun)
	_viewport.add_child(_build_environment())

	_globe = Node3D.new()
	_globe.name = "Globe"
	_viewport.add_child(_globe)
	_surface = _build_layer("Surface", 1.0, _surface_material())
	_atmosphere = _build_layer("Atmosphere", atmosphere_scale, _atmosphere_material())
	_grid = _build_layer("Grid", grid_scale, _grid_material())
	_grid.visible = false

	_display = Sprite2D.new()
	_display.name = "Display"
	_display.texture = _viewport.get_texture()
	_display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_display.scale = Vector2(pixel_size, pixel_size)
	var premul := CanvasItemMaterial.new()  # the viewport writes premultiplied alpha
	premul.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	_display.material = premul
	add_child(_display)
	_rim = PlanetRimLight.new()
	add_child(_rim)
	_rim.set_diameter(diameter)

	set_light_dir(light_dir, light_depth)
	_apply_rotation()
	if planet.look == PlanetInfo.Look.EARTH_LIKE:
		_surface_width = PlanetSprite.SURFACE_SIZE.x
		_update_detail()


## Redraw at a new on-screen size (the camera got closer or further) while keeping one texel
## per screen pixel. Only the viewport and its camera change, so this is cheap enough to call
## every frame during a camera flight. Does nothing if the size is unchanged.
func set_diameter(p_diameter: int) -> void:
	p_diameter = maxi(8, p_diameter)
	if p_diameter == diameter or _viewport == null:
		return
	diameter = p_diameter
	_rim.set_diameter(diameter)
	@warning_ignore("integer_division")
	var render_diameter := maxi(8, diameter / pixel_size)
	var vp_px := _even(ceili(render_diameter * maxf(atmosphere_scale, view_scale)) + 2)
	_viewport.size = Vector2i(vp_px, vp_px)
	_camera.size = 2.0 * vp_px / render_diameter
	_update_detail()


# --- Terrain detail ----------------------------------------------------------------------------

## Surface map width this diameter needs: the equator shows about PI * diameter px across the
## whole turn, so that many texels keep one texel per pixel.
func detail_width_for(p_diameter: int) -> int:
	var want := PI * p_diameter / float(pixel_size) * surface_texels_per_px
	var w := surface_min_width
	while w < want and w < surface_max_width:
		w *= 2
	return w


## Start building the map for [param p_diameter] now (e.g. before the camera flies in), so it
## is ready on arrival. Uses it at once if it is already built.
func prewarm_detail(p_diameter: int) -> void:
	if _surface_width > 0:
		_request_detail(detail_width_for(p_diameter))


func surface_width() -> int:
	return _surface_width


func _update_detail() -> void:
	if _surface_width <= 0:
		return
	var w := detail_width_for(diameter)
	# only ever go up in detail (a closer look); going back out keeps the sharper map
	if w > _surface_width:
		_request_detail(w)


func _request_detail(w: int) -> void:
	if w <= _surface_width and w <= _surface_wanted:
		return
	_surface_wanted = maxi(_surface_wanted, w)
	var key := "%s:%d" % [planet.id, w]
	_detail_mutex.lock()
	var busy := _detail_maps.has(key) or _detail_tasks.has(key)
	_detail_mutex.unlock()
	if busy:
		return
	var src := planet
	var task := WorkerThreadPool.add_task(func():
		var gen := src.make_generator()    # own generator: never shared between threads
		@warning_ignore("integer_division")
		var img := gen.build_color_image(gen.generate(w, w / 2))
		_detail_mutex.lock()
		_detail_maps[key] = img
		_detail_mutex.unlock(), false, "PlanetGlobe surface %s" % key)
	_detail_mutex.lock()
	_detail_tasks[key] = task
	_detail_mutex.unlock()


## Swap in the sharpest finished map not yet on the globe (called every frame, cheap).
func _poll_detail() -> void:
	if _surface_wanted <= _surface_width:
		return
	var w := _surface_wanted
	while w > _surface_width:
		var key := "%s:%d" % [planet.id, w]
		_detail_mutex.lock()
		var img: Image = _detail_maps.get(key)
		var task: int = _detail_tasks.get(key, -1)
		_detail_mutex.unlock()
		if img:
			if task >= 0 and WorkerThreadPool.is_task_completed(task):
				WorkerThreadPool.wait_for_task_completion(task)
				_detail_mutex.lock()
				_detail_tasks.erase(key)
				_detail_mutex.unlock()
			var tex := ImageTexture.create_from_image(img)
			(_surface.material_override as ShaderMaterial).set_shader_parameter("surface_map", tex)
			_surface_width = w
			return
		w /= 2


func _build_viewport(vp_px: int) -> SubViewport:
	var vp := SubViewport.new()
	vp.name = "Viewport"
	vp.size = Vector2i(vp_px, vp_px)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	return vp


## Orthographic, sized so the surface sphere (radius 1) is exactly render_diameter px wide.
func _build_camera(vp_px: int, render_diameter: int) -> Camera3D:
	var cam := Camera3D.new()
	cam.name = "Camera"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.0 * vp_px / render_diameter
	cam.position = Vector3(0, 0, 4)
	cam.near = 0.1
	cam.far = 10.0
	cam.current = true
	return cam


func _build_sun() -> DirectionalLight3D:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_energy = 1.0
	sun.shadow_enabled = false
	return sun


## No sky, no ambient light, no tonemapping: colours come out as the map paints them.
func _build_environment() -> WorldEnvironment:
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world_env := WorldEnvironment.new()
	world_env.name = "Environment"
	world_env.environment = env
	return world_env


func _build_layer(layer_name: String, radius: float, mat: ShaderMaterial) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = mesh_segments
	@warning_ignore("integer_division")
	sphere.rings = mesh_segments / 2
	var mesh := MeshInstance3D.new()
	mesh.name = layer_name
	mesh.mesh = sphere
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_globe.add_child(mesh)
	return mesh


# --- Layer materials ---------------------------------------------------------------------------

func _surface_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SURFACE_SHADER
	mat.set_shader_parameter("light_bands", light_bands)
	mat.set_shader_parameter("dither", dither)
	if planet.look == PlanetInfo.Look.EARTH_LIKE:
		mat.set_shader_parameter("surface_map", PlanetSprite.surface_texture(planet))
	else:
		# Non-Earth looks: noise coloured from the planet's palette (darkest to lightest).
		mat.set_shader_parameter("use_palette", true)
		mat.set_shader_parameter("palette_bands", planet.look == PlanetInfo.Look.GAS_GIANT)
		mat.set_shader_parameter("palette_seed", float(hash(planet.id) % 97))
		var names := ["color_a", "color_b", "color_c", "color_d"]
		for i in mini(4, planet.palette.size()):
			mat.set_shader_parameter(names[i], planet.palette[i])
	return mat


func _atmosphere_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = ATMOSPHERE_SHADER
	mat.set_shader_parameter("atmosphere_color", planet.atmosphere_color)
	mat.set_shader_parameter("shell_radius", atmosphere_scale)
	mat.set_shader_parameter("light_bands", light_bands)
	var earth := planet.look == PlanetInfo.Look.EARTH_LIKE
	mat.set_shader_parameter("cloud_cover", cloud_cover if earth else 0.0)
	mat.set_shader_parameter("cloud_seed", float(planet.terrain_seed % 1000))
	return mat


func _grid_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = GRID_SHADER
	# drawn after the atmosphere (priority 0), so the lines show over the clouds
	mat.render_priority = 1
	mat.set_shader_parameter("line_color", Color(1.0, 0.9, 0.3, grid_alpha))
	return mat


# --- Turning -----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_poll_detail()
	if not _view_dragging and view_return > 0.0 and not _view.is_equal_approx(Quaternion.IDENTITY):
		_view = _view.slerp(Quaternion.IDENTITY, 1.0 - exp(-delta * view_return))
		_apply_rotation()
	if _spinning and _globe:
		if _dragging:
			# the planet follows the mouse; remember how fast, to fling it on release
			if delta > 0.0:
				_drag_velocity = lerpf(_drag_velocity, _drag_step / delta, minf(1.0, delta * 12.0))
			_lon = wrapf(_lon + _drag_step, -PI, PI)
			_drag_step = 0.0
		else:
			_spin_velocity = lerpf(_spin_velocity, spin_speed, 1.0 - exp(-delta * spin_return))
			_lon = wrapf(_lon + delta * _spin_velocity, -PI, PI)
		_apply_rotation()
	if _flight and _flight.visible:
		_flight_time += delta
		_update_flight()


## Turn the globe so (lon, lat) faces the viewer. Stops the spin.
func face(lon: float, lat: float) -> void:
	_spinning = false
	_lon = lon
	_lat = lat
	_apply_rotation()


func set_spinning(on: bool) -> void:
	_spinning = on


## Mouse drag sideways by [param dx_px] screen pixels: the surface under the mouse moves with
## it (one planet radius of drag = one radian of turn). Call end_drag() on release.
func drag(dx_px: float) -> void:
	if not _dragging:
		_dragging = true
		_drag_velocity = _spin_velocity
	# lon grows as the surface moves left (spin_speed > 0 turns it right to left), so a drag
	# to the right lowers it
	_drag_step -= dx_px * 2.0 / maxf(8.0, diameter)


## Let go after drag(): the spin keeps the speed the drag gave it, then glides back to
## spin_speed.
func end_drag() -> void:
	if not _dragging:
		return
	_dragging = false
	_spin_velocity = clampf(_drag_velocity, -spin_max, spin_max)


func is_dragging() -> bool:
	return _dragging


## Longitude currently facing the viewer.
func current_lon() -> float:
	return _lon


## Right-drag by [param rel] screen px: turns the whole planet like a trackball (drag right =
## the front moves right, drag down = the front moves down). Its own spin keeps running.
func turn_view(rel: Vector2) -> void:
	_view_dragging = true
	var k := view_drag_gain * 2.0 / maxf(8.0, diameter)
	var turn := Quaternion(Vector3.UP, rel.x * k) * Quaternion(Vector3.RIGHT, rel.y * k)
	_view = (turn * _view).normalized()
	_apply_rotation()


func end_turn_view() -> void:
	_view_dragging = false


## Back to the normal view (no 3D turn).
func reset_view() -> void:
	_view = Quaternion.IDENTITY
	_apply_rotation()


## The tilted spin axis: straight up leaned by axial_tilt_deg toward axial_tilt_toward_deg.
func axis_basis() -> Basis:
	var toward := deg_to_rad(axial_tilt_toward_deg)
	var lean := Vector3(cos(toward), 0.0, sin(toward))
	return Basis(Vector3.UP.cross(lean).normalized(), deg_to_rad(axial_tilt_deg))


## Layers, outermost first: the 3D view turn (right-drag), tip by lat round the screen's x axis
## (face()), the tilted axis, then the spin by -lon round the planet's own axis (brings lon to
## the front). The flight path reads the result, so it stays on its spot through all of them.
func _apply_rotation() -> void:
	if _globe:
		_globe.basis = Basis(_view) * Basis(Vector3.RIGHT, _lat) * axis_basis() * Basis(Vector3.UP, -_lon)


# --- Overlays and light ------------------------------------------------------------------------

func set_grid(on: bool) -> void:
	set_grid_opacity(1.0 if on else 0.0)


## Lon/lat grid opacity, 0..1 (the PLANET stage fades it in).
func set_grid_opacity(amount: float) -> void:
	_grid.visible = amount > 0.01
	(_grid.material_override as ShaderMaterial).set_shader_parameter("opacity", clampf(amount, 0.0, 1.0))


## Amber ring around (lon, lat), `radius` in radians of arc.
func set_marker(on: bool, lon := 0.0, lat := 0.0, radius := 0.08) -> void:
	var mat := _surface.material_override as ShaderMaterial
	mat.set_shader_parameter("show_marker", on)
	mat.set_shader_parameter("marker_lonlat", Vector2(lon, lat))
	mat.set_shader_parameter("marker_radius", radius)
	mat.set_shader_parameter("marker_color", MARKER_COLOR)


# --- Flight path ---------------------------------------------------------------------------------

## Dotted flight path from orbit down to (lon, lat), with a small outlined rocket on it. The dots
## march towards the landing spot to show the rocket is on its way.
## Replaces the old amber ring marker on the planet zoom.
func set_flight_path(on: bool, lon := 0.0, lat := 0.0) -> void:
	if on and _flight == null:
		_build_flight()
	if _flight:
		_flight.visible = on
	_flight_lonlat = Vector2(lon, lat)
	_flight_time = 0.0
	if on:
		_update_flight()


func _build_flight() -> void:
	var px := 2.0 / (diameter / float(pixel_size))   # one screen pixel in world units
	_flight = Node3D.new()
	_flight.name = "FlightPath"
	_viewport.add_child(_flight)

	var dot := QuadMesh.new()
	dot.size = Vector2.ONE * px * flight_dot_px
	dot.material = _flat(flight_color)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = dot
	mm.instance_count = flight_dots
	_flight_dots = MultiMeshInstance3D.new()
	_flight_dots.name = "Dots"
	_flight_dots.multimesh = mm
	_flight.add_child(_flight_dots)

	# Rocket built along +Y (nose up), then pointed along the path each frame.
	var length := px * rocket_px
	_rocket = Node3D.new()
	_rocket.name = "Rocket"
	_flight.add_child(_rocket)
	_rocket_part("Body", _cylinder(length * 0.16, length * 0.55), Vector3.ZERO, Color("ebf3fa"))
	_rocket_part("Nose", _cone(length * 0.16, length * 0.3), Vector3(0, length * 0.42, 0), Color("c4472f"))
	_rocket_part("Fins", _cone(length * 0.3, length * 0.22), Vector3(0, -length * 0.25, 0), Color("c4472f"))
	var flame := _rocket_part("Flame", _cone(length * 0.12, length * 0.3), Vector3(0, -length * 0.5, 0), Color("ffc56b"))
	flame.rotation.x = PI   # point the flame cone backwards
	(flame.material_override as ShaderMaterial).set_shader_parameter("flicker_rate", 8.0)


## Positions dots and rocket for this frame. Everything is in the view's space, so the path
## follows the landing spot while the globe turns.
func _update_flight() -> void:
	var target := _globe.basis * _lonlat_to_unit(_flight_lonlat.x, _flight_lonlat.y)
	# start: off to one side of the target on screen, raised above the surface
	var side := Vector3(flight_start_dir.x, -flight_start_dir.y, 0.0).normalized()
	var axis := target.cross(side)
	var start_dir := target.rotated(axis.normalized(), flight_arc) if axis.length() > 0.01 else target
	# dots march from orbit towards the landing spot; the rocket holds still at rocket_at
	var march := fmod(_flight_time * dot_march_speed, 1.0)
	var mm := _flight_dots.multimesh
	for i in flight_dots:
		var u := (float(i) + march) / flight_dots
		mm.set_instance_transform(i, Transform3D(Basis(), _flight_point(start_dir, target, u)))
	var here := _flight_point(start_dir, target, rocket_at)
	var ahead := _flight_point(start_dir, target, rocket_at + 0.02)
	var forward := (ahead - here).normalized()
	_rocket.position = here
	_rocket.basis = Basis(Quaternion(Vector3.UP, forward)) if forward.length() > 0.5 else Basis()


## Point on the path at u (0 = start in orbit, 1 = on the landing spot): the direction swings
## from start to target while the height eases down, like a descent from orbit.
func _flight_point(start_dir: Vector3, target: Vector3, u: float) -> Vector3:
	var dir := start_dir.slerp(target, u)
	var height := flight_start_height * pow(1.0 - u, 1.6)
	return dir * (1.0 + 0.012 + height)


## Generator convention: lon = atan2(x, z), lat = asin(y), on the unit sphere.
static func _lonlat_to_unit(lon: float, lat: float) -> Vector3:
	return Vector3(cos(lat) * sin(lon), sin(lat), cos(lat) * cos(lon))


func _rocket_part(part_name: String, mesh: Mesh, offset: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.position = offset
	mi.material_override = _flat(color)
	_rocket.add_child(mi)
	# outline: the same mesh again, inside out and pushed out along its normals. The light rim
	# shell is pushed further, so only its outer ring shows round the dark one.
	_outline_shell(mi, mesh, "Outline", rocket_outline_color, rocket_outline_px)
	_outline_shell(mi, mesh, "Rim", rocket_rim_color, rocket_outline_px * 2.0)
	return mi


func _outline_shell(parent: MeshInstance3D, mesh: Mesh, shell_name: String, color: Color, px: float) -> void:
	var shell := MeshInstance3D.new()
	shell.name = shell_name
	shell.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = OUTLINE_SHADER
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("grow", _px_world() * px)
	shell.material_override = mat
	parent.add_child(shell)


## One screen pixel in the viewport's world units.
func _px_world() -> float:
	return 2.0 / (diameter / float(pixel_size))


func _flat(color: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FLIGHT_SHADER
	mat.set_shader_parameter("color", color)
	return mat


static func _cylinder(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 8
	return c


static func _cone(r: float, h: float) -> CylinderMesh:
	var c := _cylinder(r, h)
	c.top_radius = 0.0
	return c


## Where the light comes from on screen (x right, y down), like PlanetSprite's light_dir.
## depth: 0 = from the side, 1 = mostly from the viewer.
func set_light_dir(dir: Vector2, depth := light_depth) -> void:
	light_dir = dir
	light_depth = depth
	var to_sun := Vector3(dir.x, -dir.y, depth).normalized()
	# A DirectionalLight3D shines along its -Z axis, i.e. away from the sun.
	var up := Vector3.UP if absf(to_sun.y) < 0.99 else Vector3.BACK
	_sun.basis = Basis.looking_at(-to_sun, up)
	# The camera is not rotated, so view space = world space for the unshaded atmosphere.
	(_atmosphere.material_override as ShaderMaterial).set_shader_parameter("sun_dir", to_sun)


## Light from the star in 3D (OrbitView): [param light] is the sun direction in the globe's
## view frame (PlanetLighting.view_light: x right, y up, z towards the camera). The globe is
## truly 3D-lit, so phases come straight from it; this adds the rim light / eclipse corona.
## [param min_z] keeps some front light (the PLANET stage uses it so the surface stays readable).
## [param rim_on] = false skips the rim light and corona.
func set_sun(light: Vector3, eclipse := 0.0, min_z := -1.0, rim_on := true) -> void:
	var l := PlanetLighting.shared()
	var f := l._floored(light)
	if f.z < min_z:
		var xy := Vector2(f.x, f.y)
		xy = xy.normalized() * sqrt(1.0 - min_z * min_z) if xy.length() > 0.001 else Vector2(-0.6, 0.4)
		f = Vector3(xy.x, xy.y, min_z)
	set_light_dir(Vector2(f.x, -f.y), f.z)
	_rim.set_sun(f, eclipse, l.rim_color_for(planet), false, rim_on)
	_atmosphere_backlight(l.atmosphere_backlight if rim_on else 0.0)
	(_surface.material_override as ShaderMaterial).set_shader_parameter("ambient", l.night_fill)


func _atmosphere_backlight(amount: float) -> void:
	(_atmosphere.material_override as ShaderMaterial).set_shader_parameter("backlight", amount)


## Integer rounding helper: keeps the viewport an even size so it centres on a whole pixel.
static func _even(n: int) -> int:
	return n + (n % 2)
