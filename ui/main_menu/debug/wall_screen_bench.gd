class_name DebugWallScreenBench
extends Control
## Wall screen bench: the control room's wall screen (MapScreen) on its own, at its real
## 400x300 size, with the console buttons beside it and no report form. Step through SYSTEM ->
## ORBIT -> PLANET -> REGION -> SITE, roll new worlds, toggle the hologram filter, and once a
## landing site is picked, drive the 3D trail from that site straight away.
##
## Node tree (wall_screen_bench.tscn, rebuilt by bake_debug_scenes.gd from build_default_nodes()):
##   Backdrop, Title, ScreenBox (SubViewportContainer) > ScreenViewport > MapScreen (instanced),
##   Console (buttons and readouts)

const SCREEN_RECT := Rect2(12, 28, 400, 300)
const LIGHT := Color(0.75, 0.95, 1.0)
const AMBER := Color("f2d16b")
const STAGE_TEXT := ["SYSTEM", "ORBIT", "PLANET", "REGION", "SITE"]

# --- tuning (Inspector) -------------------------------------------------------------------------

@export_group("Screen")
## Start with the blue hologram filter on (the incident report shows it on the map stages).
@export var hologram := false

# --- state --------------------------------------------------------------------------------------

var _holo: ShaderMaterial

# --- nodes (saved in wall_screen_bench.tscn) -----------------------------------------------------

@onready var _box: SubViewportContainer = %ScreenBox
@onready var _map: MapScreen = %MapScreen
@onready var _stage: Label = %StageText
@onready var _status: Label = %StatusText
@onready var _site: Label = %SiteText
@onready var _drive: Button = %DriveFromSite
@onready var _holo_toggle: CheckBox = %Hologram


func _ready() -> void:
	_holo = ShaderMaterial.new()
	_holo.shader = preload("res://ui/screen/hologram_texture.gdshader")
	_holo.set_shader_parameter("size_px", SCREEN_RECT.size)
	_holo_toggle.button_pressed = hologram
	_set_hologram(hologram)
	_holo_toggle.toggled.connect(_set_hologram)
	%Refine.pressed.connect(_map.refine)
	%Back.pressed.connect(_map.back)
	%NewWorld.pressed.connect(WorldSeed.reroll)
	WorldSeed.seed_changed.connect(_on_seed_changed)
	_map.stage_changed.connect(_on_stage_changed)
	_map.status.connect(func(text: String): _status.text = "> " + text)
	_map.site_selected.connect(func(site: Landmark): _show_site(site))
	_drive.pressed.connect(_drive_from_site)
	_on_stage_changed(_map.stage)


func _set_hologram(on: bool) -> void:
	_box.material = _holo if on else null
	_map.screen_material = _box.material as ShaderMaterial


func _on_seed_changed(_new_seed: int) -> void:
	_map.reroll()
	_show_site(null)
	_on_stage_changed(_map.stage)


func _on_stage_changed(stage: MapScreen.Stage) -> void:
	_stage.text = "Stage %s   seed %s" % [STAGE_TEXT[stage], WorldSeed.label()]
	%Back.disabled = stage == MapScreen.Stage.SYSTEM
	%Refine.disabled = not _map.can_refine()
	_show_site(_map.selected_site if stage == MapScreen.Stage.SITE else null)


func _show_site(site: Landmark) -> void:
	_site.text = "Site: %s (grid %s)" % [site.display_name, GridRef.label(site.map_position)] if site else "Site: -"
	_drive.disabled = site == null


## Launches the 3D trail from the picked site with the launcher's other settings.
func _drive_from_site() -> void:
	var cfg := DebugSession.load_config()
	cfg.target = DebugLaunchConfig.Target.TRAIL
	cfg.seed_text = WorldSeed.label()
	cfg.start_landmark_id = _map.selected_site.id
	DebugSession.launch(get_tree(), cfg)


# --- default node tree ----------------------------------------------------------------------------

## Builds the default node tree (bake_debug_scenes.gd saves it as wall_screen_bench.tscn).
func build_default_nodes() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = preload("res://ui/theme/pixel_text_theme.tres")
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.02, 0.04, 0.08)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var title := Label.new()
	title.name = "Title"
	title.text = "WALL SCREEN BENCH"
	title.theme_type_variation = &"Heading"
	title.add_theme_color_override("font_color", LIGHT)
	title.position = Vector2(12, 10)
	add_child(title)

	var box := SubViewportContainer.new()
	box.name = "ScreenBox"
	box.unique_name_in_owner = true
	box.position = SCREEN_RECT.position
	box.size = SCREEN_RECT.size
	box.stretch = true
	add_child(box)
	var vp := SubViewport.new()
	vp.name = "ScreenViewport"
	vp.size = Vector2i(SCREEN_RECT.size)
	vp.transparent_bg = true
	vp.handle_input_locally = false
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	box.add_child(vp)
	var map: Node = (load("res://ui/incident_report/map_screen.tscn") as PackedScene).instantiate()
	map.name = "MapScreen"
	map.unique_name_in_owner = true
	vp.add_child(map)

	var console := VBoxContainer.new()
	console.name = "Console"
	console.position = Vector2(424, 28)
	console.size = Vector2(204, 300)
	console.add_theme_constant_override("separation", 4)
	add_child(console)
	for spec in [["Refine", "REFINE"], ["Back", "BACK"], ["NewWorld", "NEW WORLD"]]:
		var button := Button.new()
		button.name = spec[0]
		button.unique_name_in_owner = true
		button.text = spec[1]
		button.theme_type_variation = &"HeadingButton"
		console.add_child(button)
	var holo := CheckBox.new()
	holo.name = "Hologram"
	holo.unique_name_in_owner = true
	holo.text = "Hologram filter"
	console.add_child(holo)
	for label_name in ["StageText", "SiteText"]:
		var label := Label.new()
		label.name = label_name
		label.unique_name_in_owner = true
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 204
		label.add_theme_color_override("font_color", AMBER)
		console.add_child(label)
	var drive := Button.new()
	drive.name = "DriveFromSite"
	drive.unique_name_in_owner = true
	drive.text = "DRIVE FROM SITE"
	drive.theme_type_variation = &"HeadingButton"
	drive.tooltip_text = "Start the 3D trail from the picked site (launcher's other settings)"
	console.add_child(drive)

	var status := Label.new()
	status.name = "StatusText"
	status.unique_name_in_owner = true
	status.position = Vector2(12, 336)
	status.size = Vector2(616, 40)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_color_override("font_color", LIGHT)
	add_child(status)
	var hint := Label.new()
	hint.name = "Hint"
	hint.text = "Click planets and sites on the screen. F9 relaunch, F10 back to the launcher."
	hint.position = Vector2(12, 456)
	hint.modulate.a = 0.75
	add_child(hint)
