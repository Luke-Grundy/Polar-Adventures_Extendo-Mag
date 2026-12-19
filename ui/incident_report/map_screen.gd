class_name MapScreen
extends Node2D
## What the control-room wall screen shows while the incident report is filled in.
## It narrows down where the crew lands in five steps:
##   SYSTEM (star and planets) -> ORBIT (locked onto Terra's orbit, star behind) -> PLANET (Terra, turned to the beacon) -> REGION (north pole,
##   square grid, every region of the planet outlined: pick one) -> SITE (that region, pick a landing site).
## SYSTEM, ORBIT and PLANET are one renderer (OrbitView): the SYSTEM stage holds its space
## camera at the overview, REFINE flies that same camera down to the orbit lock, and REFINE again
## flies on at the planet while the star, the other planets and the lines fade away, leaving
## the same planet globe as the PLANET stage (Luke, Dec 15: no cut to a second planet). There
## the planet keeps turning at its own speed, a sideways mouse drag spins it faster, slower or
## backwards, and the rocket's flight path rides on the crash site as it turns (it may go round
## the back). Clicking any other planet on the SYSTEM stage flies to that planet's orbit to look
## at it; only the beacon planet goes on to the PLANET stage.
## Lives inside a SubViewport: 400x300 by default, the full 640x480 window in the incident
## report (Luke, Dec 19). Space stages fill `screen_size`; the REGION and SITE maps keep their
## 1:1 400x300 frame and sit in the middle (map_offset()). Talks to the report through signals only.
## Saved in map_screen.tscn: Content (planets and maps, rebuilt per stage) and Labels (drawn
## markers and text). Screen effects (map grid) are not an overlay:
## they live in the wall screen's material (hologram_texture.gdshader), set through
## [member screen_material].

signal stage_changed(stage: Stage)
signal status(text: String)
signal site_selected(site: Landmark)
## The player picked another region on the REGION stage (its trail map is already rebuilt).
signal region_selected(region: RegionInfo)

enum Stage { SYSTEM, ORBIT, PLANET, REGION, SITE }

## The maps' own frame (REGION and SITE are drawn 1:1 for it). The screen can be bigger.
const SIZE := Vector2(400, 300)
const AMBER := Color("f2d16b")
const LIGHT := Color(0.921569, 0.882353, 0.823529)
const POLAR_SCALE := 288.0 / PolarTerrain.IMAGE_SIZE
const POLAR_ORIGIN := Vector2(56, 6)
const SITE_SCALE := 0.625  # trail map 640x400 -> 400x250
const SITE_ORIGIN := Vector2(0, 25)

# --- tuning (edit in the Inspector on the MapScreen node) ---------------------------------------

@export_group("Screen")
## Size of the screen in px (its SubViewport). Space stages fill it; the maps stay 1:1 in the
## middle. The incident report sets it when it switches between full screen and report view.
@export var screen_size := SIZE:
	set = set_screen_size

@export_group("Look")
## Faint backing so the hologram reads as a surface; the room shows through (map stages).
@export var backing_color := Color(0.02, 0.06, 0.12, 0.35)
## Solid backing for the space stages (system, orbit, planet), so the room does not show
## through behind the planets.
@export var space_backing_color := Color(0.012, 0.018, 0.035, 1.0)
## Space stages draw the Starfield node (stars planted in space, seeded presets; pick one in
## Settings > Visuals > Stars). Off = the old flat dots below.
@export var use_starfield := true
## Old flat star dots (only when use_starfield is off).
@export var star_color := Color(1, 1, 1, 0.5)
@export var star_count := 90
@export var star_seed := 1405
## Vertical squash of the orbit ellipses (1 = circles).
@export_range(0.1, 1.0) var orbit_squash := 0.42
## The star's true diameter in system units: it draws this many px on the system view, and the
## orbit camera sizes it from its distance like everything else. Planets are 10-42.
@export var star_diameter := 48
## Tint on the terrain map at the site stage, so the icons on top stay readable.
@export var site_terrain_tint := Color(0.5, 0.5, 0.55)

