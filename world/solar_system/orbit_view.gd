class_name OrbitView
extends Node2D
## The wall screen's space renderer for the SYSTEM and ORBIT stages (Planets team). One scene,
## one camera: the SYSTEM stage is this view held at the overview pose (looking down on the
## whole system), and REFINE flies the same camera down to "lock onto" the landable planet's
## orbit: the planet turns in front of us, the star sits behind it off to one side, and the
## other planets drift by in the background, all from the real orbits. Nothing is swapped
## between the two stages, so they always look the same.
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
##   lock     - just outside the focus planet's orbit, close to it, wide lens
##   approach - straight at the focus planet until it is approach_diameter px across. This IS
##              the PLANET stage (Luke, Dec 15): the same globe the whole way, while the star,
##              the other planets, orbit dots, trail, belt and flare fade out on the way in.
## The focus planet is the one the camera locks onto: the home (landable) planet by default,
## or any other planet (Luke, Dec 15: "zoom in on any planet"), see set_focus().
## setup(..., start_pose) picks where it starts. fly_in() / fly_to_orbit() go overview -> lock,
## fly_to_planet() goes lock -> approach, fly_back_to_lock() and fly_out() go back the other way.
## All end with flight_finished.
##
## Depth: every body's z_index comes from its distance (nearer = drawn on top), all above 0 so
## nothing ever slips behind the screen's backing. The star hides the far side of the home
## orbit by draw order: dots further than the star go in OrbitPathBack (under it), nearer ones
## in OrbitPathFront (over it).
##
## Tree after setup():
##   OrbitView
##     OrbitPathBack  (OrbitPathDraw: orbit dots further away than the star, under it)
##     Star           (StarSprite)
##     OrbitPathFront (OrbitPathDraw: near orbit dots, over the star)
##     Trail          (OrbitTrailDraw: calm pixel streak behind the home planet)
##     Planet_<id> (PlanetSprite for each other planet)
##     Home        (PlanetGlobe: the landable planet in 3D layers, spinning)
##     AsteroidsBack / AsteroidsFront (AsteroidBeltDraw: the seeded AsteroidBelt's rocks
##                  behind / in front of the star, true size from distance like the planets)
##     LensFlare   (LensFlareDraw: glow, flare shape and ghosts from the star, additive)

signal flight_finished

## Draw order (z_index): further = lower. Kept above 0 so nothing slips behind the screen's
## backing, which the parent draws at z 0.
const Z_FAR := 2000
const Z_PATH_BACK := 1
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
## Planets near the star (any planet can be viewed): the lock camera swings sideways round
## the planet until the star, with this much of its glow (1 = the disc only), sits clear of it.
@export var lock_star_clear := 1.3
## The furthest it swings: how many times camera_along (1 = never swings).
@export_range(1.0, 8.0) var lock_swing_max := 5.0
## Focal length in screen px at the lock. Smaller = wider lens: the far star and planets shrink
## compared to the near home planet.
@export var lock_focal_px := 110.0

@export_group("Overview camera")
## Distance from the star at the overview (SYSTEM stage). Further = flatter perspective, so the
## near side of the orbits is not much bigger than the far side.
@export var overview_distance := 2500.0
## Scale at the overview: 1 = one system unit per screen px at the star. Below 1 zooms out so
## the outer planets stay on the 400 px screen.
@export_range(0.5, 1.5) var overview_zoom := 0.9
## How flat the system map draws its orbits (MapScreen.orbit_squash): sets the view angle.
@export_range(0.1, 1.0) var orbit_squash := 0.42
## Orbit speed at the overview (1 = the system's real periods). Blends to time_scale as the
## camera locks on.
@export var overview_time_scale := 1.0
## Dotted orbits of the other planets: same dots as the home orbit at this opacity (0..1),
## shown at the overview and faded out on the way to the lock.
@export_range(0.0, 1.0) var other_orbit_alpha := 0.6

@export_group("Approach")
## The focus planet's size (px) when fly_to_planet() ends (the PLANET stage).
@export var approach_diameter := 210
## Everything but the focus planet (star, other planets, dots, trail, belt, flare) is fully
## faded once the approach is this far along (0..1).
@export_range(0.1, 1.0) var approach_fade_end := 0.8
## Extra zoom on top of the approach pose: 1 = approach_diameter. MapScreen raises it to close
## in on the pole before the REGION map.
var approach_zoom := 1.0

