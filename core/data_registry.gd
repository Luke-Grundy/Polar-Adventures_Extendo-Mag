extends Node
## Loads every data resource once and serves it by id. Drop a new .tres into the right folder
## and it shows up here: no code change needed.

const SUPPLIES_DIR := "res://data/supplies"
const CREW_ROLES_DIR := "res://data/crew_roles"
const ROVERS_DIR := "res://data/rovers"
const PLANETS_DIR := "res://world/planets"
const SEASONS_DIR := "res://data/seasons"

var supplies: Array[SupplyType] = []
var crew_roles: Array[CrewRole] = []
var rovers: Array[RoverSpec] = []
var planets: Array[PlanetInfo] = []
var seasons: Array[SeasonInfo] = []


func _ready() -> void:
	reload()


func reload() -> void:
	supplies.assign(_load_dir(SUPPLIES_DIR))
	crew_roles.assign(_load_dir(CREW_ROLES_DIR))
	rovers.assign(_load_dir(ROVERS_DIR))
	seasons.assign(_load_dir(SEASONS_DIR))
	planets.clear()
	for dir_name in DirAccess.get_directories_at(PLANETS_DIR):
		var path := PLANETS_DIR.path_join(dir_name).path_join("planet.tres")
		if ResourceLoader.exists(path):
			planets.append(load(path))
	planets.sort_custom(func(a, b): return a.orbit_radius < b.orbit_radius)


func get_supply(id: StringName) -> SupplyType:
	return _find(supplies, id)


func get_crew_role(id: StringName) -> CrewRole:
	return _find(crew_roles, id)


func get_rover(id: StringName) -> RoverSpec:
	return _find(rovers, id)


func get_season(id: StringName) -> SeasonInfo:
	return _find(seasons, id)


func get_planet(id: StringName) -> PlanetInfo:
	return _find(planets, id)


func get_region(planet_id: StringName, region_id: StringName) -> RegionInfo:
	var planet := get_planet(planet_id)
	return planet.get_region(region_id) if planet else null


func _find(list: Array, id: StringName) -> Resource:
	for item in list:
		if item.id == id:
			return item
	return null


func _load_dir(dir_path: String) -> Array:
	var result := []
	var files := Array(ResourceLoader.list_directory(dir_path))
	files.sort()
	for file_name in files:
		if file_name.ends_with(".tres") or file_name.ends_with(".res"):
			result.append(load(dir_path.path_join(file_name)))
	return result
