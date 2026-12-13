class_name StarSprite
extends Sprite2D
## The system's star, drawn with star.gdshader.

const CORONA := 0.4


var diameter := 0
var _mat: ShaderMaterial


func setup(p_diameter: int, star_seed := 0) -> void:
	diameter = p_diameter
	var tex_size := int(diameter * (1.0 + CORONA))
	var img := Image.create_empty(tex_size, tex_size, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	texture = ImageTexture.create_from_image(img)
	var mat := ShaderMaterial.new()
	_mat = mat
	mat.shader = preload("res://world/solar_system/shaders/star.gdshader")
	mat.set_shader_parameter("pixels", float(tex_size))
	mat.set_shader_parameter("corona_width", CORONA)
	mat.set_shader_parameter("seed", float(star_seed % 997))
	material = mat


## Redraw at a new on-screen size with one texel per screen pixel (never scale the sprite).
func set_diameter(p_diameter: int) -> void:
	p_diameter = maxi(2, p_diameter)
	if p_diameter == diameter or _mat == null:
		return
	diameter = p_diameter
	var tex_size := int(diameter * (1.0 + CORONA))
	var img := Image.create_empty(tex_size, tex_size, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	texture = ImageTexture.create_from_image(img)
	_mat.set_shader_parameter("pixels", float(tex_size))
