class_name TrailHud
extends CanvasLayer
## All trail UI: heading, event toast, supplies bar, route choice, landmark arrival, pause menu,
## field quiz and the finish screen. Everything lives in the 640x120 band under the 640x360 world
## view, so the 3D view (the rover cabin at stops) is never covered. The nodes are saved in
## trail_hud.tscn:
##   Root > Band > Status (Heading, Supplies, Event), Hint, Panel > PanelBox (Title, Body, Choices)
## Band uses ui/theme/pixel_text_theme.tres (Silkscreen 8 body, Press Start 2P 8 via the "Heading"
## type variation) on top of the project theme's panel and button styles, so Art & Design can
## restyle it without touching logic. A popup (route, landmark, menu, quiz, finish) swaps the
## Status lines for the Panel; only the Choices buttons are built at runtime.

signal route_chosen(index: int)
signal landmark_closed
signal pause_toggled(open: bool)
signal end_requested
signal quiz_finished(correct: int, asked: int)

## Top of the HUD band: the 3D world view is 640x360 above it.
const BAND_TOP := 360.0
## Size of the HUD band (the window is 640x480).
const BAND_SIZE := Vector2(640, 120)
const PIXEL_TEXT_THEME := preload("res://ui/theme/pixel_text_theme.tres")
const DIAGNOSTICS_SCENE := preload("res://ui/rover_diagnostics/rover_diagnostics.tscn")

# --- tuning (edit in the Inspector on the TrailHud node) -----------------------------------------

@export_group("Gameplay")
## Questions per field quiz.
@export var quiz_length := 3
## Seconds an event message stays in the HUD band.
@export var event_seconds := 3.5

@export_group("Popup panel")
## Panel background: darker than the theme so long text stays readable.
@export var panel_bg_color := Color(0.02, 0.08, 0.14, 0.94)
## The panel fills the HUD band. When its text needs more room it grows up over the bottom of
## the world view, but never more than this (px); past that the body text is cut off.
@export var panel_max_rise := 40.0

# --- state --------------------------------------------------------------------------------------

var question_bank: QuestionBank
## Which panel is showing: &"", &"route", &"landmark", &"pause", &"quiz", &"finish".
var mode: StringName = &""
var _event_timer := 0.0
var _pause_open := false
var _modal_open := false
var _type_tween: Tween
var _quiz: Array[QuizQuestion] = []
var _quiz_index := 0
var _quiz_correct := 0
## The open rover diagnostics screen, if any.
var _diagnostics: Control

# --- nodes (saved in trail_hud.tscn; built in code only when the script is used without it) ------

var _status: Control
var _hint: Label
var _heading: Label
var _event: Label
var _supplies: Label
var _panel: PanelContainer
var _title: Label
var _body: Label
var _choices: HFlowContainer



# --- lifecycle ----------------------------------------------------------------------------------

func _ready() -> void:
	if not has_node("Root"):
		build_default_nodes()
	_status = $Root/Band/Status
	_hint = $Root/Band/Hint
	_heading = $Root/Band/Status/Heading
	_supplies = $Root/Band/Status/Supplies
	_event = $Root/Band/Status/Event
	_panel = $Root/Band/Panel
	_title = $Root/Band/Panel/PanelBox/Title
	_body = $Root/Band/Panel/PanelBox/Body
	_choices = $Root/Band/Panel/PanelBox/Choices
	_panel.visible = false
	if not _panel.has_theme_stylebox_override("panel"):
		var panel_style: StyleBoxFlat = _panel.get_theme_stylebox("panel").duplicate()
		panel_style.bg_color = panel_bg_color
		_panel.add_theme_stylebox_override("panel", panel_style)
	# a method, not a lambda: the autoload drops method connections when the HUD is freed
	if not EventBus.cargo_overflowed.is_connected(_on_cargo_overflowed):
		EventBus.cargo_overflowed.connect(_on_cargo_overflowed)


func _on_cargo_overflowed(supply_id: StringName, amount: int) -> void:
	var t = DataRegistry.get_supply(supply_id)
	flash_event("Rover full: %d %s left behind." % [amount, t.display_name.to_lower() if t else supply_id])


func _process(delta: float) -> void:
	if _event_timer > 0.0:
		_event_timer -= delta
		_event.visible = _event_timer > 0.0


func _input(event: InputEvent) -> void:
	# Tab / I opens the rover diagnostics (in _input because Tab is also focus navigation)
	if event.is_action_pressed("rover_diagnostics") and not _modal_open and _diagnostics == null:
		get_viewport().set_input_as_handled()
		open_diagnostics()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu") and not _modal_open:
		get_viewport().set_input_as_handled()
		if _pause_open:
			_close_pause()
		else:
			_open_pause()


# --- default node tree (tools/bake_scenes.gd saves it as trail_hud.tscn) ----------------------

