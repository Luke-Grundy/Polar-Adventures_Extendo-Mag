class_name CelestialSystemView
extends Control
## The 3D celestial renderer as a 400x300 screen, the same size as the wall screen
## (Planets team, #165). Star sky behind, the 3D scene in its own SubViewport (own 3D world,
## nearest filtering, 1 texel = 1 px), and the sun's lens flare over it. Hand it any Body tree:
##   view.show_system(map_screen.system_body, map_screen.system_seed)
##
## Tree (celestial_system_view.tscn, rebuilt by tools/bake_celestial_render_scenes.gd):
##   CelestialSystemView
##     Sky            (Starfield: stars planted in space, turned with the camera)
##     WorldBox       (SubViewportContainer)
##       World        (SubViewport, own 3D world, transparent)
##         CelestialRenderer > SystemPivot > Orbits, Bodies
##         Camera     (CelestialCamera)
##     LensFlare      (LensFlareDraw)
## Later stages put this on the wall screen (MapScreen) and in-world hologram planes.

const SIZE := Vector2i(400, 300)

@export_group("Sun flare")
## Same flare as the classic SYSTEM view: OrbitView's flare_strength * flare_overview_strength.
@export var flare_strength := 0.42
@export var flare_color := Color(1.0, 0.82, 0.5)
## Follow Settings > Sun flare (seed driven or picked); off = flare_shape below.
@export var flare_follow_settings := true
@export var flare_shape: OrbitView.FlareShape = OrbitView.FlareShape.X_STAR

var system_seed := 0

@onready var renderer: CelestialRenderer = %CelestialRenderer
@onready var camera: CelestialCamera = %Camera
@onready var sky: Starfield = get_node_or_null(^"Sky")
@onready var flare: LensFlareDraw = get_node_or_null(^"LensFlare")
@onready var world: SubViewport = %World


func _ready() -> void:
	size = Vector2(SIZE)
	if sky:
		sky.size = Vector2(SIZE)
		sky.screen_center = Vector2(SIZE) * 0.5


## Shows [param root] (an existing Body tree). [param p_seed] seeds the sun and sky.
func show_system(root: Body, p_seed: int, context: RenderContext = null) -> void:
	system_seed = p_seed
	if sky:
		sky.set_sky_seed(p_seed)
	renderer.show_system(root, context, p_seed)
	if flare:
		flare.shape = _flare_shape_resource()


func _process(_delta: float) -> void:
	if sky and camera:
		sky.set_camera(camera.sky_basis())
	if flare == null or renderer == null:
		return
	var star := renderer.instance_for(renderer.star_body()) if renderer.star_body() else null
	var on := star != null and star.visible
	flare.show_flare(on, star.screen_pos if on else Vector2.ZERO, Vector2(SIZE) * 0.5,
			star.diameter_px if on else 0.0, flare_color, flare_strength)


func _flare_shape_resource() -> LensFlareShape:
	var which := flare_shape
	var tree := Engine.get_main_loop() as SceneTree
	var settings := tree.root.get_node_or_null("Settings") if tree else null
	if flare_follow_settings:
		if settings and settings.get_value(&"sun_flare_mode") == 1:   # Settings.FlareMode.PICK
			which = settings.get_value(&"sun_flare_shape")
		else:   # seed driven: the same roll OrbitView makes for this system
			which = Seeds.rng(system_seed, "sun_flare").randi_range(OrbitView.FlareShape.X_STAR,
					OrbitView.FlareShape.RING_SPIKES) as OrbitView.FlareShape
	if OrbitView.FLARE_SHAPE_FILES.has(which):
		return load(OrbitView.FLARE_SHAPE_FILES[which])
	return null


## Saved node tree (see class doc).
func build_default_nodes() -> void:
	size = Vector2(SIZE)
	custom_minimum_size = Vector2(SIZE)
	clip_contents = true   # the flare's rays stop at the screen edge
	mouse_filter = Control.MOUSE_FILTER_PASS
	var sky_node := Starfield.new()
	sky_node.name = "Sky"
	sky_node.size = Vector2(SIZE)
	sky_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sky_node)
	var box := SubViewportContainer.new()
	box.name = "WorldBox"
	box.size = Vector2(SIZE)
	box.stretch = true
	add_child(box)
	var vp := SubViewport.new()
	vp.name = "World"
	vp.unique_name_in_owner = true
	vp.size = SIZE
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	box.add_child(vp)
	var r := CelestialRenderer.new()
	r.name = "CelestialRenderer"
	r.unique_name_in_owner = true
	r.context = load("res://world/solar_system/celestial_render/data/system_display.tres")
	r.build_default_nodes()
	vp.add_child(r)
	var cam := CelestialCamera.new()
	cam.name = "Camera"
	cam.unique_name_in_owner = true
	cam.current = true
	vp.add_child(cam)
	var fl := LensFlareDraw.new()
	fl.name = "LensFlare"
	add_child(fl)
