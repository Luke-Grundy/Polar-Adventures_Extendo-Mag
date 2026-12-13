class_name TrailHud
extends CanvasLayer
## All trail UI: heading, event toast, supplies bar, route choice, landmark arrival, pause menu,
## field quiz and the finish screen. Built in code for v1 and styled by ui/theme/polar_theme.tres,
## so Art & Design can restyle it without touching logic.

signal route_chosen(index: int)
signal landmark_closed
signal pause_toggled(open: bool)
signal end_requested
signal quiz_finished(correct: int, asked: int)

const QUIZ_LENGTH := 3
## Top of the HUD band: the 3D world view is 640x360 above it.
const BAND_TOP := 360.0

var question_bank: QuestionBank
## Which panel is showing: &"", &"route", &"landmark", &"pause", &"quiz", &"finish".
var mode: StringName = &""

var _heading := Label.new()
var _event := Label.new()
var _supplies := Label.new()
var _panel := PanelContainer.new()
var _panel_box := VBoxContainer.new()
var _event_timer := 0.0
var _pause_open := false
var _modal_open := false
var _quiz: Array[QuizQuestion] = []
var _quiz_index := 0
var _quiz_correct := 0


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var band := ColorRect.new()
	band.color = Color(0.02, 0.04, 0.08, 0.9)
	band.position = Vector2(0, BAND_TOP)
	band.size = Vector2(640, 480 - BAND_TOP)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(band)

	_heading.position = Vector2(8, BAND_TOP + 8)
	_heading.size = Vector2(624, 18)
	root.add_child(_heading)

	_supplies.position = Vector2(8, BAND_TOP + 30)
	_supplies.size = Vector2(624, 18)
	_supplies.add_theme_font_size_override("font_size", 10)
	root.add_child(_supplies)

	var hint := Label.new()
	hint.text = "Esc / Space: expedition menu    F3: debug"
	hint.position = Vector2(8, 462)
	hint.add_theme_font_size_override("font_size", 9)
	hint.modulate.a = 0.6
	root.add_child(hint)

	_event.position = Vector2(8, BAND_TOP + 56)
	_event.size = Vector2(624, 16)
	_event.add_theme_font_size_override("font_size", 10)
	_event.add_theme_color_override("font_color", Color("f2d16b"))
	root.add_child(_event)

	_panel.position = Vector2(80, 40)
	_panel.custom_minimum_size = Vector2(480, 0)
	_panel.visible = false
	var panel_style: StyleBoxFlat = _panel.get_theme_stylebox("panel").duplicate()
	panel_style.bg_color = Color(0.02, 0.08, 0.14, 0.88)  # darker than the theme so long text stays readable
	_panel.add_theme_stylebox_override("panel", panel_style)
	_panel_box.add_theme_constant_override("separation", 6)
	_panel.add_child(_panel_box)
	root.add_child(_panel)


func _process(delta: float) -> void:
	if _event_timer > 0.0:
		_event_timer -= delta
		_event.visible = _event_timer > 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu") and not _modal_open:
		get_viewport().set_input_as_handled()
		if _pause_open:
			_close_pause()
		else:
			_open_pause()


# --- status -----------------------------------------------------------------------------------

func set_heading(destination: String, km_left: int) -> void:
	_heading.text = "Next: %s  -  %d km" % [destination, km_left]


func flash_event(text: String) -> void:
	_event.text = text
	_event.visible = true
	_event_timer = 3.5


func show_supplies(inventory: Inventory) -> void:
	var parts := PackedStringArray()
	for supply in DataRegistry.supplies:
		parts.append("%s %d" % [supply.display_name, inventory.get_amount(supply.id)])
	_supplies.text = "   ".join(parts)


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
	var tokens := NarrativeFill.tokens_for(GameState.crew_names, GameState.crew_role)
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
	_add_button("Save", func(): SaveSystem.save_game(); flash_event("Expedition saved."))
	_add_button("End the expedition", func(): _close_pause(); end_requested.emit())


func _close_pause() -> void:
	_pause_open = false
	_close_panel()
	pause_toggled.emit(false)


func _start_quiz() -> void:
	_quiz = question_bank.pick(QUIZ_LENGTH) if question_bank else []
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
	heading.add_theme_font_size_override("font_size", 16)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel_box.add_child(heading)
	if body != "":
		var text := Label.new()
		text.text = body
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = 460
		text.add_theme_font_size_override("font_size", 10)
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
		button.call_deferred("grab_focus")


func _fit_panel() -> void:
	_panel.size = Vector2(_panel.custom_minimum_size.x, 0)
	await get_tree().process_frame  # wrapped labels know their height only after a layout pass
	_panel.size = Vector2(_panel.custom_minimum_size.x, 0)
	_panel.position.y = maxf(8.0, (BAND_TOP - _panel.size.y) / 2.0)


func _close_panel() -> void:
	mode = &""
	_modal_open = false
	_panel.visible = false
