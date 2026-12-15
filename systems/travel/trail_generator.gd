@tool
class_name TrailGenerator
extends RefCounted
## Builds a new TrailMap for a region from a seed: the fuel depot in the centre, crash sites in a
## ring near the edge of the map around it, points
## of interest on the square grid matched to the terrain under them, and one-way trails that always
## lead closer to the goal (so there are no loops and every place can reach the depot).
##
## Grid: the trail map is 640x400 in 40 px cells (GridRef). One place per cell at most.

const MAP_SIZE := Vector2(640, 400)
const KM_PER_PX := 1.6

var templates: Array[LandmarkTemplate] = []
var crash_sites := 4
var points_of_interest := 9
var max_links := 3
## Crash-site ring around the depot, as a fraction of the half map size (1 = touching the edge).
var ring_radius := 0.8
## Random turn added to each crash site's angle on the ring, in radians.
var ring_jitter := 0.35

## Optional Callable(map_pos: Vector2) -> bool: false where a stop can't be reached by road
## (RoutePlanner.dry_reach), e.g. an island. Empty = anywhere that isn't open water.
var reachable: Callable

var _rng := RandomNumberGenerator.new()


## [param biome_at] is a Callable(map_pos: Vector2) -> String returning the terrain biome name
## under a trail-map position. [param goal_pos] is where the goal sits (the pole).
func generate(seed_value: int, biome_at: Callable, goal_pos: Vector2) -> TrailMap:
	_rng.seed = seed_value
	var map := TrailMap.new()
	var used := {}
	var counts := {}

	var goal_template := _first(Landmark.Kind.GOAL)
	var goal := _make(goal_template, goal_pos, biome_at.call(goal_pos), 0)
	map.landmarks.append(goal)
	used[GridRef.cell_of(goal_pos)] = true

	# Crash sites: evenly spaced on a ring around the depot (seeded start angle and jitter), each
	# on the nearest free cell of solid ground or ice.
	var crash_template := _first(Landmark.Kind.LANDING_SITE)
	var start_angle := _rng.randf() * TAU
	var half := MAP_SIZE * 0.5
	for i in crash_sites:
		var angle := start_angle + TAU * i / crash_sites + _rng.randf_range(-ring_jitter, ring_jitter)
		var target := goal_pos + Vector2(cos(angle) * half.x, sin(angle) * half.y) * ring_radius
		var preferred := GridRef.cell_of(target.clamp(Vector2.ZERO, MAP_SIZE - Vector2.ONE))
		var cell := _find_cell(preferred, Rect2i(preferred - Vector2i(2, 2), Vector2i(5, 5)), biome_at, used)
		if cell.x < 0:
			continue
		used[cell] = true
		var pos := _cell_centre(cell)
		var site := _make(crash_template, pos, biome_at.call(pos), i)
		site.display_name = "Crash site " + GridRef.label(pos)
		site.landing_blurb = _blurb_for(biome_at.call(pos))
		map.landmarks.append(site)

	# Points of interest: random free cells between the crash sites and the depot.
	var attempts := 0
	var placed := 0
	while placed < points_of_interest and attempts < 400:
		attempts += 1
		var cell := Vector2i(_rng.randi_range(1, 14), _rng.randi_range(1, 8))
		if used.has(cell) or _near_used(cell, used):
			continue
		var pos := _cell_centre(cell) + Vector2(_rng.randf_range(-8, 8), _rng.randf_range(-8, 8))
		var biome: String = biome_at.call(pos)
		if not _walkable(biome) or not _reachable(pos):
			continue
		var template := _pick_template(biome, _coastal(pos, biome_at), counts)
		if template == null:
			continue
		counts[template.id] = counts.get(template.id, 0) + 1
		used[cell] = true
		var landmark := _make(template, pos, biome, placed)
		if counts[template.id] > 1:
			landmark.display_name += " " + GridRef.label(pos)
		map.landmarks.append(landmark)
		placed += 1

	_link(map, goal)
	return map


# --- trails ----------------------------------------------------------------------------------

