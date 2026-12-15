@tool
class_name RegionInfo
extends Resource
## A playable area on a planet. Polar Adventures' trail is the first one.

@export var id: StringName
@export var display_name: String
## Short name for the wall screen and the incident report form (e.g. "North Pole").
@export var short_name: String
@export_multiline var summary: String
## Where the region sits on the planet, using the solar system generator's convention:
## lon in [-PI, PI) with east = +x, lat in [-PI/2, PI/2] with north = up (radians).
@export_range(-180, 180, 0.1, "radians_as_degrees") var lon: float = 0.0
@export_range(-90, 90, 0.1, "radians_as_degrees") var lat: float = 0.0
## Polar regions only: the trail-map point that sits on the pole, and polar-image pixels per
## trail-map pixel. The region runs away from the pole along [member lon] (see PolarTerrain).
## A region away from the pole puts the anchor off the map (e.g. y < 0 = the pole is north of it).
@export var polar_anchor := Vector2(320, 200)   # map centre: the depot sits on the pole
@export var polar_scale := 0.5
## Where the goal (the place every trail leads to) sits on the trail map. The polar trail's
## depot is on the pole, at the map centre; other regions keep their goal in the middle too, so
## the crash-site ring stays around it.
@export var goal_position := Vector2(320, 200)
## Label drawn under the goal on the wall screen's site map (heading font, keep it short).
@export var goal_label := "FUEL DEPOT"
@export_file("*.tscn") var scene_path: String
## Hand-made trail map (the original assignment layout). Used when [member generated] is off.
@export var trail_map: TrailMap
@export_group("Generated trails")
## Make a fresh map of crash sites and points of interest for every run.
@export var generated: bool = true
@export var landmark_templates: Array[LandmarkTemplate] = []
@export var crash_sites: int = 4
@export var points_of_interest: int = 9
@export_group("")
@export var event_deck: EventDeck
@export var question_bank: QuestionBank


## Equirectangular UV on the planet's terrain map (u = lon/TAU + 0.5, v = 0.5 - lat/PI).
func terrain_uv() -> Vector2:
	return Vector2(lon / TAU + 0.5, 0.5 - lat / PI)


## The trail map for a run. Generated maps come from the planet's terrain and [param seed_value],
## so the same seed always gives the same map (saves only store the seed).
func make_trail_map(planet: PlanetInfo, seed_value: int) -> TrailMap:
	if not generated or planet == null or landmark_templates.is_empty():
		return trail_map
	var generator := TrailGenerator.new()
	generator.templates = landmark_templates
	generator.crash_sites = crash_sites
	generator.points_of_interest = points_of_interest
	# roads follow the ground: stops go only where a dry road can reach the goal, then each
	# trail gets a path around water and steep rock (and its km measured along it)
	var planner := RoutePlanner.new()
	planner.build_costs(PolarTerrain.region_sampler(planet, self), seed_value)
	generator.reachable = planner.dry_reach(goal_position)
	var map := generator.generate(seed_value, PolarTerrain.region_biome_sampler(planet, self), goal_position)
	planner.plan(map)
	return map
