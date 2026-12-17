class_name CelestialCheck
extends RefCounted
## The celestial test plan as code (Planets team). run() returns failure messages (empty = pass).
## Covers: body categories, shared Types left untouched, recursive trees, root eligibility,
## child compatibility, generation limits, seed reproducibility, galaxies with and without a
## black hole, binary orbital groups, runtime positions, relative scaling, rendering every
## category, save/load, and the bridge giving the wall screen exactly SolarSystemGen's planets.

const TYPES := "res://world/solar_system/celestial/data/types/"
const SEEDS := [1, 42, 777, 20261217, -5]

static var _fail: PackedStringArray


static func run() -> PackedStringArray:
	_fail = PackedStringArray()
	var t := {}
	for n in ["star_system", "star", "planet", "moon", "asteroid", "galaxy", "black_hole", "core_black_hole"]:
		t[n] = load(TYPES + n + ".tres")
		_check(t[n] is BodyType, "type file %s loads" % n)
	if not _fail.is_empty():
		return _fail
	var snapshot := {}
	for n in t:
		snapshot[n] = var_to_str(_props(t[n]))
	_categories(t)
	_roots_and_compat(t)
	_limits(t)
	_seeds(t)
	_galaxies(t)
	_binary(t)
	_positions(t)
	_scaling(t)
	_bridge()
	_rendering(t)
	_save_load(t)
	# nothing above may have written to a shared Type
	for n in t:
		_check(var_to_str(_props(t[n])) == snapshot[n], "type %s unchanged after generating" % n)
	return _fail


static func _check(ok: bool, what: String) -> void:
	if not ok:
		_fail.append(what)


## Stored properties of a type, nested feature blocks included (for the unchanged check).
static func _props(r: Resource) -> Dictionary:
	var d := {}
	for p in r.get_property_list():
		if p.usage & PROPERTY_USAGE_STORAGE and p.name != "script" and p.name != "resource_path":
			var v = r.get(p.name)
			d[p.name] = _props(v) if v is Resource and not (v is BodyType) else (String(v.type_id) if v is BodyType else v)
	return d


static func _categories(t: Dictionary) -> void:
	var gen := BodyGenerator.new()
	var sys := gen.generate_root(t.star_system, 3)
	_check(sys != null and gen.last_problems.is_empty(), "plain star system valid: %s" % gen.last_problems)
	_check(not sys.is_physical() and sys.diameter_km == 0.0 and sys.orbit == null, "star system is organizational, no size, no orbit")
	var stars := sys.children_of_type(&"star")
	var planets := sys.children_of_type(&"planet")
	_check(stars.size() >= 1 and planets.size() >= 2, "system has stars and planets")
	_check(stars[0].is_physical() and stars[0].properties.has("spectral_class"), "star rolled a spectral class")
	for p in planets:
		_check(p.has_diameter() and p.orbit != null and p.properties.has("look"), "planet %s has size, orbit and look" % p.id)
		_check(p.type == t.planet, "planets share the one planet type resource")
	_check(planets.size() < 2 or planets[0].orbit != planets[1].orbit, "each planet owns its own Orbit")
	_check(planets.size() < 2 or planets[0].overrides != planets[1].overrides or not is_same(planets[0].overrides, planets[1].overrides), "each body owns its own overrides dictionary")
	# overrides win over Type defaults, only on that body
	if planets.size() >= 2:
		planets[0].overrides["visual.color"] = Color.RED
		_check(planets[0].get_setting("visual.color") == Color.RED, "override changes that body")
		_check(planets[1].get_setting("visual.color") == t.planet.visual.color, "override leaves siblings on the Type default")
		planets[0].overrides.clear()
	# moons: recursion below planets, always smaller than their planet
	var moons := 0
	for s in SEEDS:
		var tree := gen.generate_root(t.star_system, s)
		for p in tree.children_of_type(&"planet"):
			for m in p.children_of_type(&"moon"):
				moons += 1
				_check(m.diameter_km <= p.diameter_km * 0.4 + 0.01, "moon %s smaller than its planet" % m.id)
				_check(m.orbit and m.orbit.semi_major_axis_km > p.diameter_km * 0.5, "moon %s orbits outside its planet" % m.id)
	_check(moons > 0, "some planets grew moons (%d)" % moons)


