@tool
class_name TrailMap
extends Resource
## The assignment's adjacency list as data: places plus one-way trails.

@export var landmarks: Array[Landmark] = []
@export var edges: Array[TrailEdge] = []


func get_landmark(id: StringName) -> Landmark:
	for landmark in landmarks:
		if landmark.id == id:
			return landmark
	return null


func edges_from(id: StringName) -> Array[TrailEdge]:
	var result: Array[TrailEdge] = []
	for edge in edges:
		if edge.from_id == id:
			result.append(edge)
	return result


## The road [param edge] follows (trail-map px), start stop to end stop. Falls back to a straight
## line when the edge has no planned path.
func path_of(edge: TrailEdge) -> PackedVector2Array:
	if edge.path.size() >= 2:
		return edge.path
	return PackedVector2Array([get_landmark(edge.from_id).map_position, get_landmark(edge.to_id).map_position])


## Where on the map the rover is after driving [param fraction] (0..1) of [param edge].
func point_along(edge: TrailEdge, fraction: float) -> Vector2:
	return RoutePlanner.point_along(path_of(edge), fraction)


func landing_sites() -> Array[Landmark]:
	var result: Array[Landmark] = []
	for landmark in landmarks:
		if landmark.kind == Landmark.Kind.LANDING_SITE:
			result.append(landmark)
	return result


## The place every trail leads to (the depot on the polar trail), or null.
func goal() -> Landmark:
	for landmark in landmarks:
		if landmark.kind == Landmark.Kind.GOAL:
			return landmark
	return null


func is_goal(id: StringName) -> bool:
	var landmark := get_landmark(id)
	return landmark != null and landmark.kind == Landmark.Kind.GOAL


## Returns a list of problems (empty = valid): unknown ids, cycles, dead ends that aren't the goal,
## and landing sites that can't reach a goal.
func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	var ids := {}
	for landmark in landmarks:
		if ids.has(landmark.id):
			problems.append("Duplicate place id: %s" % landmark.id)
		ids[landmark.id] = true
	for edge in edges:
		if not ids.has(edge.from_id) or not ids.has(edge.to_id):
			problems.append("Trail %s -> %s uses an unknown place" % [edge.from_id, edge.to_id])
		if edge.distance_km <= 0:
			problems.append("Trail %s -> %s has no distance" % [edge.from_id, edge.to_id])
	if not problems.is_empty():
		return problems
	for landmark in landmarks:
		if landmark.kind != Landmark.Kind.GOAL and edges_from(landmark.id).is_empty():
			problems.append("Dead end at %s" % landmark.id)
		if _has_cycle_from(landmark.id, {}):
			problems.append("Trails loop back through %s" % landmark.id)
			break
	for site in landing_sites():
		if not _reaches_goal(site.id):
			problems.append("Landing site %s can't reach a goal" % site.id)
	return problems


func _has_cycle_from(id: StringName, path: Dictionary) -> bool:
	if path.has(id):
		return true
	path[id] = true
	for edge in edges_from(id):
		if _has_cycle_from(edge.to_id, path):
			return true
	path.erase(id)
	return false


func _reaches_goal(id: StringName) -> bool:
	if is_goal(id):
		return true
	for edge in edges_from(id):
		if _reaches_goal(edge.to_id):
			return true
	return false