@export_group("Asteroid belt")
## Rocks in the belt (seeded from the "asteroids" stream). The belt sits outside every
## planet's orbit (Luke, Dec 15; see AsteroidBelt).
@export var belt_rocks := 360
## A rock's true size range in system units (Terra is 22 across), so they come out 1-3 px.
@export var belt_rock_size := Vector2(0.15, 0.6)
## Space between the outermost planet's edge and the belt's inner edge, and the belt's width
## (system units). Then how far rocks stray above or below the orbit plane (system units).
@export var belt_gap := 18.0
@export var belt_band := 22.0
@export var belt_thickness := 1.5
## Rocks are never drawn bigger than this (px), and rocks closer to the camera than this
## (system units) are skipped, so no asteroid ever looms in front of the camera.
@export var belt_max_px := 3
@export var belt_min_distance := 10.0
## Rocks smaller than this on screen (px) are not drawn at all; between this and 1 px they are
## one faint pixel (fainter the smaller), so the belt thins out smoothly with distance.
@export_range(0.05, 1.0) var belt_min_px := 0.2
## Large asteroids in the belt that can be selected and orbited like a planet (Deep-Fold
## Asteroid sprites, no orbit path). How many, and their true size range (system units).
@export var large_asteroids := Vector2i(3, 5)
@export var large_asteroid_size := Vector2i(4, 7)
## Large asteroids never draw smaller than this (px), so they stay visible and clickable from
## the system overview. Their true size by distance takes over once they are bigger.
@export var large_asteroid_min_px := 3

@export_group("Bodies")
## The star's true diameter in system-map units (the system map draws it at this many px).
@export var star_world_diameter := 48.0
## Orbits run this much slower here than on the system map, so the scene feels calm.
@export var time_scale := 0.25
## Planet lighting (phases from the real sun direction, rim light, eclipse corona) is tuned in
## the shared resource world/solar_system/lighting/planet_lighting.tres.

@export_group("Orbit path")
## Dotted orbit lines. Dots are fixed in space round the star (they never slide along the
## orbit), so they only move on screen when the camera moves: at the orbit lock the camera
## rides with the planet, and the dots stream past at the planet's own orbital speed.
@export var path_color := Color(0.62, 0.8, 1.0, 0.7)
## Distance between dots along an orbit (system units). Same spacing on every orbit.
@export var path_dot_spacing := 5.0
## ORBIT view only: dots on an orbit smaller than the home planet's are packed this much
## closer (times home radius / orbit radius, whole steps), so inner orbits look as solid as the
## home orbit. 0 = off. The SYSTEM overview always uses path_dot_spacing.
@export_range(0.0, 2.0) var path_lock_density := 1.0
## A dot's true size in system units; drawn 1-3 px depending on distance.
@export var path_dot_size := 1.0
## Dots fade with their distance round the orbit from their planet: full at the planet, this
## much (0..1) on the far side.
@export_range(0.0, 1.0) var path_far_alpha := 0.1
## Angle from the planet (radians) at which the dots reach path_far_alpha (PI = far side).
@export_range(0.1, 3.15) var path_fade_angle := 2.6
## Dots behind the star vanish within this many star radii of its centre (covers the corona
## and glow, so no dots show through the sun).
@export var path_sun_clear := 1.8
## At the orbit lock the far part of the orbit flattens into a nearly straight line through
## the sun. Dots fade out as the line straightens (Luke, Dec 15). Measured as how far a dot is
## from the camera across the orbit plane, compared with the sun (1 = as far as the sun, so the
## line is level with it on screen). Fully shown up to path_hide_depth.x, gone from
## path_hide_depth.y. Lower x for a longer, softer fall-off; lower y to hide more of the line.
## The SYSTEM overview keeps whole rings (the fade is weighted by the lock).
@export var path_hide_depth := Vector2(0.6, 0.95)

@export_group("Trail")
## A calm streak along the orbit behind the home planet (OrbitTrailDraw), a little thicker
## than the path dots. Head = at the planet, tail = the end.
@export var trail_head_color := Color(0.78, 0.9, 1.0, 0.75)
@export var trail_tail_color := Color(0.45, 0.62, 0.95, 0.35)
## How much of the orbit the trail covers behind the planet (radians).
@export var trail_arc := 0.45
## Trail width compared to a path dot at the same distance (1 = same as the dots).
@export_range(1.0, 4.0) var trail_thickness := 2.0
## Widest the trail may draw (px).
@export var trail_max_px := 6.0
## Brightness steps (pixel-art banding) and lanes that gust independently.
@export_range(2, 8) var trail_levels := 3
@export_range(1, 6) var trail_lanes := 1
## Wind: gust speed down the trail (px/s), gust length (px), sideways sway at the tail (0..1).
@export var trail_gust_speed := 10.0
@export var trail_gust_length := 26.0
@export_range(0.0, 1.0) var trail_sway := 0.15
## Keeps the trail's centre lit while it gusts, so it reads as one streak (0..1).
@export_range(0.0, 1.0) var trail_core := 0.85
## Trail redraws per second (stepped like hand animation; lower is cheaper).
@export var trail_fps := 12.0

