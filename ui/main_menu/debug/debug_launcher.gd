class_name DebugLauncher
extends Control
## Debug menu: start any one part of the game on its own, with a stubbed run, so you don't have
## to play through the incident report to test the trail, the cabin, the HUD and so on.
##
## Left, RUN SETUP: the world seed, the stub run (crew role, season, cargo, start stop) and
## toggles for the trail (camera, speed, events, hold at start) and debugging (F3 overlay,
## time scale). Right, LAUNCH: one button per part (DebugLaunchConfig.Target).
## Your last settings are saved to user://debug_launch.tres and come back next time.
## While a part runs: F8 hold/release the rover, F9 relaunch, F10 back here (DebugSession).
##
## Opened by the main menu's DEBUG button (as a child of its screen holder; the menu frees it
## on back_requested), or run this scene on its own with F6.
##
## Node tree (debug_launcher.tscn, rebuilt by bake_debug_scenes.gd from build_default_nodes()):
##   Backdrop, Title, Setup (VBox of rows), Launch (VBox of target rows), Footer > Back, Hint
## The controls this script reads are %UniqueNames: move and restyle them freely in the editor.

## Back pressed. The main menu frees this screen; run on its own, it opens the main menu.
signal back_requested

const MAIN_MENU_SCENE := "res://ui/main_menu/main_menu.tscn"
const FALLBACK_SCENE := "res://ui/incident_report/incident_report.tscn"
const SEASONS := ["spring", "summer", "fall", "winter"]
const CARGO_TEXT := ["Role start", "Full", "Low (1 each)", "Empty"]
const EVENT_TEXT := ["Normal", "Off", "Frequent"]
const CAMERA_TEXT := ["Micro", "Macro", "Cabin"]
const TIME_SCALES := [0.25, 0.5, 1.0, 2.0, 4.0]
const AMBER := Color("f2d16b")
const HOLO := Color(0.55, 0.9, 1.0)

## The launch buttons, top to bottom: target, button text, what it starts.
const TARGETS := [
	[DebugLaunchConfig.Target.FULL_GAME, "FULL GAME", "Incident report, then the trail. Uses the seed."],
	[DebugLaunchConfig.Target.WALL_SCREEN, "WALL SCREEN", "Solar system to landing site, no report form."],
	[DebugLaunchConfig.Target.TRAIL, "TRAIL", "3D trail from the start stop, with the camera chosen."],
	[DebugLaunchConfig.Target.ROVER_CABIN, "ROVER CABIN", "Parked at the start stop, Cabin camera."],
	[DebugLaunchConfig.Target.CAMERA_TEST, "CAMERA TEST", "Parked at the start stop. F7 cycles Micro, Macro, Cabin."],
	[DebugLaunchConfig.Target.DIAGNOSTICS, "DIAGNOSTICS", "Rover inventory screen with the stub cargo."],
	[DebugLaunchConfig.Target.HUD_BENCH, "HUD BENCH", "Events, field quiz, stop text, routes, endings."],
	[DebugLaunchConfig.Target.CELESTIAL_3D, "3D SKY (NEW)", "New 3D sky renderer vs the classic wall screen. Tab flips."],
]

# --- tuning (Inspector) -------------------------------------------------------------------------

@export_group("Look")
## Colour behind everything (opaque, so it also covers the main menu when opened from it).
@export var backdrop_color := Color(0.02, 0.04, 0.08, 1.0)

# --- state --------------------------------------------------------------------------------------

var config: DebugLaunchConfig
var _map: TrailMap   # this seed's trail map, for the start stop list
var _map_seed := 0
var _map_region: StringName = &""

# --- nodes (saved in debug_launcher.tscn) --------------------------------------------------------

@onready var _seed: LineEdit = %Seed
@onready var _reroll: Button = %Reroll
@onready var _region: OptionButton = %Region
@onready var _role: OptionButton = %Role
@onready var _season: OptionButton = %Season
@onready var _cargo: OptionButton = %Cargo
@onready var _start_stop: OptionButton = %StartStop
@onready var _camera: OptionButton = %Camera
@onready var _speed: SpinBox = %Speed
@onready var _events: OptionButton = %Events
@onready var _time_scale: OptionButton = %TimeScale
@onready var _hold: CheckBox = %HoldAtStart
@onready var _skip_walk: CheckBox = %SkipWalkOut
@onready var _overlay: CheckBox = %DebugOverlay
@onready var _status: Label = %Status
@onready var _back: Button = %Back


