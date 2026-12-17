class_name ScaleLevel
extends Resource
## How one viewing level squeezes real km into view units (Planets team): galaxy, system,
## planet... Each level has its own curves, so a galaxy view and a system view never share one
## physical-to-screen scale. View units are what OrbitView calls "true diameter / distance" in
## its own space: the renderer still does px = focal * units / camera distance, so pixel density
## stays 1:1 (no sprite scaling).
##
## Files: data/scale/<level>.tres. The "system" level is calibrated so today's wall screen
## numbers come back exactly (Terra 12,742 km = 22 units; 1 AU = 100 units; Sun = 48 units).

@export var level_id: StringName = &"system"
## Distance from the level's centre body to its direct children (planets round the star).
@export var distance_curve: ScaleCurve
## Distance from a child to ITS children (moons round a planet), so moons are not lost inside
## their planet when distances are squeezed. null = distance_curve.
@export var satellite_curve: ScaleCurve
## Diameters for any physical body without its own curve below.
@export var size_curve: ScaleCurve
## Per-type diameter curves (type id -> ScaleCurve), e.g. stars need a gentler squeeze.
@export var type_size_curves: Dictionary = {}
## Organizational bodies (and anything too small) are drawn at least this many units across.
@export var min_units: float = 1.0


func size_curve_for(type_id: StringName) -> ScaleCurve:
	var c: ScaleCurve = type_size_curves.get(type_id, type_size_curves.get(String(type_id), null))
	return c if c else size_curve


func size_to_units(km: float, type_id: StringName) -> float:
	var c := size_curve_for(type_id)
	return c.to_units(km) if c else 0.0


func size_to_km(units: float, type_id: StringName) -> float:
	var c := size_curve_for(type_id)
	return c.to_km(units) if c else 0.0


func distance_to_units(km: float, satellite: bool = false) -> float:
	var c := satellite_curve if satellite and satellite_curve else distance_curve
	return c.to_units(km) if c else km


func distance_to_km(units: float, satellite: bool = false) -> float:
	var c := satellite_curve if satellite and satellite_curve else distance_curve
	return c.to_km(units) if c else units
