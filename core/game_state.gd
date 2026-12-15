extends Node
## The current run: who the crew is, where they are, what they carry.

const DEFAULT_CREW := ["Rowan", "Ada", "Tomas", "Ines", "Kit"]
## Rover the crew drives (data/rovers/<id>.tres).
const DEFAULT_ROVER := &"expedition_8x8"

var crew_role: CrewRole
var crew_names: PackedStringArray = PackedStringArray(DEFAULT_CREW)
var season: StringName = &"spring"
## The rover's cargo: supply totals plus which cabin bay holds them (RoverCargo extends Inventory).
var inventory: Inventory = Inventory.new()
var rover_id: StringName = DEFAULT_ROVER
## The rover's live wear this run: rolled from the seed in new_run(), worn by RoverTravel,
## saved as wheel values. Read it through rover_condition().
var condition: RoverCondition
## What the leader's specialty found this run (wildlife, fossils, repairs). Saved.
var journal := FieldJournal.new()

var planet_id: StringName = &"terra"
var region_id: StringName = &"polar_trail"
## The run's world seed (a copy of WorldSeed.world_seed when the run started). Every random
## thing in the run is derived from it; the trail map is rebuilt from it on load.
var world_seed: int = 0
## Per-run random streams, all derived from world_seed (see core/seeds.gd).
var events_rng: RandomNumberGenerator
var quiz_rng: RandomNumberGenerator
var narrative_rng: RandomNumberGenerator
var trail_map: TrailMap
var current_landmark_id: StringName
var visited: Array[StringName] = []


func _ready() -> void:
	inventory = new_cargo()


func new_run(role: CrewRole, names: PackedStringArray, start_season: StringName, landing_site: StringName,
		map: TrailMap = null, seed_value: int = 0) -> void:
	world_seed = seed_value
	_start_streams()
	trail_map = map if map else build_trail_map()
	crew_role = role
	crew_names = names
	season = start_season
	inventory = new_cargo()
	if role:
		inventory.apply_effects(role.starting_supplies)
	current_landmark_id = landing_site
	visited = [landing_site]
	condition = RoverCondition.roll(rover_spec(), world_seed) if rover_spec() else null
	journal = FieldJournal.new()


func rover_spec() -> RoverSpec:
	return DataRegistry.get_rover(rover_id)


## An empty cargo for the current rover (a plain Inventory if the rover data is missing).
func new_cargo() -> Inventory:
	var spec := rover_spec()
	if spec == null:
		return Inventory.new()
	var cargo := RoverCargo.new(spec, DataRegistry.supplies)
	cargo.overflowed.connect(func(supply_id, amount): EventBus.cargo_overflowed.emit(supply_id, amount))
	return cargo


## This run's rover wear: rolled from the world seed's "rover" stream at the start (same seed,
## same rover), then worn by driving, events and repairs.
func rover_condition() -> RoverCondition:
	if condition == null and rover_spec():
		condition = RoverCondition.roll(rover_spec(), world_seed)
	return condition


func current_region() -> RegionInfo:
	return DataRegistry.get_region(planet_id, region_id)


func build_trail_map() -> TrailMap:
	var region := current_region()
	return region.make_trail_map(DataRegistry.get_planet(planet_id), Seeds.derive(world_seed, "trail_map")) \
		if region else null


func _start_streams() -> void:
	events_rng = Seeds.rng(world_seed, "events")
	quiz_rng = Seeds.rng(world_seed, "quiz")
	narrative_rng = Seeds.rng(world_seed, "narrative")


## Trails the crew knows about: every trail out of a place they've been to.
func is_trail_known(edge: TrailEdge) -> bool:
	return edge.from_id in visited


func to_dict() -> Dictionary:
	return {
		"crew_role": String(crew_role.id) if crew_role else "",
		"crew_names": Array(crew_names),
		"season": String(season),
		"inventory": inventory.to_dict(),
		"rover_id": String(rover_id),
		"planet_id": String(planet_id),
		"region_id": String(region_id),
		"world_seed": world_seed,
		# as strings: JSON numbers are doubles and would round these 64-bit states
		"rng_state": [str(events_rng.state), str(quiz_rng.state), str(narrative_rng.state)] if events_rng else [],
		"current_landmark_id": String(current_landmark_id),
		"visited": visited.map(func(id): return String(id)),
		"rover_wheels": Array(condition.wheels) if condition else [],
		"journal": journal.to_array(),
	}


func from_dict(data: Dictionary) -> void:
	crew_role = DataRegistry.get_crew_role(StringName(data.get("crew_role", "")))
	crew_names = PackedStringArray(data.get("crew_names", DEFAULT_CREW))
	season = StringName(data.get("season", "spring"))
	rover_id = StringName(data.get("rover_id", DEFAULT_ROVER))
	inventory = new_cargo()
	inventory.from_dict(data.get("inventory", {}))
	planet_id = StringName(data.get("planet_id", "terra"))
	region_id = StringName(data.get("region_id", "polar_trail"))
	world_seed = int(data.get("world_seed", 0))
	_start_streams()
	var states: Array = data.get("rng_state", [])
	if states.size() == 3:
		events_rng.state = int(states[0])
		quiz_rng.state = int(states[1])
		narrative_rng.state = int(states[2])
	trail_map = build_trail_map()
	current_landmark_id = StringName(data.get("current_landmark_id", ""))
	visited.clear()
	for id in data.get("visited", []):
		visited.append(StringName(id))
	# Wear starts from the seed; saved wheel values (older saves have none) replace it.
	condition = RoverCondition.roll(rover_spec(), world_seed) if rover_spec() else null
	var wheels: Array = data.get("rover_wheels", [])
	if condition and wheels.size() == condition.wheels.size():
		condition.wheels = PackedFloat32Array(wheels)
	journal = FieldJournal.new()
	journal.from_array(data.get("journal", []))
