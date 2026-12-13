class_name MapScreen
extends Node2D
## What the control-room wall screen shows while the incident report is filled in.
## It narrows down where the crew lands in five steps:
##   SYSTEM (star and planets) -> ORBIT (locked onto Terra's orbit, star behind) -> PLANET (Terra, turned to the beacon) -> REGION (north pole,
##   square grid) -> SITE (the trail region, pick a landing site).
## SYSTEM and ORBIT are one renderer (OrbitView): the SYSTEM stage holds its space camera at
## the overview, and REFINE flies that same camera down to the orbit lock, so both stages
## always look the same and nothing is swapped mid-flight.
## Lives inside a 400x300 SubViewport. Talks to the report through signals only.
## Saved in map_screen.tscn: Content (planets and maps, rebuilt per stage) and Labels (drawn
## markers and text). Screen effects (map grid, static on stage changes) are not an overlay:
## they live in the wall screen's material (hologram_texture.gdshader), set through
## [member screen_material].

signal stage_changed(stage: Stage)
signal status(text: String)
signal site_selected(site: Landmark)

enum Stage { SYSTEM, ORBIT, PLANET, REGION, SITE }

const SIZE := Vector2(400, 300)
const CENTER := Vector2(200, 150)
const AMBER := Color("f2d16b")
const LIGHT := Color(0.921569, 0.882353, 0.823529)
const POLAR_SCALE := 288.0 / PolarTerrain.IMAGE_SIZE
const POLAR_ORIGIN := Vector2(56, 6)
const SITE_SCALE := 0.625  # trail map 640x400 -> 400x250
const SITE_ORIGIN := Vector2(0, 25)

# --- tuning (edit in the Inspector on the MapScreen node) ---------------------------------------

@export_group("Look")
## Faint backing so the hologram reads as a surface; the room shows through (map stages).
@export var backing_color := Color(0.02, 0.06, 0.12, 0.35)
## Solid backing for the space stages (system, orbit, planet), so the room does not show
## through behind the planets.
@export var space_backing_color := Color(0.012, 0.018, 0.035, 1.0)
@export var star_color := Color(1, 1, 1, 0.5)
@export var star_count := 90
@export var star_seed := 1405
## Vertical squash of the orbit ellipses (1 = circles).
@export_range(0.1, 1.0) var orbit_squash := 0.42
## The star's true diameter in system units: it draws this many px on the system view, and the
## orbit camera sizes it from its distance like everything else. Planets are 10-42.
@export var star_diameter := 48
@export_range(0.0, 1.0) var orbit_alpha := 0.18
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
## Static burst on the screen material when a stage changes: strength and length (s).
@export_range(0.0, 1.0) var flash_strength := 0.8
@export var flash_seconds := 0.35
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
## Seconds the planet takes to turn to face the beacon.
@export var planet_turn_seconds := 2.2

# --- state --------------------------------------------------------------------------------------

var stage: Stage = Stage.SYSTEM
var planet: PlanetInfo        # the landable planet with the beacon
var region: RegionInfo
var selected_site: Landmark
## The generated map for this report, built from WorldSeed's "trail_map" stream.
var trail_map: TrailMap
var map_seed: int = 0
## Seed for which planets are in the system (SolarSystemGen). Same seed, same system.
var system_seed: int = 0
## The planets in this system, inner to outer (generated from system_seed).
var system_planets: Array[PlanetInfo] = []
var _orbit_view: OrbitView     # SYSTEM and ORBIT stages (one space camera)
var _big_planet: PlanetGlobe   # 3D layered planet: surface, atmosphere, lon/lat grid
var _stars := PackedVector2Array()
var _time := 0.0
var _hover: PlanetInfo
var _busy := false
var _turn_tween: Tween

# --- nodes (saved in map_screen.tscn; built in code only without the scene) --------------------

var _content: Node2D
var _labels: Node2D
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
	_content = $Content
	_labels = $Labels
	reroll()
	_labels.draw.connect(_draw_labels)
	_show_stage(Stage.SYSTEM)


