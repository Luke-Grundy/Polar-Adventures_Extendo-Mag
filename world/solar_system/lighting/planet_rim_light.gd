class_name PlanetRimLight
extends Sprite2D
## Rim light (sun shining through a planet's edge) and eclipse corona, drawn over a planet
## (PlanetSprite or PlanetGlobe add one as a child named "RimLight"). Draws nothing while
## the sun is in front of the planet. Settings come from PlanetLighting.

const SHADER := preload("res://world/solar_system/lighting/planet_rim.gdshader")

var lighting: PlanetLighting
var _mat := ShaderMaterial.new()
var _diameter := -1
var _margin := -1


func _init() -> void:
	name = "RimLight"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	material = _mat
	_mat.shader = SHADER
	visible = false


## Size to a planet [param diameter] px across, with room for the corona round it.
func set_diameter(diameter: int) -> void:
	var l := _lighting()
	if diameter == _diameter and l.corona_px == _margin:
		return
	_diameter = diameter
	_margin = l.corona_px
	var size := diameter + 2 * _margin      # same parity as the planet: pixels line up
	var img := Image.create_empty(maxi(2, size), maxi(2, size), false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	texture = ImageTexture.create_from_image(img)
	_mat.set_shader_parameter("pixels", float(size))
	_mat.set_shader_parameter("planet_px", float(diameter))


## [param light]: sun direction in the planet's view frame (PlanetLighting.view_light).
## [param eclipse]: share of the star this planet covers on screen (0..1).
## [param shade_disc]: also darken the disc when backlit (Deep-Fold planets, whose palettes
## never go dark on their own).
## [param rim_on] = false: no rim or corona (the backlit shading still shows).
func set_sun(light: Vector3, eclipse: float, rim_color: Color, shade_disc := false, rim_on := true) -> void:
	var l := _lighting()
	var rim := l.rim_amount(light) * l.rim_strength if rim_on else 0.0
	if not rim_on:
		eclipse = 0.0
	var shade := l.backlit_shade * clampf(-light.z, 0.0, 1.0) if shade_disc else 0.0
	shade = floorf(shade * 4.0) / 4.0       # a few flat steps, pixel-art style
	visible = rim > 0.0 or eclipse > 0.0 or shade > 0.0
	if not visible:
		return
	if l.corona_px != _margin:
		set_diameter(_diameter)
	_mat.set_shader_parameter("light", light)
	_mat.set_shader_parameter("rim", rim)
	_mat.set_shader_parameter("eclipse", eclipse)
	_mat.set_shader_parameter("rim_color", rim_color)
	_mat.set_shader_parameter("corona_color", l.sun_tint)
	_mat.set_shader_parameter("rim_width", float(l.rim_width_px))
	_mat.set_shader_parameter("corona_px", float(l.corona_px))
	_mat.set_shader_parameter("corona_strength", l.corona_strength)
	_mat.set_shader_parameter("levels", l.rim_levels)
	_mat.set_shader_parameter("shade", shade)
	_mat.set_shader_parameter("night_color", l.night_color)


func _lighting() -> PlanetLighting:
	if lighting == null:
		lighting = PlanetLighting.shared()
	return lighting
