@tool
class_name RoutePlanner
extends RefCounted
## Plans the road each TrailEdge follows over the ground, instead of a straight line between
## stops: an A* search over a cost grid that weighs slope and biome (around open water and steep
## rock, preferring flat tundra, snow and sea ice), then smoothed into a gentle curve.
##
##   build_costs(sampler, seed)   samples the ground into the cost grid.
##   dry_reach(goal_pos)          where stops may go (joined to the goal over land or sea ice).
##   plan(trail_map)              fills every edge's path (trail-map px) and distance_km.
##
## [param sampler] is PolarTerrain.region_sampler(planet, region): Callable(map_pos) ->
## Vector2(generator height, biome index), the same call the 3D ground and the site map make,
## so a path drawn on the map is the road graded into the 3D terrain.
##
## Same terrain + same seed = same paths. The seed only adds a little "wander" to the cost so
## roads over flat ground bend naturally instead of running ruler-straight.
## Owners: Integration (search, travel), Planets & Terrain (cost weights, road grading).

const MAP_SIZE := Vector2(640, 400)

# --- tunables ---------------------------------------------------------------------------------

## Size of one cost cell in trail-map px (4 m per px, so 8 px = 32 m of ground).
var cell_px := 8
## Cost of driving one cell per biome (Biomes index -> weight). Unlisted land costs 1.2.
var biome_cost := {
	Biomes.SEA_ICE: 1.0,
	Biomes.TUNDRA: 1.0,
	Biomes.GRASSLAND: 1.0,
	Biomes.TAIGA: 1.1,
	Biomes.SNOW: 1.15,
	Biomes.BEACH: 1.2,
	Biomes.ICE_CAP: 1.3,
	Biomes.FOREST: 1.5,
	Biomes.MOUNTAIN: 1.8,
}
## Extra cost per unit of slope (metres of rise per metre). Flat = 0, a 1:2 ramp adds slope_cost/2.
var slope_cost := 8.0
## Ground steeper than this (m per m) counts as a cliff: four times the slope cost.
var cliff_slope := 0.45
## Open water (ocean, shallows) is blocked. Only when a stop can't be reached any other way is it
## crossed at this cost per cell (an ice road over the shallows), so every trail still exists.
var water_fallback_cost := 40.0
## Seeded cost noise (0 = none) so roads over flat ground wander a little.
var wander := 0.35
## Size of the wander bumps, in cells.
var wander_cells := 6.0
## A shortcut that skips path corners is taken when its cost is at most this much more than the
## path it replaces. Higher = straighter roads that care less about the ground.
var shortcut_slack := 0.03
## Corner-cutting passes (Chaikin) after the shortcuts. 0 = sharp corners.
var smooth_passes := 3

## Edges the last plan() could only connect across open water (no dry route on this map).
var wet_edges: Array[TrailEdge] = []

var _w := 0
var _forced_wet := false
var _sampler: Callable
var _h := 0
var _cost := PackedFloat32Array()   # per cell, 0 = open water
var _astar := AStarGrid2D.new()


## Fills [member TrailEdge.path] and [member TrailEdge.distance_km] for every edge of [param map].
## Call build_costs() first (make_trail_map does, so the generator can use dry_reach()).
func plan(map: TrailMap) -> void:
	wet_edges.clear()
	for edge in map.edges:
		var a := map.get_landmark(edge.from_id).map_position
		var b := map.get_landmark(edge.to_id).map_position
		edge.path = find_path(a, b)
		if _forced_wet:
			wet_edges.append(edge)
		edge.distance_km = maxi(10, int(round(path_length(edge.path) * TrailGenerator.KM_PER_PX / 10.0) * 10))


