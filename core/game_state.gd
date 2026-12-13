extends Node
## The current run: who the crew is, where they are, what they carry.

const DEFAULT_CREW := ["Rowan", "Ada", "Tomas", "Ines", "Kit"]

var crew_role: CrewRole
var crew_names: PackedStringArray = PackedStringArray(DEFAULT_CREW)
var season: StringName = &"spring"
var inventory := Inventory.new()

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


func new_run(role: CrewRole, names: PackedStringArray, start_season: StringName, landing_site: StringName,
		map: TrailMap = null, seed_value: int = 0) -> void:
	world_seed = seed_value
	_start_streams()
	trail_map = map if map else build_trail_map()
	crew_role = role
	crew_names = names
	season = start_season
	inventory = Inventory.new()
	if role:
		inventory.apply_effects(role.starting_supplies)
	current_landmark_id = landing_site
	visited = [landing_site]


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
		"planet_id": String(planet_id),
		"region_id": String(region_id),
		"world_seed": world_seed,
		"rng_state": [events_rng.state, quiz_rng.state, narrative_rng.state] if events_rng else [],
		"current_landmark_id": String(current_landmark_id),
		"visited": visited.map(func(id): return String(id)),
	}


func from_dict(data: Dictionary) -> void:
	crew_role = DataRegistry.get_crew_role(StringName(data.get("crew_role", "")))
	crew_names = PackedStringArray(data.get("crew_names", DEFAULT_CREW))
	season = StringName(data.get("season", "spring"))
	inventory = Inventory.new()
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
