@tool
class_name PixelWorldView
extends SubViewportContainer
## 3D pixel-art view: the world renders into a low-res SubViewport, then scales up without
## filtering. Add world content under [member world].
##
## Texel snapping (after David Holland, "3D pixel art rendering"):
##   1. the orthographic camera only moves in whole texels, so every edge in the low-res picture
##      stays put while the camera follows something (no shimmer or crawling pixels);
##   2. the finished picture is then slid by the leftover fraction of a texel (texel_shift.gdshader),
##      so the motion still looks smooth. The SubViewport renders [constant MARGIN] spare texels on
##      every side so the slide never shows an empty edge, and this control clips them off.
## Step 2 only shows when the window draws more than one screen pixel per texel, which needs the
## project's Display > Window > Stretch > Mode set to canvas_items. With "viewport" it rounds to 0.
##
## Who moves the camera: a CameraRig (camera_rig.gd) calls show_ortho()/show_perspective() each
## frame. Without a rig the view follows [member target] in the locked iso shot at [member zoom].

## Art & Design style guide: render 640x360 at 48 screen px per metre, shown 1:1 in the
## 640-wide game viewport (the window then scales by whole numbers).
const RENDER_SIZE := Vector2i(640, 360)
## Spare texels rendered on each side for the sub-texel slide (see above).
const MARGIN := 1
const SCALE := 1
const PX_PER_M := 48.0
const PITCH_DEG := -30.0
const YAW_DEG := 45.0
const TEXEL_SHIFT := preload("res://world/render/texel_shift.gdshader")

## Integer zoom step: 1 = close (1 m = 48 px), 2 = driving (1 m = 24 px), and so on.
## Whole steps keep every texel the same size on screen.
@export_range(1, 8) var zoom := 1:
	set(value):
		zoom = maxi(1, value)
		view_height = RENDER_SIZE.y / PX_PER_M * zoom

## How far back the camera sits along its view axis (m). Must clear the tallest peaks
## (about 650 m on Terra's landscape-scale terrain); the far plane follows it.
@export var camera_distance := 2000.0

@export_group("Keep the subject visible")
## Hide terrain between the camera and the subject: the near plane is moved up to just in front
## of what the camera looks at, so a ridge between them is cut away instead of hiding the rover.
@export var clip_in_front := true
## Extra depth (m) kept in front of the subject, past the ground at the bottom edge of the view.
@export var clip_margin_m := 12.0
@export_group("")

## Turn off to see the raw snapped picture (step 1 only) when judging the effect.
@export var smooth_subtexel_shift := true

## Vertical size of the view in world units (metres). Set through [member zoom].
var view_height := RENDER_SIZE.y / PX_PER_M

## Point the default iso shot looks at (ignored while a CameraRig drives the view).
var target := Vector3.ZERO
## Set by a CameraRig: the rig then calls show_ortho()/show_perspective() itself.
var rig_controlled := false

## Nodes (saved in pixel_world_view.tscn; built in code when the script is used with .new()).
var viewport: SubViewport
var world: Node3D
var camera: Camera3D
var sun: DirectionalLight3D
var environment: WorldEnvironment
var _outline: MeshInstance3D
## Current slide of the picture in this control's pixels (texel snapping step 2).
var _shift := Vector2.ZERO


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
	if not material:
		material = ShaderMaterial.new()
		(material as ShaderMaterial).shader = TEXEL_SHIFT
	show_ortho(target, view_height)


## Builds the default node tree (used to make the .tscn, and by PixelWorldView.new()).
func build_default_nodes() -> void:
	# The control is the visible 640x360 window onto a slightly bigger render (MARGIN each side).
	stretch = false
	clip_contents = true
	size = Vector2(RENDER_SIZE * SCALE)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var shift := ShaderMaterial.new()
	shift.shader = TEXEL_SHIFT
	material = shift
	var vp := SubViewport.new()
	vp.name = "SubViewport"
	vp.size = RENDER_SIZE + Vector2i.ONE * MARGIN * 2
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
	if not rig_controlled:
		show_ortho(target, view_height)


# --- shots (called by CameraRig every frame) -----------------------------------------------------

