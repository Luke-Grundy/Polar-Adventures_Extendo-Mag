class_name DebugHudBench
extends Control
## HUD bench: the trail HUD with no 3D world behind it, for checking the text-driven systems
## quickly: travel events (rolled with the run's seeded events stream, or stepped through the
## deck in order), the field quiz, each stop's arrival text, route choices, the expedition menu,
## rover diagnostics and both journey endings. Supplies change for real (events, quiz rewards),
## so the HUD's supply line and the diagnostics screen show the effects.
##
## Started from the debug launcher (stub run already set up), or run this scene alone with F6
## (it then stubs a run from the launcher's last settings).
##
## Node tree (hud_bench.tscn, rebuilt by bake_debug_scenes.gd from build_default_nodes()):
##   Backdrop, Title, Controls (buttons, %StopPick), Log (%LogText), TrailHud (instanced)

const LIGHT := Color(0.75, 0.95, 1.0)
const AMBER := Color("f2d16b")

# --- tuning (Inspector) -------------------------------------------------------------------------

@export_group("Log")
## Lines kept in the log on the right (newest at the top).
@export_range(4, 40) var log_lines := 18

# --- state --------------------------------------------------------------------------------------

var region: RegionInfo
var trail_map: TrailMap
var _log := PackedStringArray()
var _next_event := 0

# --- nodes (saved in hud_bench.tscn) -------------------------------------------------------------

@onready var hud: TrailHud = $TrailHud
@onready var _stop_pick: OptionButton = %StopPick
@onready var _log_text: Label = %LogText


func _ready() -> void:
	if GameState.trail_map == null:
		DebugSession.stub_run(DebugSession.load_config())
	region = GameState.current_region()
	trail_map = GameState.trail_map
	for landmark in trail_map.landmarks:
		_stop_pick.add_item(landmark.display_name)
		_stop_pick.set_item_metadata(_stop_pick.item_count - 1, landmark.id)
		if landmark.id == GameState.current_landmark_id:
			_stop_pick.select(_stop_pick.item_count - 1)
	_stop_pick.item_selected.connect(func(_i):
		GameState.current_landmark_id = _stop()
		hud.set_location(trail_map.get_landmark(_stop()).display_name))

	hud.question_bank = region.question_bank
	hud.set_location(trail_map.get_landmark(GameState.current_landmark_id).display_name)
	hud.show_supplies(GameState.inventory)
	GameState.inventory.changed.connect(_on_supplies_changed)
	hud.route_chosen.connect(func(i: int):
		var edge: TrailEdge = trail_map.edges_from(_stop())[i]
		_add_log("Route chosen: %s (%d km)" % [trail_map.get_landmark(edge.to_id).display_name, edge.distance_km]))
	hud.landmark_closed.connect(func(): _add_log("Stop panel closed."))
	hud.quiz_finished.connect(_on_quiz_finished)
	hud.end_requested.connect(func(): hud.show_finish(false))

	for button_name in ["RollEvent", "NextEvent", "ArrivalText", "RouteChoice", "FieldQuiz",
			"ExpeditionMenu", "Diagnostics", "EndingDepot", "EndingGaveUp", "ResetCargo"]:
		var button: Button = find_child(button_name, true, false)
		button.pressed.connect(Callable(self, "_on_" + button_name.to_snake_case()))
	_add_log("Seed %s, %s, %d events in the deck." % [WorldSeed.label(),
		GameState.crew_role.display_name if GameState.crew_role else "no role", region.event_deck.events.size()])


func _stop() -> StringName:
	return _stop_pick.get_item_metadata(_stop_pick.selected)


# --- buttons ------------------------------------------------------------------------------------

## One roll that is sure to hit: a weighted pick from the events allowed in this stop's biome.
func _on_roll_event() -> void:
	var biome := trail_map.get_landmark(_stop()).biome
	var pool: Array[TravelEvent] = []
	for event in region.event_deck.events:
		if event.biomes.is_empty() or biome in event.biomes:
			pool.append(event)
	_fire(EventDeck.pick_weighted(pool, GameState.events_rng), "biome %s" % biome)


## Steps through every event in the deck in order, whatever the biome.
func _on_next_event() -> void:
	var events := region.event_deck.events
	_fire(events[_next_event % events.size()], "%d/%d" % [_next_event % events.size() + 1, events.size()])
	_next_event += 1


func _fire(event: TravelEvent, note: String) -> void:
	if event == null:
		_add_log("No event fits here.")
		return
	var text := event.format_text(GameState.crew_names, GameState.events_rng)
	GameState.inventory.apply_effects(event.effects)
	hud.flash_event(text)
	EventBus.travel_event.emit(text)
	_add_log("EVENT (%s) %s %s" % [note, text, _effects_text(event.effects)])


func _on_arrival_text() -> void:
	var landmark := trail_map.get_landmark(_stop())
	hud.show_landmark("%s (grid %s)" % [landmark.display_name, GridRef.label(landmark.map_position)],
		NarrativeFill.arrival_text(landmark, trail_map, GameState.crew_names, GameState.crew_role,
			GameState.narrative_rng),
		landmark.kind == Landmark.Kind.GOAL)


