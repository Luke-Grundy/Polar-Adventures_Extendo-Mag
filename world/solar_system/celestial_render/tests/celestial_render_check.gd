class_name CelestialRenderCheck
extends RefCounted
## The 3D celestial renderer's checks (Planets team, #165), mapped to the proposal's
## acceptance list. run(root) returns failure messages (empty = pass); tests/run_checks.gd calls
## it. Standalone: godot --headless --path . -s world/solar_system/celestial_render/tests/celestial_render_check_main.gd
##   RENDER-01/15 one tree, two renderers   RENDER-02/13 Body data never changes
##   RENDER-04 pixel-exact billboards         RENDER-05 flat / inclined layouts
##   RENDER-06 new handler, no core change    RENDER-08 static vs simulation
##   RENDER-12 hand-built tree, no generator  + apparent scale = the wall screen's numbers,
##   compressed keeps orbit order and moons outside their planet, orbit paths are cached.

const SEEDS := [1405, 42, 20261219]
const VIEW := "res://world/solar_system/celestial_render/presentation/celestial_system_view.tscn"

static var _fail: PackedStringArray


static func run(root: Node) -> PackedStringArray:
	_fail = PackedStringArray()
	var terra: PlanetInfo = null
	var registry := root.get_node_or_null("DataRegistry")
	if registry:
		for p in registry.planets:
			if p.is_landable() and terra == null:
				terra = p
	for s in SEEDS:
		var system := CelestialBridge.home_system(s, terra)
		_check(system != null, "home system for seed %d" % s)
		if system == null:
			continue
		var before := _snapshot(system)
		_apparent_matches_wall_screen(system)
		_layouts(system)
		_compressed(system)
		_renderer(root, system, s)
		_check(_snapshot(system) == before, "seed %d: Body data unchanged after rendering" % s)
	_manual_tree(root)
	return _fail


# --- spatial -------------------------------------------------------------------------------------

static func _apparent_matches_wall_screen(system: Body) -> void:
	var ctx := RenderContext.new()
	var space := RenderSpace.new(ctx)
	var sm := CelestialBridge.scale_manager()
	var mine := space.positions(system, 12.5)
	var theirs := sm.display_positions(system, 12.5)
	for planet in system.children:
		_check(mine[planet.id].is_equal_approx(theirs[planet.id]), "apparent position of %s = ScaleManager" % planet.id)
		_check(is_equal_approx(space.diameter(planet), sm.display_diameter(planet)), "apparent size of %s = ScaleManager" % planet.id)
		if planet.planet_info:
			_check(absf(space.diameter(planet) - planet.planet_info.size_px) < 0.51, "apparent size of %s = wall screen px" % planet.id)


static func _layouts(system: Body) -> void:
	var ctx := RenderContext.new()
	var space := RenderSpace.new(ctx)
	ctx.layout = RenderContext.Layout.INCLINED
	var tilted := space.positions(system, 7.0)
	ctx.layout = RenderContext.Layout.FLAT
	var flat := space.positions(system, 7.0)
	var any_tilt := false
	for planet in system.children:
		for moon in planet.children:
			var off_t: Vector3 = tilted[moon.id] - tilted[planet.id]
			var off_f: Vector3 = flat[moon.id] - flat[planet.id]
			_check(absf(off_f.y) < 0.0001, "flat layout puts %s in its planet's plane" % moon.id)
			_check(absf(off_t.length() - off_f.length()) < 0.001, "flat layout keeps %s's distance" % moon.id)
			if absf(off_t.y) > 0.0001:
				any_tilt = true
			if moon.orbit.inclination_deg == 0.0:
				continue
			# the orbit path folds the same way
			var pts := space.orbit_points(moon, planet, 1, 16)
			for p in pts:
				_check(absf(p.y) < 0.0001, "flat orbit path of %s lies flat" % moon.id)
				break
	var has_moons := false
	for planet in system.children:
		has_moons = has_moons or not planet.children.is_empty()
	if has_moons:
		_check(any_tilt, "inclined layout keeps the moons' real tilts")


static func _compressed(system: Body) -> void:
	var ctx := RenderContext.new()
	ctx.scale_mode = RenderContext.ScaleMode.COMPRESSED
	var space := RenderSpace.new(ctx)
	var spots := space.positions(system, 3.0)
	var last_km := -1.0
	var last_units := -1.0
	for planet in system.children:
		if planet.orbit == null or planet.orbit.semi_major_axis_km <= 0.0:
			continue
		var units: float = spots[planet.id].length()
		if planet.orbit.semi_major_axis_km > last_km:
			_check(units > last_units, "compressed keeps orbit order (%s)" % planet.id)
		last_km = planet.orbit.semi_major_axis_km
		last_units = units
		var r := space.diameter(planet) * 0.5
		for moon in planet.children:
			var gap: float = (spots[moon.id] - spots[planet.id]).length()
			_check(gap > r + space.diameter(moon) * 0.5, "compressed puts %s outside its planet" % moon.id)


# --- renderer ------------------------------------------------------------------------------------

