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
	if fingerprints.size() < 5:
		failures.append("only %d different systems from 7 seeds" % fingerprints.size())
	for f in failures:
		push_error("[solar_system_check] " + f)
	if failures.is_empty():
		print("All solar system checks passed.")
	quit(0 if failures.is_empty() else 1)


func _fingerprint(planets: Array[PlanetInfo]) -> String:
	return ",".join(planets.map(func(p: PlanetInfo) -> String:
		return "%s:%d:%.3f:%.3f" % [p.id, p.size_px, p.orbit_radius, p.orbit_phase]))
