class_name TrailHud
extends CanvasLayer
## All trail UI: heading, event toast, supplies bar, route choice, landmark arrival, pause menu,
## field quiz and the finish screen. The nodes are saved in trail_hud.tscn (Root > Band, Heading,
## Supplies, Hint, Event, Panel > PanelBox) and styled by ui/theme/polar_theme.tres, so Art &
## Design can restyle it without touching logic. Panel contents are built per popup at runtime.

signal route_chosen(index: int)
signal landmark_closed
signal pause_toggled(open: bool)
signal end_requested
signal quiz_finished(correct: int, asked: int)

## Top of the HUD band: the 3D world view is 640x360 above it.
const BAND_TOP := 360.0
const DIAGNOSTICS_SCENE := preload("res://ui/rover_diagnostics/rover_diagnostics.tscn")

# --- tuning (edit in the Inspector on the TrailHud node) -----------------------------------------

@export_group("Gameplay")
## Questions per field quiz.
@export var quiz_length := 3
## Seconds an event message stays in the HUD band.
@export var event_seconds := 3.5

@export_group("Popup panel")
## Panel background: darker than the theme so long text stays readable.
@export var panel_bg_color := Color(0.02, 0.08, 0.14, 0.88)
@export var panel_title_font_size := 16
@export var panel_body_font_size := 10
## Width (px) that body text wraps at inside the panel.
@export var panel_text_width := 460.0
## Smallest gap (px) between the panel and the top of the screen.
@export var panel_top_margin := 8.0

# --- state --------------------------------------------------------------------------------------

var question_bank: QuestionBank
## Which panel is showing: &"", &"route", &"landmark", &"pause", &"quiz", &"finish".
var mode: StringName = &""
var _event_timer := 0.0
var _pause_open := false
var _modal_open := false
var _quiz: Array[QuizQuestion] = []
var _quiz_index := 0
var _quiz_correct := 0
## The open rover diagnostics screen, if any.
var _diagnostics: Control

# --- nodes (saved in trail_hud.tscn; built in code only when the script is used without it) ------

var _heading: Label
var _event: Label
var _supplies: Label
var _panel: PanelContainer
var _panel_box: VBoxContainer



# --- lifecycle ----------------------------------------------------------------------------------

func _ready() -> void:
	if not has_node("Root"):
		build_default_nodes()
	_heading = $Root/Heading
	_supplies = $Root/Supplies
	_event = $Root/Event
	_panel = $Root/Panel
	_panel_box = $Root/Panel/PanelBox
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

	var band := ColorRect.new()
	band.name = "Band"
	band.color = Color(0.02, 0.04, 0.08, 0.9)
	band.position = Vector2(0, BAND_TOP)
	band.size = Vector2(640, 480 - BAND_TOP)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(band)

	var heading := Label.new()
	heading.name = "Heading"
	heading.position = Vector2(8, BAND_TOP + 8)
	heading.size = Vector2(624, 18)
	root.add_child(heading)

	var supplies := Label.new()
	supplies.name = "Supplies"
	supplies.position = Vector2(8, BAND_TOP + 30)
	supplies.size = Vector2(624, 18)
	supplies.add_theme_font_size_override("font_size", 10)
	root.add_child(supplies)

	var hint := Label.new()
	hint.name = "Hint"
	hint.text = "Esc / Space: expedition menu    Tab: rover diagnostics    F3: debug"
	hint.position = Vector2(8, 462)
	hint.add_theme_font_size_override("font_size", 9)
	hint.modulate.a = 0.6
	root.add_child(hint)

	var event := Label.new()
	event.name = "Event"
	event.position = Vector2(8, BAND_TOP + 56)
	event.size = Vector2(624, 16)
	event.add_theme_font_size_override("font_size", 10)
	event.add_theme_color_override("font_color", Color("f2d16b"))
	root.add_child(event)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.position = Vector2(80, 40)
	panel.custom_minimum_size = Vector2(480, 0)
	panel.visible = false
	root.add_child(panel)
	var box := VBoxContainer.new()
	box.name = "PanelBox"
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)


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
	var title := NarrativeFill.fill(copy.finish_goal_title if reached_goal else copy.finish_quit_title, tokens)
	var body := NarrativeFill.fill(copy.finish_goal_body if reached_goal else copy.finish_quit_body, tokens)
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
	for child in _panel_box.get_children():
		_panel_box.remove_child(child)
		child.queue_free()
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", panel_title_font_size)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel_box.add_child(heading)
	if body != "":
		var text := Label.new()
		text.text = body
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = panel_text_width
		text.add_theme_font_size_override("font_size", panel_body_font_size)
		_panel_box.add_child(text)
	_panel.visible = true
	_panel.size = Vector2.ZERO
	_fit_panel.call_deferred()


func _add_button(text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	_panel_box.add_child(button)
	if _panel_box.get_children().filter(func(c): return c is Button).size() == 1:
		# the panel may be rebuilt before this runs (fast clicks, or a panel that opens and closes in one frame)
		(func(): if is_instance_valid(button) and button.is_inside_tree(): button.grab_focus()).call_deferred()


func _fit_panel() -> void:
	_panel.size = Vector2(_panel.custom_minimum_size.x, 0)
	await get_tree().process_frame  # wrapped labels know their height only after a layout pass
	_panel.size = Vector2(_panel.custom_minimum_size.x, 0)
	_panel.position.y = maxf(panel_top_margin, (BAND_TOP - _panel.size.y) / 2.0)


func _close_panel() -> void:
	mode = &""
	_modal_open = false
	_panel.visible = false