static func _roots_and_compat(t: Dictionary) -> void:
	var gen := BodyGenerator.new()
	_check(gen.generate_root(t.planet, 1) == null, "a planet may not be a root")
	_check(gen.generate_root(t.moon, 1) == null, "a moon may not be a root")
	for n in ["star_system", "galaxy", "black_hole"]:
		_check(gen.generate_root(t[n], 1, 3, 8, 60) != null, "%s may be a root" % n)
	_check(t.star.allows_child(t.planet), "anything goes by default (star may hold a planet)")
	_check(not t.planet.allows_child(t.star), "planet may not hold a star")
	_check(not t.moon.allows_child(t.planet), "moon may not hold a planet")
	# validator catches a hand-built bad tree
	var bad := Body.new()
	bad.id = &"bad"
	bad.type = t.planet
	bad.diameter_km = 10000.0
	var star := Body.new()
	star.id = &"oops"
	star.type = t.star
	star.diameter_km = 1.0e6
	bad.children.append(star)
	var problems := BodyValidator.validate(bad, true)
	_check(problems.size() >= 2, "validator flags bad root and bad child: %s" % problems)


static func _limits(t: Dictionary) -> void:
	var gen := BodyGenerator.new()
	var g := gen.generate_root(t.galaxy, 9, 6, 32, 50)
	_check(g.count() <= 50, "total budget holds (%d)" % g.count())
	_check(gen.last_notes.size() > 0, "limits left a note when they cut")
	var deep := gen.generate_root(t.galaxy, 9, 1, 32, 4000)
	var max_d := [0]
	deep.walk(func(_b: Body, d: int) -> void: max_d[0] = maxi(max_d[0], d))
	_check(max_d[0] <= 1, "depth limit holds")
	var narrow := gen.generate_root(t.galaxy, 9, 6, 3, 4000)
	var widest := [0]
	narrow.walk(func(b: Body, _d: int) -> void: widest[0] = maxi(widest[0], b.children.size()))
	_check(widest[0] <= 3, "children-per-body limit holds")
	# black hole -> galaxy -> (core) black hole: stops, never loops
	var hole := gen.generate_root(t.black_hole, 4, 8, 32, 300)
	_check(hole != null and hole.children_of_type(&"galaxy").size() == 1, "root black hole grows a galaxy")
	_check(hole.count() <= 300, "black hole tree stays inside the budget")


static func _seeds(t: Dictionary) -> void:
	var gen := BodyGenerator.new()
	var seen := {}
	for s in SEEDS:
		var a := _fingerprint(gen.generate_root(t.galaxy, s, 6, 32, 600))
		var b := _fingerprint(gen.generate_root(t.galaxy, s, 6, 32, 600))
		_check(a == b, "seed %d gives the same galaxy twice" % s)
		seen[a] = true
	_check(seen.size() == SEEDS.size(), "different seeds give different galaxies")


static func _fingerprint(root: Body) -> String:
	var parts := PackedStringArray()
	root.walk(func(b: Body, d: int) -> void:
		parts.append("%d|%s|%s|%.3f|%s" % [d, b.id, b.display_name, b.diameter_km,
			"%.3f,%.4f" % [b.orbit.semi_major_axis_km, b.orbit.phase] if b.orbit else "-"]))
	return "\n".join(parts)


static func _galaxies(t: Dictionary) -> void:
	var gen := BodyGenerator.new()
	var with_hole := 0
	var without := 0
	for s in range(1, 40):
		var g := gen.generate_root(t.galaxy, s, 3, 32, 400)
		_check(gen.last_problems.is_empty(), "galaxy %d valid: %s" % [s, gen.last_problems])
		if g.children_of_type(&"core_black_hole").is_empty():
			without += 1
		else:
			with_hole += 1
		_check(g.children_of_type(&"star_system").size() >= 8, "galaxy %d has star systems" % s)
	_check(without > 0, "galaxies form without a black hole (%d)" % without)
	_check(with_hole > 0, "galaxies can have a central black hole (%d)" % with_hole)


