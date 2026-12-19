class_name OrbitLayoutTransform
extends RefCounted
## Display layouts for orbits (Planets team, #165): INCLINED keeps the tilts from the data,
## FLAT folds every orbit into its parent's plane. Works on offsets PositionCalculator already
## computed, so the orbit maths lives in one place and no Orbit is ever edited.
## (The whole display plane's turn is a Node3D transform, RenderContext.plane_basis().)


## [param orbit]'s offset (km) at time [param t] in [param layout].
static func offset(orbit: Orbit, t: float, layout: RenderContext.Layout) -> Vector3:
	var p := PositionCalculator.local_offset(orbit, t)
	if layout == RenderContext.Layout.FLAT and orbit:
		p = flatten(p, orbit)
	return p


## Undo the inclination PositionCalculator applied (it tilts round x, then turns round y by the
## ascending node): turn back, untilt, turn again. Same angle round the orbit, now in y = 0.
static func flatten(p: Vector3, orbit: Orbit) -> Vector3:
	if orbit.inclination_deg == 0.0:
		return p
	var node := deg_to_rad(orbit.ascending_node_deg)
	p = p.rotated(Vector3.UP, node)
	p = p.rotated(Vector3.RIGHT, -deg_to_rad(orbit.inclination_deg))
	p = p.rotated(Vector3.UP, -node)
	p.y = 0.0   # float dust
	return p


## Simulation time at which [param orbit] reaches mean anomaly [param m] (for sampling paths).
static func time_at_anomaly(orbit: Orbit, m: float) -> float:
	if orbit == null or orbit.period_s <= 0.0 or orbit.model == Orbit.Model.FIXED:
		return 0.0
	return (m - orbit.phase) * orbit.period_s / TAU
