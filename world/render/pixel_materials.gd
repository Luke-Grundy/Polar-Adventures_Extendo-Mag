@tool
class_name PixelMaterials
extends RefCounted
## Materials for the 3D pixel-art world, built on the shared shader stack in assets/shaders/
## (Luke's set: toon_shader, outline_material, Shadow_grass, Water2, wind, pixelate).
## Use these instead of making StandardMaterial3D so everything shades the same way.

const TOON := preload("res://assets/shaders/toon_shader.gdshader")
const OUTLINE := preload("res://assets/shaders/outline_material.gdshader")
const GRASS := preload("res://assets/shaders/Shadow_grass.gdshader")
const WATER := preload("res://assets/shaders/Water2.gdshader")
const GRASS_TEXTURES := [
	preload("res://assets/textures/Grass Assets/Grass tuft.png"),
	preload("res://assets/textures/Grass Assets/Grass Bush.png"),
	preload("res://assets/textures/Grass Assets/Grass Bush 2.png"),
]

static var _toon_cache := {}


## Banded toon material in one flat colour (cached per colour).
static func toon(color: Color, texture: Texture2D = null) -> ShaderMaterial:
	var key := color.to_html() + (str(texture.get_instance_id()) if texture else "")
	if not _toon_cache.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = TOON
		mat.set_shader_parameter("albedo", color)
		if texture:
			mat.set_shader_parameter("albedo_texture", texture)
		mat.set_shader_parameter("cuts", 3)
		_toon_cache[key] = mat
	return _toon_cache[key]


## Screen-space 1 px outline + highlight pass, drawn on a quad in front of the camera.
static func outline() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = OUTLINE
	mat.set_shader_parameter("shadow_strength", 0.5)
	mat.set_shader_parameter("highlight_strength", 0.2)
	return mat


## Billboard grass lit (and shadowed) like the ground under it.
static func grass(texture: Texture2D, tint: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = GRASS
	mat.set_shader_parameter("albedo", tint)
	mat.set_shader_parameter("texture_albedo", texture)
	return mat


## Toon water with foam where it meets the shore.
static func water(deep: Color, shallow: Color, tiling: Vector2) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WATER
	mat.set_shader_parameter("surfaceNoise", _noise(0.08, 1))
	mat.set_shader_parameter("distortNoise", _noise(0.04, 2))
	mat.set_shader_parameter("surface_noise_tiling", tiling)
	mat.set_shader_parameter("_DepthGradientDeep", deep)
	mat.set_shader_parameter("_DepthGradientShallow", shallow)
	mat.set_shader_parameter("foam_color", Color(0.85, 0.93, 1.0, 1.0))
	return mat


static func _noise(freq: float, noise_seed: int) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.frequency = freq
	n.seed = noise_seed
	var tex := NoiseTexture2D.new()
	tex.noise = n
	tex.width = 128
	tex.height = 128
	tex.seamless = true
	return tex
