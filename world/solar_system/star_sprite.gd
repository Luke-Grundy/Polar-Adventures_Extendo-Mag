class_name StarSprite
extends Sprite2D
## The system's star, drawn with star.gdshader.

const CORONA := 0.4


func setup(diameter: int, star_seed := 0) -> void:
	var tex_size := int(diameter * (1.0 + CORONA))
	var img := Image.create_empty(tex_size, tex_size, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	texture = ImageTexture.create_from_image(img)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/solar_system/shaders/star.gdshader")
	mat.set_shader_parameter("pixels", float(tex_size))
	mat.set_shader_parameter("corona_width", CORONA)
	mat.set_shader_parameter("seed", float(star_seed % 997))
	material = mat
