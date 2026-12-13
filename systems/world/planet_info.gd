class_name PlanetInfo
extends Resource
## The link between the solar system generator and the game world.
## The generator owns how a planet looks; this resource says what's on it.

@export var id: StringName
@export var display_name: String
## Which planet of the generated system this is: SolarSystem.generate(system_seed, count)
## then planets[planet_index]. See world/solar_system/README.md.
@export var system_seed: int = 0
@export var planet_index: int = 0
## Scene from world/solar_system/ that renders this planet. Optional until the generator lands.
@export_file("*.tscn") var visual_scene_path: String
## The 2D terrain map the pixel planet is drawn from (and the isometric world is built on).
@export var terrain_map: Texture2D
@export var regions: Array[RegionInfo] = []


func get_region(region_id: StringName) -> RegionInfo:
	for region in regions:
		if region.id == region_id:
			return region
	return null