func _ready() -> void:
	if not has_node("Setup"):
		build_default_nodes()
		_bind_after_build()
	config = DebugSession.load_config()
	_fill_options()
	_show_config()
	_seed.text_submitted.connect(func(_t): _use_typed_seed())
	_seed.focus_exited.connect(_use_typed_seed)
	_region.item_selected.connect(func(_i): _refresh_stops())
	_reroll.pressed.connect(func():
		WorldSeed.reroll()
		_seed.text = WorldSeed.label()
		_refresh_stops())
	_back.pressed.connect(_on_back)
	for row in TARGETS:
		var button: Button = find_child("Launch" + _target_key(row[0]), true, false)
		if button:
			button.pressed.connect(launch.bind(row[0]))
	_refresh_stops()


## Starts [param target] with the settings on screen.
func launch(target: DebugLaunchConfig.Target) -> void:
	_read_controls()
	config.target = target
	DebugSession.launch(get_tree(), config)


func _on_back() -> void:
	_read_controls()
	ResourceSaver.save(config, DebugSession.SAVE_PATH)
	back_requested.emit()
	# run on its own (F6, or F10 from a part): there is no menu to free us, so open it
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file(MAIN_MENU_SCENE if ResourceLoader.exists(MAIN_MENU_SCENE) else FALLBACK_SCENE)


# --- controls <-> config ------------------------------------------------------------------------

func _fill_options() -> void:
	_region.clear()
	var planet := DebugSession.home_planet()
	for region in (planet.regions if planet else []):
		_region.add_item(region.short_name if region.short_name != "" else String(region.id))
		_region.set_item_metadata(_region.item_count - 1, region.id)
	_role.clear()
	for role in DataRegistry.crew_roles:
		_role.add_item(role.display_name)
		_role.set_item_metadata(_role.item_count - 1, role.id)
	_fill(_season, SEASONS.map(func(s): return s.capitalize()))
	_fill(_cargo, CARGO_TEXT)
	_fill(_camera, CAMERA_TEXT)
	_fill(_events, EVENT_TEXT)
	_fill(_time_scale, TIME_SCALES.map(func(t): return "x%s" % t))


func _show_config() -> void:
	_seed.text = config.seed_text if config.seed_text != "" else WorldSeed.label()
	_region.select(maxi(0, _index_of_meta(_region, config.region_id)))
	_use_typed_seed()
	_role.select(maxi(0, _index_of_meta(_role, config.crew_role_id)))
	_season.select(maxi(0, SEASONS.find(config.season)))
	_cargo.select(config.cargo)
	_camera.select(config.camera)
	_speed.value = config.km_per_second
	_events.select(config.events)
	_time_scale.select(maxi(0, TIME_SCALES.find(config.time_scale)) if config.time_scale in TIME_SCALES else 2)
	_hold.button_pressed = config.hold_at_start
	_skip_walk.button_pressed = config.skip_walk_out
	_overlay.button_pressed = config.debug_overlay


func _read_controls() -> void:
	_use_typed_seed()
	config.seed_text = WorldSeed.label()
	config.region_id = _region_id()
	config.crew_role_id = _role.get_item_metadata(_role.selected) if _role.selected >= 0 else &""
	config.season = SEASONS[_season.selected]
	config.cargo = _cargo.selected as DebugLaunchConfig.Cargo
	config.start_landmark_id = _start_stop.get_item_metadata(_start_stop.selected) if _start_stop.selected >= 0 else &""
	config.camera = _camera.selected
	config.km_per_second = _speed.value
	config.events = _events.selected as DebugLaunchConfig.Events
	config.time_scale = TIME_SCALES[_time_scale.selected]
	config.hold_at_start = _hold.button_pressed
	config.skip_walk_out = _skip_walk.button_pressed
	config.debug_overlay = _overlay.button_pressed