## Builds the default node tree (tools/bake_scenes.gd saves it as trail_hud.tscn).
func build_default_nodes() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# the band under the world view: all HUD text and popups live here
	var band := ColorRect.new()
	band.name = "Band"
	band.color = Color(0.02, 0.04, 0.08, 0.9)
	band.position = Vector2(0, BAND_TOP)
	band.size = BAND_SIZE
	band.theme = PIXEL_TEXT_THEME
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(band)

	# status lines while driving; hidden while a popup is up
	var status := VBoxContainer.new()
	status.name = "Status"
	status.position = Vector2(8, 8)
	status.size = Vector2(BAND_SIZE.x - 16, 80)
	status.add_theme_constant_override("separation", 6)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(status)

	var heading := Label.new()
	heading.name = "Heading"
	heading.theme_type_variation = &"Heading"
	status.add_child(heading)

	var supplies := Label.new()
	supplies.name = "Supplies"
	status.add_child(supplies)

	var event := Label.new()
	event.name = "Event"
	event.add_theme_color_override("font_color", Color("f2d16b"))
	status.add_child(event)

	var hint := Label.new()
	hint.name = "Hint"
	hint.text = "Esc / Space: expedition menu    Tab: rover diagnostics    F3: debug"
	hint.position = Vector2(8, BAND_SIZE.y - 18)
	hint.size = Vector2(BAND_SIZE.x - 16, 12)
	hint.modulate.a = 0.6
	band.add_child(hint)

	# popup: fills the band (grows upward only if its text needs it, see panel_max_rise)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.size = BAND_SIZE
	panel.custom_minimum_size = BAND_SIZE
	panel.visible = false
	band.add_child(panel)
	var box := VBoxContainer.new()
	box.name = "PanelBox"
	box.add_theme_constant_override("separation", 5)
	panel.add_child(box)
	var title := Label.new()
	title.name = "Title"
	title.theme_type_variation = &"Heading"
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(title)
	var body := Label.new()
	body.name = "Body"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(body)
	# choice buttons sit in a row and wrap to a second row when they don't fit
	var choices := HFlowContainer.new()
	choices.name = "Choices"
	choices.add_theme_constant_override("h_separation", 6)
	choices.add_theme_constant_override("v_separation", 4)
	box.add_child(choices)


# --- status -----------------------------------------------------------------------------------

func set_heading(destination: String, km_left: int) -> void:
	_heading.text = "Next: %s  -  %d km" % [destination, km_left]


## Status line when parked (e.g. at the start, before the first leg).
func set_location(place: String) -> void:
	_heading.text = "At %s" % place


func flash_event(text: String) -> void:
	_event.text = text
	_event.visible = true
	_event_timer = event_seconds


func show_supplies(inventory: Inventory) -> void:
	var parts := PackedStringArray()
	for supply in DataRegistry.supplies:
		parts.append("%s %d" % [supply.display_name, inventory.get_amount(supply.id)])
	_supplies.text = "   ".join(parts)


## Opens ui/rover_diagnostics over everything and holds the rover while it's up. Returns to the
## expedition menu if that's where it was opened from.
func open_diagnostics() -> void:
	if _diagnostics:
		return
	var from_pause := _pause_open
	_panel.visible = false
	_diagnostics = DIAGNOSTICS_SCENE.instantiate()
	$Root.add_child(_diagnostics)
	if not from_pause:
		pause_toggled.emit(true)
	_diagnostics.closed.connect(func():
		_diagnostics = null
		if from_pause:
			_open_pause()
		else:
			pause_toggled.emit(false))


# --- panels -----------------------------------------------------------------------------------

func ask_route(place: String, options: PackedStringArray) -> void:
	mode = &"route"
	_open_panel("The trail splits at the %s." % place, "Which way should the crew go?", true)
	for i in options.size():
		_add_button(options[i], func(): _close_panel(); route_chosen.emit(i))


func show_landmark(title: String, description: String, is_goal: bool) -> void:
	mode = &"landmark"
	_open_panel("You have reached the %s!" % title, description, true)
	_add_button("Finish the expedition" if is_goal else "Return to the trail",
		func(): _close_panel(); landmark_closed.emit())


func show_finish(reached_goal: bool) -> void:
	var copy := NarrativeFill.copy()
	var tokens := NarrativeFill.tokens_for(GameState.crew_names, GameState.crew_role, null, GameState.narrative_rng)
	# {goal}: the region's goal (North Pole Fuel Depot on the polar trail)
	var goal: Landmark = GameState.trail_map.goal() if GameState.trail_map else null
	tokens["goal"] = goal.display_name if goal else "fuel depot"
	var title := NarrativeFill.fill(copy.finish_goal_title if reached_goal else copy.finish_quit_title, tokens)
	var body := NarrativeFill.fill(copy.finish_goal_body if reached_goal else copy.finish_quit_body, tokens)
	body += "\n\n" + NarrativeFill.journal_summary(GameState.journal, tokens)
	mode = &"finish"
	_open_panel(title, body, true)
	_add_button("File a new report", func(): get_tree().change_scene_to_file("res://ui/incident_report/incident_report.tscn"))


