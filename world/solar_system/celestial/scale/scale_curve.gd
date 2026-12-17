class_name ScaleCurve
extends Resource
## One km -> view-units mapping (Planets team): units = ref_units * (km / ref_km)^exponent.
## exponent 1 = true proportions; below 1 squeezes big values together so tiny planets and huge
## stars can share one screen. Used by ScaleLevel; never changes Body data.

## A real size (km) and the view size it should get.
@export var ref_km: float = 1.0
@export var ref_units: float = 1.0
## 1 = linear. 0.5 = square root. Must be > 0.
@export_range(0.05, 2.0, 0.01) var exponent: float = 1.0


func to_units(km: float) -> float:
	if km <= 0.0 or ref_km <= 0.0:
		return 0.0
	return ref_units * pow(km / ref_km, exponent)


func to_km(units: float) -> float:
	if units <= 0.0 or ref_units <= 0.0:
		return 0.0
	return ref_km * pow(units / ref_units, 1.0 / exponent)


static func make(p_ref_km: float, p_ref_units: float, p_exponent: float) -> ScaleCurve:
	var c := ScaleCurve.new()
	c.ref_km = p_ref_km
	c.ref_units = p_ref_units
	c.exponent = p_exponent
	return c
