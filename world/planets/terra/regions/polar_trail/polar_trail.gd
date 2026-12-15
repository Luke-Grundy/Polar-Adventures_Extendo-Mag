extends Node2D
## Polar Adventures region: a top-down trail map the rover drives across.
## The assignment's stage B (game_loop, choose_next_trail, travel_to_landmark, show_landmark_arrival,
## expedition_menu, quiz) rebuilt as one scene. Art is placeholder: World & Level / Art & Design
## replace the _draw() code with real map art and landmark scenes.

const LIGHT := Color(0.921569, 0.882353, 0.823529)
const ICE := Color(0.27451, 0.372549, 0.54902)
const DIM := Color(0.921569, 0.882353, 0.823529, 0.6)
const AMBER := Color("f2d16b")
const GRID := Color(0.45, 0.85, 1.0, 0.35)
## Terrain is dimmed so icons, routes and labels stand out on the hologram.
const TERRAIN_TINT := Color(0.5, 0.5, 0.55)
const QUIZ_LENGTH := 3

var region: RegionInfo
var trail_map: TrailMap
var travel := RoverTravel.new()
var rover := Sprite2D.new()
var _driven: Array[TrailEdge] = []
var _terrain: Texture2D
var _overlay := CrtOverlay.new()
## The map is drawn into _layer inside a CanvasGroup, so the hologram shader can process it as one
## image while the control room shows through behind.
var _holo := CanvasGroup.new()
var _layer := Node2D.new()

@onready var hud: TrailHud = $TrailHud


func _ready() -> void:
	region = GameState.current_region()
	trail_map = GameState.trail_map if GameState.trail_map else region.trail_map
	var planet := DataRegistry.get_planet(GameState.planet_id)
	if planet and planet.terrain_seed != 0:
		_terrain = PolarTerrain.region_texture(planet, region)
	var backdrop: Control = preload("res://ui/incident_report/control_room_backdrop.gd").new()
	backdrop.modulate = Color(0.6, 0.6, 0.6)
	add_child(backdrop)
	var holo_mat := ShaderMaterial.new()
	holo_mat.shader = preload("res://ui/screen/hologram_group.gdshader")
	_holo.material = holo_mat
	add_child(_holo)
	_holo.add_child(_layer)
	_layer.draw.connect(_draw_map)
	add_child(_overlay)
	_overlay.set_grid(10000.0, Vector2.ZERO, 0.0)  # grid is drawn in the map; overlay only for the static flash
	_overlay.flash(0.5)
	travel.trail_map = trail_map
	travel.event_deck = region.event_deck
	add_child(travel)
	travel.progressed.connect(_on_progressed)
	travel.event_happened.connect(_on_event)
	travel.arrived.connect(_on_arrived)
	travel.repaired.connect(func(text: String, _wheel): _on_event(text, null))

	rover.texture = preload("res://assets/sprites/rover/rover.png")
	rover.scale = Vector2(0.5, 0.5)
	_holo.add_child(rover)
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
	_layer.queue_redraw()


func _on_progressed(edge: TrailEdge, km_done: float) -> void:
	rover.position = trail_map.point_along(edge, km_done / edge.distance_km)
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
		NarrativeFill.arrival_text(landmark, trail_map, GameState.crew_names, GameState.crew_role,
			GameState.narrative_rng, GameState.journal),
		landmark.kind == Landmark.Kind.GOAL)
	_layer.queue_redraw()


func _on_quiz_finished(correct: int, asked: int) -> void:
	var reward := region.question_bank.reward_for(correct, asked)
	GameState.inventory.apply_effects(reward)
	hud.show_quiz_result(correct, asked, reward)


func _end_journey(reached_goal: bool) -> void:
	travel.paused = true
	EventBus.journey_finished.emit(reached_goal)
	hud.show_finish(reached_goal)


func _draw_map() -> void:
	var c := _layer
	var font := ThemeDB.fallback_font
	if _terrain:
		c.draw_texture(_terrain, Vector2.ZERO, TERRAIN_TINT)
	else:
		c.draw_rect(Rect2(0, 0, 640, 400), Color(0.113725, 0.168627, 0.32549))
	# square coordinate grid (GridRef cells)
	for x in range(0, 641, int(GridRef.CELL)):
		c.draw_line(Vector2(x, 0), Vector2(x, 400), GRID, 1.0)
	for y in range(0, 401, int(GridRef.CELL)):
		c.draw_line(Vector2(0, y), Vector2(640, y), GRID, 1.0)
	# trails: only the ones the crew knows (out of places they've reached); driven ones brighter
	for edge in trail_map.edges:
		if not GameState.is_trail_known(edge):
			continue
		var path := trail_map.path_of(edge)
		var color := LIGHT if edge in _driven else DIM
		if edge in _driven:
			c.draw_polyline(path, color, 1.0)
		else:
			var dashes := RoutePlanner.resample(path, 4.0)
			for i in range(0, dashes.size() - 1, 2):
				c.draw_line(dashes[i], dashes[i + 1], color, 1.0)
		# arrow and km label sit on the road, pointing along it
		var mid := RoutePlanner.point_along(path, 0.55)
		var dir := (RoutePlanner.point_along(path, 0.57) - RoutePlanner.point_along(path, 0.53)).normalized()
		c.draw_colored_polygon(PackedVector2Array([mid + dir * 5, mid - dir * 3 + dir.orthogonal() * 3, mid - dir * 3 - dir.orthogonal() * 3]), color)
		var km_pos := RoutePlanner.point_along(path, 0.4) + dir.orthogonal() * 8
		c.draw_string_outline(font, km_pos, "%d" % edge.distance_km, HORIZONTAL_ALIGNMENT_CENTER, -1, 8, 3, Color.BLACK)
		c.draw_string(font, km_pos, "%d" % edge.distance_km, HORIZONTAL_ALIGNMENT_CENTER, -1, 8, color)
	# places: every crash site and point of interest is visible as an icon
	for landmark in trail_map.landmarks:
		var p := landmark.map_position
		var visited := landmark.id in GameState.visited
		var color := Color.WHITE if visited else LIGHT
		if landmark.kind == Landmark.Kind.GOAL:
			color = AMBER
		MapIcons.draw(c, landmark.icon, p, color, 1.5 if landmark.kind == Landmark.Kind.GOAL else 1.2)
		if visited or landmark.kind != Landmark.Kind.LANDMARK:
			var label_pos := p + Vector2(-60, 16)
			c.draw_string_outline(font, label_pos, landmark.display_name, HORIZONTAL_ALIGNMENT_CENTER, 120, 9, 3, Color.BLACK)
			c.draw_string(font, label_pos, landmark.display_name, HORIZONTAL_ALIGNMENT_CENTER, 120, 9, color)
