class_name PlanetSprite
extends Sprite2D
## Draws one PlanetInfo as a pixel planet at any size. Earth-like planets sample their real
## terrain (pixel_planet.gdshader); the rest use pixel_variant.gdshader.

const EARTH_SHADER := preload("res://world/solar_system/shaders/pixel_planet.gdshader")
const VARIANT_SHADER := preload("res://world/solar_system/shaders/pixel_variant.gdshader")
const SURFACE_SIZE := Vector2i(256, 128)
const RING_EXTENT := 2.0

static var _surface_cache := {}
static var _no_effects: ImageTexture

var planet: PlanetInfo
var diameter: int = 24
var spin_speed: float = 0.15
var _mat := ShaderMaterial.new()
var _lon := 0.0
var _spinning := true


func setup(p_planet: PlanetInfo, p_diameter: int) -> void:
	planet = p_planet
	diameter = p_diameter
	var extent := RING_EXTENT if planet.has_ring else 1.0
	if planet.look == PlanetInfo.Look.EARTH_LIKE:
		extent = 1.0 + 0.1  # atmosphere
	var tex_size := maxi(8, int(diameter * extent))
	var img := Image.create_empty(tex_size, tex_size, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	texture = ImageTexture.create_from_image(img)
	material = _mat
	if planet.look == PlanetInfo.Look.EARTH_LIKE:
		_mat.shader = EARTH_SHADER
		_mat.set_shader_parameter("surface_map", surface_texture(planet))
		_mat.set_shader_parameter("effect_map", empty_effects())
		_mat.set_shader_parameter("marker_map", empty_effects())
		_mat.set_shader_parameter("pixels", float(tex_size))
		_mat.set_shader_parameter("atmosphere_color", planet.atmosphere_color)
		_mat.set_shader_parameter("cloud_seed", float(planet.terrain_seed % 1000))
		_mat.set_shader_parameter("cloud_cover", 0.35)
		_mat.set_shader_parameter("light_dir", Vector2(-0.6, -0.4))
	else:
		_mat.shader = VARIANT_SHADER
		_mat.set_shader_parameter("planet_type", int(planet.look) - 1)
		_mat.set_shader_parameter("pixels", float(tex_size))
		_mat.set_shader_parameter("extent", extent)
		_mat.set_shader_parameter("seed", float(hash(planet.id) % 97))
		_mat.set_shader_parameter("has_ring", planet.has_ring)
		_mat.set_shader_parameter("glow_color", planet.glow_color)
		_mat.set_shader_parameter("atmosphere_color", planet.atmosphere_color)
		_mat.set_shader_parameter("light_dir", Vector2(-0.6, -0.4))
		var names := ["color_a", "color_b", "color_c", "color_d"]
		for i in mini(4, planet.palette.size()):
			_mat.set_shader_parameter(names[i], planet.palette[i])


## Earth-like surface map (equirectangular), cached per planet.
static func surface_texture(p: PlanetInfo) -> ImageTexture:
	if not _surface_cache.has(p.id):
		var gen := p.make_generator()
		var map := gen.generate(SURFACE_SIZE.x, SURFACE_SIZE.y)
		_surface_cache[p.id] = ImageTexture.create_from_image(gen.build_color_image(map))
	return _surface_cache[p.id]


## The Earth shader blends EffectField and marker textures on top; an unset sampler reads as opaque white,
## so give it a transparent one until events are hooked up.
static func empty_effects() -> ImageTexture:
	if _no_effects == null:
		var img := Image.create_empty(4, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		_no_effects = ImageTexture.create_from_image(img)
	return _no_effects


func _process(delta: float) -> void:
	if _spinning and planet and planet.look == PlanetInfo.Look.EARTH_LIKE:
		_lon = wrapf(_lon + delta * spin_speed, -PI, PI)
		_mat.set_shader_parameter("center_lon", _lon)


## Earth-like only: turn the planet so (lon, lat) faces the viewer. Stops the spin.
func face(lon: float, lat: float) -> void:
	_spinning = false
	_lon = lon
	_mat.set_shader_parameter("center_lon", lon)
	_mat.set_shader_parameter("center_lat", lat)


func set_spinning(on: bool) -> void:
	_spinning = on


func set_grid(on: bool) -> void:
	_mat.set_shader_parameter("show_grid", on)


func set_marker(on: bool, lon := 0.0, lat := 0.0, radius := 0.08) -> void:
	_mat.set_shader_parameter("show_marker", on)
	_mat.set_shader_parameter("marker_lonlat", Vector2(lon, lat))
	_mat.set_shader_parameter("marker_radius", radius)
	_mat.set_shader_parameter("marker_color", Color("f2d16b"))


func current_lon() -> float:
	return _lon