@export_group("Lens flare")
@export var flare_strength := 0.7
## Flare strength in the SYSTEM (overview) view, as a fraction of flare_strength. The flare
## blends from this up to full as the camera flies down to the orbit lock.
@export_range(0.0, 1.0) var flare_overview_strength := 0.6
@export var flare_color := Color(1.0, 0.82, 0.5)
## Follow the player's Settings (Display > Sun flare / Sun effects). Off = use the exports in
## this group (handy when tuning in the editor).
@export var sun_follow_settings := true
## Shape drawn over the sun's glow (presets copy Luke's reference sheet; STREAK = the original
## horizontal line). Preview them all in world/solar_system/flare_shapes/flare_preview.tscn.
@export var flare_shape := FlareShape.X_STAR
## Your own LensFlareShape (.tres); when set it replaces the preset above.
@export var flare_shape_custom: LensFlareShape
## The original Pixel Planets sun effects (StarSprite.set_effects): drifting sunspots, glow
## blobs behind the sun and curling storm flares on its rim.
@export var sun_sunspots := false
@export var sun_blobs := false
@export var sun_storms := false
@export_group("")

## Flare shape presets, in the order of Luke's reference sheet (row by row).
enum FlareShape { STREAK, X_STAR, SCOPE_RINGS, BURST, SCATTERED, SPARKLE_STAR, SOFT_STAR, RING_CROSS, LONG_STAR, RING_SPIKES }
const FLARE_SHAPE_FILES := {
	FlareShape.X_STAR: "res://world/solar_system/flare_shapes/01_x_star.tres",
	FlareShape.SCOPE_RINGS: "res://world/solar_system/flare_shapes/02_scope_rings.tres",
	FlareShape.BURST: "res://world/solar_system/flare_shapes/03_burst.tres",
	FlareShape.SCATTERED: "res://world/solar_system/flare_shapes/04_scattered.tres",
	FlareShape.SPARKLE_STAR: "res://world/solar_system/flare_shapes/05_sparkle_star.tres",
	FlareShape.SOFT_STAR: "res://world/solar_system/flare_shapes/06_soft_star.tres",
	FlareShape.RING_CROSS: "res://world/solar_system/flare_shapes/07_ring_cross.tres",
	FlareShape.LONG_STAR: "res://world/solar_system/flare_shapes/08_long_star.tres",
	FlareShape.RING_SPIKES: "res://world/solar_system/flare_shapes/09_ring_spikes.tres",
}

var screen_center := Vector2(200, 150)
## The light direction last given to the home planet (the PLANET stage starts from it):
## screen direction (x right, y down) and its 3D form in the planet's view frame.
var home_light := Vector2(-0.6, -0.4)
var home_light_3d := Vector3(-0.6, 0.4, 0.25)

var _planets: Array[PlanetInfo] = []
var _home: PlanetInfo
var _home_globe: PlanetGlobe
var _focus: PlanetInfo     # the planet the lock / approach camera is on (home by default)
var _belt := AsteroidBelt.new()
var _belt_back: AsteroidBeltDraw
var _belt_front: AsteroidBeltDraw
var _star: StarSprite
var _others := {}          # PlanetInfo -> PlanetSprite
var _distances := {}       # StringName id (or &"star") -> distance from the camera
var _time := 0.0
var _path_back: OrbitPathDraw
var _path_front: OrbitPathDraw
var _trail: OrbitTrailDraw
var _screen := {}          # PlanetInfo -> Vector3(screen x, screen y, radius px), visible bodies
var _flare: LensFlareDraw
## The flare shape this system's seed rolled (stream "sun_flare"), used in seed-driven mode.
var _seeded_flare_shape := FlareShape.X_STAR
# camera flight: blend from one pose to another (poses are recomputed every frame, because the
# planet keeps moving)
## The camera's right / up / forward from the last update (Starfield turns the sky with it).
var _cam_basis := Basis(Vector3.RIGHT, Vector3.UP, Vector3.FORWARD)
var _pose_from := &"lock"
var _pose_to := &"lock"
var _blend := 1.0
var _flight_seconds := 1.0


