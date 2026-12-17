class_name OrbitalCapabilities
extends Resource
## Orbit rules for a BodyType (Planets team): may it orbit, may things orbit it, and how far
## out and how fast its children go. The shared TypeGenerator reads the "children" group from
## the PARENT's type when it gives a new child an orbit.

## Unit for the child distance ranges below.
enum AxisUnit { KM, PARENT_RADII }

static var _fallback: OrbitalCapabilities

## Bodies of this type get an Orbit round their parent when generated.
@export var can_orbit: bool = true
## Other bodies may orbit this one (children get orbits).
@export var can_be_orbited: bool = true
## Model for new orbits of bodies of this type.
@export var model: Orbit.Model = Orbit.Model.CIRCULAR
@export var eccentricity: Vector2 = Vector2(0.0, 0.05)
@export var inclination_deg: Vector2 = Vector2(-3.0, 3.0)

@export_group("Children")
## Distance range for this body's children, in [member child_axis_unit]. Children are spread
## over it on a log scale (inner ones close together, outer ones far apart).
@export var child_axis_unit: AxisUnit = AxisUnit.KM
@export var child_axis: Vector2 = Vector2(5.0e7, 6.0e8)
## Kepler-style period: period_s = ref_period_s * (axis / ref_axis)^1.5, same unit as above.
@export var child_ref_axis: float = 1.496e8
@export var child_ref_period_s: float = 60.0
@export_group("")


static func fallback() -> OrbitalCapabilities:
	if _fallback == null:
		_fallback = OrbitalCapabilities.new()
	return _fallback


## Simulation period for a child at [param axis] (in child_axis_unit).
func child_period(axis: float) -> float:
	if child_ref_axis <= 0.0:
		return child_ref_period_s
	return child_ref_period_s * pow(maxf(axis, 0.0) / child_ref_axis, 1.5)
