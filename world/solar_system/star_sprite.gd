class_name StarSprite
extends Sprite2D
## The system's star, drawn with star.gdshader (boiling surface + flickering corona).
##
## Optional animated effects from the original Pixel Planets star (Deep-Fold, vendored in
## pixel_planets/Star/), each a child sprite with its own shader, all in our sun's warm colours:
##   Sunspots - cell-noise spots drifting across the surface (Star.gdshader), over our body
##   Blobs    - soft bright puffs round the sun (StarBlobs.gdshader), behind it
##   Storms   - curling rim flares (StarFlares.gdshader), in front
## Turn them on with set_effects(); OrbitView does that from Settings or its exports.

const CORONA := 0.4
## The original star's blobs and storms are drawn in a square twice the sun's size.
const HALO_SCALE := 2.0
## Pixel Planets drives its shaders with a hand-made clock (not TIME); these are the original
## Star.gd speed factors for each layer.
const SPOTS_SPEED := 0.005
const BLOBS_SPEED := 0.01
const STORMS_SPEED := 0.015

## Sunspot ramp: our sun's core, mid and edge, then the original's dark red for the spots.
const SPOT_DARK := Color("7c191a")

var diameter := 0
var _mat: ShaderMaterial
var _seed := 0.0
var _time := 0.0
var _spots: Sprite2D
var _blobs: Sprite2D
var _storms: Sprite2D


func setup(p_diameter: int, star_seed := 0) -> void:
	diameter = p_diameter
	var mat := ShaderMaterial.new()
	_mat = mat
	mat.shader = preload("res://world/solar_system/shaders/star.gdshader")
	mat.set_shader_parameter("corona_width", CORONA)
	mat.set_shader_parameter("seed", float(star_seed % 997))
	material = mat
	_seed = float(star_seed % 1000) / 100.0 + 1.0   # the original shaders want seed 1..10
	_resize()


## Redraw at a new on-screen size with one texel per screen pixel (never scale the sprite).
func set_diameter(p_diameter: int) -> void:
	p_diameter = maxi(2, p_diameter)
	if p_diameter == diameter or _mat == null:
		return
	diameter = p_diameter
	_resize()


## Shows or hides the original Pixel Planets effects. Layers are built the first time they are
## needed, so a sun with everything off costs nothing extra.
func set_effects(sunspots: bool, blobs: bool, storms: bool) -> void:
	if sunspots and _spots == null:
		_spots = _layer("Sunspots", "res://world/solar_system/pixel_planets/Star/Star.gdshader", {
			"colors": PackedColorArray([_c("color_core"), _c("color_mid"), _c("color_edge"), SPOT_DARK]),
			"n_colors": 4, "should_dither": true, "size": 4.463, "OCTAVES": 4, "TILES": 1.0,
		})
	if blobs and _blobs == null:
		_blobs = _layer("Blobs", "res://world/solar_system/pixel_planets/Star/StarBlobs.gdshader", {
			"colors": PackedColorArray([_c("color_core")]),
			"circle_amount": 2.0, "circle_size": 1.0, "size": 4.93, "OCTAVES": 4,
		})
		_blobs.show_behind_parent = true
	if storms and _storms == null:
		_storms = _layer("Storms", "res://world/solar_system/pixel_planets/Star/StarFlares.gdshader", {
			"colors": PackedColorArray([_c("color_mid"), _c("color_core")]),
			"should_dither": true, "storm_width": 0.3, "storm_dither_width": 0.0, "scale": 1.0,
			"circle_amount": 2.0, "circle_scale": 1.0, "size": 1.6, "OCTAVES": 4,
		})
	if _spots: _spots.visible = sunspots
	if _blobs: _blobs.visible = blobs
	if _storms: _storms.visible = storms
	_resize()


func _process(delta: float) -> void:
	_time += delta
	for layer: Sprite2D in [_spots, _blobs, _storms]:
		if layer and layer.visible:
			var m: ShaderMaterial = layer.material
			var factor := SPOTS_SPEED if layer == _spots else (BLOBS_SPEED if layer == _blobs else STORMS_SPEED)
			# same clock as the original Planet.gd: t * (round(size) * 2 / time_speed) * factor
			var multiplier: float = roundf(m.get_shader_parameter("size")) * 2.0 / float(m.get_shader_parameter("time_speed"))
			m.set_shader_parameter("time", _time * multiplier * factor)


func _resize() -> void:
	var tex_size := int(diameter * (1.0 + CORONA))
	texture = _blank(tex_size)
	_mat.set_shader_parameter("pixels", float(tex_size))
	if _spots:
		_spots.texture = _blank(diameter)
		_spots.material.set_shader_parameter("pixels", float(diameter))
	for halo: Sprite2D in [_blobs, _storms]:
		if halo:
			var s := int(diameter * HALO_SCALE)
			halo.texture = _blank(s)
			halo.material.set_shader_parameter("pixels", float(s))


func _layer(layer_name: String, shader_path: String, params: Dictionary) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = layer_name
	var m := ShaderMaterial.new()
	m.shader = load(shader_path)
	m.set_shader_parameter("time_speed", 0.05)
	m.set_shader_parameter("rotation", 0.0)
	m.set_shader_parameter("seed", _seed)
	for key in params:
		m.set_shader_parameter(key, params[key])
	s.material = m
	add_child(s)
	return s


## A colour from our own star shader (its defaults), so the effects match the sun.
func _c(param: String) -> Color:
	var v = _mat.get_shader_parameter(param)
	if v == null:
		v = RenderingServer.shader_get_parameter_default(_mat.shader.get_rid(), param)
	return v if v is Color else Color.WHITE


static func _blank(size: int) -> ImageTexture:
	var img := Image.create_empty(maxi(1, size), maxi(1, size), false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	return ImageTexture.create_from_image(img)