## Applies the seed typed in the field (if it changed) and rebuilds the start stop list.
func _use_typed_seed() -> void:
	var text := _seed.text.strip_edges()
	if text != "" and text != WorldSeed.label():
		WorldSeed.set_seed_text(text)
	_refresh_stops()


## Lists this seed's stops (landing sites first, then points of interest, then the depot).
func _refresh_stops() -> void:
	if _map == null or _map_seed != WorldSeed.world_seed or _map_region != _region_id():
		_map = DebugSession.trail_map_for_seed(_region_id())
		_map_seed = WorldSeed.world_seed
		_map_region = _region_id()
	var keep: StringName = _start_stop.get_item_metadata(_start_stop.selected) \
		if _start_stop.selected >= 0 else (config.start_landmark_id if config else &"")
	_start_stop.clear()
	if _map == null:
		_status.text = "No trail map for this seed."
		return
	var kinds := ["Site", "Stop", "Depot"]
	for kind in [Landmark.Kind.LANDING_SITE, Landmark.Kind.LANDMARK, Landmark.Kind.GOAL]:
		for landmark in _map.landmarks:
			if landmark.kind == kind:
				_start_stop.add_item("%s: %s" % [kinds[kind], landmark.display_name])
				_start_stop.set_item_metadata(_start_stop.item_count - 1, landmark.id)
	_start_stop.select(maxi(0, _index_of_meta(_start_stop, DebugSession.pick_start(_map, keep))))
	_status.text = "Seed %s: %d stops, %d trails." % [WorldSeed.label(), _map.landmarks.size(), _map.edges.size()]


# --- helpers ------------------------------------------------------------------------------------

func _region_id() -> StringName:
	return _region.get_item_metadata(_region.selected) if _region and _region.selected >= 0 else &""


static func _fill(option: OptionButton, items: Array) -> void:
	option.clear()
	for item in items:
		option.add_item(item)


static func _index_of_meta(option: OptionButton, value) -> int:
	for i in option.item_count:
		if option.get_item_metadata(i) == value:
			return i
	return -1


static func _target_key(target: int) -> String:
	return String(DebugLaunchConfig.Target.keys()[target]).to_pascal_case()


func _bind_after_build() -> void:
	# @onready ran before the nodes existed (scene-less run): look them up again
	for prop in ["_seed:Seed", "_reroll:Reroll", "_region:Region", "_role:Role", "_season:Season", "_cargo:Cargo",
			"_start_stop:StartStop", "_camera:Camera", "_speed:Speed", "_events:Events",
			"_time_scale:TimeScale", "_hold:HoldAtStart", "_skip_walk:SkipWalkOut",
			"_overlay:DebugOverlay", "_status:Status", "_back:Back"]:
		var pair: PackedStringArray = prop.split(":")
		set(pair[0], find_child(pair[1], true, false))


# --- default node tree ----------------------------------------------------------------------------

