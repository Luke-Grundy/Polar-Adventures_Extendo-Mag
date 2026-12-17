extends SceneTree
## Writes the default celestial Type and ScaleLevel files (Planets team):
##   godot --headless --path . -s world/solar_system/celestial/tools/bake_celestial_data.gd
## data/types/*.tres and data/scale/*.tres. After the first bake, edit those files in the
## Inspector; re-running this OVERWRITES them with the defaults below (change both together).

const TYPES := "res://world/solar_system/celestial/data/types/"
const SCALE := "res://world/solar_system/celestial/data/scale/"
const AU_KM := 1.495978707e8
const LY_KM := 9.4607e12
const BIG := [&"galaxy", &"star_system", &"star", &"black_hole"]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(TYPES)
	DirAccess.make_dir_recursive_absolute(SCALE)
	var system := _scale_system()
	_save(system, SCALE + "system.tres")
	_save(_scale_galaxy(), SCALE + "galaxy.tres")
	system = load(SCALE + "system.tres")

	# leaves first, so parents can reference saved files
	var moon := MoonType.new()
	_base(moon, &"moon", "Moon", BodyType.Category.PHYSICAL, false, 20.0, 5300.0)
	moon.max_parent_fraction = 0.4
	moon.forbidden_child_types.assign(BIG + [&"planet", &"moon"])
	moon.visual = _visual(VisualSettings.DrawAs.DISC, Color(0.72, 0.72, 0.76), 1)
	moon.physical = _physical(Vector2(1.5, 3.5), Vector2(40, 250), 0.05)
	moon.orbital = _orbital(true, false)
	_save(moon, TYPES + "moon.tres")
	moon = load(TYPES + "moon.tres")

	var asteroid := AsteroidType.new()
	_base(asteroid, &"asteroid", "Asteroid", BodyType.Category.PHYSICAL, false, 1.0, 1000.0)
	asteroid.forbidden_child_types.assign(BIG + [&"planet"])
	asteroid.visual = _visual(VisualSettings.DrawAs.DISC, Color(0.55, 0.5, 0.45), 1)
	asteroid.physical = _physical(Vector2(1.2, 5.0), Vector2(100, 300), 0.0)
	asteroid.orbital = _orbital(true, true, OrbitalCapabilities.AxisUnit.PARENT_RADII, Vector2(3, 20), 10.0, 6.0)
	asteroid.orbital.eccentricity = Vector2(0.0, 0.25)
	asteroid.orbital.model = Orbit.Model.ELLIPTICAL
	_save(asteroid, TYPES + "asteroid.tres")
	asteroid = load(TYPES + "asteroid.tres")

	var planet := PlanetType.new()
	_base(planet, &"planet", "Planet", BodyType.Category.PHYSICAL, false, 300.0, 150000.0)
	planet.forbidden_child_types.assign(BIG + [&"planet"])
	planet.look_weights = SolarSystemGen.KIND_WEIGHTS.duplicate()
	planet.visual = _visual(VisualSettings.DrawAs.PIXEL_PLANET, Color(0.6, 0.7, 0.8), 3)
	planet.physical = _physical(Vector2(0.7, 5.5), Vector2(50, 700), 0.6)
	planet.behaviour = _behaviour(false, true, Vector2(8, 60))
	planet.orbital = _orbital(true, true, OrbitalCapabilities.AxisUnit.PARENT_RADII, Vector2(3, 60), 10.0, 8.0)
	planet.generation_rules.assign([_rule(moon, 1, 3, 0.7, 2000.0)])
	planet.generator = PlanetGenerator.new()
	_save(planet, TYPES + "planet.tres")
	planet = load(TYPES + "planet.tres")

	var star := StarType.new()
	_base(star, &"star", "Star", BodyType.Category.PHYSICAL, false, 1.2e5, 3.6e6)
	star.forbidden_child_types.assign([&"galaxy", &"star_system"])
	star.visual = _visual(VisualSettings.DrawAs.STAR, Color(1.0, 0.93, 0.7), 3)
	star.physical = _physical(Vector2(0.5, 1.5), Vector2(2800, 9500), 1.0)
	star.behaviour = _behaviour(true, false, Vector2(300, 900))
	star.orbital = _orbital(true, true)
	star.generator = StarGenerator.new()
	_save(star, TYPES + "star.tres")
	star = load(TYPES + "star.tres")

	var sys := StarSystemType.new()
	_base(sys, &"star_system", "Star system", BodyType.Category.ORGANIZATIONAL, true, 0.0, 0.0)
	sys.forbidden_child_types.assign([&"galaxy", &"star_system"])
	sys.visual = _visual(VisualSettings.DrawAs.MARKER, Color(0.9, 0.9, 0.6), 2)
	# 0.2..30 AU; 1 AU = 246 s keeps legacy pacing (24 s at the 46 px inner slot)
	sys.orbital = _orbital(true, true, OrbitalCapabilities.AxisUnit.KM, Vector2(0.2, 30.0) * AU_KM, AU_KM, 246.0)
	var companion := _rule(star, 1, 1, 0.3)
	companion.excludes_types.assign([&"black_hole"])
	sys.generation_rules.assign([_rule(star, 1, 1, 1.0), companion, _rule(planet, 2, 8, 1.0), _rule(asteroid, 1, 3, 0.4)])
	var ssg := StarSystemGenerator.new()
	ssg.star_type = star
	ssg.planet_type = planet
	ssg.system_scale = system
	sys.generator = ssg
	_save(sys, TYPES + "star_system.tres")
	sys = load(TYPES + "star_system.tres")

	# A galaxy's optional central black hole is its own type (no rules), and the root-able black
	# hole grows a galaxy: black_hole -> galaxy -> core_black_hole, so the files never loop.
	var core_hole := _black_hole(&"core_black_hole", "Central black hole", false)
	_save(core_hole, TYPES + "core_black_hole.tres")
	core_hole = load(TYPES + "core_black_hole.tres")

	var galaxy := GalaxyType.new()
	_base(galaxy, &"galaxy", "Galaxy", BodyType.Category.ORGANIZATIONAL, true, 0.0, 0.0)
	galaxy.forbidden_child_types.assign([&"planet", &"moon", &"star"])
	galaxy.visual = _visual(VisualSettings.DrawAs.MARKER, Color(0.7, 0.6, 1.0), 3)
	galaxy.orbital = _orbital(false, true)
	var core := _rule(core_hole, 1, 1, 0.6)
	core.exclusive_group = &"core"
	galaxy.generation_rules.assign([core, _rule(sys, 8, 24, 1.0)])
	galaxy.generator = GalaxyGenerator.new()
	_save(galaxy, TYPES + "galaxy.tres")

	var hole := _black_hole(&"black_hole", "Black hole", true)
	hole.generation_rules.assign([_rule(load(TYPES + "galaxy.tres"), 1, 1, 1.0)])
	_save(hole, TYPES + "black_hole.tres")
	print("Baked celestial data.")
	quit(0)