## [param planets]: the system (SolarSystemGen.planets_for). [param home_id]: the landable one.
## [param start_pose]: &"overview" (SYSTEM stage) or &"lock" (ORBIT stage).
func setup(planets: Array[PlanetInfo], home_id: StringName, star_seed: int, start_time: float,
		start_pose: StringName = &"lock") -> void:
	_planets = planets
	_time = start_time
	_pose_from = start_pose
	_pose_to = start_pose
	for p in planets:
		if p.id == home_id:
			_home = p
	_focus = _home
	var tree := Engine.get_main_loop() as SceneTree
	var world_seed = tree.root.get_node_or_null("WorldSeed") if tree else null
	var rng: RandomNumberGenerator
	if world_seed:
		rng = world_seed.rng("asteroids")
	else:
		rng = RandomNumberGenerator.new()
		rng.seed = hash("asteroids")
	_belt.build(planets, rng, belt_rocks, belt_rock_size, belt_gap, belt_band, belt_thickness)
	var large_rng: RandomNumberGenerator
	if world_seed:
		large_rng = world_seed.rng("asteroids:large")
	else:
		large_rng = RandomNumberGenerator.new()
		large_rng.seed = hash("asteroids:large")
	_belt.build_large(large_rng, large_rng.randi_range(large_asteroids.x, large_asteroids.y),
			large_asteroid_size, star_seed)
	_path_back = OrbitPathDraw.new()
	_path_back.name = "OrbitPathBack"
	_path_back.z_index = Z_PATH_BACK
	add_child(_path_back)
	_belt_back = AsteroidBeltDraw.new()
	_belt_back.name = "AsteroidsBack"
	_belt_back.z_index = Z_PATH_BACK
	add_child(_belt_back)
	_star = StarSprite.new()
	_star.name = "Star"
	_star.setup(int(star_world_diameter), star_seed)
	_apply_sun_effects()
	var settings := _settings_node()
	if settings:
		settings.changed.connect(func(key: StringName) -> void:
			if String(key).begins_with("sun_"):
				_apply_sun_effects())
	add_child(_star)
	_path_front = OrbitPathDraw.new()
	_path_front.name = "OrbitPathFront"
	add_child(_path_front)
	_belt_front = AsteroidBeltDraw.new()
	_belt_front.name = "AsteroidsFront"
	add_child(_belt_front)
	_trail = OrbitTrailDraw.new()
	_trail.name = "Trail"
	add_child(_trail)
	for p in planets + _belt.large:
		if p == _home:
			continue
		var s := PlanetSprite.new()
		s.name = ("Asteroid_%s" if _is_minor(p) else "Planet_%s") % p.id
		s.setup(p, maxi(3, p.size_px))
		add_child(s)
		_others[p] = s
	_home_globe = PlanetGlobe.new()
	_home_globe.name = "Home"
	_home_globe.setup(_home, maxi(8, _home.size_px))
	add_child(_home_globe)
	# start building the sharper surface map for the PLANET stage now, so it is ready on arrival
	_home_globe.prewarm_detail(approach_diameter)
	# seed-driven flare: one of the nine reference shapes (not the old streak) per system
	_seeded_flare_shape = Seeds.rng(star_seed, "sun_flare").randi_range(FlareShape.X_STAR, FlareShape.RING_SPIKES) as FlareShape
	_flare = LensFlareDraw.new()
	_flare.name = "LensFlare"
	_flare.z_index = Z_FLARE
	add_child(_flare)
	VisualTuning.attach(self, &"orbit_view")   # Settings > Visuals sliders
	_update()


# --- public API ---------------------------------------------------------------------------------

## Which preset the sun flare shows now: the player's Settings choice (seed-driven = the shape
## this system's seed rolled, or the shape they picked), else the flare_shape export.
func current_flare_shape() -> FlareShape:
	var settings := _settings_node()
	if sun_follow_settings and settings:
		if settings.get_value(&"sun_flare_mode") == 1:   # Settings.FlareMode.PICK
			return settings.get_value(&"sun_flare_shape")
		return _seeded_flare_shape
	return flare_shape


## The Settings autoload, or null (tests, -s scripts). Looked up from the scene tree's root, so it
## also works while this view is still being set up and is not in the tree yet.
func _settings_node() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Settings") if tree else null


## Turns the star's original Pixel Planets effects on or off (Settings, else the exports).
func _apply_sun_effects() -> void:
	var settings := _settings_node()
	if sun_follow_settings and settings:
		_star.set_effects(settings.get_value(&"sun_sunspots"), settings.get_value(&"sun_blobs"),
				settings.get_value(&"sun_storms"))
	else:
		_star.set_effects(sun_sunspots, sun_blobs, sun_storms)


## The LensFlareShape in use: the custom one if set, else the current preset (null = streak).
func flare_shape_resource() -> LensFlareShape:
	if flare_shape_custom:
		return flare_shape_custom
	var which := current_flare_shape()
	if FLARE_SHAPE_FILES.has(which):
		return load(FLARE_SHAPE_FILES[which])   # ResourceLoader caches it after the first load
	return null


## The camera's orientation this frame: x = right, y = up, z = forward (toward what it looks at).
## MapScreen hands it to the Starfield so the stars stay planted in space.
func camera_basis() -> Basis:
	return _cam_basis


## Fly from the system-map view down to the orbit lock.
func fly_in(seconds := 2.4) -> void:
	_fly(&"overview", &"lock", seconds)


## Fly from the system-map view down to the orbit lock of any planet (by id).
func fly_to_orbit(id: StringName, seconds := 2.4) -> void:
	set_focus(id)
	_fly(&"overview", &"lock", seconds)


## Fly from the orbit lock back up to the system-map view.
func fly_out(seconds := 2.0) -> void:
	_fly(&"lock", &"overview", seconds)