## Builds the default node tree (bake_debug_scenes.gd saves it as debug_launcher.tscn).
func build_default_nodes() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = preload("res://ui/theme/pixel_text_theme.tres")
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = backdrop_color
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var title := Label.new()
	title.name = "Title"
	title.text = "DEBUG LAUNCHER"
	title.theme_type_variation = &"Heading"
	title.add_theme_color_override("font_color", HOLO)
	title.position = Vector2(12, 10)
	add_child(title)

	# left column: what the launched part starts with
	var setup := VBoxContainer.new()
	setup.name = "Setup"
	setup.position = Vector2(12, 30)
	setup.size = Vector2(290, 400)
	setup.add_theme_constant_override("separation", 3)
	add_child(setup)
	setup.add_child(_section("WORLD"))
	var seed_row := _row("Seed", _unique(LineEdit.new(), "Seed"))
	var seed_field: LineEdit = seed_row.get_node("Seed")
	seed_field.placeholder_text = "number or word"
	seed_field.tooltip_text = "World seed: same seed, same world. Enter to apply."
	var reroll: Button = _unique(Button.new(), "Reroll")
	reroll.text = "New"
	reroll.tooltip_text = "Roll a new random seed"
	seed_row.add_child(reroll)
	setup.add_child(seed_row)
	setup.add_child(_section("STUB RUN"))
	var region: OptionButton = _unique(OptionButton.new(), "Region")
	region.tooltip_text = "Which region of the planet to play (the wall screen's REGION stage)"
	setup.add_child(_row("Region", region))
	setup.add_child(_row("Crew role", _unique(OptionButton.new(), "Role")))
	setup.add_child(_row("Season", _unique(OptionButton.new(), "Season")))
	setup.add_child(_row("Cargo", _unique(OptionButton.new(), "Cargo")))
	var stop: OptionButton = _unique(OptionButton.new(), "StartStop")
	stop.clip_text = true
	stop.tooltip_text = "Where the rover starts (trail parts) and which stop the HUD bench uses"
	setup.add_child(_row("Start stop", stop))
	setup.add_child(_section("TRAIL"))
	setup.add_child(_row("Camera", _unique(OptionButton.new(), "Camera")))
	var speed: SpinBox = _unique(SpinBox.new(), "Speed")
	speed.min_value = 1
	speed.max_value = 400
	speed.step = 1
	speed.suffix = "km/s"
	speed.tooltip_text = "Rover speed in trail km per second (game default 30)"
	setup.add_child(_row("Speed", speed))
	setup.add_child(_row("Events", _unique(OptionButton.new(), "Events")))
	var hold: CheckBox = _unique(CheckBox.new(), "HoldAtStart")
	hold.text = "Hold rover at start (F8 drives)"
	setup.add_child(hold)
	var skip: CheckBox = _unique(CheckBox.new(), "SkipWalkOut")
	skip.text = "Skip crew walk-out at stops"
	setup.add_child(skip)
	setup.add_child(_section("DEBUG"))
	setup.add_child(_row("Time scale", _unique(OptionButton.new(), "TimeScale")))
	var overlay: CheckBox = _unique(CheckBox.new(), "DebugOverlay")
	overlay.text = "F3 overlay (also debug event odds)"
	setup.add_child(overlay)

	# right column: one row per part of the game
	var launch_box := VBoxContainer.new()
	launch_box.name = "Launch"
	launch_box.position = Vector2(318, 30)
	launch_box.size = Vector2(310, 400)
	launch_box.add_theme_constant_override("separation", 4)
	add_child(launch_box)
	launch_box.add_child(_section("LAUNCH"))
	for row in TARGETS:
		var key := _target_key(row[0])
		var item := VBoxContainer.new()
		item.name = key
		item.add_theme_constant_override("separation", 1)
		var button := Button.new()
		button.name = "Launch" + key
		button.text = row[1]
		button.theme_type_variation = &"HeadingButton"
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.add_child(button)
		var about := Label.new()
		about.name = "About"
		about.text = row[2]
		about.modulate.a = 0.75
		item.add_child(about)
		launch_box.add_child(item)

	var footer := HBoxContainer.new()
	footer.name = "Footer"
	footer.position = Vector2(12, 452)
	footer.size = Vector2(616, 18)
	footer.add_theme_constant_override("separation", 10)
	add_child(footer)
	var back: Button = _unique(Button.new(), "Back")
	back.text = "BACK"
	back.theme_type_variation = &"HeadingButton"
	footer.add_child(back)
	var status: Label = _unique(Label.new(), "Status")
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.add_theme_color_override("font_color", HOLO)
	footer.add_child(status)
	var hint := Label.new()
	hint.name = "Hint"
	hint.text = "In a part: F7 camera  F8 hold  F9 relaunch  F10 back"
	hint.modulate.a = 0.75
	footer.add_child(hint)


func _unique(node: Node, node_name: String) -> Node:
	node.name = node_name
	node.unique_name_in_owner = true
	return node


func _section(text: String) -> Label:
	var label := Label.new()
	label.name = text.capitalize().replace(" ", "") + "Header"
	label.text = text
	label.theme_type_variation = &"Heading"
	label.add_theme_color_override("font_color", AMBER)
	return label


func _row(caption: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = caption.replace(" ", "") + "Row"
	var label := Label.new()
	label.name = "Caption"
	label.text = caption
	label.custom_minimum_size.x = 80
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row