static func _binary(t: Dictionary) -> void:
	var gen := BodyGenerator.new()
	var found := 0
	for s in range(1, 80):
		var sys := gen.generate_root(t.star_system, s)
		if sys.children_of_type(&"star").size() < 2:
			_check(sys.orbital_groups.is_empty(), "single-star system has no orbital group")
			continue
		found += 1
		_check(gen.last_problems.is_empty(), "binary system %d valid: %s" % [s, gen.last_problems])
		var g := sys.find_group(StarSystemGenerator.GROUP_ID)
		_check(g != null and g.member_ids.size() == 2, "binary makes one group with both stars")
		var calc := PositionCalculator.new()
		for time: float in [0.0, 13.0, 101.0]:
			var pos := calc.positions(sys, time)
			var a: Vector3 = pos[g.member_ids[0]]
			var b: Vector3 = pos[g.member_ids[1]]
			var m := [sys.find(g.member_ids[0]).diameter_km, sys.find(g.member_ids[1]).diameter_km]
			var centre: Vector3 = (a * m[0] + b * m[1]) / (m[0] + m[1])
			_check(centre.length() < a.distance_to(b) * 0.01, "stars balance round the barycentre (t=%s)" % time)
		for p in sys.children_of_type(&"planet"):
			_check(p.orbit.around == g.id, "planet circles the binary, not one star")
		_check(sys.find_parent_of(g.member_ids[0]) == sys, "stars stay plain children of their system")
		if found >= 4:
			break
	_check(found > 0, "some systems roll a binary")


static func _positions(t: Dictionary) -> void:
	var o := Orbit.new()
	o.semi_major_axis_km = 100.0
	o.period_s = 40.0
	o.phase = 0.3
	for time: float in [0.0, 10.0, 33.3]:
		var a: float = 0.3 + time * TAU / 40.0
		_check(PositionCalculator.local_offset(o, time).distance_to(Vector3(cos(a), 0, sin(a)) * 100.0) < 1e-6, "circular orbit matches OrbitView maths at t=%s" % time)
	o.model = Orbit.Model.ELLIPTICAL
	o.eccentricity = 0.5
	o.phase = 0.0
	_check(absf(PositionCalculator.local_offset(o, 0.0).length() - 50.0) < 1e-6, "ellipse starts at periapsis a(1-e)")
	_check(absf(PositionCalculator.local_offset(o, 20.0).length() - 150.0) < 1e-4, "ellipse half a lap later at apoapsis a(1+e)")
	o.model = Orbit.Model.FIXED
	_check(PositionCalculator.local_offset(o, 0.0) == PositionCalculator.local_offset(o, 99.0), "FIXED orbit never moves")
	# moons ride along with their planet
	var gen := BodyGenerator.new()
	var sys := gen.generate_root(t.star_system, 42)
	var calc := PositionCalculator.new()
	for p in sys.children_of_type(&"planet"):
		for m in p.children:
			var pos := calc.positions(sys, 7.0)
			var off: Vector3 = pos[m.id] - pos[p.id]
			_check(absf(off.length() - m.orbit.semi_major_axis_km) < m.orbit.semi_major_axis_km * 0.6, "moon %s placed round its planet" % m.id)
	var first := calc.positions(sys, 5.0)
	_check(is_same(first, calc.positions(sys, 5.0)), "same time reuses the cached positions")


