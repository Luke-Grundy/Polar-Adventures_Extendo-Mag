class_name OrbitView
extends Node2D
## Wall screen stage between the system map and the planet zoom: the camera "locks onto" the
## landable planet's orbit. The planet turns in front of us, the star sits behind it off to one
## side, and the other planets drift by in the background, all from the real orbits.
## Owner: Planets team.
##
## How it works: the system is treated as flat 3D (orbit plane = x/z, up = y), in the same
## units as the system map (PlanetInfo.orbit_radius, size_px). Every frame the camera is placed
## just outside the home planet's orbit, a little above it, looking back past the planet toward
## the star; everything is projected with a simple pinhole camera. Sprites further away draw
## behind nearer ones (z_index from depth).
##
## Tree after setup():
##   OrbitView
##     OrbitPath   (OrbitPathDraw: the home orbit as a dotted line + a fading trail behind the planet)
##     Star        (StarSprite, sized by distance)
##     Planet_<id> (PlanetSprite for each other planet, sized by distance)
##     Home        (PlanetGlobe: the landable planet in 3D layers, spinning)
##     LensFlare   (LensFlareDraw: soft glow and ghosts from the star, additive)
##
## Pixel density: nothing here is scaled. Bodies are redrawn at their apparent size with
## set_diameter(), so one texel is always one screen pixel, the same as on every other stage.

## Where the camera sits relative to the home planet: out from the star, along the orbit
## (positive = ahead of the planet), and above the orbit plane. System-map px.
@export var camera_out := 34.0
@export var camera_along := -26.0
@export var camera_up := 30.0
## What the camera looks at: 0 = the home planet, 1 = the star.
@export_range(0.0, 1.0) var look_toward_star := 0.22
## Pinhole focal length in screen px (bigger = more zoomed in).
@export var focal_px := 260.0
## The home planet's on-screen diameter (px).
@export var home_diameter := 112
## The star's true diameter in system-map px (it is far away, so it shrinks with distance).
@export var star_world_diameter := 20.0
## Orbits run this much slower here than on the system map, so the scene feels calm.
@export var time_scale := 0.25
@export_group("Orbit path and trail")
## Dotted line along the home planet's orbit, and the fading trail behind the planet.
@export var path_color := Color(0.62, 0.8, 1.0, 0.45)
## Screen px between path dots.
@export var path_dot_spacing := 6.0
@export var trail_color := Color(0.75, 0.9, 1.0, 0.8)
## How much of the orbit the trail covers behind the planet (radians).
@export var trail_arc := 0.35
## Trail width at the planet (px); it thins to 1 px at the tail.
@export var trail_width_px := 6.0
@export_group("Lens flare")
@export var flare_strength := 0.7
@export var flare_color := Color(1.0, 0.82, 0.5)
@export_group("")

## Light direction depth for the home planet: < 0 lit from behind (crescent), 0 = from the side.
@export var home_light_depth := 0.05

var screen_center := Vector2(200, 150)
var _planets: Array[PlanetInfo] = []
var _home: PlanetInfo
var _home_globe: PlanetGlobe
var _star: StarSprite
var _others := {}          # PlanetInfo -> PlanetSprite
var _time := 0.0
var _star_px := 64.0       # StarSprite build size; resized each frame with set_diameter
var _path: OrbitPathDraw
var _flare: LensFlareDraw


## [param planets]: the system (SolarSystemGen.planets_for). [param home_id]: the landable one.
func setup(planets: Array[PlanetInfo], home_id: StringName, star_seed: int, start_time: float) -> void:
	_planets = planets
	_time = start_time
	for p in planets:
		if p.id == home_id:
			_home = p
	_path = OrbitPathDraw.new()
	_path.name = "OrbitPath"
	_path.z_index = 50          # over the background bodies, under the home planet
	add_child(_path)
	_star = StarSprite.new()
	_star.name = "Star"
	_star.setup(int(_star_px), star_seed)
	add_child(_star)
	for p in planets:
		if p == _home:
			continue
		var s := PlanetSprite.new()
		s.name = "Planet_%s" % p.id
		s.setup(p, maxi(8, p.size_px))
		add_child(s)
		_others[p] = s
	_home_globe = PlanetGlobe.new()
	_home_globe.name = "Home"
	_home_globe.setup(_home, home_diameter)
	add_child(_home_globe)
	_flare = LensFlareDraw.new()
	_flare.name = "LensFlare"
	_flare.z_index = 110
	add_child(_flare)
	_update()


