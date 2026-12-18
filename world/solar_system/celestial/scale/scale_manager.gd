class_name ScaleManager
extends RefCounted
## Turns real Body sizes and positions into view units for the current viewing level
## (Planets team). Reads Bodies, never writes them: switching level only changes what comes out.
##
##   var scales := ScaleManager.new([load(".../scale/system.tres"), load(".../scale/galaxy.tres")])
##   scales.set_level(&"system")
##   var units := scales.display_diameter(planet)            # Terra -> 22.0
##   var spots := scales.display_positions(system, time)     # id -> Vector3 in view units
##
## Positions are squeezed per level of the tree, not from the origin: a moon's offset from its
## planet goes through the satellite curve and is added to the planet's squeezed spot, so moons
## stay round their planet whatever the squeeze.

var levels: Dictionary = {}
var current: ScaleLevel


func _init(p_levels: Array = []) -> void:
	for l in p_levels:
		if l is ScaleLevel:
			levels[l.level_id] = l
	if not p_levels.is_empty():
		current = p_levels[0]


## Switch view level. Returns false (and keeps the old one) for an unknown id.
func set_level(level_id: StringName) -> bool:
	if not levels.has(level_id):
		return false
	current = levels[level_id]
	return true


## Diameter in view units: the level's curve for physical bodies, min_units for the rest.
func display_diameter(body: Body) -> float:
	if current == null or body == null:
		return 0.0
	if not body.has_diameter():
		return current.min_units
	return maxf(current.min_units, current.size_to_units(body.diameter_km, body.type.type_id if body.type else &""))


## Every body's position in view units at simulation time [param t], [param root] at the origin.
func display_positions(root: Body, t: float) -> Dictionary:
	var out := {}
	out[root.id] = Vector3.ZERO
	_place_children(root, Vector3.ZERO, t, 0, out)
	return out


func _place_children(parent: Body, parent_units: Vector3, t: float, depth: int, out: Dictionary) -> void:
	var group_units := {}
	for g in parent.orbital_groups:
		var off := PositionCalculator.local_offset(g.barycentre_orbit, t)
		group_units[g.id] = parent_units + _squeeze(off, depth > 0)
	for c in parent.children:
		var base: Vector3 = parent_units
		if c.orbit and c.orbit.around != &"" and group_units.has(c.orbit.around):
			base = group_units[c.orbit.around]
		var spot := base + _squeeze(PositionCalculator.local_offset(c.orbit, t), depth > 0)
		out[c.id] = spot
		_place_children(c, spot, t, depth + 1, out)


## Keeps the direction of [param km_offset], maps its length through the level's curve.
func _squeeze(km_offset: Vector3, satellite: bool) -> Vector3:
	var d := km_offset.length()
	if d <= 0.0 or current == null:
		return Vector3.ZERO
	return km_offset / d * current.distance_to_units(d, satellite)
