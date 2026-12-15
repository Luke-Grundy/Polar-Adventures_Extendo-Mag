class_name AsteroidBelt
extends RefCounted
## A seeded asteroid belt orbiting the star in OrbitView's 3D space (Planets team).
## Replaces the old screen-edge rocks (AsteroidDrift): every rock is a real body with an orbit,
## a true size in system-map units and a measured camera distance, so it is drawn
##     size_px = focal_px * true_size / distance
## like the planets (Luke, Dec 15: "at this distance to a planet there should not be close
## asteroids"). From an orbit lock the belt is a scatter of 1-3 px specks; from the overview it
## is a faint ring.
##
## Where it sits: in the gap just inside the home planet's orbit (between it and the next planet
## in), so it shows between the home planet and the star and the orbit camera, which sits
## outside the home orbit, never flies through it. If the home planet is the innermost, the
## belt goes in the gap outside it.
##
## Seeded: the world seed's "asteroids" stream picks every rock's orbit, size, height and colour.
##
## This only holds the rocks and does the maths. OrbitView projects them each frame and hands
## the screen dots to two AsteroidBeltDraw layers (behind and in front of the star).

## One entry per rock in each array: orbit radius, start angle, height above the orbit plane,
## true size (system units), orbit period (s) and shade (0..1, picks its colour).
var radii := PackedFloat32Array()
var phases := PackedFloat32Array()
var heights := PackedFloat32Array()
var sizes := PackedFloat32Array()
var periods := PackedFloat32Array()
var shades := PackedFloat32Array()
## The belt's middle radius and half width (system units), for tests and the codex.
var center_radius := 0.0
var half_width := 0.0


## Build the belt for [param planets] (inner to outer) around [param home].
## [param count] rocks, true sizes in [param size_range] (system units; Terra is 22 across).
func build(planets: Array[PlanetInfo], home: PlanetInfo, rng: RandomNumberGenerator,
		count: int, size_range: Vector2, width_of_gap: float, thickness: float) -> void:
	var slot := planets.find(home)
	var inner := 0.0
	var outer := 0.0
	if slot > 0:
		inner = planets[slot - 1].orbit_radius + planets[slot - 1].size_px * 0.5
		outer = home.orbit_radius - home.size_px * 0.5
	elif planets.size() > 1:
		inner = home.orbit_radius + home.size_px * 0.5
		outer = planets[1].orbit_radius - planets[1].size_px * 0.5
	else:
		inner = home.orbit_radius * 0.6
		outer = home.orbit_radius * 0.8
	if outer < inner:
		var mid := (inner + outer) * 0.5
		inner = mid - 2.0
		outer = mid + 2.0
	center_radius = (inner + outer) * 0.5
	half_width = (outer - inner) * 0.5 * width_of_gap
	var inner_period := SolarSystemGen.INNER_PERIOD_S
	for i in count:
		# a soft band: most rocks near the middle of the belt
		var r := center_radius + (rng.randf() + rng.randf() - 1.0) * half_width
		radii.append(r)
		phases.append(rng.randf() * TAU)
		heights.append(rng.randf_range(-1.0, 1.0) * thickness)
		sizes.append(rng.randf_range(size_range.x, size_range.y))
		periods.append(inner_period * pow(maxf(1.0, r) / SolarSystemGen.INNER_ORBIT, 1.5))
		shades.append(rng.randf())


func count() -> int:
	return radii.size()


## Rock [param i]'s position at [param time] (orbit plane = x/z, up = y), like the planets.
func position(i: int, time: float) -> Vector3:
	var a := phases[i] + time * TAU / periods[i]
	return Vector3(cos(a) * radii[i], heights[i], sin(a) * radii[i])
