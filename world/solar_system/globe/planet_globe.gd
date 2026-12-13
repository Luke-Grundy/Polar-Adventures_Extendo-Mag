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

@export_group("Size")
## Atmosphere sphere radius, relative to the surface (1.0). Also sets how much space is
## left around the planet in the viewport.
@export var atmosphere_scale := 1.08
## Grid sphere radius, relative to the surface. Just above it so lines sit on top.
@export var grid_scale := 1.004
## Render at diameter / pixel_size and scale up by pixel_size: 2 = chunkier pixels.
@export_range(1, 4) var pixel_size := 1
## Sphere smoothness. Higher = rounder edge at big sizes.
@export var mesh_segments := 96

@export_group("Motion")
## Radians per second while spinning.
@export var spin_speed := 0.15

@export_group("Light")
## Screen direction the light comes from, like PlanetSprite (x right, y down).
@export var light_dir := Vector2(-0.6, -0.4)
## How much the light comes from the viewer's side: 0 = side-lit half moon, 1 = mostly lit.
@export var light_depth := 0.25
@export var light_bands := 5
@export var dither := true

@export_group("Atmosphere")
## 0 = clear sky. Earth-like planets only.
@export_range(0.0, 1.0) var cloud_cover := 0.35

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

var _lon := 0.0
var _lat := 0.0
var _spinning := true


# --- Building ----------------------------------------------------------------------------------

## Build the globe for `p_planet`, `p_diameter` screen pixels across (the surface, not the
## atmosphere). Call before or after adding to the tree.
func setup(p_planet: PlanetInfo, p_diameter: int) -> void:
	planet = p_planet
	diameter = p_diameter
	for child in get_children():
		child.free()
	var render_diameter := maxi(8, diameter / pixel_size)
	var vp_px := _even(ceili(render_diameter * atmosphere_scale) + 2)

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

	set_light_dir(light_dir, light_depth)
	_apply_rotation()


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
	return mat


# --- Turning -----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _spinning and _globe:
		_lon = wrapf(_lon + delta * spin_speed, -PI, PI)
		_apply_rotation()


## Turn the globe so (lon, lat) faces the viewer. Stops the spin.
func face(lon: float, lat: float) -> void:
	_spinning = false
	_lon = lon
	_lat = lat
	_apply_rotation()


func set_spinning(on: bool) -> void:
	_spinning = on


## Longitude currently facing the viewer.
func current_lon() -> float:
	return _lon


## First spin the globe by -lon around its axis (brings lon to the front),
## then tip it by lat around the screen's x axis (brings lat to the centre).
func _apply_rotation() -> void:
	if _globe:
		_globe.basis = Basis(Vector3.RIGHT, _lat) * Basis(Vector3.UP, -_lon)


# --- Overlays and light ------------------------------------------------------------------------

func set_grid(on: bool) -> void:
	_grid.visible = on


## Amber ring around (lon, lat), `radius` in radians of arc.
func set_marker(on: bool, lon := 0.0, lat := 0.0, radius := 0.08) -> void:
	var mat := _surface.material_override as ShaderMaterial
	mat.set_shader_parameter("show_marker", on)
	mat.set_shader_parameter("marker_lonlat", Vector2(lon, lat))
	mat.set_shader_parameter("marker_radius", radius)
	mat.set_shader_parameter("marker_color", MARKER_COLOR)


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


## Integer rounding helper: keeps the viewport an even size so it centres on a whole pixel.
static func _even(n: int) -> int:
	return n + (n % 2)
