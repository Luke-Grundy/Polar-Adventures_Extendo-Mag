class_name MapScreen
extends Node2D
## What the control-room wall screen shows while the incident report is filled in.
## It narrows down where the crew lands in four steps:
##   SYSTEM (star and planets) -> PLANET (Terra, turned to the beacon) -> REGION (north pole,
##   square grid) -> SITE (the trail region, pick a landing site).
## Lives inside a 400x300 SubViewport. Talks to the report through signals only.

signal stage_changed(stage: Stage)
signal status(text: String)
signal site_selected(site: Landmark)

enum Stage { SYSTEM, PLANET, REGION, SITE }

const SIZE := Vector2(400, 300)
const CENTER := Vector2(200, 150)
const AMBER := Color("f2d16b")
const LIGHT := Color(0.921569, 0.882353, 0.823529)
const ORBIT_SQUASH := 0.42
const POLAR_SCALE := 288.0 / PolarTerrain.IMAGE_SIZE
const POLAR_ORIGIN := Vector2(56, 6)
const SITE_SCALE := 0.625  # trail map 640x400 -> 400x250
const SITE_ORIGIN := Vector2(0, 25)

var stage: Stage = Stage.SYSTEM
var planet: PlanetInfo        # the landable planet with the beacon
var region: RegionInfo
var selected_site: Landmark

var _content := Node2D.new()
var _labels := Node2D.new()
var _overlay := CrtOverlay.new()
var _planet_sprites: Array[PlanetSprite] = []
var _big_planet: PlanetSprite
var _stars := PackedVector2Array()
var _time := 0.0
var _hover: PlanetSprite
var _busy := false


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1405
	for i in 90:
		_stars.append(Vector2(rng.randf() * SIZE.x, rng.randf() * SIZE.y))
	for p in DataRegistry.planets:
		if p.is_landable() and planet == null:
			planet = p
	region = planet.regions[0] if planet else null
	add_child(_content)
	add_child(_labels)
	_labels.draw.connect(_draw_labels)
	add_child(_overlay)
	_show_stage(Stage.SYSTEM)


func _process(delta: float) -> void:
	_time += delta
	if stage == Stage.SYSTEM:
		for sprite in _planet_sprites:
			sprite.position = _orbit_position(sprite.planet)
			# light each planet from the star's side
			var to_star := (CENTER - sprite.position).normalized()
			sprite.material.set_shader_parameter("light_dir", Vector2(to_star.x, to_star.y))
	_labels.queue_redraw()


func _orbit_position(p: PlanetInfo) -> Vector2:
	var a := p.orbit_phase + _time * TAU / p.orbit_period_s
	return CENTER + Vector2(cos(a), sin(a) * ORBIT_SQUASH) * p.orbit_radius


# --- navigation --------------------------------------------------------------------------------

func refine() -> void:
	if _busy:
		return
	match stage:
		Stage.SYSTEM:
			for sprite in _planet_sprites:
				if sprite.planet == planet:
					_zoom_into(sprite.position, Stage.PLANET)
		Stage.PLANET:
			_zoom_into(CENTER, Stage.REGION)
		Stage.REGION:
			_zoom_into(_region_rect_on_screen().get_center(), Stage.SITE)


func back() -> void:
	if _busy or stage == Stage.SYSTEM:
		return
	_overlay.flash()
	_show_stage(stage - 1)


func can_refine() -> bool:
	return stage != Stage.SITE