## Orthographic shot looking at [param focus], [param height] metres tall, at [param pitch_deg] /
## [param yaw_deg]. Snapped to the texel grid (texel snapping steps 1 and 2).
func show_ortho(focus: Vector3, height: float, pitch_deg := PITCH_DEG, yaw_deg := YAW_DEG) -> void:
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.rotation_degrees = Vector3(pitch_deg, yaw_deg, 0)
	# the render is MARGIN texels taller than what is shown, so the camera sees that much more
	var texel := height / RENDER_SIZE.y
	camera.size = height + texel * MARGIN * 2
	camera.far = camera_distance * 4.0
	# Near plane: normally just in front of the camera. With clip_in_front it moves up to the
	# subject, leaving only the ground visible at the bottom edge of the view plus clip_margin_m.
	# (ground at the bottom edge is height/2 below centre on screen, which is that much / tan(pitch)
	# closer to the camera along the view axis)
	camera.near = 0.5
	if clip_in_front:
		var pitch := absf(deg_to_rad(pitch_deg))
		var ground_in_front := height * 0.5 / tan(maxf(pitch, 0.1))
		camera.near = maxf(0.5, camera_distance - ground_in_front - clip_margin_m)
	var basis := Basis.from_euler(camera.rotation)

	# step 1: express the focus in camera space and snap x/y to whole texels
	var local := basis.inverse() * focus
	var snapped_xy := Vector2(round(local.x / texel), round(local.y / texel)) * texel
	camera.position = basis * Vector3(snapped_xy.x, snapped_xy.y, local.z) + basis.z * camera_distance

	# step 2: the camera stopped short by `left_over` texels, so slide the picture to match.
	# (camera x is screen right; camera y is screen up, so it flips)
	var left_over := (Vector2(local.x, local.y) - snapped_xy) / texel
	_set_shift(Vector2(-left_over.x, left_over.y) * SCALE if smooth_subtexel_shift else Vector2.ZERO)
	_fit_outline()


## Perspective shot from [param from] looking at [param look_at_point], [param fov_deg] tall.
## Not snapped: snapping only works for orthographic cameras.
## [param near] above 0 overrides the near plane (CameraRig uses it to keep the Micro clip-in-front
## going at the start of a blend).
func show_perspective(from: Vector3, look_at_point: Vector3, fov_deg: float, far := 4000.0, near := 0.0) -> void:
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = fov_deg
	camera.position = from
	if not from.is_equal_approx(look_at_point):
		camera.look_at_from_position(from, look_at_point, Vector3.UP)
	var dist := from.distance_to(look_at_point)
	# very narrow lenses sit far away (see CameraRig): keep near/far around the subject
	camera.near = clampf(dist * 0.02, 0.05, 50.0) if near <= 0.0 else near
	camera.far = dist + far
	_set_shift(Vector2.ZERO)
	_fit_outline()


func _set_shift(shift: Vector2) -> void:
	# the window can only show whole screen pixels: round to the screen's pixel grid
	var screen_px := _screen_pixels_per_texel()
	_shift = (shift * screen_px).round() / screen_px
	if material is ShaderMaterial:
		# -MARGIN hides the spare texels on the left/top
		(material as ShaderMaterial).set_shader_parameter("shift_px", _shift - Vector2.ONE * MARGIN * SCALE)


## How many real screen pixels one texel covers (1 unless stretch mode is canvas_items).
func _screen_pixels_per_texel() -> float:
	if not is_inside_tree():
		return 1.0
	var win := get_window()
	if win.content_scale_mode != Window.CONTENT_SCALE_MODE_CANVAS_ITEMS or win.content_scale_size.y <= 0:
		return 1.0
	return maxf(1.0, floorf(float(win.size.y) / win.content_scale_size.y)) * SCALE


## Keeps the outline quad covering the whole view, just past the near plane.
func _fit_outline() -> void:
	if not (_outline and _outline.mesh):
		return
	var aspect := float(viewport.size.x) / viewport.size.y if viewport else 16.0 / 9.0
	var h := camera.size
	var dist := camera.near + 0.05
	if camera.projection == Camera3D.PROJECTION_PERSPECTIVE:
		dist = camera.near * 1.02
		h = 2.0 * dist * tan(deg_to_rad(camera.fov) * 0.5)
	_outline.position = Vector3(0, 0, -dist)
	(_outline.mesh as QuadMesh).size = Vector2(h * aspect, h) * 1.05


## Screen position (in this control's pixels) of a world point.
func project(point: Vector3) -> Vector2:
	return (camera.unproject_position(point) - Vector2.ONE * MARGIN) * SCALE + _shift


func is_visible_point(point: Vector3) -> bool:
	var p := project(point)
	return Rect2(Vector2.ZERO, size).has_point(p) and not camera.is_position_behind(point)