@export_group("Text")
## Pixel fonts for the wall screen (Luke, Dec 13): headings and important labels in
## heading_font, everything else in screen_font. Use fonts imported with anti-aliasing off, at
## their native pixel size (or whole multiples), so each glyph pixel is one screen pixel.
## In assets/fonts/: PressStart2P-Regular.ttf (8), Silkscreen-Regular.ttf (8),
## Micro5-Regular.ttf (11, tiny caps that fit the most text).
@export var heading_font: Font = preload("res://assets/fonts/PressStart2P-Regular.ttf")
@export var heading_font_size := 8
@export var screen_font: Font = preload("res://assets/fonts/Silkscreen-Regular.ttf")
@export var screen_font_size := 8

@export_group("Grid overlay")
@export var space_grid_cell := 25.0
@export_range(0.0, 1.0) var space_grid_opacity := 0.0
@export_range(0.0, 1.0) var map_grid_opacity := 0.6

@export_group("Transitions")
## No static bursts between stages (Luke, Dec 13): stages change by camera flights and fades.
## Seconds the space camera takes to fly from the system view to the orbit lock, and from the
## lock to the planet. Pixels never scale: every body is redrawn at the size its camera
## distance gives (see OrbitView).
@export var orbit_fly_in_seconds := 2.4
@export var planet_approach_seconds := 1.6
## The planet's size (px) on the PLANET stage; the orbit camera flies in until Terra is this big.
@export var planet_diameter := 210
## PLANET -> REGION: how much bigger the globe gets as the camera closes in on the pole.
@export var pole_close_in := 1.8
## Length (s) of the PLANET -> REGION close-in; the map stages fade over half of it.
@export var refine_seconds := 0.6
## Seconds the lon/lat grid takes to fade in once the PLANET stage is reached.
@export var grid_fade_seconds := 0.8
## Seconds to fly back out (PLANET -> ORBIT and ORBIT -> SYSTEM on BACK).
@export var back_fly_seconds := 1.4
## A press that moves less than this (px) before release is a click (REFINE on the PLANET
## stage); more is a drag that spins the planet.
@export var drag_click_slop := 3.0

# --- state --------------------------------------------------------------------------------------

var stage: Stage = Stage.SYSTEM
var planet: PlanetInfo        # the landable planet with the beacon
## The region the crew will land in: the planet's first (the beacon's) until the player picks
## another on the REGION stage.
var region: RegionInfo
var selected_site: Landmark
## The generated map for this report, built from WorldSeed's "trail_map" stream.
var trail_map: TrailMap
var map_seed: int = 0
## Seed for which planets are in the system (SolarSystemGen). Same seed, same system.
var system_seed: int = 0
## The planets in this system, inner to outer (generated from system_seed).
var system_planets: Array[PlanetInfo] = []
## The whole home star system as Body data (star, planets, moons). See world/solar_system/celestial/.
var system_body: Body
var _orbit_view: OrbitView     # SYSTEM, ORBIT and PLANET stages (one space camera)
## The planet the ORBIT stage is looking at: the beacon planet, or any other one picked on
## the SYSTEM stage (those can be viewed but not landed on).
var focus: PlanetInfo
var _stars := PackedVector2Array()
var _time := 0.0
var _hover: PlanetInfo
var _hover_region: RegionInfo
var _busy := false
var _grid_tween: Tween
var _pressing := false         # left button held on the PLANET stage
var _turning := false          # right button held on the PLANET stage (3D view turn)
var _press_moved := 0.0

# --- nodes (saved in map_screen.tscn; built in code only without the scene) --------------------

var _starfield: Starfield     # sky behind the space stages (SYSTEM, ORBIT, PLANET)
var _content: Node2D
var _labels: Node2D
## The last grid set on the screen material: [cell, map-frame offset, opacity] (_set_grid).
var _grid := []
## The wall screen's material (hologram_texture.gdshader); the incident report sets it.
## Grid and static are uniforms on it. Null = no screen effects (e.g. the scene run alone).
var screen_material: ShaderMaterial


# --- lifecycle ----------------------------------------------------------------------------------

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = star_seed
	for i in star_count:
		_stars.append(Vector2(rng.randf() * SIZE.x, rng.randf() * SIZE.y))
	for p in DataRegistry.planets:
		if p.is_landable() and planet == null:
			planet = p
	_pick_system()
	var world_seed := get_node_or_null("/root/WorldSeed")
	if world_seed:
		world_seed.seed_changed.connect(_on_seed_changed)
	region = planet.regions[0] if planet else null
	if not has_node("Content"):
		build_default_nodes()
	VisualTuning.attach(self, &"map_screen")   # Settings > Visuals sliders
	_starfield = get_node_or_null(^"Starfield")
	if _starfield:
		_starfield.size = screen_size
		_starfield.screen_center = screen_center()
		_starfield.set_sky_seed(system_seed)
	_content = $Content
	_labels = $Labels
	reroll()
	_labels.draw.connect(_draw_labels)
	_show_stage(Stage.SYSTEM)