## Samples the ground on a lattice at half-cell spacing and turns it into per-cell costs.
func build_costs(sampler: Callable, seed_value: int) -> void:
	_sampler = sampler
	_w = ceili(MAP_SIZE.x / cell_px)
	_h = ceili(MAP_SIZE.y / cell_px)
	# lattice: cell corners, edge midpoints and centres -> (2w+1) x (2h+1) samples
	var lw := _w * 2 + 1
	var lh := _h * 2 + 1
	var metres := PackedFloat32Array()
	var water := PackedByteArray()
	var biome := PackedByteArray()
	metres.resize(lw * lh)
	water.resize(lw * lh)
	biome.resize(lw * lh)
	var half := cell_px * 0.5
	for ly in lh:
		for lx in lw:
			var p := Vector2(lx * half, ly * half).clamp(Vector2.ZERO, MAP_SIZE - Vector2.ONE)
			var s: Vector2 = sampler.call(p)
			var b := int(s.y)
			var i := ly * lw + lx
			metres[i] = RegionMap.height_m(s.x, b)
			water[i] = 1 if Biomes.is_water(b) and b != Biomes.SEA_ICE else 0
			biome[i] = b
	var noise := FastNoiseLite.new()
	noise.seed = Seeds.derive(seed_value, "route_paths")
	noise.frequency = 1.0 / wander_cells
	var cell_m := cell_px * RegionMap.METRES_PER_PX
	_cost.resize(_w * _h)
	for cy in _h:
		for cx in _w:
			var c := (cy * 2 + 1) * lw + cx * 2 + 1   # lattice index of the cell centre
			var wet := false
			for oy in [-1, 0, 1]:
				for ox in [-1, 0, 1]:
					if water[c + oy * lw + ox]:
						wet = true
			if wet:
				_cost[cy * _w + cx] = 0.0
				continue
			# steepest rise across the cell (centre to each corner / edge middle)
			var slope := 0.0
			for oy in [-1, 0, 1]:
				for ox in [-1, 0, 1]:
					if ox == 0 and oy == 0:
						continue
					var run := Vector2(ox, oy).length() * cell_m * 0.5
					slope = maxf(slope, absf(metres[c + oy * lw + ox] - metres[c]) / run)
			var cost: float = biome_cost.get(int(biome[c]), 1.2)
			cost += slope * slope_cost * (4.0 if slope > cliff_slope else 1.0)
			cost *= 1.0 + wander * (noise.get_noise_2d(cx, cy) * 0.5 + 0.5)
			_cost[cy * _w + cx] = cost
	_astar.region = Rect2i(0, 0, _w, _h)
	_astar.cell_size = Vector2.ONE
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.update()
	_set_water(false)


## Smoothed road from [param a] to [param b] (trail-map px). Starts at a, ends at b.
## The cost grid only sees water at its lattice points, so the finished road is checked against
## the ground every 2 px; a cell where it still touches water is marked wet and the road
## re-planned (a few tries at most).
func find_path(a: Vector2, b: Vector2) -> PackedVector2Array:
	var points := _search(a, b)
	for attempt in 4:
		if _forced_wet:
			break
		var wet := _wet_cells(points, a, b)
		if wet.is_empty():
			break
		for cell in wet:
			_cost[cell.y * _w + cell.x] = 0.0
			_astar.set_point_solid(cell, true)
			_astar.set_point_weight_scale(cell, water_fallback_cost)
		points = _search(a, b)
	return points


## Cells (not the two end cells) where [param points] runs over open water, by the real sampler.
func _wet_cells(points: PackedVector2Array, a: Vector2, b: Vector2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var ends := [_cell_of(a), _cell_of(b)]
	for p in resample(points, 2.0):
		var biome := int(_sampler.call(p).y)
		var cell := _cell_of(p)
		if Biomes.is_water(biome) and biome != Biomes.SEA_ICE and not cell in ends and not cell in out:
			out.append(cell)
	return out


func _search(a: Vector2, b: Vector2) -> PackedVector2Array:
	var ca := _cell_of(a)
	var cb := _cell_of(b)
	# stops sit on land, but a pad on the shore may fall in a wet cell: open both ends
	var ends := [ca, cb]
	for cell in ends:
		_astar.set_point_solid(cell, false)
		if _cost[cell.y * _w + cell.x] <= 0.0:
			_astar.set_point_weight_scale(cell, 1.0)
	var ids := _astar.get_id_path(ca, cb)
	_forced_wet = ids.is_empty()
	if ids.is_empty():
		_set_water(true)   # no dry route: allow costly ice-road crossings, just for this trail
		ids = _astar.get_id_path(ca, cb)
		_set_water(false)
	for cell in ends:
		if _cost[cell.y * _w + cell.x] <= 0.0:
			_astar.set_point_solid(cell, true)
	var points := PackedVector2Array()
	points.append(a)
	for i in range(1, ids.size() - 1):
		points.append(_centre_of(ids[i]))
	points.append(b)
	points = _pull_string(points)
	for pass_i in smooth_passes:
		points = _chaikin(points)
	return points


## A Callable(map_pos) -> bool: true where the ground is joined to [param from] by a dry route
## (land or sea ice). TrailGenerator places stops only there, so no stop sits on an island the
## rover can't drive off. Call build_costs() first.
func dry_reach(from: Vector2) -> Callable:
	var seen := PackedByteArray()
	seen.resize(_w * _h)
	var start := _cell_of(from)
	var todo: Array[Vector2i] = [start]
	seen[start.y * _w + start.x] = 1
	while not todo.is_empty():
		var cell: Vector2i = todo.pop_back()
		for step in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			if next.x < 0 or next.y < 0 or next.x >= _w or next.y >= _h:
				continue
			var i := next.y * _w + next.x
			if seen[i] or _cost[i] <= 0.0:
				continue
			seen[i] = 1
			todo.append(next)
	return func(map_pos: Vector2) -> bool:
		var cell := _cell_of(map_pos)
		return seen[cell.y * _w + cell.x] == 1


## Cost of driving one cell at [param map_pos]; 0 = open water (or off the map).
func cost_at(map_pos: Vector2) -> float:
	var cell := _cell_of(map_pos)
	return _cost[cell.y * _w + cell.x]


func _set_water(passable: bool) -> void:
	for cy in _h:
		for cx in _w:
			var c := _cost[cy * _w + cx]
			var cell := Vector2i(cx, cy)
			if c <= 0.0:
				_astar.set_point_solid(cell, not passable)
				_astar.set_point_weight_scale(cell, water_fallback_cost)
			else:
				_astar.set_point_weight_scale(cell, c)


func _cell_of(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int(p.x / cell_px), 0, _w - 1), clampi(int(p.y / cell_px), 0, _h - 1))


