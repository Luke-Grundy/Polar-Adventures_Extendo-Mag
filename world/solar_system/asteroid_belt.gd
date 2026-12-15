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
## Where it sits: outside every planet's orbit (Luke, Dec 15: "the asteroid belt should be outside
## of any orbiting planets for now"). Its inner edge is [param gap] system units beyond the
## outermost planet's edge, and it is [param band] units wide, so no orbit camera ever sits in it.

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


## Build the belt for [param planets] (inner to outer).
## [param count] rocks, true sizes in [param size_range] (system units; Terra is 22 across).
func build(planets: Array[PlanetInfo], rng: RandomNumberGenerator, count: int,
		size_range: Vector2, gap: float, band: float, thickness: float) -> void:
	var edge := 0.0      # outermost reach of any planet
	for p in planets:
		edge = maxf(edge, p.orbit_radius + p.size_px * 0.5)
	half_width = maxf(0.5, band * 0.5)
	center_radius = edge + gap + half_width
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