func _black_hole(id: StringName, name: String, root: bool) -> BlackHoleType:
	var hole := BlackHoleType.new()
	_base(hole, id, name, BodyType.Category.PHYSICAL, root, 5.9e6, 5.9e8)
	hole.visual = _visual(VisualSettings.DrawAs.BLACK_HOLE, Color(0.02, 0.0, 0.05), 3)
	hole.visual.secondary_color = Color(1.0, 0.6, 0.25)
	hole.orbital = _orbital(true, true)
	hole.generator = BlackHoleGenerator.new()
	return hole


func _scale_system() -> ScaleLevel:
	var l := ScaleLevel.new()
	l.level_id = &"system"
	l.distance_curve = ScaleCurve.make(AU_KM, 100.0, 0.5)
	l.satellite_curve = ScaleCurve.make(384400.0, 16.0, 0.5)
	l.size_curve = ScaleCurve.make(12742.0, 22.0, 0.35)
	l.type_size_curves = {"star": ScaleCurve.make(1392700.0, 48.0, 0.5),
		"black_hole": ScaleCurve.make(5.9e7, 24.0, 0.3)}
	l.min_units = 1.0
	return l


func _scale_galaxy() -> ScaleLevel:
	var l := ScaleLevel.new()
	l.level_id = &"galaxy"
	l.distance_curve = ScaleCurve.make(50000.0 * LY_KM, 140.0, 1.0)
	l.size_curve = ScaleCurve.make(1392700.0, 1.0, 0.1)
	l.min_units = 2.0
	return l


func _base(t: BodyType, id: StringName, name: String, cat: BodyType.Category, root: bool, dmin: float, dmax: float) -> void:
	t.type_id = id
	t.display_name = name
	t.category = cat
	t.can_be_root = root
	t.diameter_km_min = dmin
	t.diameter_km_max = dmax


func _visual(kind: VisualSettings.DrawAs, color: Color, min_px: int) -> VisualSettings:
	var v := VisualSettings.new()
	v.draw_as = kind
	v.color = color
	v.min_px = min_px
	return v


func _physical(density: Vector2, temp: Vector2, atmo: float) -> PhysicalProperties:
	var p := PhysicalProperties.new()
	p.density_g_cm3 = density
	p.surface_temp_k = temp
	p.atmosphere_chance = atmo
	return p


func _behaviour(light: bool, visitable: bool, spin_h: Vector2) -> BehaviourSettings:
	var b := BehaviourSettings.new()
	b.emits_light = light
	b.visitable = visitable
	b.rotation_period_h = spin_h
	return b


func _orbital(orbits: bool, orbited: bool, unit := OrbitalCapabilities.AxisUnit.KM,
		axis := Vector2(5.0e7, 6.0e8), ref_axis := 1.496e8, ref_period := 60.0) -> OrbitalCapabilities:
	var o := OrbitalCapabilities.new()
	o.can_orbit = orbits
	o.can_be_orbited = orbited
	o.child_axis_unit = unit
	o.child_axis = axis
	o.child_ref_axis = ref_axis
	o.child_ref_period_s = ref_period
	return o


func _rule(child: BodyType, lo: int, hi: int, chance: float, min_parent_km := 0.0, max_depth := -1) -> GenerationRule:
	var r := GenerationRule.new()
	r.child_type = child
	r.min_count = lo
	r.max_count = hi
	r.probability = chance
	r.min_parent_diameter_km = min_parent_km
	r.max_depth = max_depth
	return r


func _save(res: Resource, path: String) -> void:
	var err := ResourceSaver.save(res, path)
	if err != OK:
		push_error("could not save %s (%d)" % [path, err])