func _zoom_into(point: Vector2, next: Stage) -> void:
	_busy = true
	var tween := create_tween().set_parallel()
	var zoom := 4.0
	tween.tween_property(_content, "scale", Vector2(zoom, zoom), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(_content, "position", CENTER - point * zoom, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(func():
		_overlay.flash()
		_show_stage(next)
		_busy = false)


func _show_stage(next: Stage) -> void:
	stage = next
	_content.scale = Vector2.ONE
	_content.position = Vector2.ZERO
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_planet_sprites.clear()
	_big_planet = null
	_hover = null
	match stage:
		Stage.SYSTEM:
			_build_system()
		Stage.PLANET:
			_build_planet()
		Stage.REGION:
			_build_region()
		Stage.SITE:
			_build_site()
	queue_redraw()
	stage_changed.emit(stage)


# --- stages ------------------------------------------------------------------------------------

func _build_system() -> void:
	_overlay.set_grid(25.0, Vector2.ZERO, 0.35)
	var star := StarSprite.new()
	star.setup(30, 7)
	star.position = CENTER
	_content.add_child(star)
	for p in DataRegistry.planets:
		var sprite := PlanetSprite.new()
		sprite.setup(p, p.size_px)
		sprite.position = _orbit_position(p)
		_content.add_child(sprite)
		_planet_sprites.append(sprite)
	status.emit("Scanning system for the distress beacon. Select the planet sending it, or press REFINE.")


func _build_planet() -> void:
	_overlay.set_grid(25.0, Vector2.ZERO, 0.35)
	_big_planet = PlanetSprite.new()
	_big_planet.setup(planet, 210)
	_big_planet.position = CENTER
	_big_planet.set_grid(true)
	_big_planet.set_marker(true, region.lon, region.lat, 0.1)
	_big_planet.material.set_shader_parameter("light_depth", 0.9)
	_content.add_child(_big_planet)
	# turn the planet so the beacon (near the north pole) faces the screen
	var start_lon := _big_planet.current_lon()
	var tween := create_tween()
	tween.tween_method(func(t: float):
		_big_planet.face(lerp_angle(start_lon, region.lon, t), lerpf(0.0, region.lat - 0.25, t)),
		0.0, 1.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	status.emit("%s. %s Beacon at %s. Press REFINE to scan the pole." % [planet.display_name, planet.scan_note, _lonlat_text(region.lon, region.lat)])


func _build_region() -> void:
	_overlay.set_grid(64.0 * POLAR_SCALE, POLAR_ORIGIN, 0.6)
	var map := Sprite2D.new()
	map.centered = false
	map.texture = PolarTerrain.texture_for(planet, region.lon)
	map.scale = Vector2(POLAR_SCALE, POLAR_SCALE)
	map.position = POLAR_ORIGIN
	_content.add_child(map)
	status.emit("North pole of %s, top-down. The beacon is inside the marked area. Select it or press REFINE." % planet.display_name)


func _build_site() -> void:
	_overlay.set_grid(GridRef.CELL * SITE_SCALE, SITE_ORIGIN, 0.6)
	var map := Sprite2D.new()
	map.centered = false
	map.texture = PolarTerrain.region_texture(planet, region)
	map.scale = Vector2(SITE_SCALE, SITE_SCALE)
	map.position = SITE_ORIGIN
	_content.add_child(map)
	if selected_site:
		_announce_site(selected_site)
	else:
		status.emit("%s. Select a landing site (blinking squares)." % region.display_name)


# --- input -------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if _busy:
		return
	if event is InputEventMouseMotion and stage == Stage.SYSTEM:
		_hover = _planet_at(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_click(event.position)


func _click(pos: Vector2) -> void:
	match stage:
		Stage.SYSTEM:
			var sprite := _planet_at(pos)
			if sprite == null:
				return
			if sprite.planet.is_landable():
				_zoom_into(sprite.position, Stage.PLANET)
			else:
				status.emit("%s. %s" % [sprite.planet.display_name, sprite.planet.scan_note])
		Stage.PLANET:
			if pos.distance_to(CENTER) < 105:
				refine()
		Stage.REGION:
			if _region_rect_on_screen().grow(6).has_point(pos):
				refine()
		Stage.SITE:
			for site in region.trail_map.landing_sites():
				if _site_to_screen(site.map_position).distance_to(pos) < 12:
					selected_site = site
					_announce_site(site)
					site_selected.emit(site)


func _announce_site(site: Landmark) -> void:
	status.emit("%s (grid %s). %s" % [site.display_name, GridRef.label(site.map_position), site.landing_blurb])


func _planet_at(pos: Vector2) -> PlanetSprite:
	for sprite in _planet_sprites:
		if sprite.position.distance_to(pos) < maxf(sprite.planet.size_px * 0.5, 8.0) + 3:
			return sprite
	return null


# --- drawing -----------------------------------------------------------------------------------

func _region_rect_on_screen() -> Rect2:
	var r := PolarTerrain.region_rect(region)
	return Rect2(POLAR_ORIGIN + r.position * POLAR_SCALE, r.size * POLAR_SCALE)


func _site_to_screen(map_pos: Vector2) -> Vector2:
	return SITE_ORIGIN + map_pos * SITE_SCALE


func _blink(rate := 2.0) -> bool:
	return fmod(_time * rate, 1.0) < 0.6


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color("02030a"))
	for s in _stars:
		draw_rect(Rect2(s, Vector2.ONE), Color(1, 1, 1, 0.5))
	if stage == Stage.SYSTEM:
		for p in DataRegistry.planets:
			var pts := PackedVector2Array()
			for i in 65:
				var a := TAU * i / 64.0
				pts.append(CENTER + Vector2(cos(a), sin(a) * ORBIT_SQUASH) * p.orbit_radius)
			draw_polyline(pts, Color(LIGHT, 0.18), 1.0)


func _draw_labels() -> void:
	var font := ThemeDB.fallback_font
	match stage:
		Stage.SYSTEM:
			for sprite in _planet_sprites:
				var p := sprite.planet
				var pos := sprite.position
				var r := maxf(p.size_px * 0.5, 6.0) + 3
				if p.is_landable() and _blink():
					_labels.draw_rect(Rect2(pos - Vector2(r, r), Vector2(r, r) * 2), Color("d9534f"), false, 1.0)
					_labels.draw_string(font, pos + Vector2(r + 3, -r), "BEACON", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("d9534f"))
				if sprite == _hover:
					_labels.draw_rect(Rect2(pos - Vector2(r, r), Vector2(r, r) * 2), AMBER, false, 1.0)
					_labels.draw_string(font, pos + Vector2(r + 3, 4), p.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, AMBER)
			_header("SYSTEM SCAN")
		Stage.PLANET:
			_header("%s  //  BEACON %s" % [planet.display_name.to_upper(), _lonlat_text(region.lon, region.lat)])
		Stage.REGION:
			var rect := _region_rect_on_screen()
			if _blink():
				_labels.draw_rect(rect, AMBER, false, 1.0)
			_labels.draw_string(font, rect.position + Vector2(2, -3), region.id.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, AMBER)
			var cell := 64.0 * POLAR_SCALE
			for i in 8:
				_labels.draw_string(font, POLAR_ORIGIN + Vector2(i * cell + 2, 10), GridRef.column_name(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(AMBER, 0.8))
				_labels.draw_string(font, POLAR_ORIGIN + Vector2(-12, i * cell + 12), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(AMBER, 0.8))
			_header("NORTH POLE  //  TOP-DOWN")
		Stage.SITE:
			_draw_site(font)


func _draw_site(font: Font) -> void:
	var cell := GridRef.CELL * SITE_SCALE
	for i in 16:
		_labels.draw_string(font, SITE_ORIGIN + Vector2(i * cell + 2, 9), GridRef.column_name(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(AMBER, 0.8))
	for i in 10:
		_labels.draw_string(font, SITE_ORIGIN + Vector2(2, i * cell + 18), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(AMBER, 0.8))
	var trail_map := region.trail_map
	for edge in trail_map.edges:
		var a := _site_to_screen(trail_map.get_landmark(edge.from_id).map_position)
		var b := _site_to_screen(trail_map.get_landmark(edge.to_id).map_position)
		_labels.draw_line(a, b, Color(0.0, 0.0, 0.0, 0.45), 1.0)
	for landmark in trail_map.landmarks:
		var p := _site_to_screen(landmark.map_position)
		if landmark.kind == Landmark.Kind.LANDING_SITE:
			var chosen := landmark == selected_site
			var color := AMBER if chosen else Color("d9534f")
			if chosen or _blink():
				_labels.draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), color, false, 1.0)
			_labels.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), color)
			_labels.draw_string_outline(font, p + Vector2(-50, 16), landmark.display_name, HORIZONTAL_ALIGNMENT_CENTER, 100, 8, 3, Color.BLACK)
			_labels.draw_string(font, p + Vector2(-50, 16), landmark.display_name, HORIZONTAL_ALIGNMENT_CENTER, 100, 8, color)
		else:
			_labels.draw_rect(Rect2(p - Vector2(1.5, 1.5), Vector2(3, 3)), Color(0, 0, 0, 0.6))
	_header("%s  //  SELECT LANDING SITE" % region.id.to_upper())


func _header(text: String) -> void:
	var font := ThemeDB.fallback_font
	_labels.draw_rect(Rect2(0, 0, SIZE.x, 13), Color(0, 0, 0, 0.6))
	_labels.draw_string(font, Vector2(4, 10), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, AMBER)


func _lonlat_text(lon: float, lat: float) -> String:
	var ns := "N" if lat >= 0 else "S"
	var ew := "E" if lon >= 0 else "W"
	return "%d°%s %d°%s" % [absi(roundi(rad_to_deg(lat))), ns, absi(roundi(rad_to_deg(lon))), ew]
