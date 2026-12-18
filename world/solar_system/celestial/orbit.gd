class_name Orbit
extends Resource
## How one Body moves round its reference point (Planets team). Data only: PositionCalculator
## turns it into a position for a given time. Each Body owns its own Orbit (never shared), so
## changing one planet's orbit can't move another.
##
## Frame: the orbit plane is x/z with y up, the same as OrbitView. Angle 0 = +x, growing
## toward +z, so a CIRCULAR orbit gives exactly OrbitView's
##     Vector3(cos(a), 0, sin(a)) * radius,  a = phase + t * TAU / period_s
## Add new parameters at the end (saved .tres store them by name, enums by number).

## CIRCULAR: constant speed, eccentricity ignored. ELLIPTICAL: Kepler's equation.
## FIXED: parked at semi_major_axis_km along angle [member phase], never moves (e.g. a star
## system's spot in a galaxy). New models go at the end.
enum Model { CIRCULAR, ELLIPTICAL, FIXED }

@export var model: Model = Model.CIRCULAR
## What it circles: empty = its parent Body's centre; otherwise the id of an OrbitalGroup on
## the parent (the group's barycentre).
@export var around: StringName
## Mean distance from the reference point, in km.
@export var semi_major_axis_km: float = 0.0
## 0 = circle, toward 1 = long thin ellipse (ELLIPTICAL only).
@export_range(0.0, 0.99, 0.001) var eccentricity: float = 0.0
## Tilt of the orbit plane from the system plane, degrees.
@export_range(-180.0, 180.0, 0.1) var inclination_deg: float = 0.0
## Where the tilted plane crosses the system plane, degrees round y.
@export_range(-180.0, 180.0, 0.1) var ascending_node_deg: float = 0.0
## Direction of the closest point inside the orbit plane, degrees (ELLIPTICAL only).
@export_range(-180.0, 180.0, 0.1) var periapsis_deg: float = 0.0
## Simulation seconds per lap (the wall screen's 24 s inner planet). <= 0 = does not move.
@export var period_s: float = 60.0
## Angle (radians) at time 0: the starting angle for CIRCULAR and FIXED, the mean anomaly for
## ELLIPTICAL.
@export var phase: float = 0.0


## Mean anomaly at simulation time [param t], radians.
func mean_anomaly(t: float) -> float:
	if model == Model.FIXED or period_s <= 0.0:
		return phase
	return phase + t * TAU / period_s


## Problems with these numbers, empty when fine.
func validate() -> PackedStringArray:
	var out := PackedStringArray()
	if semi_major_axis_km < 0.0:
		out.append("negative semi-major axis")
	if model == Model.ELLIPTICAL and (eccentricity < 0.0 or eccentricity >= 1.0):
		out.append("eccentricity must be in [0, 1)")
	if model != Model.FIXED and semi_major_axis_km > 0.0 and period_s <= 0.0:
		out.append("moving orbit needs a period")
	return out
