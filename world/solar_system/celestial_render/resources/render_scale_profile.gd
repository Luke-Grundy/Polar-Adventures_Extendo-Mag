class_name RenderScaleProfile
extends Resource
## One way to turn real km into view units for the 3D celestial renderer (Planets team, #165).
## The curves themselves are a ScaleLevel (data/scale/*.tres in celestial/), the same maths
## OrbitView's numbers come from:  units = ref_units * (km / ref_km) ^ exponent.
## This adds what the proposal's BodySizeScaleProfile asks for on top: size clamps, per-type
## multipliers, and moons pushed clear of their planet.
## Reads Bodies only, never writes them.

## Distance and size curves. scale_apparent.tres uses the wall screen's own system.tres.
@export var level: ScaleLevel

@export_group("Body sizes")
## Smallest / largest a physical body is drawn (view units). 0 = no limit.
@export var min_diameter_units := 0.0
@export var max_diameter_units := 0.0
## Extra size per type id, e.g. {"moon": 1.5}. Missing = 1.
@export var type_size_multipliers: Dictionary = {}

@export_group("Moons")
## Moons (children of a child) start this far outside their parent's drawn edge (view units),
## so a squeezed moon never lands inside its planet. -1 = off (plain curve, like system.tres).
@export var satellite_clearance := -1.0


## Diameter in view units for [param body].
func diameter_units(body: Body) -> float:
	if level == null or body == null:
		return 0.0
	if not body.has_diameter():
		return level.min_units
	var type_id: StringName = body.type.type_id if body.type else &""
	var units := maxf(level.min_units, level.size_to_units(body.diameter_km, type_id))
	units *= float(type_size_multipliers.get(String(type_id), type_size_multipliers.get(type_id, 1.0)))
	if min_diameter_units > 0.0:
		units = maxf(units, min_diameter_units)
	if max_diameter_units > 0.0:
		units = minf(units, max_diameter_units)
	return units


## Length in view units of an offset of [param km] from a parent. [param satellite] = the
## parent is itself a child (moons); [param parent_radius_units] = the parent's drawn radius.
func distance_units(km: float, satellite: bool, parent_radius_units := 0.0) -> float:
	if level == null:
		return km
	var units := level.distance_to_units(km, satellite)
	if satellite and satellite_clearance >= 0.0:
		units += parent_radius_units + satellite_clearance
	return units
