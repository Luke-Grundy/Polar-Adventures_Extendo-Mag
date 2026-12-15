class_name RoverTravel
extends Node
## Drives the rover along one trail at a time, following the trail's planned road
## (TrailEdge.path; distance_km is measured along it). Pure logic: a view listens to the signals and
## moves a sprite. Rolls the region's EventDeck once per km, like the assignment's game loop.

signal progressed(edge: TrailEdge, km_done: float)
signal event_happened(text: String, event: TravelEvent)
signal arrived(landmark_id: StringName)

@export var km_per_second: float = 40.0

var trail_map: TrailMap
var event_deck: EventDeck
var current_edge: TrailEdge
var km_done: float = 0.0
var paused: bool = false
var _km_rolled: int = 0


func start_edge(edge: TrailEdge) -> void:
	current_edge = edge
	km_done = 0.0
	_km_rolled = 0


func is_driving() -> bool:
	return current_edge != null


func km_remaining() -> int:
	if current_edge == null:
		return 0
	return ceili(current_edge.distance_km - km_done)


## Where the rover is on the trail map (px), following the edge's planned road.
func map_position() -> Vector2:
	if current_edge == null or trail_map == null:
		return Vector2.ZERO
	return trail_map.point_along(current_edge, km_done / current_edge.distance_km)


func _process(delta: float) -> void:
	if current_edge == null or paused:
		return
	km_done = minf(km_done + km_per_second * delta, current_edge.distance_km)
	_roll_events()
	progressed.emit(current_edge, km_done)
	if km_done >= current_edge.distance_km:
		var arrived_at := current_edge.to_id
		current_edge = null
		arrived.emit(arrived_at)


func _roll_events() -> void:
	if event_deck == null:
		return
	var biome := &""
	var destination := trail_map.get_landmark(current_edge.to_id) if trail_map else null
	if destination:
		biome = destination.biome
	while _km_rolled < floori(km_done):
		_km_rolled += 1
		var event := event_deck.roll(biome, Debug.enabled, GameState.events_rng)
		if event:
			GameState.inventory.apply_effects(event.effects)
			event_happened.emit(event.format_text(GameState.crew_names, GameState.events_rng), event)
