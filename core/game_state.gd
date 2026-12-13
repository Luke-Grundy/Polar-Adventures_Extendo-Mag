extends Node
## The current run: who the crew is, where they are, what they carry.

const DEFAULT_CREW := ["Rowan", "Ada", "Tomas", "Ines", "Kit"]

var crew_role: CrewRole
var crew_names: PackedStringArray = PackedStringArray(DEFAULT_CREW)
var season: StringName = &"spring"
var inventory := Inventory.new()

var planet_id: StringName = &"terra"
var region_id: StringName = &"polar_trail"
var current_landmark_id: StringName
var visited: Array[StringName] = []


func new_run(role: CrewRole, names: PackedStringArray, start_season: StringName, landing_site: StringName) -> void:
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


func to_dict() -> Dictionary:
	return {
		"crew_role": String(crew_role.id) if crew_role else "",
		"crew_names": Array(crew_names),
		"season": String(season),
		"inventory": inventory.to_dict(),
		"planet_id": String(planet_id),
		"region_id": String(region_id),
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
	current_landmark_id = StringName(data.get("current_landmark_id", ""))
	visited.clear()
	for id in data.get("visited", []):
		visited.append(StringName(id))