func _centre_of(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * cell_px


## Cost of a straight run from a to b, sampled every quarter cell. INF if it touches open water
## (unless that water is in an end cell, or the whole path already had to cross water).
func _line_cost(a: Vector2, b: Vector2, allow_water: bool) -> float:
	var length := a.distance_to(b)
	var steps := maxi(1, ceili(length / (cell_px * 0.25)))
	var total := 0.0
	var ca := _cell_of(a)
	var cb := _cell_of(b)
	for i in steps:
		var p := a.lerp(b, (i + 0.5) / steps)
		var cell := _cell_of(p)
		var c := _cost[cell.y * _w + cell.x]
		if c <= 0.0:
			if not allow_water and cell != ca and cell != cb:
				return INF
			c = water_fallback_cost
		total += c * length / steps
	return total


## Greedy shortcuts: from each kept point, jump to the farthest later point whose straight line
## costs no more (within shortcut_slack) than the path it skips. Turns the grid's stair-steps
## into long, direct stretches that still bend where the ground asks them to.
func _pull_string(points: PackedVector2Array) -> PackedVector2Array:
	var n := points.size()
	if n <= 2:
		return points
	var wet := false
	for i in n - 1:
		if is_inf(_line_cost(points[i], points[i + 1], false)):
			wet = true
	var seg := PackedFloat32Array()
	seg.resize(n)
	for i in n - 1:
		seg[i + 1] = seg[i] + _line_cost(points[i], points[i + 1], true)
	var out := PackedVector2Array([points[0]])
	var i := 0
	while i < n - 1:
		var next := i + 1
		for j in range(n - 1, i + 1, -1):
			var direct := _line_cost(points[i], points[j], wet)
			if direct <= (seg[j] - seg[i]) * (1.0 + shortcut_slack):
				next = j
				break
		out.append(points[next])
		i = next
	return out


## One pass of Chaikin corner cutting; the ends stay where they are. A cut that would put the
## road into open water keeps its corner.
func _chaikin(points: PackedVector2Array) -> PackedVector2Array:
	if points.size() <= 2:
		return points
	var out := PackedVector2Array([points[0]])
	for i in points.size() - 1:
		var p := points[i]
		var q := points[i + 1]
		var near := p.lerp(q, 0.25)
		var far := p.lerp(q, 0.75)
		if i > 0:
			if is_inf(_line_cost(out[out.size() - 1], near, false)):
				out.append(p)
			out.append(near)
		if i < points.size() - 2:
			out.append(far)
	out.append(points[points.size() - 1])
	return out


# --- polyline helpers (used by TrailMap, RoverTravel and the views) ---------------------------

static func path_length(points: PackedVector2Array) -> float:
	var total := 0.0
	for i in points.size() - 1:
		total += points[i].distance_to(points[i + 1])
	return total


## The point [param fraction] (0..1) of the way along [param points], by length.
static func point_along(points: PackedVector2Array, fraction: float) -> Vector2:
	if points.size() == 1:
		return points[0]
	var target := clampf(fraction, 0.0, 1.0) * path_length(points)
	for i in points.size() - 1:
		var step := points[i].distance_to(points[i + 1])
		if target <= step or i == points.size() - 2:
			return points[i].lerp(points[i + 1], clampf(target / maxf(step, 0.0001), 0.0, 1.0))
		target -= step
	return points[points.size() - 1]


## [param points] cut into pieces no longer than [param step], as a denser polyline.
static func resample(points: PackedVector2Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var n := maxi(1, ceili(a.distance_to(b) / step))
		for k in n:
			out.append(a.lerp(b, float(k) / n))
	if not points.is_empty():
		out.append(points[points.size() - 1])
	return out
