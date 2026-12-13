extends SceneTree
## Writes the starting solar system's planets (one Earth-like, four Pixel Planets-style kinds).
##   godot --headless -s tools/build_solar_system.gd
## Terra's planet.tres is updated in place so its regions stay linked. Tweak values in the editor
## afterwards; re-running this overwrites them.

const PLANETS := [
	# id, name, look, orbit radius, period, phase, size, palette, glow, atmosphere, ring, note
	["cinder", "Cinder", PlanetInfo.Look.LAVA, 46.0, 24.0, 0.4, 14,
		["2a1a1f", "4a2b2b", "6e3b2f", "8f5a3c"], Color("ffb03b"), Color(1, 0.5, 0.2, 0.0), false,
		"Molten surface. Surface temperature well past rover limits. No signal."],
	["terra", "Terra", PlanetInfo.Look.EARTH_LIKE, 80.0, 40.0, 2.2, 22,
		[], Color.WHITE, Color(0.45, 0.7, 1.0, 0.65), false,
		"Earth-like. Ice-age conditions at the poles. Distress beacon detected near the north pole."],
	["rime", "Rime", PlanetInfo.Look.ICE, 112.0, 62.0, 4.0, 18,
		["5f7fa8", "9fbfdb", "d4e6f2", "f4fbff"], Color.WHITE, Color(0.8, 0.9, 1.0, 0.5), false,
		"Frozen ocean world. Ice sheets kilometres thick. No signal."],
	["vesta_major", "Vesta Major", PlanetInfo.Look.GAS_GIANT, 150.0, 90.0, 5.4, 40,
		["7a4b3a", "b07a52", "d9b07c", "f2dcb0"], Color("c8553d"), Color(1, 0.8, 0.6, 0.0), true,
		"Gas giant with rings. No solid surface to land on. No signal."],
	["dust", "Dust", PlanetInfo.Look.BARREN, 182.0, 120.0, 1.1, 12,
		["3b3640", "5c5560", "847b82", "b5aca8"], Color.WHITE, Color(0, 0, 0, 0), false,
		"Airless rock, heavily cratered. No signal."],
]


func _init() -> void:
	for p in PLANETS:
		var path := "res://world/planets/%s/planet.tres" % p[0]
		var planet: PlanetInfo = load(path) if ResourceLoader.exists(path) else PlanetInfo.new()
		planet.id = p[0]
		planet.display_name = p[1]
		planet.look = p[2]
		planet.orbit_radius = p[3]
		planet.orbit_period_s = p[4]
		planet.orbit_phase = p[5]
		planet.size_px = p[6]
		var palette := PackedColorArray()
		for hex in p[7]:
			palette.append(Color(hex))
		planet.palette = palette
		planet.glow_color = p[8]
		planet.atmosphere_color = p[9]
		planet.has_ring = p[10]
		planet.scan_note = p[11]
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var err := ResourceSaver.save(planet, path)
		if err != OK:
			push_error("Could not save " + path)
	print("Wrote %d planets." % PLANETS.size())
	quit()
