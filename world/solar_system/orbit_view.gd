class_name OrbitView
extends Node2D
## Wall screen stage between the system map and the planet zoom: the camera "locks onto" the
## landable planet's orbit. The planet turns in front of us, the star sits behind it off to one
## side, and the other planets drift by in the background, all from the real orbits.
## Owner: Planets team.
##
## One camera, real distances: the system is flat 3D (orbit plane = x/z, up = y) in system-map
## units (PlanetInfo.orbit_radius, size_px). Every body has a true diameter in those units
## (planets: size_px, star: star_world_diameter) and a measurable distance from the camera
## (camera_distance()). Its on-screen size is always
##     diameter_px = focal_px * true_diameter / distance
## and it is redrawn at that size with set_diameter(), never scaled. So every pixel on the screen
## is the same size, whatever is near or far, and sizes change smoothly as the camera moves.
##
## Camera poses (camera position, look-at point, focal length):
##   overview - far above the star, matching the system map (1 unit = 1 px at the star)
##   lock     - just outside the home orbit, close to the planet, wide lens
##   approach - straight at the planet until it is approach_diameter px across (hands over to
##              the PLANET stage's globe at exactly that size)
## fly_in() goes overview -> lock, fly_to_planet() goes lock -> approach. Both end with
## flight_finished.
##
## Tree after setup():
##   OrbitView
##     OrbitPath   (OrbitPathDraw: the home orbit as a dotted line + a fading trail behind the planet)
##     Star        (StarSprite)
##     Planet_<id> (PlanetSprite for each other planet)
##     Home        (PlanetGlobe: the landable planet in 3D layers, spinning)
##     LensFlare   (LensFlareDraw: soft glow and ghosts from the star, additive)

signal flight_finished

## Draw order (z_index): further = lower. Kept above 0 so nothing slips behind the screen's
## backing, which the parent draws at z 0.
const Z_FAR := 2000
const Z_PATH := 2500
const Z_HOME := 3000
const Z_FLARE := 3500

## Kilometres per system-map unit: Terra is 22 units across and Earth-sized (12,742 km).
const KM_PER_UNIT := 12742.0 / 22.0

@export_group("Lock camera")
## Where the camera sits relative to the home planet: out from the star, along the orbit, and
## above the orbit plane (system-map units).
@export var camera_out := 15.0
@export var camera_along := -11.0
@export var camera_up := 12.5
## What the camera looks at: 0 = the home planet, 1 = the star.
@export_range(0.0, 1.0) var look_toward_star := 0.22
## Focal length in screen px at the lock. Smaller = wider lens: the far star and planets shrink
## compared to the near home planet.
@export var lock_focal_px := 110.0

@export_group("Overview camera")
## Distance from the star when the flight starts. The focal length equals this distance, so
## 1 unit = 1 px at the star, the same scale as the system map.
@export var overview_distance := 1000.0
## How flat the system map draws its orbits (MapScreen.orbit_squash): sets the view angle.
@export_range(0.1, 1.0) var orbit_squash := 0.42

@export_group("Approach")
## The home planet's size (px) when fly_to_planet() ends; the PLANET stage's globe uses it.
@export var approach_diameter := 210

@export_group("Bodies")
## The star's true diameter in system-map units (the system map draws it at this many px).
@export var star_world_diameter := 48.0
## Orbits run this much slower here than on the system map, so the scene feels calm.
@export var time_scale := 0.25
## Light direction depth for the home planet: < 0 lit from behind (crescent), 0 = from the side.
@export var home_light_depth := 0.05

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

var screen_center := Vector2(200, 150)
## The light direction last given to the home planet (the PLANET stage starts from it).
var home_light := Vector2(-0.6, -0.4)

var _planets: Array[PlanetInfo] = []
var _home: PlanetInfo
var _home_globe: PlanetGlobe
var _star: StarSprite
var _others := {}          # PlanetInfo -> PlanetSprite
var _distances := {}       # StringName id (or &"star") -> distance from the camera
var _time := 0.0
var _path: OrbitPathDraw
var _flare: LensFlareDraw
# camera flight: blend from one pose to another (poses are recomputed every frame, because the
# planet keeps moving)
var _pose_from := &"lock"
var _pose_to := &"lock"
var _blend := 1.0
var _flight_seconds := 1.0


## [param planets]: the system (SolarSystemGen.planets_for). [param home_id]: the landable one.
func setup(planets: Array[PlanetInfo], home_id: StringName, star_seed: int, start_time: float) -> void:
	_planets = planets
	_time = start_time
	for p in planets:
		if p.id == home_id:
			_home = p
	_path = OrbitPathDraw.new()
	_path.name = "OrbitPath"
	_path.z_index = Z_PATH      # over the background bodies, under the home planet
	add_child(_path)
	_star = StarSprite.new()
	_star.name = "Star"
	_star.setup(int(star_world_diameter), star_seed)
	add_child(_star)
	for p in planets:
		if p == _home:
			continue
		var s := PlanetSprite.new()
		s.name = "Planet_%s" % p.id
		s.setup(p, maxi(3, p.size_px))
		add_child(s)
		_others[p] = s
	_home_globe = PlanetGlobe.new()
	_home_globe.name = "Home"
	_home_globe.setup(_home, maxi(8, _home.size_px))
	add_child(_home_globe)
	_flare = LensFlareDraw.new()
	_flare.name = "LensFlare"
	_flare.z_index = Z_FLARE
	add_child(_flare)
	_update()


# --- public API ---------------------------------------------------------------------------------

## Fly from the system-map view down to the orbit lock.
func fly_in(seconds := 2.4) -> void:
	_fly(&"overview", &"lock", seconds)