static func _renderer(root: Node, system: Body, s: int) -> void:
	var a: CelestialSystemView = (load(VIEW) as PackedScene).instantiate()
	var b: CelestialSystemView = (load(VIEW) as PackedScene).instantiate()
	root.add_child(a)
	root.add_child(b)
	var ctx := RenderContext.new()
	ctx.simulation = RenderContext.Simulation.STATIC_PRESENTATION
	ctx.presentation_time = 30.0
	a.show_system(system, s, ctx)
	b.show_system(system, s, ctx.duplicate())
	var ra := a.renderer
	var rb := b.renderer
	# RENDER-01/15: the same tree on two screens, same spots, nothing generated twice
	_check(ra.root_body == rb.root_body, "two screens share one Body tree")
	var pa := ra.space.positions(ra.scope, ra.time)
	var pb := rb.space.positions(rb.scope, rb.time)
	_check(pa.keys() == pb.keys(), "two screens place the same bodies")
	for k in pa:
		_check(pa[k].is_equal_approx(pb[k]), "two screens agree on %s" % k)
	# handlers: star, planets, moons
	var kinds := {}
	for body in ra.drawn_bodies():
		kinds[ra.instance_for(body).handler.handler_name] = true
	_check(kinds.has("Star") and kinds.has("Planet"), "star and planet handlers used (%s)" % str(kinds.keys()))
	# RENDER-04: one texel = one screen pixel, true size in whole pixels
	ra.update_frame()
	var vp_h := float(ra.get_viewport().get_visible_rect().size.y)
	var cam := a.camera
	var checked := 0
	for body in ra.drawn_bodies():
		var inst := ra.instance_for(body)
		if not inst.visible:
			continue
		var ppu := CelestialRenderer._px_per_unit(cam, inst.depth, vp_h)
		_check(absf(inst.sprite.pixel_size * ppu - 1.0) < 0.001, "%s: one texel per screen pixel" % body.id)
		var want := maxi(ctx.min_body_px, roundi(ra.space.diameter(body) * ppu))
		_check(inst.diameter_px == want, "%s drawn at its true size (%d px, want %d)" % [body.id, inst.diameter_px, want])
		_check(inst.canvas.size.x == inst.canvas_px and (inst.canvas_px - inst.diameter_px) % 2 == 0, "%s canvas fits and is centred" % body.id)
		checked += 1
	_check(checked >= 3, "at least 3 bodies on screen (%d)" % checked)
	# RENDER-08: static holds, simulation moves
	var t0 := ra.time
	ra._process(1.0)
	_check(ra.time == t0, "static presentation holds the time")
	ctx.simulation = RenderContext.Simulation.INTERACTIVE_SIMULATION
	ra.apply_context()
	ra._process(1.0)
	_check(ra.time > t0, "simulation advances the time")
	# orbit paths are cached: same context = no rebuild; a new style rebuilds each once
	var orbits := ra.get_node("SystemPivot/Orbits") as OrbitPathRenderer
	var built := orbits.builds
	ra.apply_context()
	_check(orbits.builds == built, "orbit paths reused when nothing changed")
	ctx.orbit_style = RenderContext.OrbitStyle.SOLID
	ra.apply_context()
	_check(orbits.builds > built, "orbit paths rebuilt for a new style")
	built = orbits.builds
	ra._process(1.0)
	_check(orbits.builds == built, "moving bodies do not rebuild their paths")
	a.free()
	b.free()


## RENDER-06 + RENDER-12: a tree made by hand (no generator), and a brand-new kind of Body
## drawn by a handler registered from outside.
static func _manual_tree(root: Node) -> void:
	var star_t: BodyType = load("res://world/solar_system/celestial/data/types/star.tres")
	var planet_t: BodyType = load("res://world/solar_system/celestial/data/types/planet.tres")
	var sys := Body.new()
	sys.id = &"hand"
	var star := Body.new()
	star.id = &"hand/star"
	star.type = star_t
	star.diameter_km = 1_000_000.0
	sys.add_child_body(star)
	var rock := Body.new()
	rock.id = &"hand/rock"
	rock.type = planet_t
	rock.diameter_km = 5000.0
	rock.orbit = Orbit.new()
	rock.orbit.semi_major_axis_km = 1.5e8
	rock.orbit.period_s = 50.0
	sys.add_child_body(rock)
	var odd_type := AsteroidType.new()   # any concrete type; the id is what is new
	odd_type.type_id = &"comet_test"
	var comet := Body.new()
	comet.id = &"hand/comet"
	comet.type = odd_type
	comet.diameter_km = 20.0
	comet.orbit = Orbit.new()
	comet.orbit.semi_major_axis_km = 3e8
	comet.orbit.period_s = 90.0
	sys.add_child_body(comet)
	var view: CelestialSystemView = (load(VIEW) as PackedScene).instantiate()
	root.add_child(view)
	var comet_handler := _CometHandler.new()
	view.renderer.registry.register(comet_handler)
	view.show_system(sys, 7)
	var r := view.renderer
	_check(r.drawn_bodies().size() == 3, "hand-built tree draws all 3 bodies (%d)" % r.drawn_bodies().size())
	_check(r.instance_for(comet) != null and r.instance_for(comet).handler == comet_handler, "registered handler draws the new kind")
	_check(r.instance_for(star) != null and r.instance_for(star).handler is StarVisualHandler, "star handler picked for the hand-built star")
	_check(r.instance_for(rock) != null and r.instance_for(rock).handler is MarkerVisualHandler, "planet without wall-screen data falls back to a marker")
	view.free()


class _CometHandler extends BodyVisualHandler:
	func _init() -> void:
		handler_name = "CometTest"

	func can_handle(body: Body) -> bool:
		return body.type != null and body.type.type_id == &"comet_test"


static func _snapshot(system: Body) -> String:
	var parts := PackedStringArray()
	system.walk(func(b: Body, _d: int) -> void:
		var o := b.orbit
		parts.append("%s|%s|%f|%s|%s" % [b.id, b.type.resource_path if b.type else "", b.diameter_km,
				var_to_str([o.model, o.semi_major_axis_km, o.eccentricity, o.inclination_deg, o.ascending_node_deg,
						o.periapsis_deg, o.period_s, o.phase, o.around]) if o else "-",
				var_to_str(b.properties.keys()) + str(b.children.size())]))
	return "\n".join(parts)


static func _check(ok: bool, what: String) -> void:
	if not ok:
		_fail.append(what)
