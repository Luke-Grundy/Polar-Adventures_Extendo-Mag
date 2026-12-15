@tool
class_name RoverCondition
extends RefCounted
## The rover's wear for one run, rolled from the run seed so the same seed always gives the
## same rover. During a run the wheels wear as the rover drives (wear()), events can damage
## them and an Engineer can patch them (repair_worst()); GameState keeps the live condition and
## saves the wheel values, so a loaded run keeps its wear.

## Each wheel's condition, 0..1, front left first, then front right, and so on to the back.
var wheels: PackedFloat32Array = []
var hull := 1.0
var battery := 1.0
## How fast each wheel wears relative to the spec's rate (0.6..1.4), rolled with the rest so
## the same seed always wears the same wheel out first.
var wear_rates: PackedFloat32Array = []
## Painted on the rover and shown in the diagnostics header, e.g. "PA-417".
var call_sign := ""


## The rover's stream of the universal world seed (core/seeds.gd).
const SEED_STREAM := "rover"


## [param world_seed] is the run's universal world seed (GameState.world_seed).
static func roll(spec: RoverSpec, world_seed: int) -> RoverCondition:
	var rng := Seeds.rng(world_seed, SEED_STREAM)
	var c := RoverCondition.new()
	for i in spec.wheel_count:
		c.wheels.append(snappedf(rng.randf_range(spec.worst_wheel, 1.0), 0.01))
	c.hull = snappedf(rng.randf_range(spec.worst_hull, 1.0), 0.01)
	c.battery = snappedf(rng.randf_range(spec.worst_battery, 1.0), 0.01)
	c.call_sign = "PA-%03d" % rng.randi_range(100, 999)
	# Rolled last so the starting wear above is unchanged from older builds.
	for i in spec.wheel_count:
		c.wear_rates.append(snappedf(rng.randf_range(0.6, 1.4), 0.01))
	return c


## Wears every wheel for [param km] driven. Deterministic: no random rolls, so the same seed
## and the same km always leave the same wheels.
func wear(km: float, spec: RoverSpec) -> void:
	for i in wheels.size():
		var rate := wear_rates[i] if i < wear_rates.size() else 1.0
		wheels[i] = maxf(0.0, wheels[i] - spec.wheel_wear_per_km * rate * km)


## Speed multiplier from wheel wear: 1.0 on new wheels, spec.worn_out_speed on wheels at 0.
func speed_factor(spec: RoverSpec) -> float:
	return lerpf(spec.worn_out_speed, 1.0, clampf(average_wheel(), 0.0, 1.0))


## Takes [param amount] off one wheel (an event: a cut tyre, a cracked rim).
func damage_wheel(index: int, amount: float) -> void:
	if index >= 0 and index < wheels.size():
		wheels[index] = maxf(0.0, wheels[index] - amount)


## Patches the most worn wheel by [param amount] (capped at 1). Returns the wheel's index.
func repair_worst(amount: float) -> int:
	var i := worst_wheel_index()
	if i < wheels.size():
		wheels[i] = minf(1.0, wheels[i] + amount)
	return i


## Human name of a wheel for event text: index 0 = "front left", 1 = "front right", ...
static func wheel_name(index: int, wheel_count: int) -> String:
	var axle := index / 2
	var axles := maxi(1, wheel_count / 2)
	var side := "left" if index % 2 == 0 else "right"
	if axle == 0:
		return "front %s" % side
	if axle == axles - 1:
		return "rear %s" % side
	return "axle %d %s" % [axle + 1, side]


func average_wheel() -> float:
	var total := 0.0
	for w in wheels:
		total += w
	return total / maxf(wheels.size(), 1)


## Index of the most worn wheel.
func worst_wheel_index() -> int:
	var worst := 0
	for i in wheels.size():
		if wheels[i] < wheels[worst]:
			worst = i
	return worst
