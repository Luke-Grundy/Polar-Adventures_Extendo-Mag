class_name PositionCalculator
extends RefCounted
## Works out where Bodies are at a simulation time, in real km (Planets team). Orbits are the
## source of truth; nothing here is stored on a Body. A small cache keeps the last time's
## answer so several readers in one frame share the work.
##
##   var calc := PositionCalculator.new()
##   var where := calc.positions(system, time)   # id -> Vector3 km, system centre at origin
##
## Reference points: a Body's orbit is measured from its parent's position, or from the
## barycentre of one of the parent's OrbitalGroups when Orbit.around names one.

var _cache_root: Body
var _cache_time := NAN
var _cache: Dictionary = {}


## Offset (km) from the reference point for [param orbit] at time [param t]. null -> zero.
## Same frame as OrbitView: orbit plane x/z, angle 0 = +x toward +z.
static func local_offset(orbit: Orbit, t: float) -> Vector3:
	if orbit == null or orbit.semi_major_axis_km <= 0.0:
		return Vector3.ZERO
	var m := orbit.mean_anomaly(t)
	var a := orbit.semi_major_axis_km
	var p: Vector3
	if orbit.model == Orbit.Model.ELLIPTICAL and orbit.eccentricity > 0.0:
		var e := orbit.eccentricity
		var big_e := m
		for i in 8:   # Newton on Kepler's equation E - e sin E = M
			big_e -= (big_e - e * sin(big_e) - m) / (1.0 - e * cos(big_e))
		p = Vector3(a * (cos(big_e) - e), 0.0, a * sqrt(1.0 - e * e) * sin(big_e))
		p = p.rotated(Vector3.UP, -deg_to_rad(orbit.periapsis_deg))
	else:
		p = Vector3(cos(m), 0.0, sin(m)) * a
	if orbit.inclination_deg != 0.0 or orbit.ascending_node_deg != 0.0:
		p = p.rotated(Vector3.RIGHT, deg_to_rad(orbit.inclination_deg))
		p = p.rotated(Vector3.UP, -deg_to_rad(orbit.ascending_node_deg))
	return p


## Every body's position in km at [param t], [param root] at the origin. Cached per (root, t).
func positions(root: Body, t: float) -> Dictionary:
	if root == _cache_root and t == _cache_time:
		return _cache
	var out := {}
	out[root.id] = Vector3.ZERO
	_place(root, Vector3.ZERO, t, out)
	_cache_root = root
	_cache_time = t
	_cache = out
	return out


func position_of(root: Body, body_id: StringName, t: float) -> Vector3:
	return positions(root, t).get(body_id, Vector3.ZERO)


## Barycentre of [param group] on [param parent] (km, parent at origin).
static func barycentre(group: OrbitalGroup, t: float) -> Vector3:
	return local_offset(group.barycentre_orbit, t) if group else Vector3.ZERO


## Drop the cache (call after editing orbits).
func invalidate() -> void:
	_cache_root = null
	_cache = {}


func _place(parent: Body, parent_km: Vector3, t: float, out: Dictionary) -> void:
	for c in parent.children:
		var base := parent_km
		if c.orbit and c.orbit.around != &"":
			base += barycentre(parent.find_group(c.orbit.around), t)
		var spot := base + local_offset(c.orbit, t)
		out[c.id] = spot
		_place(c, spot, t, out)
