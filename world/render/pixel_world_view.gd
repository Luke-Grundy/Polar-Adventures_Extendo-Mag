class_name PixelWorldView
extends SubViewportContainer
## 3D pixel-art view: the world renders into a low-res SubViewport through an orthographic
## isometric camera, then scales up without filtering. The camera snaps to whole texels so the
## pixels don't crawl as it follows something. Add world content under [member world].
##
## After: David Holland, "3D pixel art rendering" (low-res render, nearest upscale, outlines).

const RENDER_SIZE := Vector2i(320, 240)
const SCALE := 2
const PITCH_DEG := -30.0
const YAW_DEG := 45.0

## Vertical size of the view in world units (metres).
@export var view_height := 26.0

var viewport := SubViewport.new()
var world := Node3D.new()
var camera := Camera3D.new()
var sun := DirectionalLight3D.new()
var target := Vector3.ZERO
var _outline := MeshInstance3D.new()


func _ready() -> void:
	stretch = true
	stretch_shrink = SCALE
	size = Vector2(RENDER_SIZE * SCALE)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	viewport.size = RENDER_SIZE
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.positional_shadow_atlas_size = 0
	add_child(viewport)
	viewport.add_child(world)

	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("0b1220")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.65, 0.8)
	env.environment.ambient_light_energy = 0.35
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment.tonemap_exposure = 0.9
	world.add_child(env)

	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 0.85
	sun.light_color = Color(1.0, 0.95, 0.85)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 120.0
	world.add_child(sun)

	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = view_height
	camera.near = 0.5
	camera.far = 400.0
	camera.rotation_degrees = Vector3(PITCH_DEG, YAW_DEG, 0)
	world.add_child(camera)

	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	_outline.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/render/outline_post.gdshader")
	_outline.material_override = mat
	_outline.extra_cull_margin = 16384.0
	_outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(_outline)
	_outline.position = Vector3(0, 0, -1)
	_update_camera()


func _process(_delta: float) -> void:
	_update_camera()


## Places the camera to look at [member target], snapped to the texel grid.
func _update_camera() -> void:
	var basis := camera.global_transform.basis if camera.is_inside_tree() else Basis.from_euler(camera.rotation)
	var texel := view_height / RENDER_SIZE.y
	# express the target in camera space, snap x/y to whole texels, back to world space
	var local := basis.inverse() * target
	local.x = round(local.x / texel) * texel
	local.y = round(local.y / texel) * texel
	var snapped := basis * local
	camera.position = snapped + basis.z * 150.0


## Screen position (in this control's pixels) of a world point.
func project(point: Vector3) -> Vector2:
	return camera.unproject_position(point) * SCALE


func is_visible_point(point: Vector3) -> bool:
	var p := project(point)
	return Rect2(Vector2.ZERO, size).has_point(p) and not camera.is_position_behind(point)