## Fly from the orbit lock straight at the focus planet until it is approach_diameter px
## across, fading out everything else (the PLANET stage).
func fly_to_planet(seconds := 1.6) -> void:
	_fly(&"lock", &"approach", seconds)


## Back out from the PLANET stage to the orbit lock, fading everything back in.
func fly_back_to_lock(seconds := 1.2) -> void:
	_fly(&"approach", &"lock", seconds)


## Which planet the lock and approach poses frame. Only change it at the overview.
func set_focus(id: StringName) -> void:
	for p in _planets + _belt.large:
		if p.id == id:
			_focus = p
	_update()


func focus() -> PlanetInfo:
	return _focus


## The large belt asteroids: selectable and orbitable like planets, but not planets (no orbit
## path, not in the planet list). MapScreen labels them on hover.
func minor_bodies() -> Array[PlanetInfo]:
	return _belt.large


func _is_minor(p: PlanetInfo) -> bool:
	return _belt.large.has(p)


## The landable planet's globe (the PLANET stage turns on its grid and flight path).
func home_globe() -> PlanetGlobe:
	return _home_globe


func is_flying() -> bool:
	return _blend < 1.0


## Distance from the camera to a planet (by id) or to the star (&"star"), in system-map units.
func camera_distance(id: StringName) -> float:
	return _distances.get(id, -1.0)


## The home planet's distance from the camera in km (for the range readout).
func home_range_km() -> float:
	return camera_distance(_home.id) * KM_PER_UNIT


## The focus planet's distance from the camera in km.
func focus_range_km() -> float:
	return camera_distance(_focus.id) * KM_PER_UNIT


## Where the home planet is on screen.
func home_position() -> Vector2:
	return _home_globe.position


func home_radius() -> float:
	return _home_globe.diameter * 0.5


## Where a body is on screen and how big: Vector3(x, y, radius px), or radius -1 when hidden.
func body_screen(p: PlanetInfo) -> Vector3:
	return _screen.get(p, Vector3(0, 0, -1))


## The planet under a screen point (system view clicks and hover), or null.
func body_at(pos: Vector2) -> PlanetInfo:
	var best: PlanetInfo = null
	var best_z := -1
	for p: PlanetInfo in _screen:
		var b: Vector3 = _screen[p]
		if pos.distance_to(Vector2(b.x, b.y)) < maxf(b.z, 6.0) + 3.0:
			var z := _home_globe.z_index if p == _home else (_others[p] as Node2D).z_index
			if z > best_z:
				best = p
				best_z = z
	return best


## 0 at the lock or overview, 1 at the approach (the PLANET stage), blended during a flight.
func approach_amount() -> float:
	var a := 1.0 if _pose_from == &"approach" else 0.0
	var b := 1.0 if _pose_to == &"approach" else 0.0
	return lerpf(a, b, smoothstep(0.0, 1.0, _blend))


## How much everything except the focus planet still shows: 1 until the approach, 0 by
## approach_fade_end of it.
func surroundings_alpha() -> float:
	return 1.0 - smoothstep(0.0, approach_fade_end, approach_amount())


## 0 at the overview, 1 at the lock or approach (blended during a flight).
func lock_amount() -> float:
	var a := 0.0 if _pose_from == &"overview" else 1.0
	var b := 0.0 if _pose_to == &"overview" else 1.0
	return lerpf(a, b, smoothstep(0.0, 1.0, _blend))


## Draw order from distance: nearer = higher z. Spread over 2..Z_FAR across the deepest the
## overview can see, so depth sorting works at every pose.
func _z_for(depth: float) -> int:
	return clampi(Z_FAR - int(depth / (overview_distance * 1.3) * (Z_FAR - 2)), 2, Z_FAR)


func _fly(from: StringName, to: StringName, seconds: float) -> void:
	_pose_from = from
	_pose_to = to
	_flight_seconds = maxf(0.05, seconds)
	_blend = 0.0
	_update()


func _process(delta: float) -> void:
	_time += delta * lerpf(overview_time_scale, time_scale, lock_amount())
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


## [classic light, rim light on] from the player's Settings (Visuals > Planets); real sun
## light with the rim when there are no Settings (tests, previews) or sun_follow_settings is off.
func _light_settings() -> Array:
	var settings := _settings_node()
	if sun_follow_settings and settings:
		return [settings.get_value(&"planet_light_mode") == 1, settings.get_value(&"planet_rim_light")]
	return [false, true]


## The old look: lit side-on from the sun's screen direction (no phases).
static func _classic_light(screen_dir: Vector2) -> Vector3:
	var d := screen_dir.normalized() if screen_dir.length() > 0.001 else Vector2(-0.6, -0.4).normalized()
	return Vector3(d.x, -d.y, 0.25).normalized()