func _link(map: TrailMap, goal: Landmark) -> void:
	var goal_pos := goal.map_position
	for landmark in map.landmarks:
		if landmark == goal:
			continue
		var my_dist := landmark.map_position.distance_to(goal_pos)
		# candidates: places strictly closer to the goal, nearest first
		var closer: Array[Landmark] = []
		for other in map.landmarks:
			if other != landmark and other.map_position.distance_to(goal_pos) < my_dist - 20.0:
				closer.append(other)
		closer.sort_custom(func(a, b):
			return a.map_position.distance_to(landmark.map_position) < b.map_position.distance_to(landmark.map_position))
		var links := 1 + (1 if _rng.randf() < 0.6 else 0) + (1 if _rng.randf() < 0.2 else 0)
		links = mini(links, max_links)
		var made := 0
		for other in closer:
			if made >= links:
				break
			if other.map_position.distance_to(landmark.map_position) > 330.0 and made > 0:
				break
			var edge := TrailEdge.new()
			edge.from_id = landmark.id
			edge.to_id = other.id
			edge.distance_km = int(round(other.map_position.distance_to(landmark.map_position) * KM_PER_PX / 10.0) * 10)
			map.edges.append(edge)
			made += 1
		if made == 0:
			var edge := TrailEdge.new()
			edge.from_id = landmark.id
			edge.to_id = goal.id
			edge.distance_km = int(round(goal_pos.distance_to(landmark.map_position) * KM_PER_PX / 10.0) * 10)
			map.edges.append(edge)


# --- placement helpers -----------------------------------------------------------------------

func _make(template: LandmarkTemplate, pos: Vector2, biome: String, index: int) -> Landmark:
	var landmark := Landmark.new()
	landmark.id = StringName("%s_%d" % [template.id, index])
	landmark.display_name = template.display_name
	landmark.kind = template.kind
	landmark.icon = template.icon
	landmark.biome = biome_tag(biome)
	landmark.map_position = pos
	landmark.description = template.description
	landmark.role_notes = template.role_notes
	return landmark


func _first(kind: Landmark.Kind) -> LandmarkTemplate:
	for template in templates:
		if template.kind == kind:
			return template
	var fallback := LandmarkTemplate.new()
	fallback.id = &"goal" if kind == Landmark.Kind.GOAL else &"crash_site"
	fallback.display_name = "Fuel depot" if kind == Landmark.Kind.GOAL else "Crash site"
	fallback.kind = kind
	return fallback


func _pick_template(biome: String, coastal: bool, counts: Dictionary) -> LandmarkTemplate:
	var pool: Array[LandmarkTemplate] = []
	var total := 0.0
	for template in templates:
		if template.kind != Landmark.Kind.LANDMARK or counts.get(template.id, 0) >= template.max_count:
			continue
		if not template.biomes.is_empty() and not biome in template.biomes:
			continue
		if template.needs_coast and not coastal:
			continue
		pool.append(template)
		total += template.weight
	var pick := _rng.randf() * total
	for template in pool:
		pick -= template.weight
		if pick <= 0.0:
			return template
	return pool.back() if not pool.is_empty() else null


func _blurb_for(biome: String) -> String:
	for template in templates:
		if template.kind == Landmark.Kind.LANDING_SITE and biome in template.biomes and template.blurb != "":
			return template.blurb
	return "The ship came down hard here. The rover is intact."


func _find_cell(preferred: Vector2i, area: Rect2i, biome_at: Callable, used: Dictionary) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := INF
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var cell := Vector2i(x, y)
			if used.has(cell) or x < 0 or x > 15 or y < 0 or y > 9 or _near_used(cell, used):
				continue
			if not _walkable(biome_at.call(_cell_centre(cell))) or not _reachable(_cell_centre(cell)):
				continue
			var d := Vector2(cell - preferred).length() + _rng.randf() * 0.5
			if d < best_d:
				best_d = d
				best = cell
	return best


func _near_used(cell: Vector2i, used: Dictionary) -> bool:
	for other in used:
		if absi(other.x - cell.x) <= 1 and absi(other.y - cell.y) <= 1:
			return true
	return false


func _coastal(pos: Vector2, biome_at: Callable) -> bool:
	for offset in [Vector2(30, 0), Vector2(-30, 0), Vector2(0, 30), Vector2(0, -30)]:
		if _is_open_water(biome_at.call(pos + offset)):
			return true
	return false



func _reachable(pos: Vector2) -> bool:
	return not reachable.is_valid() or reachable.call(pos)


static func _cell_centre(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * GridRef.CELL


static func _walkable(biome: String) -> bool:
	return not _is_open_water(biome)


static func _is_open_water(biome: String) -> bool:
	return biome in ["Deep ocean", "Ocean", "Shallows"]


## Terrain biome name -> the coarse tags travel events filter on.
static func biome_tag(biome: String) -> StringName:
	match biome:
		"Sea ice":
			return &"sea_ice"
		"Ice cap", "Snow":
			return &"glacier"
		"Mountain":
			return &"mountains"
		"Tundra", "Taiga", "Grassland", "Forest", "Beach":
			return &"tundra"
	return &"polar"
