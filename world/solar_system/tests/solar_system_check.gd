## Headless check for SolarSystemGen (Planets team).
##   godot --headless --path . -s world/solar_system/tests/solar_system_check.gd
## For several seeds: the same seed gives the same system (ids, sizes, orbits), planets are
## ordered smallest to largest outward, the landable planet is always in, and different seeds
## give different systems. Prints "All solar system checks passed." or exits with code 1.
extends SceneTree


func _initialize() -> void:
	var terra: PlanetInfo = load("res://world/planets/terra/planet.tres")
	var failures: Array[String] = []
	var fingerprints := {}
	for sd in [1, 2, 3, 99, 4242, 12345, 38432099]:
		var a := SolarSystemGen.planets_for(sd, terra)
		var b := SolarSystemGen.planets_for(sd, terra)
		var print_a := _fingerprint(a)
		if print_a != _fingerprint(b):
			failures.append("seed %d: two runs differ" % sd)
		fingerprints[print_a] = true
		if a.size() < SolarSystemGen.PLANET_COUNT.x or a.size() > SolarSystemGen.PLANET_COUNT.y:
			failures.append("seed %d: %d planets" % [sd, a.size()])
		if not a.any(func(p: PlanetInfo) -> bool: return p.id == terra.id):
			failures.append("seed %d: no landable planet" % sd)
		for i in range(1, a.size()):
			if a[i].size_px < a[i - 1].size_px:
				failures.append("seed %d: planet %d is smaller than the one inside it" % [sd, i])
			if a[i].orbit_radius <= a[i - 1].orbit_radius:
				failures.append("seed %d: orbits out of order at %d" % [sd, i])
		print("[solar_system_check] seed %d: %s" % [sd, a.map(func(p: PlanetInfo) -> String: return "%s(%d)" % [p.display_name, p.size_px])])
	# every Pixel Planets kind must actually come up over a spread of seeds
	var kinds := {}
	for sd in 200:
		for p in SolarSystemGen.planets_for(sd * 7919 + 1, terra):
			kinds[p.look] = true
	for k in SolarSystemGen.KIND_WEIGHTS:
		if not kinds.has(k):
			failures.append("kind %s never picked in 200 seeds" % PlanetInfo.Look.keys()[k])
	print("[solar_system_check] kinds seen: ", kinds.keys().map(func(k): return PlanetInfo.Look.keys()[k]))
	if fingerprints.size() < 5:
		failures.append("only %d different systems from 7 seeds" % fingerprints.size())
	# every sun flare preset loads, and the seed-driven pick lands on all nine across seeds
	for key in OrbitView.FLARE_SHAPE_FILES:
		if not load(OrbitView.FLARE_SHAPE_FILES[key]) is LensFlareShape:
			failures.append("flare preset %s does not load as LensFlareShape" % OrbitView.FlareShape.keys()[key])
	var flares := {}
	for sd in 200:
		flares[Seeds.rng(sd * 7919 + 1, "sun_flare").randi_range(OrbitView.FlareShape.X_STAR, OrbitView.FlareShape.RING_SPIKES)] = true
	if flares.size() != OrbitView.FLARE_SHAPE_FILES.size():
		failures.append("seeded sun flare only picked %d of %d shapes" % [flares.size(), OrbitView.FLARE_SHAPE_FILES.size()])
	# every Settings > Visuals slider points at a real number on its target
	for t in VisualTuning.TUNERS:
		var v = VisualTuning.default_value(t)
		if not (v is float or v is int):
			failures.append("visual tuner %s: %s.%s is not a number" % [t.id, t.target, t.prop])
	# every starfield preset loads, and the seeded sky lands on every preset across seeds
	for key in Starfield.STYLE_FILES:
		if not load(Starfield.STYLE_FILES[key]) is StarfieldStyle:
			failures.append("starfield preset %s does not load as StarfieldStyle" % Starfield.Style.keys()[key])
	var skies := {}
	var sky := Starfield.new()
	for sd in 60:
		sky.set_sky_seed(sd * 7919 + 1)
		skies[sky._seeded_style] = true
	sky.free()
	if skies.size() != Starfield.STYLE_FILES.size():
		failures.append("seeded starfield only picked %d of %d styles" % [skies.size(), Starfield.STYLE_FILES.size()])
	_check_lighting(failures)
	for f in failures:
		push_error("[solar_system_check] " + f)
	if failures.is_empty():
		print("All solar system checks passed.")
	quit(0 if failures.is_empty() else 1)


func _fingerprint(planets: Array[PlanetInfo]) -> String:
	return ",".join(planets.map(func(p: PlanetInfo) -> String:
		return "%s:%d:%.3f:%.3f" % [p.id, p.size_px, p.orbit_radius, p.orbit_phase]))


## Planet lighting maths (lighting/planet_lighting.gd): phases and eclipse coverage.
func _check_lighting(failures: Array) -> void:
	var l := PlanetLighting.shared()
	var r := Vector3.RIGHT
	var u := Vector3.UP
	# camera at +z; sun behind the camera = full disc, sun behind the planet = backlit
	var full := PlanetLighting.view_light(Vector3.ZERO, Vector3(0, 0, 100), Vector3(0, 0, 10), r, u)
	var back := PlanetLighting.view_light(Vector3.ZERO, Vector3(0, 0, -100), Vector3(0, 0, 10), r, u)
	var side := PlanetLighting.view_light(Vector3.ZERO, Vector3(-100, 0, 0), Vector3(0, 0, 10), r, u)
	if not (full.z > 0.99 and back.z < -0.99 and side.x < -0.99):
		failures.append("view_light phases wrong: %s %s %s" % [full, back, side])
	if l.rim_amount(full) != 0.0 or l.rim_amount(back) < 0.99:
		failures.append("rim light should be off when front-lit and full when backlit")
	if l.deep_fold_point(full).distance_to(Vector2(0.5, 0.5)) > 0.01:
		failures.append("Deep-Fold light point should be centred at full phase")
	if PlanetLighting.coverage(Vector2.ZERO, 20, Vector2.ZERO, 10) < 0.99 \
			or PlanetLighting.coverage(Vector2(100, 0), 5, Vector2.ZERO, 10) > 0.0:
		failures.append("eclipse coverage wrong")