## A pose as [camera position, look-at point, focal length in px].
## The lock and approach poses frame the focus planet. Their offsets are tuned for the home
## planet and scaled by the focus planet's size, so any planet fills the view the same way.
func _pose(pose_name: StringName) -> Array:
	var home := _world_pos(_focus)
	var k := float(_focus.size_px) / maxf(1.0, _home.size_px)
	var out := home.normalized()
	var along := Vector3.UP.cross(out).normalized()
	var lock_cam := _lock_camera(home, out, along, k)
	match pose_name:
		&"overview":
			# looking down at the star from the side the system map is drawn from (+z is the
			# bottom of the map), tilted so the orbits squash like the map's
			var tilt := asin(orbit_squash)
			return [Vector3(0.0, sin(tilt), cos(tilt)) * overview_distance, Vector3.ZERO, overview_distance * overview_zoom]
		&"approach":
			var dist := lock_focal_px * _focus.size_px / (float(approach_diameter) * approach_zoom)
			return [home + (lock_cam - home).normalized() * dist, home, lock_focal_px]
		_:
			# look a little toward the star (scaled like the camera offsets)
			var look := home - out * (look_toward_star * _home.orbit_radius * k)
			return [lock_cam, look, lock_focal_px]


## Where the lock camera sits for a focus planet at [param home]: the tuned offset (scaled by
## the planet's size, k), swung round the planet along its orbit until the star sits clear of
## it on screen. Inner planets see a big star right behind them from the tuned spot (Luke,
## Dec 15: any planet's orbit view); the swing keeps the distance, so the planet's size holds.
func _lock_camera(home: Vector3, out: Vector3, along: Vector3, k: float) -> Vector3:
	var offset := out * camera_out + along * camera_along + Vector3.UP * camera_up
	var dist := offset.length() * k
	var planet_r := _focus.size_px * 0.55          # with its atmosphere
	var star_r := star_world_diameter * 0.5 * lock_star_clear
	var cam := home + offset.normalized() * dist
	var swing := 1.0
	while swing <= lock_swing_max:
		cam = home + (out * camera_out + along * camera_along * swing + Vector3.UP * camera_up).normalized() * dist
		var to_planet := home - cam
		var to_star := -cam
		var gap := to_planet.angle_to(to_star)
		var needed := asin(minf(1.0, planet_r / to_planet.length())) + asin(minf(1.0, star_r / to_star.length()))
		if gap >= needed:
			break
		swing += 0.25
	return cam