func _on_route_choice() -> void:
	var labels := PackedStringArray()
	for edge in trail_map.edges_from(_stop()):
		labels.append("%s (%d km)" % [trail_map.get_landmark(edge.to_id).display_name, edge.distance_km])
	if labels.is_empty():
		_add_log("No trails out of %s." % trail_map.get_landmark(_stop()).display_name)
		return
	hud.ask_route(trail_map.get_landmark(_stop()).display_name, labels)


func _on_field_quiz() -> void:
	hud._start_quiz()   # the HUD's own quiz flow (normally opened from the expedition menu)


func _on_expedition_menu() -> void:
	hud._open_pause()


func _on_diagnostics() -> void:
	hud.open_diagnostics()


func _on_ending_depot() -> void:
	EventBus.journey_finished.emit(true)
	hud.show_finish(true)


func _on_ending_gave_up() -> void:
	EventBus.journey_finished.emit(false)
	hud.show_finish(false)


func _on_reset_cargo() -> void:
	GameState.inventory.changed.disconnect(_on_supplies_changed)
	DebugSession.stub_run(DebugSession.load_config(), trail_map)
	GameState.current_landmark_id = _stop()
	GameState.inventory.changed.connect(_on_supplies_changed)
	hud.show_supplies(GameState.inventory)
	_add_log("Cargo reset to the launcher's choice.")


# --- HUD signals --------------------------------------------------------------------------------

func _on_quiz_finished(correct: int, asked: int) -> void:
	var reward := region.question_bank.reward_for(correct, asked)
	GameState.inventory.apply_effects(reward)
	hud.show_quiz_result(correct, asked, reward)
	_add_log("QUIZ %d/%d %s" % [correct, asked, _effects_text(reward)])


func _on_supplies_changed(_id, _n) -> void:
	hud.show_supplies(GameState.inventory)


# --- log ----------------------------------------------------------------------------------------

func _add_log(line: String) -> void:
	_log.insert(0, line)
	if _log.size() > log_lines:
		_log.resize(log_lines)
	_log_text.text = "\n".join(_log)


static func _effects_text(effects: Dictionary) -> String:
	if effects.is_empty():
		return ""
	var parts := PackedStringArray()
	for id in effects:
		parts.append("%+d %s" % [effects[id], id])
	return "[" + ", ".join(parts) + "]"


# --- default node tree ----------------------------------------------------------------------------

## Builds the default node tree (bake_debug_scenes.gd saves it as hud_bench.tscn).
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
	title.text = "HUD BENCH"
	title.theme_type_variation = &"Heading"
	title.add_theme_color_override("font_color", LIGHT)
	title.position = Vector2(12, 10)
	add_child(title)

	var controls := VBoxContainer.new()
	controls.name = "Controls"
	controls.position = Vector2(12, 28)
	controls.size = Vector2(170, 300)
	controls.add_theme_constant_override("separation", 3)
	add_child(controls)
	controls.add_child(_header("EVENTS"))
	controls.add_child(_button("RollEvent", "Roll event here", "A sure hit from this stop's biome (seeded)"))
	controls.add_child(_button("NextEvent", "Next event in deck", "Every event in order, any biome"))
	controls.add_child(_header("STOP"))
	var pick := OptionButton.new()
	pick.name = "StopPick"
	pick.unique_name_in_owner = true
	pick.clip_text = true
	controls.add_child(pick)
	controls.add_child(_button("ArrivalText", "Arrival text", "The stop panel as the crew arrive"))
	controls.add_child(_button("RouteChoice", "Route choice", "The fork panel for trails out of this stop"))
	controls.add_child(_header("PANELS"))
	controls.add_child(_button("FieldQuiz", "Field quiz", "Seeded questions, real reward"))
	controls.add_child(_button("ExpeditionMenu", "Expedition menu", "Same as Esc"))
	controls.add_child(_button("Diagnostics", "Rover diagnostics", "Same as Tab"))
	controls.add_child(_button("EndingDepot", "Ending: reached depot", ""))
	controls.add_child(_button("EndingGaveUp", "Ending: gave up", ""))
	controls.add_child(_button("ResetCargo", "Reset cargo", "Back to the launcher's cargo choice"))

	var log_box := VBoxContainer.new()
	log_box.name = "Log"
	log_box.position = Vector2(196, 28)
	log_box.size = Vector2(432, 300)
	add_child(log_box)
	log_box.add_child(_header("LOG"))
	var text := Label.new()
	text.name = "LogText"
	text.unique_name_in_owner = true
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(432, 0)
	text.add_theme_color_override("font_color", LIGHT)
	log_box.add_child(text)

	var h: Node = (load("res://ui/hud/trail_hud.tscn") as PackedScene).instantiate()
	h.name = "TrailHud"
	add_child(h)


func _header(text: String) -> Label:
	var label := Label.new()
	label.name = text.to_pascal_case() + "Header"
	label.text = text
	label.theme_type_variation = &"Heading"
	label.add_theme_color_override("font_color", AMBER)
	return label


func _button(node_name: String, text: String, tip: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.tooltip_text = tip
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	return button
