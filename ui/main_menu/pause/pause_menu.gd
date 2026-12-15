class_name PauseMenu
extends CanvasLayer
## Esc pause menu for scenes that have none of their own (incident report, debug-launched
## parts): RESUME, SETTINGS, MAIN MENU, QUIT. Pauses the tree while open.
## The trail world keeps its own EXPEDITION MENU (ui/hud/trail_hud.gd) and adds the same
## Settings / Main menu / Quit entries through the static helpers below.
##
## Use: PauseMenu.open(self) from a scene's Esc handler. It frees itself on RESUME.

signal resumed

const SCENE := "res://ui/main_menu/pause/pause_menu.tscn"
const SETTINGS_SCENE := "res://ui/main_menu/settings/settings_screen.tscn"
const MAIN_MENU := "res://ui/main_menu/main_menu.tscn"
const HOLO := Color(0.55, 0.9, 1.0)

## Pause the scene tree while the menu is open (off for scenes that pause themselves).
@export var pause_tree := true


## Opens the pause menu over `host`'s scene. Returns it.
static func open(host: Node) -> PauseMenu:
	var menu: PauseMenu = (load(SCENE) as PackedScene).instantiate()
	host.get_tree().root.add_child(menu)
	return menu


## Opens the settings screen on its own layer over everything; it frees itself on BACK.
## `on_close` runs after it closes (e.g. to give focus back).
static func open_settings(host: Node, on_close := Callable()) -> Control:
	var layer := CanvasLayer.new()
	layer.name = "SettingsLayer"
	layer.layer = 90
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var screen: Control = (load(SETTINGS_SCENE) as PackedScene).instantiate()
	layer.add_child(screen)
	host.get_tree().root.add_child(layer)
	screen.back_requested.connect(func():
		layer.queue_free()
		if on_close.is_valid():
			on_close.call())
	return screen


## Leaves the current scene for the main menu (unpauses first).
static func go_to_main_menu(host: Node) -> void:
	host.get_tree().paused = false
	host.get_tree().change_scene_to_file(MAIN_MENU)


func _ready() -> void:
	if not has_node("Root"):
		build_default_nodes()
	process_mode = Node.PROCESS_MODE_ALWAYS
	if pause_tree:
		get_tree().paused = true
	%ResumeButton.pressed.connect(resume)
	%SettingsButton.pressed.connect(func():
		%Buttons.visible = false
		open_settings(self, func(): %Buttons.visible = true; %SettingsButton.grab_focus()))
	%MainMenuButton.pressed.connect(func(): queue_free(); go_to_main_menu(self))
	%QuitButton.pressed.connect(func(): get_tree().quit())
	%ResumeButton.grab_focus.call_deferred()


func resume() -> void:
	if pause_tree:
		get_tree().paused = false
	resumed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if %Buttons.visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause_menu")):
		get_viewport().set_input_as_handled()
		resume()


# --- default node tree (tools/bake_scenes.gd saves it as pause_menu.tscn) -----------------------

## Builds the default node tree (tools/bake_scenes.gd saves it as pause_menu.tscn).
func build_default_nodes() -> void:
	layer = 80
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = load("res://ui/theme/pixel_text_theme.tres")
	add_child(root)
	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.color = Color(0.02, 0.03, 0.08, 0.75)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)
	var buttons := VBoxContainer.new()
	buttons.name = "Buttons"
	buttons.unique_name_in_owner = true
	buttons.position = Vector2(240, 170)
	buttons.size = Vector2(160, 0)
	buttons.add_theme_constant_override("separation", 6)
	root.add_child(buttons)
	var title := Label.new()
	title.name = "Title"
	title.text = "PAUSED"
	title.theme_type_variation = &"Heading"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", HOLO)
	buttons.add_child(title)
	for spec in [["ResumeButton", "RESUME"], ["SettingsButton", "SETTINGS"],
			["MainMenuButton", "MAIN MENU"], ["QuitButton", "QUIT"]]:
		var button := Button.new()
		button.name = spec[0]
		button.unique_name_in_owner = true
		button.text = spec[1]
		button.theme_type_variation = &"HeadingButton"
		button.custom_minimum_size = Vector2(160, 18)
		buttons.add_child(button)