## The camera for this frame: the flight blend between two poses, eased. The focal length is
## zoom is blended in log space so it feels even and never pulls back.
func _camera() -> Array:
	var a := _pose(_pose_from)
	if _blend >= 1.0:
		return a
	var b := _pose(_pose_to)
	var t := smoothstep(0.0, 1.0, _blend)
	var cam: Vector3 = (a[0] as Vector3).lerp(b[0], t)
	var look: Vector3 = (a[1] as Vector3).lerp(b[1], t)
	# Blend the zoom (focal / distance to the look point), not the focal length, in log space,
	# so whatever we look at only ever grows during the flight: no pull-back before the swoop.
	var zoom_a := float(a[2]) / maxf(0.01, (a[0] as Vector3).distance_to(a[1]))
	var zoom_b := float(b[2]) / maxf(0.01, (b[0] as Vector3).distance_to(b[1]))
	var zoom := exp(lerpf(log(zoom_a), log(zoom_b), t))
	return [cam, look, zoom * cam.distance_to(look)]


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
	_cam_basis = Basis(right, up, forward)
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

	_screen.clear()
	var lock := lock_amount()
	# everything but the focus planet fades out on the approach (the PLANET stage)
	var around := surroundings_alpha()
	# star
	var s: Vector3 = project.call(Vector3.ZERO)
	_star.visible = s.z > 0 and around > 0.01
	_star.modulate.a = around
	var star_px: int = size_px.call(star_world_diameter, Vector3.ZERO, &"star")
	if _star.visible:
		_star.position = Vector2(s.x, s.y).round()
		_star.set_diameter(star_px)
		_star.z_index = _z_for(s.z)
	_path_front.z_index = _star.z_index + 1
	_belt_front.z_index = _star.z_index + 1
	_trail.z_index = _star.z_index + 1
	# home planet, depth sorted like everything else (at the lock it is the nearest body)
	var home := _world_pos(_home)
	var h: Vector3 = project.call(home)
	_home_globe.position = Vector2(h.x, h.y).round()
	_home_globe.set_diameter(size_px.call(float(_home.size_px), home, _home.id))
	_home_globe.z_index = _z_for(h.z) + 1
	var home_alpha := 1.0 if _focus == _home else around
	_home_globe.visible = h.z > 0 and home_alpha > 0.01
	_home_globe.modulate.a = home_alpha
	if _home_globe.visible:
		_screen[_home] = Vector3(_home_globe.position.x, _home_globe.position.y, home_radius())
	# light: the real sun direction in each planet's view frame (phases), plus how much of the
	# star it covers on screen (eclipse: rim + corona, and the lens flare dims)
	var lit := PlanetLighting.shared()
	var light_settings := _light_settings()
	var classic: bool = light_settings[0]
	var rim_on: bool = light_settings[1]
	var star_r := star_px * 0.5
	var sun_covered := 0.0
	home_light_3d = PlanetLighting.view_light(home, Vector3.ZERO, cam, right, up)
	if classic:
		home_light_3d = _classic_light(_star.position - _home_globe.position)
	home_light = Vector2(home_light_3d.x, -home_light_3d.y).normalized()
	var home_eclipse := 0.0
	if _star.visible and h.z < s.z:
		home_eclipse = PlanetLighting.coverage(_home_globe.position, home_radius(), _star.position, star_r)
	sun_covered = maxf(sun_covered, home_eclipse)
	var home_min := lit.home_min_z
	if _pose_to == &"approach":       # ease into the PLANET stage's front light
		home_min = lerpf(home_min, lit.planet_stage_min_z, smoothstep(0.0, 1.0, _blend))
	_home_globe.set_sun(home_light_3d, home_eclipse, home_min, rim_on and not classic)
	# other planets, depth sorted
	for p in _others:
		var sprite: PlanetSprite = _others[p]
		var world := _world_pos(p)
		var q: Vector3 = project.call(world)
		var px: int = size_px.call(float(p.size_px), world, p.id)
		var alpha := 1.0 if p == _focus else around
		sprite.visible = q.z > 0 and px < 400 and alpha > 0.01
		if not sprite.visible:
			continue
		sprite.modulate.a = alpha
		sprite.position = Vector2(q.x, q.y).round()
		if _is_minor(p):
			px = maxi(large_asteroid_min_px, px)
		sprite.set_diameter(maxi(2, px))
		sprite.z_index = _z_for(q.z)
		var eclipse := 0.0
		if _star.visible and q.z < s.z:
			eclipse = PlanetLighting.coverage(sprite.position, maxi(2, px) * 0.5, _star.position, star_r)
		sun_covered = maxf(sun_covered, eclipse)
		var light := _classic_light(_star.position - sprite.position) if classic \
				else PlanetLighting.view_light(world, Vector3.ZERO, cam, right, up)
		sprite.set_sun(light, eclipse, rim_on and not classic)
		_screen[p] = Vector3(sprite.position.x, sprite.position.y, maxi(2, px) * 0.5)

	var a0 := _focus.orbit_phase + _time * TAU / _focus.orbit_period_s   # focus planet's angle
	var focus_screen := body_screen(_focus)
	# orbit dots: the focus planet's orbit always, other orbits at the overview (faded out as we
	# lock on); all of them fade out on the approach
	var back := PackedVector4Array()
	var front := PackedVector4Array()
	var sun := Vector2(s.x, s.y)
	var sun_clear := star_px * 0.5 * path_sun_clear
	var others_alpha := 1.0 - lock
	var cam_flat := Vector2(cam.x, cam.z)    # camera over the orbit plane
	var sun_flat_dist := maxf(0.01, cam_flat.length())
	for p in _planets:
		var is_focus := p == _focus
		if (not is_focus and others_alpha <= 0.01) or around <= 0.01:
			continue
		var tint := (1.0 if is_focus else others_alpha * other_orbit_alpha) * around
		var a_planet := p.orbit_phase + _time * TAU / p.orbit_period_s
		var body := body_screen(p)
		var n := maxi(8, roundi(TAU * p.orbit_radius / maxf(0.5, path_dot_spacing)))
		# At the lock, small orbits get extra dots in between so they read as a line like the
		# home orbit does (Luke, Dec 15). Every k-th dot is an overview dot; the in-between ones
		# fade in with the lock, so nothing pops and the SYSTEM overview is unchanged.
		var k := 1
		if is_focus and lock > 0.0:
			k = clampi(roundi(path_lock_density * _home.orbit_radius / maxf(0.01, p.orbit_radius)), 1, 8)
		for j in n * k:
			var ang := TAU * j / (n * k)      # fixed in space: dots never slide along the orbit
			var extra := 1.0 if j % k == 0 else lock   # in-between dots only at the lock
			var q: Vector3 = project.call(Vector3(cos(ang), 0.0, sin(ang)) * p.orbit_radius)
			if q.z <= 0.0:
				continue
			var pos := Vector2(q.x, q.y)
			if body.z > 0.0 and pos.distance_to(Vector2(body.x, body.y)) < body.z + 2.0:
				continue      # under the planet itself
			var behind_sun := q.z > s.z and s.z > 0.0
			if behind_sun and pos.distance_to(sun) < sun_clear:
				continue      # no dots through the sun
			var from_planet := absf(wrapf(ang - a_planet, -PI, PI))   # 0 at the planet .. PI
			var alpha := lerpf(1.0, path_far_alpha, smoothstep(0.0, path_fade_angle, from_planet)) * tint * extra
			# at the lock, dots fade out as they get as far away as the sun, where the orbit
			# flattens into a line through it
			var depth := cam_flat.distance_to(Vector2(cos(ang), sin(ang)) * p.orbit_radius) / sun_flat_dist
			alpha *= lerpf(1.0, 1.0 - smoothstep(path_hide_depth.x, path_hide_depth.y, depth), lock)
			if alpha < 0.02:
				continue
			var dot_px := clampf(roundf(focal * path_dot_size / q.z), 1.0, 3.0)
			var dot := Vector4(pos.x, pos.y, dot_px, alpha)
			if behind_sun:
				back.append(dot)
			else:
				front.append(dot)
	_path_back.show_dots(back, path_color)
	_path_front.show_dots(front, path_color)

	# trail: samples along the orbit behind the planet, width from the true size and distance
	var trail := PackedVector4Array()
	var m := 40
	for i in m:
		var u := float(i) / (m - 1)
		var ang := a0 - trail_arc * u          # orbits run with increasing angle: trail is behind
		var q: Vector3 = project.call(Vector3(cos(ang), 0.0, sin(ang)) * _focus.orbit_radius)
		var dot_px := clampf(focal * path_dot_size / q.z, 1.0, 3.0) if q.z > 0.0 else 0.0
		var w := dot_px * trail_thickness if q.z > 0.0 else -1.0
		trail.append(Vector4(q.x, q.y, w, u))
	_trail.head_color = trail_head_color
	_trail.tail_color = trail_tail_color
	_trail.levels = trail_levels
	_trail.lanes = trail_lanes
	_trail.gust_speed = trail_gust_speed
	_trail.gust_length = trail_gust_length
	_trail.sway = trail_sway
	_trail.core = trail_core
	_trail.redraw_fps = trail_fps
	_trail.max_width_px = trail_max_px
	_trail.modulate.a = around
	# no orbit streak behind a large asteroid (Luke: they have no orbit path)
	_trail.visible = around > 0.01 and not _is_minor(_focus)
	_trail.show_trail(trail, Vector2(focus_screen.x, focus_screen.y), maxf(focus_screen.z, 1.0))

	_update_belt(project, cam, focal, s, around)
	# lens flare from the star through the screen centre (fainter in the SYSTEM overview)
	_flare.shape = flare_shape_resource()
	var flare_left := 1.0 - sun_covered * lit.flare_dim      # a planet over the sun dims the flare
	_flare.show_flare(_star.visible, _star.position, screen_center, star_px, flare_color, flare_strength * lerpf(flare_overview_strength, 1.0, lock) * around * flare_left)


