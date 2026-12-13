class_name PixelWorldView
extends SubViewportContainer
## 3D pixel-art view: the world renders into a low-res SubViewport through an orthographic
## isometric camera, then scales up without filtering. The camera snaps to whole texels so the
## pixels don't crawl as it follows something. Add world content under [member world].
##
## After: David Holland, "3D pixel art rendering" (low-res render, nearest upscale, outlines).

## Art & Design style guide: render 640x360 at 48 screen px per metre, shown 1:1 in the
## 640-wide game viewport (the window then scales by whole numbers).
const RENDER_SIZE := Vector2i(640, 360)
const SCALE := 1
const PX_PER_M := 48.0
const PITCH_DEG := -30.0
const YAW_DEG := 45.0

## Integer zoom step: 1 = close (1 m = 48 px), 2 = driving (1 m = 24 px), and so on.
## Whole steps keep every texel the same size on screen.
@export_range(1, 8) var zoom := 1:
	set(value):
		zoom = maxi(1, value)
		view_height = RENDER_SIZE.y / PX_PER_M * zoom
		if camera:
			camera.size = view_height
			_fit_outline()

## How far back the camera sits along its view axis (m). Must clear the tallest peaks
## (about 650 m on Terra's landscape-scale terrain); the far plane follows it.
@export var camera_distance := 2000.0:
	set(value):
		camera_distance = value
		if camera:
			camera.far = camera_distance * 4.0

## Vertical size of the view in world units (metres). Set through [member zoom].
var view_height := RENDER_SIZE.y / PX_PER_M

var target := Vector3.ZERO

## Nodes (saved in pixel_world_view.tscn; built in code when the script is used with .new()).
var viewport: SubViewport
var world: Node3D
var camera: Camera3D
var sun: DirectionalLight3D
var environment: WorldEnvironment
var _outline: MeshInstance3D


## The view as an editable scene: pixel_world_view.tscn.
static func create() -> PixelWorldView:
	return (load("res://world/render/pixel_world_view.tscn") as PackedScene).instantiate()


func _ready() -> void:
	if not has_node("SubViewport"):
		build_default_nodes()
	viewport = $SubViewport
	world = $SubViewport/World
	camera = $SubViewport/World/Camera3D
	sun = $SubViewport/World/Sun
	environment = $SubViewport/World/WorldEnvironment
	_outline = $SubViewport/World/Camera3D/Outline
	camera.size = view_height
	camera.far = camera_distance * 4.0
	_fit_outline()
	_update_camera()


## Builds the default node tree (used to make the .tscn, and by PixelWorldView.new()).
func build_default_nodes() -> void:
	stretch = true
	stretch_shrink = SCALE
	size = Vector2(RENDER_SIZE * SCALE)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var vp := SubViewport.new()
	vp.name = "SubViewport"
	vp.size = RENDER_SIZE
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.positional_shadow_atlas_size = 0
	add_child(vp)
	var w := Node3D.new()
	w.name = "World"
	vp.add_child(w)

	var env := WorldEnvironment.new()
	env.name = "WorldEnvironment"
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("0b1220")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.65, 0.8)
	env.environment.ambient_light_energy = 0.35
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment.tonemap_exposure = 0.9
	w.add_child(env)

	var light := DirectionalLight3D.new()
	light.name = "Sun"
	light.rotation_degrees = Vector3(-50, -30, 0)
	light.light_energy = 2.2  # toon_shader divides by PI
	light.light_color = Color(1.0, 0.95, 0.85)
	light.shadow_enabled = true
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = 120.0
	w.add_child(light)

	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = view_height
	cam.near = 0.5
	cam.far = 8000.0
	cam.rotation_degrees = Vector3(PITCH_DEG, YAW_DEG, 0)
	w.add_child(cam)

	# outline pass: a quad covering the whole ortho view, just past the near plane
	var outline := MeshInstance3D.new()
	outline.name = "Outline"
	outline.mesh = QuadMesh.new()
	outline.material_override = PixelMaterials.outline()
	outline.extra_cull_margin = 16384.0
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outline.position = Vector3(0, 0, -1)
	cam.add_child(outline)


func _process(_delta: float) -> void:
	_update_camera()


func _fit_outline() -> void:
	if _outline and _outline.mesh:
		var aspect := float(RENDER_SIZE.x) / RENDER_SIZE.y
		(_outline.mesh as QuadMesh).size = Vector2(view_height * aspect, view_height) * 1.05


## Places the camera to look at [member target], snapped to the texel grid.
func _update_camera() -> void:
	var basis := camera.global_transform.basis if camera.is_inside_tree() else Basis.from_euler(camera.rotation)
	var texel := view_height / RENDER_SIZE.y
	# express the target in camera space, snap x/y to whole texels, back to world space
	var local := basis.inverse() * target
	local.x = round(local.x / texel) * texel
	local.y = round(local.y / texel) * texel
	var snapped := basis * local
	camera.position = snapped + basis.z * camera_distance


## Screen position (in this control's pixels) of a world point.
func project(point: Vector3) -> Vector2:
	return camera.unproject_position(point) * SCALE


func is_visible_point(point: Vector3) -> bool:
	var p := project(point)
	return Rect2(Vector2.ZERO, size).has_point(p) and not camera.is_position_behind(point)
