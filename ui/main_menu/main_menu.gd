class_name MainMenu
extends Control
## The game's entry scene: PLAY, SETTINGS, DEBUG, SYSTEMS, QUIT.
##
## PLAY starts the normal game flow (incident report) unchanged. SETTINGS, DEBUG and SYSTEMS
## open a screen as an overlay inside %ScreenHolder; the screen closes itself by emitting
## `back_requested` (or `closed`) and the menu frees it. Each screen is its own scene, owned by
## its team, so the menu only knows their paths (exported below):
##   Settings  ui/main_menu/settings/settings_screen.tscn  (Integration)
##   Debug     ui/main_menu/debug/debug_launcher.tscn      (debug scene launcher)
##   Systems   ui/main_menu/codex/codex_screen.tscn        (in-game systems codex)
## A screen whose scene doesn't exist yet shows its button disabled.
##
## Other scenes return here with get_tree().change_scene_to_file(MainMenu.PATH).

## This scene, for "back to main menu" buttons elsewhere.
const PATH := "res://ui/main_menu/main_menu.tscn"
const HOLO := Color(0.55, 0.9, 1.0)

@export_group("Scenes")
## What PLAY starts: the first scene of the normal game flow.
@export_file("*.tscn") var play_scene := "res://ui/incident_report/incident_report.tscn"
@export_file("*.tscn") var settings_scene := "res://ui/main_menu/settings/settings_screen.tscn"
@export_file("*.tscn") var debug_scene := "res://ui/main_menu/debug/debug_launcher.tscn"
@export_file("*.tscn") var systems_scene := "res://ui/main_menu/codex/codex_screen.tscn"

@export_group("Look")
## Game title at the top (Press Start 2P 8, the Heading type variation).
@export var title_text := "POLAR ADVENTURES"
## Line under the title.
@export var subtitle_text := "Extendo-Mag base"

## The screen open over the menu (settings, debug, systems), or null.
var open_screen: Control

var _buttons: Dictionary = {}  # name -> Button


func _ready() -> void:
	if not has_node("Buttons"):
		build_default_nodes()
	%Title.text = title_text
	%Subtitle.text = subtitle_text
	_buttons = {
		&"play": %PlayButton, &"settings": %SettingsButton, &"debug": %DebugButton,
		&"systems": %SystemsButton, &"quit": %QuitButton,
	}
	%PlayButton.pressed.connect(play)
	%SettingsButton.pressed.connect(open_screen_scene.bind(settings_scene))
	%DebugButton.pressed.connect(open_screen_scene.bind(debug_scene))
	%SystemsButton.pressed.connect(open_screen_scene.bind(systems_scene))
	%QuitButton.pressed.connect(func(): get_tree().quit())
	# screens built by other teams may not be merged yet
	for pair in [[%SettingsButton, settings_scene], [%DebugButton, debug_scene], [%SystemsButton, systems_scene]]:
		var ready := ResourceLoader.exists(pair[1])
		pair[0].disabled = not ready
		if not ready:
			pair[0].tooltip_text = "Coming soon"
	var settings := get_node_or_null("/root/Settings")
	if settings:
		settings.changed.connect(func(_key): _update_seed_line())
	_update_seed_line()
	%PlayButton.grab_focus.call_deferred()


## Starts the game as it is now: picks the run's world seed (Settings), then the incident report.
func play() -> void:
	var settings := get_node_or_null("/root/Settings")
	if settings:
		settings.prepare_run_seed()
	get_tree().change_scene_to_file(play_scene)


## Opens a screen scene over the menu. Returns it (null if it can't be loaded).
func open_screen_scene(path: String) -> Control:
	close_screen()
	if not ResourceLoader.exists(path):
		return null
	var screen := (load(path) as PackedScene).instantiate() as Control
	if screen == null:
		return null
	open_screen = screen
	%ScreenHolder.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for signal_name in [&"back_requested", &"closed"]:
		if screen.has_signal(signal_name):
			screen.connect(signal_name, close_screen)
	%Buttons.visible = false
	return screen


func close_screen() -> void:
	if is_instance_valid(open_screen):
		open_screen.queue_free()
	open_screen = null
	%Buttons.visible = true
	%PlayButton.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	# Esc on a screen that doesn't handle it itself still gets back to the menu
	if event.is_action_pressed("ui_cancel") and open_screen != null:
		get_viewport().set_input_as_handled()
		close_screen()


func _update_seed_line() -> void:
	var settings := get_node_or_null("/root/Settings")
	var line := "World seed: new each PLAY"
	if settings and settings.get_value(&"seed_mode") == 1 and String(settings.get_value(&"locked_seed")).strip_edges() != "":
		line = "World seed: locked to %s" % settings.get_value(&"locked_seed")
	%SeedLine.text = line


# --- default node tree (tools/bake_scenes.gd saves it as main_menu.tscn) ------------------------

## Builds the default node tree (tools/bake_scenes.gd saves it as main_menu.tscn).
func build_default_nodes() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = load("res://ui/theme/pixel_text_theme.tres")

	var backdrop := Control.new()
	backdrop.name = "Backdrop"
	backdrop.set_script(load("res://ui/main_menu/menu_backdrop.gd"))
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	var title_box := VBoxContainer.new()
	title_box.name = "TitleBlock"
	title_box.position = Vector2(0, 96)
	title_box.size = Vector2(640, 32)
	title_box.add_theme_constant_override("separation", 6)
	var title: Label = _unique(Label.new(), "Title")
	title.theme_type_variation = &"Heading"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", HOLO)
	title.text = title_text
	title_box.add_child(title)
	var subtitle: Label = _unique(Label.new(), "Subtitle")
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.text = subtitle_text
	title_box.add_child(subtitle)
	add_child(title_box)

	var buttons := VBoxContainer.new()
	buttons.name = "Buttons"
	buttons.unique_name_in_owner = true
	buttons.position = Vector2(240, 176)
	buttons.size = Vector2(160, 0)
	buttons.add_theme_constant_override("separation", 6)
	for spec in [["PlayButton", "PLAY", "Start the game as it is now"],
			["SettingsButton", "SETTINGS", "Display, camera, world seed and debug settings"],
			["DebugButton", "DEBUG", "Jump straight to one part of the game"],
			["SystemsButton", "SYSTEMS", "Charts and tables for each game system"],
			["QuitButton", "QUIT", "Close the game"]]:
		var button: Button = _unique(Button.new(), spec[0])
		button.theme_type_variation = &"HeadingButton"
		button.text = spec[1]
		button.tooltip_text = spec[2]
		button.custom_minimum_size = Vector2(160, 18)
		buttons.add_child(button)
	add_child(buttons)

	var seed_line: Label = _unique(Label.new(), "SeedLine")
	seed_line.position = Vector2(0, 440)
	seed_line.size = Vector2(640, 12)
	seed_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seed_line.modulate = Color(1, 1, 1, 0.7)
	seed_line.text = "World seed: new each PLAY"
	add_child(seed_line)

	var holder: Control = _unique(Control.new(), "ScreenHolder")
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)


func _unique(node: Node, node_name: String) -> Node:
	node.name = node_name
	node.unique_name_in_owner = true
	return node