## Asteroid belt rocks: projected like the planets, sized from their true size and distance,
## split behind / in front of the star like the orbit dots. Rocks hidden behind a planet are
## left out (the rocks are drawn on one layer per side of the star, so draw order alone can't
## hide them). Sub-pixel rocks are passed with their fractional size and drawn faint.
func _update_belt(project: Callable, cam: Vector3, focal: float, star: Vector3, alpha: float) -> void:
	var back := PackedVector4Array()
	var front := PackedVector4Array()
	if alpha > 0.01:
		# planets that can hide rocks: Vector4(screen x, screen y, radius px, camera distance)
		var blockers := PackedVector4Array()
		for p: PlanetInfo in _screen:
			var b: Vector3 = _screen[p]
			if b.z >= 1.0:
				blockers.append(Vector4(b.x, b.y, b.z, camera_distance(p.id)))
		var max_x := screen_center.x * 2.0 + 4.0
		var max_y := screen_center.y * 2.0 + 4.0
		for i in _belt.count():
			var world := _belt.position(i, _time)
			var dist := world.distance_to(cam)
			if dist < belt_min_distance:
				continue
			var px := focal * _belt.sizes[i] / dist
			if px < belt_min_px:
				continue      # too far to see
			var q: Vector3 = project.call(world)
			if q.z <= 0.0 or q.x < -4.0 or q.y < -4.0 or q.x > max_x or q.y > max_y:
				continue
			var pos := Vector2(q.x, q.y)
			var hidden := false
			for b in blockers:
				if dist > b.w and pos.distance_to(Vector2(b.x, b.y)) < b.z:
					hidden = true
					break
			if hidden:
				continue
			var size := minf(px, float(belt_max_px)) if px >= 1.0 else px
			var rock := Vector4(q.x, q.y, size, _belt.shades[i])
			if star.z > 0.0 and q.z > star.z:
				back.append(rock)
			else:
				front.append(rock)
	for layer: AsteroidBeltDraw in [_belt_back, _belt_front]:
		layer.modulate.a = alpha
		layer.visible = alpha > 0.01
	var star_pos := Vector2(star.x, star.y)
	_belt_back.show_rocks(back, star_pos)
	_belt_front.show_rocks(front, star_pos)
