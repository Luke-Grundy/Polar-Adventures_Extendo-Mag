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
## Large asteroids (Luke, Dec 15): a few bigger rocks ride in the belt as real, selectable
## bodies. Each is a PlanetInfo with look ASTEROID (drawn by PlanetSprite with Deep-Fold's
## Asteroid), so the orbit camera can lock onto it like a planet. They have no orbit path, and
## they are not in the planet list, so nothing that walks the planets (orbit dots, labels of the
## system scan, the belt's own placement) treats them as planets. Seeded from their own stream
## ("asteroids:large"), so changing the rock count never moves them.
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
## The large, selectable asteroids (see build_large()).
var large: Array[PlanetInfo] = []

const LARGE_NOTE := "Large belt asteroid, slow tumble. Too small to hold the rover. No signal."
## Rock colours for the large asteroids, light to dark (match AsteroidBeltDraw's specks).
## Each asteroid gets these nudged a little warmer or cooler, so no two look the same.
const LARGE_COLORS := [Color("cdbca6"), Color("8c7f84"), Color("5a5262")]
const LARGE_PREFIXES := ["KR", "VX", "TL", "OS", "DR", "MN", "QA", "ZB"]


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


## Make [param count] large asteroids inside the belt (call after build()). True sizes in
## [param size_range] (system units, Terra is 22 across): small enough that from the overview
## they are only a few px, big enough that the orbit lock shows the Deep-Fold rock.
func build_large(rng: RandomNumberGenerator, count: int, size_range: Vector2i, system_seed: int) -> void:
	large.clear()
	var phase0 := rng.randf() * TAU
	for i in count:
		var a := PlanetInfo.new()
		a.look = PlanetInfo.Look.ASTEROID
		# spread round the belt, so they never bunch up
		a.orbit_phase = fposmod(phase0 + TAU * (i + rng.randf_range(-0.3, 0.3)) / maxf(1.0, count), TAU)
		a.orbit_radius = center_radius + rng.randf_range(-0.6, 0.6) * half_width
		a.orbit_period_s = SolarSystemGen.INNER_PERIOD_S * pow(a.orbit_radius / SolarSystemGen.INNER_ORBIT, 1.5)
		a.size_px = rng.randi_range(size_range.x, size_range.y)
		a.display_name = "%s-%d" % [LARGE_PREFIXES[rng.randi() % LARGE_PREFIXES.size()], rng.randi_range(100, 999)]
		a.id = StringName("asteroid_%d" % i)
		a.scan_note = LARGE_NOTE
		var warm := rng.randf_range(-0.04, 0.04)
		var tone := rng.randf_range(-0.06, 0.06)
		for c: Color in LARGE_COLORS:
			a.palette.append(Color(c.r + warm + tone, c.g + tone, c.b - warm + tone))
		a.system_seed = system_seed
		a.planet_index = 100 + i
		large.append(a)
