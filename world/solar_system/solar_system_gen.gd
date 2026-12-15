class_name SolarSystemGen
extends RefCounted
## Picks the planets of the home system from one seed (Planets team).
## Same seed -> same system, every time: all randomness here comes from one
## RandomNumberGenerator seeded with [param system_seed], never from randf()/randi().
##
## What the seed decides:
##   - how many planets (PLANET_COUNT range) and which kinds (PlanetInfo.Look)
##   - each planet's name, size, orbit radius, orbit speed and starting angle
##   - planets are ordered by size: smaller ones orbit closer to the star, larger ones further
##     out (Luke, Dec 13), so the landable planet's slot follows from its size
## What it does not: the landable planet itself is the authored Terra resource
## (it owns the regions, trail data and terrain seed), so it is always in the system.
## Its orbit numbers are replaced on a copy; the .tres on disk is not changed.
##
##   var planets := SolarSystemGen.planets_for(seed)   # sorted inner to outer

## How many planets, including the landable one.
const PLANET_COUNT := Vector2i(4, 6)
## Orbit radius (system-view px) of the innermost and outermost slots on the 400x300 screen.
## Wider apart since Dec 13 (Luke: "space the planets out more").
const INNER_ORBIT := 46.0
const OUTER_ORBIT := 190.0
## Starting angles are spread round the star (golden-angle steps plus a little jitter), so
## planets don't bunch up on one side of the screen.
const PHASE_JITTER := 0.5
## Seconds per orbit for the innermost slot; outer slots are slower (Kepler-ish, period ~ r^1.5).
const INNER_PERIOD_S := 24.0
## Kinds a non-landable planet can be, with how often each comes up.
const KIND_WEIGHTS := {
	PlanetInfo.Look.BARREN: 3,
	PlanetInfo.Look.GAS_GIANT: 3,
	PlanetInfo.Look.LAVA: 2,
	PlanetInfo.Look.ICE: 2,
	PlanetInfo.Look.DRY: 2,
	PlanetInfo.Look.OCEAN: 2,
	PlanetInfo.Look.ISLANDS: 2,
	PlanetInfo.Look.ASTEROID: 1,
}
## Size range (px across) per kind on the system view.
const KIND_SIZE := {
	PlanetInfo.Look.BARREN: Vector2i(10, 14),
	PlanetInfo.Look.GAS_GIANT: Vector2i(30, 42),
	PlanetInfo.Look.LAVA: Vector2i(12, 16),
	PlanetInfo.Look.ICE: Vector2i(14, 20),
	PlanetInfo.Look.DRY: Vector2i(12, 18),
	PlanetInfo.Look.OCEAN: Vector2i(14, 22),
	PlanetInfo.Look.ISLANDS: Vector2i(14, 22),
	PlanetInfo.Look.ASTEROID: Vector2i(7, 10),
}
const KIND_NOTE := {
	PlanetInfo.Look.BARREN: "Airless rock, heavily cratered. No signal.",
	PlanetInfo.Look.GAS_GIANT: "Gas giant. No solid surface to land on. No signal.",
	PlanetInfo.Look.LAVA: "Molten surface, well past rover limits. No signal.",
	PlanetInfo.Look.ICE: "Frozen world, ice kilometres thick. No signal.",
	PlanetInfo.Look.DRY: "Dry dust world, thin air. No signal.",
	PlanetInfo.Look.OCEAN: "Ocean world cut by rivers, no stable ground near the beacon. No signal.",
	PlanetInfo.Look.ISLANDS: "Scattered islands under heavy cloud. No signal.",
	PlanetInfo.Look.ASTEROID: "Captured asteroid, too small to hold the rover. No signal.",
}
const GOLDEN_ANGLE := 2.39996323
const SYLLABLES := ["ka", "ri", "mo", "ve", "ta", "lu", "sor", "vex", "dra", "nim", "os", "pel",
		"qua", "thi", "zan", "bri", "cor", "mir", "ul", "yen"]


## The system for [param system_seed], inner to outer. [param landable] is the authored
## Earth-like planet (defaults to the first landable one in DataRegistry).
static func planets_for(system_seed: int, landable: PlanetInfo = null) -> Array[PlanetInfo]:
	var rng := RandomNumberGenerator.new()
	rng.seed = system_seed
	var count := rng.randi_range(PLANET_COUNT.x, PLANET_COUNT.y)
	# pick the planets first, then hand out orbits smallest-first
	var bodies: Array[PlanetInfo] = []
	for i in count - (1 if landable else 0):
		bodies.append(_random_planet(rng, i))
	if landable:
		bodies.append(landable.duplicate() as PlanetInfo)   # keep regions etc., change orbit only
	# stable sort by size (ties keep pick order, so the result is still fixed by the seed)
	var order: Array[int] = []
	for i in bodies.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		return bodies[a].size_px < bodies[b].size_px or (bodies[a].size_px == bodies[b].size_px and a < b))
	var out: Array[PlanetInfo] = []
	var phase0 := rng.randf() * TAU
	for slot in order.size():
		var p: PlanetInfo = bodies[order[slot]]
		var r := lerpf(INNER_ORBIT, OUTER_ORBIT, float(slot) / maxf(1.0, count - 1))
		p.orbit_radius = r + rng.randf_range(-4.0, 4.0)
		p.orbit_period_s = INNER_PERIOD_S * pow(p.orbit_radius / INNER_ORBIT, 1.5)
		p.orbit_phase = fposmod(phase0 + slot * GOLDEN_ANGLE + rng.randf_range(-PHASE_JITTER, PHASE_JITTER), TAU)
		p.system_seed = system_seed
		p.planet_index = slot
		if p != bodies.back() or landable == null:
			_seed_axis(p, system_seed)
		out.append(p)
	return out


static func _random_planet(rng: RandomNumberGenerator, slot: int) -> PlanetInfo:
	var p := PlanetInfo.new()
	p.look = _pick_kind(rng)
	p.display_name = _name(rng)
	p.id = StringName("gen_%d_%s" % [slot, p.display_name.to_lower()])
	var size: Vector2i = KIND_SIZE[p.look]
	p.size_px = rng.randi_range(size.x, size.y)
	p.has_ring = p.look == PlanetInfo.Look.GAS_GIANT and rng.randf() < 0.5
	p.scan_note = KIND_NOTE[p.look]
	return p


static func _pick_kind(rng: RandomNumberGenerator) -> PlanetInfo.Look:
	var total := 0
	for k in KIND_WEIGHTS:
		total += KIND_WEIGHTS[k]
	var roll := rng.randi_range(1, total)
	for k in KIND_WEIGHTS:
		roll -= KIND_WEIGHTS[k]
		if roll <= 0:
			return k
	return PlanetInfo.Look.BARREN


static func _name(rng: RandomNumberGenerator) -> String:
	var n := ""
	for i in rng.randi_range(2, 3):
		n += SYLLABLES[rng.randi() % SYLLABLES.size()]
	return n.capitalize()


## Axial tilt from its own seed (system seed + planet id), so adding it never changed the
## numbers the system rng hands out: same systems as before, now with tilted axes.
static func _seed_axis(p: PlanetInfo, system_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = Seeds.derive(system_seed, "axis:%s" % p.id)
	p.axial_tilt_deg = rng.randf_range(5.0, 30.0)
	p.axial_tilt_toward_deg = rng.randf_range(-180.0, 180.0)