## Where the home planet is on screen (for the zoom into the next stage).
func home_position() -> Vector2:
	return _home_globe.position


func home_radius() -> float:
	return home_diameter * 0.5


func _process(delta: float) -> void:
	_time += delta * time_scale
	_update()


# --- camera and projection ----------------------------------------------------------------------

## Planet position in the orbit plane (x/z), same maths as the system map's orbits.
func _world_pos(p: PlanetInfo) -> Vector3:
	var a := p.orbit_phase + _time * TAU / p.orbit_period_s
	return Vector3(cos(a), 0.0, sin(a)) * p.orbit_radius


func _update() -> void:
	if _home == null:
		return
	var home := _world_pos(_home)
	var out := home.normalized()
	var along := Vector3.UP.cross(out).normalized()   # direction of travel
	var cam := home + out * camera_out + along * camera_along + Vector3.UP * camera_up
	var look := home.lerp(Vector3.ZERO, look_toward_star)
	var forward := (look - cam).normalized()
	var right := forward.cross(Vector3.UP).normalized()
	var up := right.cross(forward)
	var project := func(p: Vector3) -> Vector3:   # -> (screen x, screen y, depth)
		var d := p - cam
		var depth := d.dot(forward)
		if depth <= 0.5:
			return Vector3(0, 0, -1)
		return Vector3(screen_center.x + d.dot(right) / depth * focal_px,
				screen_center.y - d.dot(up) / depth * focal_px, depth)

	# home planet: fixed size, always in front
	var h: Vector3 = project.call(home)
	_home_globe.position = Vector2(h.x, h.y).round()
	_home_globe.z_index = 100
	# star: scaled with distance, behind the planet
	var s: Vector3 = project.call(Vector3.ZERO)
	_star.visible = s.z > 0
	if _star.visible:
		_star.position = Vector2(s.x, s.y).round()
		_star.set_diameter(roundi(star_world_diameter * focal_px / s.z))
		_star.z_index = -int(s.z)
		var to_sun := (_star.position - _home_globe.position).normalized()
		_home_globe.set_light_dir(to_sun, home_light_depth)
	# other planets: scaled with distance, depth sorted
	for p in _others:
		var sprite: PlanetSprite = _others[p]
		var q: Vector3 = project.call(_world_pos(p))
		sprite.visible = q.z > 0
		if not sprite.visible:
			continue
		sprite.position = Vector2(q.x, q.y).round()
		var px: float = p.size_px * focal_px / q.z
		sprite.set_diameter(clampi(roundi(px), 3, 96))
		sprite.z_index = -int(q.z)
		sprite.set_light_dir((_star.position - sprite.position).normalized())

	# orbit path (whole orbit, dotted) and the trail just behind the planet
	var path_pts := PackedVector3Array()
	var steps := 160
	var a0 := _home.orbit_phase + _time * TAU / _home.orbit_period_s
	for i in steps + 1:
		var a := a0 + TAU * i / steps
		path_pts.append(project.call(Vector3(cos(a), 0.0, sin(a)) * _home.orbit_radius))
	var trail_pts := PackedVector3Array()
	for i in 25:
		var a := a0 - trail_arc * i / 24.0      # orbits run with increasing angle: trail is behind
		trail_pts.append(project.call(Vector3(cos(a), 0.0, sin(a)) * _home.orbit_radius))
	_path.set_sun(s, _star.diameter * 0.5)
	_path.show_path(path_pts, trail_pts, home_radius(), path_color, path_dot_spacing, trail_color, trail_width_px)

	# lens flare from the star through the screen centre
	_flare.show_flare(_star.visible, _star.position, screen_center, _star.diameter, flare_color, flare_strength)
