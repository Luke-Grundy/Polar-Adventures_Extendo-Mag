extends Node2D
## Polar Adventures region: a top-down trail map the rover drives across.
## The assignment's stage B (game_loop, choose_next_trail, travel_to_landmark, show_landmark_arrival,
## expedition_menu, quiz) rebuilt as one scene. Art is placeholder: World & Level / Art & Design
## replace the _draw() code with real map art and landmark scenes.

const LIGHT := Color(0.921569, 0.882353, 0.823529)
const ICE := Color(0.27451, 0.372549, 0.54902)
const DIM := Color(0.921569, 0.882353, 0.823529, 0.45)
const BIOME_COLORS := {
	&"sea_ice": Color("7fb8e6"), &"glacier": Color("cfe8ff"), &"tundra": Color("9cbf7a"),
	&"mountains": Color("a39384"), &"polar": Color("f2d16b"),
}
const QUIZ_LENGTH := 3

var region: RegionInfo
var trail_map: TrailMap
var travel := RoverTravel.new()
var rover := Sprite2D.new()
var _driven: Array[TrailEdge] = []
var _terrain: Texture2D
var _overlay := CrtOverlay.new()

@onready var hud: TrailHud = $TrailHud


func _ready() -> void:
	region = GameState.current_region()
	trail_map = region.trail_map
	var planet := DataRegistry.get_planet(GameState.planet_id)
	if planet and planet.terrain_seed != 0:
		_terrain = PolarTerrain.region_texture(planet, region)
	add_child(_overlay)
	_overlay.set_grid(GridRef.CELL, Vector2.ZERO, 0.3)
	_overlay.flash(0.5)
	travel.trail_map = trail_map
	travel.event_deck = region.event_deck
	add_child(travel)
	travel.progressed.connect(_on_progressed)
	travel.event_happened.connect(_on_event)
	travel.arrived.connect(_on_arrived)

	rover.texture = preload("res://assets/sprites/rover/rover.png")
	rover.scale = Vector2(0.5, 0.5)
	add_child(rover)
	rover.position = trail_map.get_landmark(GameState.current_landmark_id).map_position

	hud.route_chosen.connect(_on_route_chosen)
	hud.landmark_closed.connect(_next_leg)
	hud.pause_toggled.connect(func(open: bool): travel.paused = open)
	hud.end_requested.connect(_end_journey.bind(false))
	hud.quiz_finished.connect(_on_quiz_finished)
	hud.question_bank = region.question_bank
	hud.show_supplies(GameState.inventory)
	GameState.inventory.changed.connect(func(_id, _n): hud.show_supplies(GameState.inventory))
	EventBus.region_entered.emit(region.id)
	_next_leg()


## Decide what happens at the current place: finish, drive the only trail, or ask at a fork.
func _next_leg() -> void:
	var here := GameState.current_landmark_id
	if trail_map.is_goal(here):
		_end_journey(true)
		return
	var options := trail_map.edges_from(here)
	if options.size() == 1:
		_drive(options[0])
	else:
		var labels := PackedStringArray()
		for edge in options:
			labels.append("%s (%d km)" % [trail_map.get_landmark(edge.to_id).display_name, edge.distance_km])
		travel.paused = true
		hud.ask_route(trail_map.get_landmark(here).display_name, labels)


func _on_route_chosen(index: int) -> void:
	travel.paused = false
	_drive(trail_map.edges_from(GameState.current_landmark_id)[index])


func _drive(edge: TrailEdge) -> void:
	_driven.append(edge)
	travel.start_edge(edge)
	var target := trail_map.get_landmark(edge.to_id)
	rover.flip_h = target.map_position.x < rover.position.x
	hud.set_heading(target.display_name, edge.distance_km)
	queue_redraw()


func _on_progressed(edge: TrailEdge, km_done: float) -> void:
	var a := trail_map.get_landmark(edge.from_id).map_position
	var b := trail_map.get_landmark(edge.to_id).map_position
	rover.position = a.lerp(b, km_done / edge.distance_km)
	hud.set_heading(trail_map.get_landmark(edge.to_id).display_name, travel.km_remaining())


func _on_event(text: String, _event: TravelEvent) -> void:
	hud.flash_event(text)
	EventBus.travel_event.emit(text)


func _on_arrived(landmark_id: StringName) -> void:
	GameState.current_landmark_id = landmark_id
	GameState.visited.append(landmark_id)
	EventBus.landmark_reached.emit(landmark_id)
	var landmark := trail_map.get_landmark(landmark_id)
	hud.show_landmark("%s (grid %s)" % [landmark.display_name, GridRef.label(landmark.map_position)],
		landmark.description, landmark.kind == Landmark.Kind.GOAL)
	queue_redraw()


func _on_quiz_finished(correct: int, asked: int) -> void:
	var reward := region.question_bank.reward_for(correct, asked)
	GameState.inventory.apply_effects(reward)
	hud.show_quiz_result(correct, asked, reward)


func _end_journey(reached_goal: bool) -> void:
	travel.paused = true
	EventBus.journey_finished.emit(reached_goal)
	hud.show_finish(reached_goal)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	if _terrain:
		draw_texture(_terrain, Vector2.ZERO)
		draw_rect(Rect2(0, 0, 640, 400), Color(0.02, 0.03, 0.08, 0.3))
	else:
		draw_rect(Rect2(0, 0, 640, 400), Color(0.113725, 0.168627, 0.32549))
	# trails: dim for untravelled, bright for the route the crew has driven
	for edge in trail_map.edges:
		var a := trail_map.get_landmark(edge.from_id).map_position
		var b := trail_map.get_landmark(edge.to_id).map_position
		var color := LIGHT if edge in _driven else DIM
		draw_line(a, b, color, 1.0)
		var mid := a.lerp(b, 0.55)
		var dir := (b - a).normalized()
		draw_colored_polygon(PackedVector2Array([mid + dir * 5, mid - dir * 3 + dir.orthogonal() * 3, mid - dir * 3 - dir.orthogonal() * 3]), color)
		var km_pos := a.lerp(b, 0.4) + dir.orthogonal() * 8
		draw_string_outline(font, km_pos, "%d" % edge.distance_km, HORIZONTAL_ALIGNMENT_CENTER, -1, 8, 3, Color.BLACK)
		draw_string(font, km_pos, "%d" % edge.distance_km, HORIZONTAL_ALIGNMENT_CENTER, -1, 8, color)
	# places
	for landmark in trail_map.landmarks:
		var p := landmark.map_position
		var fill: Color = BIOME_COLORS.get(landmark.biome, LIGHT)
		var visited := landmark.id in GameState.visited
		var radius := 9.0 if landmark.kind == Landmark.Kind.GOAL else 6.0
		draw_circle(p, radius, fill if visited else fill.darkened(0.55))
		draw_arc(p, radius, 0, TAU, 24, LIGHT, 1.0)
		var label_pos := p + Vector2(-60, radius + 11)
		draw_string_outline(font, label_pos, landmark.display_name, HORIZONTAL_ALIGNMENT_CENTER, 120, 9, 3, Color.BLACK)
		draw_string(font, label_pos, landmark.display_name, HORIZONTAL_ALIGNMENT_CENTER, 120, 9, LIGHT)
