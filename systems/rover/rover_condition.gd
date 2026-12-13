@tool
class_name RoverCondition
extends RefCounted
## The rover's wear for one run, rolled from the run seed so the same seed always gives the
## same rover. Nothing is saved: rebuild it from the seed (GameState.rover_condition()).

## Each wheel's condition, 0..1, front left first, then front right, and so on to the back.
var wheels: PackedFloat32Array = []
var hull := 1.0
var battery := 1.0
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
	return c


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