func _process(delta: float) -> void:
	_time += delta
	_labels.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _busy:
		return
	if event is InputEventMouseMotion and stage == Stage.SYSTEM:
		_hover = _planet_at(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_click(event.position)


func _draw() -> void:
	# faint backing so the hologram reads as a surface; the room shows through
	draw_rect(Rect2(Vector2.ZERO, SIZE), space_backing_color if stage <= Stage.PLANET else backing_color)
	for s in _stars:
		draw_rect(Rect2(s, Vector2.ONE), star_color)
	# orbit rings, planets and star are drawn by OrbitView (SYSTEM and ORBIT stages)

## Which planets are in the system: SolarSystemGen from the world seed's "solar_system" stream.
func _pick_system() -> void:
	var world_seed := get_node_or_null("/root/WorldSeed")
	system_seed = world_seed.sub_seed("solar_system") if world_seed else GameState.world_seed
	system_planets = SolarSystemGen.planets_for(system_seed, planet)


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
	if stage == Stage.SITE:
		_flash()
		_show_stage(Stage.SITE)


func refine() -> void:
	if _busy:
		return
	match stage:
		Stage.SYSTEM:
			# the same space camera flies from the system view down to the orbit lock: no
			# rebuild, so the view never changes renderer
			_busy = true
			_flash()
			stage = Stage.ORBIT
			queue_redraw()
			stage_changed.emit(stage)
			_emit_orbit_status()
			_orbit_view.flight_finished.connect(func(): _busy = false, CONNECT_ONE_SHOT)
			_orbit_view.fly_in(orbit_fly_in_seconds)
		Stage.ORBIT:
			# keep flying straight at the planet until it is the PLANET stage's size, then hand over
			_busy = true
			_orbit_view.flight_finished.connect(func():
				var light := _orbit_view.home_light
				_show_stage(Stage.PLANET)
				_big_planet.set_light_dir(light, 0.9)
				_busy = false, CONNECT_ONE_SHOT)
			_orbit_view.fly_to_planet(planet_approach_seconds)
		Stage.PLANET:
			# the camera keeps closing in on the pole (globe redrawn bigger, never scaled), then the map
			_busy = true
			if _turn_tween:
				_turn_tween.kill()
			var start := _big_planet.diameter
			var tween := create_tween().set_parallel()
			tween.tween_method(func(d: float): _big_planet.set_diameter(roundi(d)), float(start),
					start * pole_close_in, refine_seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			tween.tween_property(_content, "modulate:a", 0.0, refine_seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			tween.chain().tween_callback(func(): _fade_to(Stage.REGION))
		Stage.REGION:
			_busy = true
			var tween := create_tween()
			tween.tween_property(_content, "modulate:a", 0.0, refine_seconds * 0.5)
			tween.tween_callback(func(): _fade_to(Stage.SITE))


## Show the next stage and fade it in (map stages: no zoom, so pixels stay one size).
func _fade_to(next: Stage) -> void:
	_flash()
	_show_stage(next)
	_content.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_content, "modulate:a", 1.0, refine_seconds * 0.5)
	tween.tween_callback(func(): _busy = false)


func back() -> void:
	if _busy or stage == Stage.SYSTEM:
		return
	_flash()
	_show_stage(stage - 1)


func can_refine() -> bool:
	return stage != Stage.SITE

# --- stages -------------------------------------------------------------------------------------

func _show_stage(next: Stage) -> void:
	stage = next
	if _turn_tween:
		_turn_tween.kill()
		_turn_tween = null
	_content.modulate.a = 1.0
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_big_planet = null
	_orbit_view = null
	_hover = null
	match stage:
		Stage.SYSTEM:
			_build_space(&"overview")
			status.emit(NarrativeFill.copy().scan_system)
		Stage.ORBIT:
			_build_space(&"lock")
			_emit_orbit_status()
		Stage.PLANET:
			_build_planet()
		Stage.REGION:
			_build_region()
		Stage.SITE:
			_build_site()
	queue_redraw()
	stage_changed.emit(stage)


## The space view (SYSTEM and ORBIT): star, planets, orbits, trail. [param pose] is where its
## camera starts: &"overview" for the system view, &"lock" for the orbit lock.
func _build_space(pose: StringName) -> void:
	_set_grid(space_grid_cell, Vector2.ZERO, space_grid_opacity if pose == &"overview" else 0.0)
	_orbit_view = OrbitView.new()
	_orbit_view.name = "OrbitView"
	_orbit_view.screen_center = CENTER
	_orbit_view.orbit_squash = orbit_squash
	_orbit_view.star_world_diameter = star_diameter
	_orbit_view.approach_diameter = planet_diameter
	_orbit_view.orbit_line_color = Color(LIGHT, orbit_alpha)
	_orbit_view.setup(system_planets, planet.id, system_seed, _time, pose)
	_content.add_child(_orbit_view)


func _emit_orbit_status() -> void:
	status.emit("Locked onto %s's orbit. %s Press REFINE to approach." % [planet.display_name, planet.scan_note])


func _build_planet() -> void:
	_set_grid(space_grid_cell, Vector2.ZERO, space_grid_opacity)
	_big_planet = PlanetGlobe.new()
	_big_planet.setup(planet, planet_diameter)
	_big_planet.position = CENTER
	_big_planet.set_light_dir(Vector2(-0.6, -0.4), 0.9)
	_big_planet.set_grid(true)
	_big_planet.set_flight_path(true, region.lon, region.lat)   # dotted path + rocket to the beacon
	_content.add_child(_big_planet)
	# turn the planet so the beacon (near the north pole) faces the screen
	var start_lon := _big_planet.current_lon()
	_turn_tween = create_tween()
	_turn_tween.tween_method(func(t: float):
		_big_planet.face(lerp_angle(start_lon, region.lon, t), lerpf(0.0, region.lat - 0.25, t)),
		0.0, 1.0, planet_turn_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	status.emit(NarrativeFill.fill(NarrativeFill.copy().scan_planet, {
		"planet": planet.display_name, "scan_note": planet.scan_note, "coords": _lonlat_text(region.lon, region.lat)}))


func _build_region() -> void:
	_set_grid(64.0 * POLAR_SCALE, POLAR_ORIGIN, map_grid_opacity)
	var map := Sprite2D.new()
	map.centered = false
	# top-down pole from the terrain generator, coloured by the 3D ground textures (drawn 1:1)
	map.texture = RegionMap.texture(RegionMap.polar_image(planet, region, int(PolarTerrain.IMAGE_SIZE * POLAR_SCALE)))
	map.position = POLAR_ORIGIN
	_content.add_child(map)
	status.emit(NarrativeFill.fill(NarrativeFill.copy().scan_region, {"planet": planet.display_name}))


func _build_site() -> void:
	_set_grid(GridRef.CELL * SITE_SCALE, SITE_ORIGIN, map_grid_opacity)
	var map := Sprite2D.new()
	map.centered = false
	# sampled at screen resolution (one texel per screen pixel, never scaled) from the same
	# generator data the 3D ground uses
	var site_px := Vector2i(roundi(TrailGenerator.MAP_SIZE.x * SITE_SCALE), roundi(TrailGenerator.MAP_SIZE.y * SITE_SCALE))
	map.texture = RegionMap.texture(RegionMap.site_image(planet, region, site_px))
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
				status.emit("%s. %s" % [p.display_name, p.scan_note])
		Stage.ORBIT:
			if pos.distance_to(_orbit_view.home_position()) < _orbit_view.home_radius() + 4:
				refine()
		Stage.PLANET:
			if pos.distance_to(CENTER) < 105:
				refine()
		Stage.REGION:
			if _region_rect_on_screen().grow(6).has_point(pos):
				refine()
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
			for p in system_planets:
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
			var range_km := roundi(_orbit_view.home_range_km() / 100.0) * 100 if _orbit_view else 0
			_header("%s  //  ORBIT LOCK  //  RANGE %s KM" % [planet.display_name.to_upper(), _thousands(range_km)])
		Stage.PLANET:
			_header("%s  //  BEACON %s" % [planet.display_name.to_upper(), _lonlat_text(region.lon, region.lat)])
		Stage.REGION:
			var rect := _region_rect_on_screen()
			if _blink():
				_labels.draw_rect(rect, AMBER, false, 1.0)
			_labels.draw_string(font, rect.position + Vector2(2, -3), region.id.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, screen_font_size, AMBER)
			var cell := 64.0 * POLAR_SCALE
			for i in 8:
				_labels.draw_string(font, POLAR_ORIGIN + Vector2(i * cell + 2, 10), GridRef.column_name(i), HORIZONTAL_ALIGNMENT_LEFT, -1, screen_font_size, Color(AMBER, 0.8))
				_labels.draw_string(font, POLAR_ORIGIN + Vector2(-12, i * cell + 12), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, screen_font_size, Color(AMBER, 0.8))
			_header("NORTH POLE  //  TOP-DOWN")
		Stage.SITE:
			_draw_site(font)


func _draw_site(font: Font) -> void:
	var cell := GridRef.CELL * SITE_SCALE
	for i in 16:
		_labels.draw_string(font, SITE_ORIGIN + Vector2(i * cell + 2, 9), GridRef.column_name(i), HORIZONTAL_ALIGNMENT_LEFT, -1, screen_font_size, Color(AMBER, 0.8))
	for i in 10:
		_labels.draw_string(font, SITE_ORIGIN + Vector2(2, i * cell + 18), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, screen_font_size, Color(AMBER, 0.8))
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
				_labels.draw_string_outline(_heading(), p + Vector2(-50, 14), "FUEL DEPOT", HORIZONTAL_ALIGNMENT_CENTER, 100, heading_font_size, 3, Color.BLACK)
				_labels.draw_string(_heading(), p + Vector2(-50, 14), "FUEL DEPOT", HORIZONTAL_ALIGNMENT_CENTER, 100, heading_font_size, AMBER)
			_:
				MapIcons.draw(_labels, landmark.icon, p, Color.WHITE, 0.8)
	_header("%s  //  SURVEY %06X  //  SELECT CRASH SITE" % [region.id.to_upper(), map_seed & 0xFFFFFF])


func _font() -> Font:
	return screen_font if screen_font else ThemeDB.fallback_font


func _heading() -> Font:
	return heading_font if heading_font else _font()


## A label beside a body: on its right, or on its left when it would run off the screen.
func _side_label(font: Font, font_size: int, pos: Vector2, r: float, dy: float, text: String, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var x := pos.x + r + 3
	if x + width > SIZE.x - 2:
		x = pos.x - r - 3 - width
	_labels.draw_string(font, Vector2(roundf(x), roundf(pos.y + dy)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _header(text: String) -> void:
	text = text.replace("  //  ", " // ")   # the heading font is wide: single spaces
	_labels.draw_rect(Rect2(0, 0, SIZE.x, 13), Color(0.1, 0.3, 0.5, 0.5))
	_labels.draw_string(_heading(), Vector2(4, 11), text, HORIZONTAL_ALIGNMENT_LEFT, int(SIZE.x) - 8, heading_font_size, AMBER)


func _region_rect_on_screen() -> Rect2:
	var r := PolarTerrain.region_rect(region)
	return Rect2(POLAR_ORIGIN + r.position * POLAR_SCALE, r.size * POLAR_SCALE)


func _site_to_screen(map_pos: Vector2) -> Vector2:
	return SITE_ORIGIN + map_pos * SITE_SCALE


# --- screen effects (uniforms on the wall screen's material) -------------------------------------

func _set_grid(cell: float, grid_offset := Vector2.ZERO, opacity := 1.0) -> void:
	if screen_material == null:
		return
	screen_material.set_shader_parameter("grid_cell", cell)
	screen_material.set_shader_parameter("grid_offset", grid_offset)
	screen_material.set_shader_parameter("grid_opacity", opacity)


## A burst of static, as if the screen is switching feeds.
func _flash(duration := -1.0) -> void:
	if screen_material == null:
		return
	if duration < 0.0:
		duration = flash_seconds
	var tween := create_tween()
	tween.tween_method(func(v: float): screen_material.set_shader_parameter("flicker", v), flash_strength, 0.0, duration)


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
	for holder in ["Content", "Labels"]:
		var n := Node2D.new()
		n.name = holder
		add_child(n)