func _open_pause() -> void:
	_pause_open = true
	pause_toggled.emit(true)
	mode = &"pause"
	_open_panel("EXPEDITION MENU", "", false)
	_add_button("Continue the journey", _close_pause)
	_add_button("Take the field quiz (earn supplies)", _start_quiz)
	_add_button("Rover diagnostics (Tab)", open_diagnostics)
	_add_button("Save", func(): SaveSystem.save_game(); flash_event("Expedition saved."))
	_add_button("End the expedition", func(): _close_pause(); end_requested.emit())
	_add_button("Settings", _open_settings)
	_add_button("Main menu", func(): PauseMenu.go_to_main_menu(self))
	_add_button("Quit game", func(): get_tree().quit())


## Settings over the expedition menu; the menu's keys wait until it closes.
func _open_settings() -> void:
	_modal_open = true
	PauseMenu.open_settings(self, func(): _modal_open = false; _open_pause())


func _close_pause() -> void:
	_pause_open = false
	_close_panel()
	pause_toggled.emit(false)


func _start_quiz() -> void:
	_quiz = question_bank.pick(quiz_length, GameState.quiz_rng) if question_bank else []
	_quiz_index = 0
	_quiz_correct = 0
	_show_question()


func _show_question() -> void:
	if _quiz_index >= _quiz.size():
		quiz_finished.emit(_quiz_correct, _quiz.size())
		return
	var q := _quiz[_quiz_index]
	mode = &"quiz"
	_open_panel("Question %d of %d" % [_quiz_index + 1, _quiz.size()], q.prompt, false)
	for i in q.choices.size():
		_add_button("ABCD"[i] + ". " + q.choices[i], func():
			if q.is_correct(i):
				_quiz_correct += 1
			_quiz_index += 1
			_show_question())


func show_quiz_result(correct: int, asked: int, reward: Dictionary) -> void:
	var lines := PackedStringArray(["You answered %d out of %d correctly." % [correct, asked]])
	if reward.is_empty():
		lines.append("The crew searches the ice but comes back empty-handed.")
	for supply_id in reward:
		lines.append("+%d %s" % [reward[supply_id], supply_id])
	_open_panel("Field quiz", "\n".join(lines), false)
	_add_button("Back to the menu", _open_pause)


# --- helpers ----------------------------------------------------------------------------------

func _open_panel(title: String, body: String, modal: bool) -> void:
	_modal_open = modal
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
	_title.text = title
	_body.text = body
	_body.visible = body != ""
	_type_out_body()
	_status.visible = false
	_hint.visible = false
	_panel.visible = true
	_fit_panel.call_deferred()


## Types the panel text out at the player's text speed (Settings > Text speed; 0 = at once).
func _type_out_body() -> void:
	if _type_tween:
		_type_tween.kill()
	_body.visible_ratio = 1.0
	var settings := get_node_or_null("/root/Settings")
	var speed: int = settings.get_value(&"text_speed") if settings else 0
	if speed <= 0 or _body.text == "":
		return
	# after shaping, so the panel is sized for the whole text from the first frame
	_body.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_body.visible_ratio = 0.0
	_type_tween = create_tween()
	_type_tween.tween_property(_body, "visible_ratio", 1.0, _body.get_total_character_count() / float(speed))


func _add_button(text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	_choices.add_child(button)
	if _choices.get_child_count() == 1:
		# the panel may be rebuilt before this runs (fast clicks, or a panel that opens and closes in one frame)
		(func(): if is_instance_valid(button) and button.is_inside_tree(): button.grab_focus()).call_deferred()


## Sizes the panel to its text: the whole band, taller only when needed (up to panel_max_rise
## over the world view), anchored to the bottom of the screen.
func _fit_panel() -> void:
	_body.max_lines_visible = -1
	_panel.size = BAND_SIZE
	await get_tree().process_frame  # wrapped labels know their height only after a layout pass
	if not _panel.visible:
		return
	var height := _panel.get_combined_minimum_size().y
	var limit := BAND_SIZE.y + panel_max_rise
	if height > limit:
		# too much text: show as many whole lines as fit
		var line_h := _body.get_line_height() + _body.get_theme_constant("line_spacing")
		var spare := ceilf((height - limit) / line_h)
		_body.max_lines_visible = maxi(1, _body.get_line_count() - int(spare))
		height = limit
	height = maxf(height, BAND_SIZE.y)
	_panel.size = Vector2(BAND_SIZE.x, height)
	_panel.position = Vector2(0, BAND_SIZE.y - height)


## How far (px) the open panel reaches up over the 640x360 world view (0 = it stays in the band).
func panel_rise() -> float:
	return maxf(0.0, -_panel.position.y) if _panel.visible else 0.0


func _close_panel() -> void:
	mode = &""
	_modal_open = false
	_panel.visible = false
	_status.visible = true
	_hint.visible = true