## Resizes the screen live: the space camera re-centres and the maps move to the middle.
## Nothing is scaled, so pixels stay true size.
func set_screen_size(value: Vector2) -> void:
	screen_size = value
	if not is_node_ready():
		return
	if _starfield:
		_starfield.size = screen_size
		_starfield.screen_center = screen_center()
	if _orbit_view:
		_orbit_view.screen_center = screen_center()
	_place_content()
	_apply_grid()
	queue_redraw()


## The middle of the screen, on a whole pixel (where the space camera looks).
func screen_center() -> Vector2:
	return (screen_size / 2.0).floor()


## Where the 400x300 map frame sits on a bigger screen (zero on a 400x300 screen).
func map_offset() -> Vector2:
	return ((screen_size - SIZE) / 2.0).floor().max(Vector2.ZERO)


## Map stages draw in the map frame: Content moves with it. Space stages use screen pixels.
func _place_content() -> void:
	if _content:
		_content.position = map_offset() if stage >= Stage.REGION else Vector2.ZERO


func _process(delta: float) -> void:
	_time += delta
	_labels.queue_redraw()
	if _starfield and _orbit_view:
		_starfield.set_camera(_orbit_view.camera_basis())


func _unhandled_input(event: InputEvent) -> void:
	if _busy:
		return
	if stage == Stage.PLANET and _planet_drag(event):
		return
	if event is InputEventMouseMotion and stage == Stage.SYSTEM:
		_hover = _planet_at(event.position)
	elif event is InputEventMouseMotion and stage == Stage.REGION:
		_hover_region = _region_at(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_click(event.position)


## PLANET stage: press and drag sideways to spin the planet; a press that barely moves is a
## click (REFINE when on the planet). Right-drag turns the planet in 3D on top of its spin.
## Returns true when it used the event.
func _planet_drag(event: InputEvent) -> bool:
	var globe := _orbit_view.home_globe() if _orbit_view else null
	if globe == null:
		return false
	# right-drag: turn the whole planet in 3D (its spin keeps running underneath)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_turning = event.pressed
		if not event.pressed:
			globe.end_turn_view()
		return true
	if event is InputEventMouseMotion and _turning:
		globe.turn_view(event.relative)
		return true
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressing = true
			_press_moved = 0.0
		elif _pressing:
			_pressing = false
			_turning = false
			globe.end_drag()
			if _press_moved < drag_click_slop:
				_click(event.position)
		return true
	if event is InputEventMouseMotion and _pressing:
		_press_moved += absf(event.relative.x) + absf(event.relative.y)
		if _press_moved >= drag_click_slop:
			globe.drag(event.relative.x)
		return true
	return false


func _draw() -> void:
	# faint backing so the hologram reads as a surface; the room shows through
	draw_rect(Rect2(Vector2.ZERO, screen_size), space_backing_color if stage <= Stage.PLANET else backing_color)
	if not _starfield_shown():
		for s in _stars:
			draw_rect(Rect2(s, Vector2.ONE), star_color)
	# orbit rings, planets and star are drawn by OrbitView (SYSTEM and ORBIT stages)

## Which planets are in the system: the home star system Body tree (CelestialBridge, built on
## SolarSystemGen) from the world seed's "solar_system" stream. OrbitView still draws the
## PlanetInfo list; system_body holds the full tree (star, planets, moons) for what comes next.
func _pick_system() -> void:
	var world_seed := get_node_or_null("/root/WorldSeed")
	system_seed = world_seed.sub_seed("solar_system") if world_seed else GameState.world_seed
	system_body = CelestialBridge.home_system(system_seed, planet)
	system_planets = CelestialBridge.planet_infos(system_body)
	if _starfield:
		_starfield.set_sky_seed(system_seed)


func _on_seed_changed(_new_seed: int) -> void:
	_pick_system()
	if stage == Stage.SYSTEM:
		_show_stage(Stage.SYSTEM)

# --- public API (the incident report's console buttons) -----------------------------------------

## Rebuilds the survey (crash sites and points of interest) from the current world seed.
## The incident report calls this after the seed changes (RESCAN or a typed seed).
func reroll() -> void:
	map_seed = WorldSeed.sub_seed("trail_map")
	trail_map = region.make_trail_map(planet, map_seed) if region else null
	selected_site = null
	_prewarm_maps()
	if stage == Stage.SITE:
		_show_stage(Stage.SITE)


## Makes [param next] the landing region: rebuilds its survey from the same world seed (each
## region's map comes from its own terrain, so the same seed gives a different map per region).
func select_region(next: RegionInfo) -> void:
	if next == null or next == region:
		return
	region = next
	reroll()
	region_selected.emit(region)
	if stage == Stage.REGION:
		_emit_region_status()


func refine() -> void:
	if _busy:
		return
	match stage:
		Stage.SYSTEM:
			# the same space camera flies from the system view down to the orbit lock: no
			# rebuild, so the view never changes renderer
			_fly_to_orbit(planet)
		Stage.ORBIT:
			if focus != planet:
				status.emit("%s. %s No beacon here: press BACK to return to the system." % [focus.display_name, focus.scan_note])
				return
			# keep flying straight at the planet while everything else fades: the same globe
			# becomes the PLANET stage, then its grid and the rocket come in
			_busy = true
			_orbit_view.flight_finished.connect(func():
				stage = Stage.PLANET
				_enter_planet_stage(true)
				queue_redraw()
				stage_changed.emit(stage)
				_busy = false, CONNECT_ONE_SHOT)
			_orbit_view.fly_to_planet(planet_approach_seconds)
		Stage.PLANET:
			# the camera keeps closing in (globe redrawn bigger, never scaled), then the map
			_busy = true
			_pressing = false
			_turning = false
			var tween := create_tween().set_parallel()
			tween.tween_property(_orbit_view, "approach_zoom", pole_close_in, refine_seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			tween.tween_property(_content, "modulate:a", 0.0, refine_seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			tween.chain().tween_callback(func(): _fade_to(Stage.REGION))
		Stage.REGION:
			_busy = true
			var tween := create_tween()
			tween.tween_property(_content, "modulate:a", 0.0, refine_seconds * 0.5)
			tween.tween_callback(func(): _fade_to(Stage.SITE))


## Show the next stage and fade it in (map stages: no zoom, so pixels stay one size).
func _fade_to(next: Stage) -> void:
	_show_stage(next)
	_content.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_content, "modulate:a", 1.0, refine_seconds * 0.5)
	tween.tween_callback(func(): _busy = false)


func back() -> void:
	if _busy or stage == Stage.SYSTEM:
		return
	match stage:
		Stage.ORBIT:
			# fly the same camera back up to the system view
			_busy = true
			_orbit_view.flight_finished.connect(func():
				stage = Stage.SYSTEM
				_set_grid(space_grid_cell, Vector2.ZERO, space_grid_opacity)
				status.emit(NarrativeFill.copy().scan_system)
				queue_redraw()
				stage_changed.emit(stage)
				_busy = false, CONNECT_ONE_SHOT)
			_orbit_view.fly_out(back_fly_seconds)
		Stage.PLANET:
			# grid and rocket off, then back out to the orbit lock as everything fades back in
			_busy = true
			_pressing = false
			_turning = false
			var globe := _orbit_view.home_globe()
			globe.end_drag()
			globe.end_turn_view()
			globe.reset_view()
			globe.set_flight_path(false)
			if _grid_tween:
				_grid_tween.kill()
			globe.set_grid_opacity(0.0)
			_orbit_view.flight_finished.connect(func():
				stage = Stage.ORBIT
				_emit_orbit_status()
				queue_redraw()
				stage_changed.emit(stage)
				_busy = false, CONNECT_ONE_SHOT)
			_orbit_view.fly_back_to_lock(back_fly_seconds)
		_:
			_show_stage(stage - 1)


func can_refine() -> bool:
	if stage == Stage.ORBIT and focus != planet:
		return false
	return stage != Stage.SITE


## SYSTEM -> ORBIT: the space camera flies down to [param p]'s orbit (any planet).
func _fly_to_orbit(p: PlanetInfo) -> void:
	_busy = true
	focus = p
	stage = Stage.ORBIT
	_set_grid(space_grid_cell, Vector2.ZERO, 0.0)
	queue_redraw()
	stage_changed.emit(stage)
	_emit_orbit_status()
	_orbit_view.flight_finished.connect(func(): _busy = false, CONNECT_ONE_SHOT)
	_orbit_view.fly_to_orbit(p.id, orbit_fly_in_seconds)

# --- stages -------------------------------------------------------------------------------------

func _show_stage(next: Stage) -> void:
	stage = next
	if _grid_tween:
		_grid_tween.kill()
		_grid_tween = null
	_content.modulate.a = 1.0
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_orbit_view = null
	_hover = null
	_hover_region = null
	_pressing = false
	_turning = false
	match stage:
		Stage.SYSTEM:
			focus = planet
			_build_space(&"overview")
			status.emit(NarrativeFill.copy().scan_system)
		Stage.ORBIT:
			_build_space(&"lock")
			_emit_orbit_status()
		Stage.PLANET:
			focus = planet
			_build_space(&"approach")
			_enter_planet_stage(false)
		Stage.REGION:
			_build_region()
		Stage.SITE:
			_build_site()
	_place_content()
	if _starfield:
		_starfield.visible = _starfield_shown()
	queue_redraw()
	stage_changed.emit(stage)


## The Starfield shows on the space stages (the PLANET stage keeps the orbit lock's sky).
func _starfield_shown() -> bool:
	return use_starfield and _starfield != null and stage <= Stage.PLANET


## The space view (SYSTEM and ORBIT): star, planets, orbits, trail. [param pose] is where its
## camera starts: &"overview" for the system view, &"lock" for the orbit lock.
func _build_space(pose: StringName) -> void:
	_set_grid(space_grid_cell, Vector2.ZERO, space_grid_opacity if pose == &"overview" else 0.0)
	_orbit_view = OrbitView.new()
	_orbit_view.name = "OrbitView"
	_orbit_view.screen_center = screen_center()
	_orbit_view.orbit_squash = orbit_squash
	_orbit_view.star_world_diameter = star_diameter
	_orbit_view.approach_diameter = planet_diameter
	if focus == null:
		focus = planet
	_orbit_view.setup(system_planets, planet.id, system_seed, _time, pose)
	if focus != planet:
		_orbit_view.set_focus(focus.id)
	_content.add_child(_orbit_view)


func _emit_orbit_status() -> void:
	if focus != planet:
		status.emit("Orbiting %s. %s No beacon here: press BACK to return to the system." % [focus.display_name, focus.scan_note])
		return
	status.emit("Locked onto %s's orbit. %s Press REFINE to approach." % [planet.display_name, planet.scan_note])


## The PLANET stage on the orbit view's own globe (no second planet): it keeps spinning at its
## own speed and keeps the orbit lighting; the lon/lat grid fades in ([param fade]) and the
## rocket's flight path locks onto the beacon, riding round with it as the planet turns.
func _enter_planet_stage(fade: bool) -> void:
	_set_grid(space_grid_cell, Vector2.ZERO, space_grid_opacity)
	var globe := _orbit_view.home_globe()
	var beacon := _beacon_region()
	globe.set_flight_path(true, beacon.lon, beacon.lat)   # dotted path + rocket to the beacon
	if _grid_tween:
		_grid_tween.kill()
	if fade:
		globe.set_grid_opacity(0.0)
		_grid_tween = create_tween()
		_grid_tween.tween_method(globe.set_grid_opacity, 0.0, 1.0, grid_fade_seconds)
	else:
		globe.set_grid_opacity(1.0)
	status.emit(NarrativeFill.fill(NarrativeFill.copy().scan_planet, {
		"planet": planet.display_name, "scan_note": planet.scan_note, "coords": _lonlat_text(beacon.lon, beacon.lat)}))


## Performance: start building the REGION and SITE map images on worker threads now, so the
## stage changes later don't stall the screen (see RegionMap.prewarm).
func _prewarm_maps() -> void:
	if planet and region:
		RegionMap.prewarm(planet, _beacon_region(), int(PolarTerrain.IMAGE_SIZE * POLAR_SCALE), _site_px())
		RegionMap.prewarm_site(planet, region, _site_px())


func _site_px() -> Vector2i:
	return Vector2i(roundi(TrailGenerator.MAP_SIZE.x * SITE_SCALE), roundi(TrailGenerator.MAP_SIZE.y * SITE_SCALE))


func _build_region() -> void:
	_set_grid(64.0 * POLAR_SCALE, POLAR_ORIGIN, map_grid_opacity)
	var map := Sprite2D.new()
	map.centered = false
	# top-down pole from the terrain generator, coloured by the 3D ground textures (drawn 1:1),
	# turned to the beacon region's bearing with every region outlined
	map.texture = RegionMap.texture(RegionMap.polar_image(planet, _beacon_region(), int(PolarTerrain.IMAGE_SIZE * POLAR_SCALE)))
	map.position = POLAR_ORIGIN
	_content.add_child(map)
	_emit_region_status()


func _emit_region_status() -> void:
	if planet.regions.size() == 1:
		status.emit(NarrativeFill.fill(NarrativeFill.copy().scan_region, {"planet": planet.display_name}))
		return
	# several regions: say which one is picked and how to switch
	var where := "The beacon is here." if region == _beacon_region() else "Away from the beacon."
	status.emit("%s. %s %s Click another area to switch, or press REFINE to land." % [
		_region_name(region), region.summary, where])


func _build_site() -> void:
	_set_grid(GridRef.CELL * SITE_SCALE, SITE_ORIGIN, map_grid_opacity)
	var map := Sprite2D.new()
	map.centered = false
	# sampled at screen resolution (one texel per screen pixel, never scaled) from the same
	# generator data the 3D ground uses
	map.texture = RegionMap.texture(RegionMap.site_image(planet, region, _site_px()))
	map.modulate = site_terrain_tint
	map.position = SITE_ORIGIN
	_content.add_child(map)
	if selected_site:
		_announce_site(selected_site)
	else:
		status.emit(NarrativeFill.fill(NarrativeFill.copy().scan_sites, {"count": trail_map.landing_sites().size()}))

# --- input --------------------------------------------------------------------------------------

func _click(pos: Vector2) -> void:
	match stage:
		Stage.SYSTEM:
			var p := _planet_at(pos)
			if p == null:
				return
			if p.is_landable():
				refine()
			else:
				_fly_to_orbit(p)       # look at any planet from its orbit (no landing)
		Stage.ORBIT:
			if focus == planet and pos.distance_to(_orbit_view.home_position()) < _orbit_view.home_radius() + 4:
				refine()
		Stage.PLANET:
			if pos.distance_to(screen_center()) < planet_diameter * 0.5:
				refine()
		Stage.REGION:
			# click a region to pick it; click the picked one again (or REFINE) to go in
			var hit := _region_at(pos)
			if hit == null:
				return
			if hit == region:
				refine()
			else:
				select_region(hit)
		Stage.SITE:
			for site in trail_map.landing_sites():
				if _site_to_screen(site.map_position).distance_to(pos) < 12:
					selected_site = site
					_announce_site(site)
					site_selected.emit(site)


func _announce_site(site: Landmark) -> void:
	status.emit("%s (grid %s). %s" % [site.display_name, GridRef.label(site.map_position), site.landing_blurb])


func _planet_at(pos: Vector2) -> PlanetInfo:
	return _orbit_view.body_at(pos) if _orbit_view else null

# --- drawing ------------------------------------------------------------------------------------

func _draw_labels() -> void:
	var font := _font()
	match stage:
		Stage.SYSTEM:
			# planets, plus the large belt asteroids (hover label only, no orbit path)
			var bodies: Array[PlanetInfo] = system_planets.duplicate()
			if _orbit_view:
				bodies.append_array(_orbit_view.minor_bodies())
			for p in bodies:
				var b := _orbit_view.body_screen(p) if _orbit_view else Vector3(0, 0, -1)
				if b.z < 0.0:
					continue
				var pos := Vector2(b.x, b.y)
				var r := maxf(b.z, 6.0) + 3
				if p.is_landable() and _blink():
					_labels.draw_rect(Rect2(pos - Vector2(r, r), Vector2(r, r) * 2), Color("d9534f"), false, 1.0)
					_side_label(_heading(), heading_font_size, pos, r, -r + 7, "BEACON", Color("d9534f"))
				if p == _hover:
					_labels.draw_rect(Rect2(pos - Vector2(r, r), Vector2(r, r) * 2), AMBER, false, 1.0)
					_side_label(font, screen_font_size, pos, r, 4, p.display_name, AMBER)
			_header("SYSTEM SCAN")
		Stage.ORBIT:
			var range_km := roundi(_orbit_view.focus_range_km() / 100.0) * 100 if _orbit_view else 0
			var who := focus if focus else planet
			_header("%s  //  ORBIT LOCK  //  RANGE %s KM" % [who.display_name.to_upper(), _thousands(range_km)])
		Stage.PLANET:
			_header("%s  //  BEACON %s" % [planet.display_name.to_upper(), _lonlat_text(region.lon, region.lat)])
		Stage.REGION:
			# outlines are baked into the map; the picked region blinks, the hovered one lights up
			for r in planet.regions:
				var outline := _region_outline_on_screen(r)
				var chosen := r == region
				if (chosen and _blink()) or r == _hover_region:
					_labels.draw_polyline(_closed(outline), AMBER if chosen else LIGHT, 1.0)
				# name inside the area's top-left corner, so it never sits on a neighbour's edge
				var at := _top_left(outline) + Vector2(3, 10)
				var label := _region_name(r).to_upper()
				_labels.draw_string_outline(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, screen_font_size, 3, Color.BLACK)
				_labels.draw_string(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, screen_font_size, AMBER if chosen else LIGHT)
			var cell := 64.0 * POLAR_SCALE
			for i in 8:
				_labels.draw_string(font, map_offset() + POLAR_ORIGIN + Vector2(i * cell + 2, 10), GridRef.column_name(i), HORIZONTAL_ALIGNMENT_LEFT, -1, screen_font_size, Color(AMBER, 0.8))
				_labels.draw_string(font, map_offset() + POLAR_ORIGIN + Vector2(-12, i * cell + 12), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, screen_font_size, Color(AMBER, 0.8))
			_header("NORTH POLE  //  TOP-DOWN  //  %d %s" % [planet.regions.size(), "REGION" if planet.regions.size() == 1 else "REGIONS"])
		Stage.SITE:
			_draw_site(font)


func _draw_site(font: Font) -> void:
	var cell := GridRef.CELL * SITE_SCALE
	for i in 16:
		_labels.draw_string(font, map_offset() + SITE_ORIGIN + Vector2(i * cell + 2, 9), GridRef.column_name(i), HORIZONTAL_ALIGNMENT_LEFT, -1, screen_font_size, Color(AMBER, 0.8))
	for i in 10:
		_labels.draw_string(font, map_offset() + SITE_ORIGIN + Vector2(2, i * cell + 18), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, screen_font_size, Color(AMBER, 0.8))
	# routes are unknown from orbit: only crash sites and point-of-interest icons show
	for landmark in trail_map.landmarks:
		var p := _site_to_screen(landmark.map_position)
		match landmark.kind:
			Landmark.Kind.LANDING_SITE:
				var chosen := landmark == selected_site
				var color := AMBER if chosen else Color("ff6b5b")
				if chosen or _blink():
					_labels.draw_rect(Rect2(p - Vector2(7, 7), Vector2(14, 14)), color, false, 1.0)
				MapIcons.draw(_labels, &"crash", p, color, 0.9)
				var text := GridRef.label(landmark.map_position)
				_labels.draw_string_outline(font, p + Vector2(-30, 17), text, HORIZONTAL_ALIGNMENT_CENTER, 60, screen_font_size, 3, Color.BLACK)
				_labels.draw_string(font, p + Vector2(-30, 17), text, HORIZONTAL_ALIGNMENT_CENTER, 60, screen_font_size, color)
			Landmark.Kind.GOAL:
				MapIcons.draw(_labels, landmark.icon, p, AMBER, 1.0)
				_labels.draw_string_outline(_heading(), p + Vector2(-60, 14), region.goal_label, HORIZONTAL_ALIGNMENT_CENTER, 120, heading_font_size, 3, Color.BLACK)
				_labels.draw_string(_heading(), p + Vector2(-60, 14), region.goal_label, HORIZONTAL_ALIGNMENT_CENTER, 120, heading_font_size, AMBER)
			_:
				MapIcons.draw(_labels, landmark.icon, p, Color.WHITE, 0.8)
	_header("%s  //  SURVEY %06X  //  SELECT CRASH SITE" % [_region_name(region).to_upper(), map_seed & 0xFFFFFF])


func _font() -> Font:
	return screen_font if screen_font else ThemeDB.fallback_font


func _heading() -> Font:
	return heading_font if heading_font else _font()


## A label beside a body: on its right, or on its left when it would run off the screen.
func _side_label(font: Font, font_size: int, pos: Vector2, r: float, dy: float, text: String, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var x := pos.x + r + 3
	if x + width > screen_size.x - 2:
		x = pos.x - r - 3 - width
	_labels.draw_string(font, Vector2(roundf(x), roundf(pos.y + dy)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _header(text: String) -> void:
	text = text.replace("  //  ", " // ")   # the heading font is wide: single spaces
	_labels.draw_rect(Rect2(0, 0, screen_size.x, 13), Color(0.1, 0.3, 0.5, 0.5))
	_labels.draw_string(_heading(), Vector2(4, 11), text, HORIZONTAL_ALIGNMENT_LEFT, int(screen_size.x) - 8, heading_font_size, AMBER)


## The region that carries the distress beacon (the planet's first): the PLANET stage turns to
## it and the REGION map is turned to its bearing.
func _beacon_region() -> RegionInfo:
	return planet.regions[0] if planet and not planet.regions.is_empty() else region


## [param r]'s game area on the REGION map, in screen px (a turned rectangle).
func _region_outline_on_screen(r: RegionInfo) -> PackedVector2Array:
	var out := PolarTerrain.region_outline(r, _beacon_region().lon)
	for i in out.size():
		out[i] = map_offset() + POLAR_ORIGIN + out[i] * POLAR_SCALE
	return out


## The region under a screen point on the REGION map (a few px of slack), or null.
func _region_at(pos: Vector2) -> RegionInfo:
	if planet == null:
		return null
	for r in planet.regions:
		var outline := _region_outline_on_screen(r)
		if Geometry2D.is_point_in_polygon(pos, outline):
			return r
		for i in outline.size():
			var a := outline[i]
			var b := outline[(i + 1) % outline.size()]
			if Geometry2D.get_closest_point_to_segment(pos, a, b).distance_to(pos) < 6.0:
				return r
	return null


func _region_name(r: RegionInfo) -> String:
	return r.short_name if r.short_name != "" else String(r.id).capitalize()


func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var out := points.duplicate()
	out.append(points[0])
	return out


## Top-left-most corner of an outline (where its label goes), on whole pixels.
func _top_left(points: PackedVector2Array) -> Vector2:
	var best := points[0]
	for p in points:
		if p.y + p.x * 0.01 < best.y + best.x * 0.01:
			best = p
	return best.round()


func _site_to_screen(map_pos: Vector2) -> Vector2:
	return map_offset() + SITE_ORIGIN + map_pos * SITE_SCALE


# --- screen effects (uniforms on the wall screen's material) -------------------------------------

## [param grid_offset] is in map-frame px (the map stages' origin); kept so a resize can move it.
func _set_grid(cell: float, grid_offset := Vector2.ZERO, opacity := 1.0) -> void:
	_grid = [cell, grid_offset, opacity]
	_apply_grid()


func _apply_grid() -> void:
	if screen_material == null or _grid.is_empty():
		return
	screen_material.set_shader_parameter("size_px", screen_size)
	screen_material.set_shader_parameter("grid_cell", _grid[0])
	screen_material.set_shader_parameter("grid_offset", _grid[1] + (map_offset() if stage >= Stage.REGION else Vector2.ZERO))
	screen_material.set_shader_parameter("grid_opacity", _grid[2])


func _blink(rate := 2.0) -> bool:
	return fmod(_time * rate, 1.0) < 0.6


func _thousands(n: int) -> String:
	var t := str(n)
	var out := ""
	while t.length() > 3:
		out = "," + t.right(3) + out
		t = t.left(t.length() - 3)
	return t + out


func _lonlat_text(lon: float, lat: float) -> String:
	var ns := "N" if lat >= 0 else "S"
	var ew := "E" if lon >= 0 else "W"
	return "%d°%s %d°%s" % [absi(roundi(rad_to_deg(lat))), ns, absi(roundi(rad_to_deg(lon))), ew]

# --- default node tree (tools/bake_scenes.gd saves it as map_screen.tscn) -----------------------

## Builds the default node tree (tools/bake_scenes.gd saves it as map_screen.tscn).
func build_default_nodes() -> void:
	var sky := Starfield.new()
	sky.name = "Starfield"
	sky.size = screen_size
	add_child(sky)
	for holder in ["Content", "Labels"]:
		var n := Node2D.new()
		n.name = holder
		add_child(n)

