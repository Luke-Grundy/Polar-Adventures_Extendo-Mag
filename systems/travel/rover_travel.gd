class_name RoverTravel
extends Node
## Drives the rover along one trail at a time, following the trail's planned road
## (TrailEdge.path; distance_km is measured along it). Pure logic: a view listens to the signals and
## moves a sprite. Rolls the region's EventDeck once per km, like the assignment's game loop.
## Each km also wears the wheels (GameState.rover_condition()); worn wheels slow the rover and
## make breakdowns likelier, and a crew whose role can repair patches the worst wheel.

signal progressed(edge: TrailEdge, km_done: float)
signal event_happened(text: String, event: TravelEvent)
signal arrived(landmark_id: StringName)
## The crew patched a wheel. [param text] is ready for the HUD.
signal repaired(text: String, wheel_index: int)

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
	km_done = minf(km_done + km_per_second * speed_factor() * delta, current_edge.distance_km)
	_roll_events()
	progressed.emit(current_edge, km_done)
	if km_done >= current_edge.distance_km:
		var arrived_at := current_edge.to_id
		current_edge = null
		arrived.emit(arrived_at)


## Speed multiplier from the rover's wheel wear (1.0 without rover data).
func speed_factor() -> float:
	var condition: RoverCondition = GameState.rover_condition()
	return condition.speed_factor(GameState.rover_spec()) if condition else 1.0


func _roll_events() -> void:
	var biome := &""
	var destination := trail_map.get_landmark(current_edge.to_id) if trail_map else null
	if destination:
		biome = destination.biome
	var condition: RoverCondition = GameState.rover_condition()
	var spec: RoverSpec = GameState.rover_spec()
	while _km_rolled < floori(km_done):
		_km_rolled += 1
		if condition:
			condition.wear(1.0, spec)
			_try_repair(condition, spec)
		if event_deck == null:
			continue
		var role: CrewRole = GameState.crew_role
		var event := event_deck.roll(biome, Debug.enabled, GameState.events_rng,
			condition.average_wheel() if condition else 1.0, role.specialty if role else &"",
			DataRegistry.get_season(GameState.season))
		if event:
			GameState.inventory.apply_effects(event.effects)
			var text := event.format_text(GameState.crew_names, GameState.events_rng)
			if event.wheel_damage > 0.0 and condition:
				var wheel := GameState.events_rng.randi_range(0, condition.wheels.size() - 1)
				condition.damage_wheel(wheel, event.wheel_damage)
				text = text.replace("{wheel}", RoverCondition.wheel_name(wheel, condition.wheels.size()))
			text = text.replace("{wheel}", "front left")  # no rover data: any wheel reads fine
			if event.find != &"":
				GameState.journal.add(event.find, _place_name(), text)
			event_happened.emit(text, event)


## A crew led by a role with field_repair patches the worst wheel once it drops below the spec's
## threshold, if there is equipment for it. No random rolls: same run, same repairs.
func _try_repair(condition: RoverCondition, spec: RoverSpec) -> void:
	var role: CrewRole = GameState.crew_role
	if role == null or role.field_repair <= 0.0 or spec == null:
		return
	var worst := condition.worst_wheel_index()
	if condition.wheels.is_empty() or condition.wheels[worst] >= spec.repair_below:
		return
	if GameState.inventory.get_amount(&"equipment") < spec.repair_equipment_cost:
		return
	GameState.inventory.apply_effects({"equipment": -spec.repair_equipment_cost})
	condition.repair_worst(spec.repair_amount * role.field_repair)
	var fixer := GameState.crew_names[0] if GameState.crew_names.size() > 0 else "The engineer"
	var text := "%s swaps the bearings on the %s wheel. (-%d equipment)" % [fixer,
		RoverCondition.wheel_name(worst, condition.wheels.size()), spec.repair_equipment_cost]
	GameState.journal.add(role.specialty, _place_name(), text)
	repaired.emit(text, worst)


## Where an entry was logged: "on the way to the Ravine" while driving.
func _place_name() -> String:
	var target := trail_map.get_landmark(current_edge.to_id) if trail_map and current_edge else null
	return "on the way to the %s" % target.display_name if target else "on the trail"