## Fly from the orbit lock straight at the home planet until it is approach_diameter px across.
func fly_to_planet(seconds := 1.6) -> void:
	_fly(&"lock", &"approach", seconds)


func is_flying() -> bool:
	return _blend < 1.0


## Distance from the camera to a planet (by id) or to the star (&"star"), in system-map units.
func camera_distance(id: StringName) -> float:
	return _distances.get(id, -1.0)


## The home planet's distance from the camera in km (for the range readout).
func home_range_km() -> float:
	return camera_distance(_home.id) * KM_PER_UNIT


## Where the home planet is on screen.
func home_position() -> Vector2:
	return _home_globe.position


func home_radius() -> float:
	return _home_globe.diameter * 0.5


func _z_for(depth: float) -> int:
	return clampi(Z_FAR - int(depth), 1, Z_FAR)


func _fly(from: StringName, to: StringName, seconds: float) -> void:
	_pose_from = from
	_pose_to = to
	_flight_seconds = maxf(0.05, seconds)
	_blend = 0.0
	_update()


func _process(delta: float) -> void:
	_time += delta * time_scale
	if _blend < 1.0:
		_blend = minf(1.0, _blend + delta / _flight_seconds)
		if _blend >= 1.0:
			_pose_from = _pose_to
			_update()
			flight_finished.emit()
			return
	_update()


# --- camera poses -------------------------------------------------------------------------------

## Planet position in the orbit plane (x/z), same maths as the system map's orbits.
func _world_pos(p: PlanetInfo) -> Vector3:
	var a := p.orbit_phase + _time * TAU / p.orbit_period_s
	return Vector3(cos(a), 0.0, sin(a)) * p.orbit_radius


## A pose as [camera position, look-at point, focal length in px].
func _pose(pose_name: StringName) -> Array:
	var home := _world_pos(_home)
	var out := home.normalized()
	var along := Vector3.UP.cross(out).normalized()
	var lock_cam := home + out * camera_out + along * camera_along + Vector3.UP * camera_up
	match pose_name:
		&"overview":
			# looking down at the star from the side the system map is drawn from (+z is the
			# bottom of the map), tilted so the orbits squash like the map's
			var tilt := asin(orbit_squash)
			return [Vector3(0.0, sin(tilt), cos(tilt)) * overview_distance, Vector3.ZERO, overview_distance]
		&"approach":
			var dist := lock_focal_px * _home.size_px / float(approach_diameter)
			return [home + (lock_cam - home).normalized() * dist, home, lock_focal_px]
		_:
			return [lock_cam, home.lerp(Vector3.ZERO, look_toward_star), lock_focal_px]


## The camera for this frame: the flight blend between two poses, eased. The focal length is
## blended in log space so the zoom feels even.
func _camera() -> Array:
	var a := _pose(_pose_from)
	if _blend >= 1.0:
		return a
	var b := _pose(_pose_to)
	var t := smoothstep(0.0, 1.0, _blend)
	var cam: Vector3 = (a[0] as Vector3).lerp(b[0], t)
	var look: Vector3 = (a[1] as Vector3).lerp(b[1], t)
	var focal := exp(lerpf(log(float(a[2])), log(float(b[2])), t))
	return [cam, look, focal]


# --- projection ---------------------------------------------------------------------------------

func _update() -> void:
	if _home == null:
		return
	var camera := _camera()
	var cam: Vector3 = camera[0]
	var focal: float = camera[2]
	var forward := ((camera[1] as Vector3) - cam).normalized()
	var right := forward.cross(Vector3.UP).normalized()
	var up := right.cross(forward)
	# -> (screen x, screen y, depth along the view); depth <= 0 = behind the camera
	var project := func(p: Vector3) -> Vector3:
		var d := p - cam
		var depth := d.dot(forward)
		if depth <= 0.5:
			return Vector3(0, 0, -1)
		return Vector3(screen_center.x + d.dot(right) / depth * focal,
				screen_center.y - d.dot(up) / depth * focal, depth)
	# on-screen size from the true size and the measured distance
	var size_px := func(true_diameter: float, world: Vector3, id: StringName) -> int:
		var dist := world.distance_to(cam)
		_distances[id] = dist
		return roundi(focal * true_diameter / maxf(dist, 0.01))

	# home planet: always drawn in front
	var home := _world_pos(_home)
	var h: Vector3 = project.call(home)
	_home_globe.position = Vector2(h.x, h.y).round()
	_home_globe.set_diameter(size_px.call(float(_home.size_px), home, _home.id))
	_home_globe.z_index = Z_HOME
	# star
	var s: Vector3 = project.call(Vector3.ZERO)
	_star.visible = s.z > 0
	var star_px: int = size_px.call(star_world_diameter, Vector3.ZERO, &"star")
	if _star.visible:
		_star.position = Vector2(s.x, s.y).round()
		_star.set_diameter(star_px)
		_star.z_index = _z_for(s.z)
		home_light = (_star.position - _home_globe.position).normalized()
		_home_globe.set_light_dir(home_light, home_light_depth)
	# other planets, depth sorted
	for p in _others:
		var sprite: PlanetSprite = _others[p]
		var world := _world_pos(p)
		var q: Vector3 = project.call(world)
		var px: int = size_px.call(float(p.size_px), world, p.id)
		sprite.visible = q.z > 0 and px < 400
		if not sprite.visible:
			continue
		sprite.position = Vector2(q.x, q.y).round()
		sprite.set_diameter(maxi(2, px))
		sprite.z_index = _z_for(q.z)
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
	_path.set_sun(s, star_px * 0.5)
	_path.show_path(path_pts, trail_pts, home_radius(), path_color, path_dot_spacing, trail_color, trail_width_px)

	# lens flare from the star through the screen centre
	_flare.show_flare(_star.visible, _star.position, screen_center, star_px, flare_color, flare_strength)