static func _scaling(t: Dictionary) -> void:
	var sm := CelestialBridge.scale_manager(&"system")
	var terra := Body.new()
	terra.id = &"t"
	terra.type = t.planet
	terra.diameter_km = 12742.0
	_check(absf(sm.display_diameter(terra) - 22.0) < 1e-3, "system level: Terra is 22 units")
	var giant := Body.new()
	giant.id = &"g"
	giant.type = t.planet
	giant.diameter_km = 139820.0
	var r := sm.display_diameter(giant) / sm.display_diameter(terra)
	_check(r > 1.5 and r < 11.0, "big planets bigger but squeezed (%.2fx, real 11x)" % r)
	var before := giant.diameter_km
	_check(sm.set_level(&"galaxy"), "switch to galaxy level")
	_check(sm.display_diameter(terra) != 22.0, "galaxy level uses its own scale")
	_check(giant.diameter_km == before, "changing level never edits Body data")
	_check(not sm.set_level(&"nope"), "unknown level refused")
	sm.set_level(&"system")
	# moons squeezed round their planet, not lost inside it
	var gen := BodyGenerator.new()
	var sys := gen.generate_root(t.star_system, 42)
	var spots := sm.display_positions(sys, 0.0)
	for p in sys.children_of_type(&"planet"):
		for m in p.children:
			var gap: float = (spots[m.id] - spots[p.id]).length()
			_check(gap > 0.0, "moon %s has its own spot on screen" % m.id)


static func _bridge() -> void:
	var terra: PlanetInfo = load("res://world/planets/terra/planet.tres")
	var sm := CelestialBridge.scale_manager(&"system")
	for s in SEEDS:
		var old := SolarSystemGen.planets_for(s, terra)
		var sys := CelestialBridge.home_system(s, terra)
		var now := CelestialBridge.planet_infos(sys)
		_check(sys.properties.get("home", false), "home flag set")
		_check(now.size() == old.size(), "seed %d: bridge keeps the planet count" % s)
		for i in mini(now.size(), old.size()):
			var a: PlanetInfo = old[i]
			var b: PlanetInfo = now[i]
			_check(a.id == b.id and a.size_px == b.size_px and is_equal_approx(a.orbit_radius, b.orbit_radius)
					and is_equal_approx(a.orbit_phase, b.orbit_phase) and a.look == b.look,
					"seed %d: planet %d is the same as SolarSystemGen's" % [s, i])
		var spots := sm.display_positions(sys, 3.0)
		for p in sys.children_of_type(&"planet"):
			var info := p.planet_info
			_check(absf(sm.display_diameter(p) - info.size_px) < 0.01, "seed %d: %s km maps back to %d px" % [s, p.id, info.size_px])
			var ang := info.orbit_phase + 3.0 * TAU / info.orbit_period_s
			var want := Vector3(cos(ang), 0, sin(ang)) * info.orbit_radius
			_check((spots[p.id] as Vector3).distance_to(want) < 0.01, "seed %d: %s positions match OrbitView's" % [s, p.id])
		_check(sys.find(&"terra") != null and sys.find(&"terra").planet_info.is_landable(), "Terra is in the home system with its regions")
		_check(terra.orbit_radius == (load("res://world/planets/terra/planet.tres") as PlanetInfo).orbit_radius, "authored Terra .tres untouched")


static func _rendering(t: Dictionary) -> void:
	var gen := BodyGenerator.new()
	for root in [gen.generate_root(t.star_system, 5), gen.generate_root(t.galaxy, 5, 3, 32, 300)]:
		var r := BodyRenderer.new()
		r.level = &"galaxy" if root.type is GalaxyType else &"system"
		r.show_body(root)
		_check(r.visual_count() == root.count(), "renderer made one visual per body of %s (%d/%d)" % [root.type.type_id, r.visual_count(), root.count()])
		r.update_visuals(2.0)
		for c in root.children:
			_check(r.visual_for(c.id) != null, "visual for %s" % c.id)
		var kinds := {}
		for v in r.visuals():
			kinds[v.draw_as] = true
		_check(kinds.size() >= 2, "%s draws several kinds of body" % root.type.type_id)
		r.free()


static func _save_load(t: Dictionary) -> void:
	var gen := BodyGenerator.new()
	var sys := gen.generate_root(t.star_system, 77)
	var path := "user://celestial_check.tres"
	_check(ResourceSaver.save(sys, path) == OK, "save a generated system")
	var back: Body = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	_check(back != null and _fingerprint(back) == _fingerprint(sys), "loaded system matches what was saved")
	_check(back != null and back.children[0].type == t.star or back.children[0].type.resource_path == t.star.resource_path, "loaded bodies point at the shared type files")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
