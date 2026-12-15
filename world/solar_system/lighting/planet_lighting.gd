class_name PlanetLighting
extends Resource
## How planets in space are lit by their star (Planets team). One shared resource,
## planet_lighting.tres, used by OrbitView, PlanetSprite and PlanetGlobe: open it in the
## inspector to tune every planet at once.
##
## The light is a 3D vector in the planet's *view frame*: x = screen right, y = screen up,
## z = towards the camera. Its z is cos(phase angle):
##   z =  1  sun behind the camera -> full disc lit
##   z =  0  sun to the side       -> half lit
##   z = -1  sun behind the planet -> only an edge (rim) of light, an eclipse if it covers the sun
##
## Planet-to-planet shadows are NOT built yet. Hook for later: OrbitView already knows every
## body's world position and screen disc, so a caster list (screen centre, radius, softness)
## can be passed to PlanetRimLight the same way `eclipse` is, and the rim shader can darken the
## part of the disc inside each caster's shadow cone.

@export_group("Phases")
## Deep-Fold palettes never go very dark, so a backlit Deep-Fold planet is shaded towards
## night_color by up to this much (0..1) as the sun goes behind it: the silhouette reads
## against the star. (The 3D globe and Earth-like sprites are truly lit and skip this.)
@export_range(0.0, 1.0) var backlit_shade := 0.35
@export var night_color := Color(0.02, 0.02, 0.06)
## Smallest lit amount (0..1) a planet keeps at any phase, so far-side planets still read.
## 0 = true physics (a planet with the sun right behind it is black apart from its rim).
## Luke (Dec 15): cheat a little so backlit planets keep some detail, hence 0.15 not 0.
@export_range(0.0, 1.0) var phase_floor := 0.15
## "Fill light" on the night side, a cheat with no real source: how much of its day colour
## the 3D globe's dark side keeps (0 = black night, real; the old look was 0.04).
@export_range(0.0, 1.0) var night_fill := 0.22
## Deep-Fold planets light by distance from a point in UV space. These are that point's
## distance from the disc centre (in disc diameters) at phase 0, 90 and 180 degrees.
@export var deep_fold_offset_full := 0.0
@export var deep_fold_offset_half := 0.6
@export var deep_fold_offset_new := 1.5

@export_group("Rim light")
## The rim (light through the planet's edge) starts at this phase angle (degrees) and is
## full at 180 (sun straight behind the planet).
@export_range(90.0, 180.0) var rim_start_deg := 115.0
## Glow of the 3D globe's atmosphere shell when the sun is behind it (0..1).
@export_range(0.0, 1.0) var atmosphere_backlight := 0.9
## Rim thickness in screen px (inside the disc edge).
@export_range(1, 4) var rim_width_px := 2
## Rim opacity at full backlight (0..1).
@export_range(0.0, 1.0) var rim_strength := 1.0
## Alpha steps in the rim and corona (pixel-art banding, Bayer dithered between steps).
@export_range(2, 6) var rim_levels := 3
## Rim colour: the planet's atmosphere colour when it has air (atmosphere alpha > 0),
## otherwise the sun's tint.
@export var rim_use_atmosphere := true
## The sun's light colour (rim on airless bodies, and the corona).
@export var sun_tint := Color(1.0, 0.86, 0.58)

@export_group("Eclipse")
## When a planet covers the star on screen, the sun's glow spills round its silhouette:
## a corona this many px wide outside the disc.
@export_range(0, 12) var corona_px := 5
@export_range(0.0, 1.0) var corona_strength := 0.85
## Lens flare fades by this much (0..1) of the share of the star a planet covers.
@export_range(0.0, 1.0) var flare_dim := 1.0

@export_group("Home planet")
## The home planet at the ORBIT lock keeps at least this much front light (light z, -1..1).
## -1 = true lighting (the lock camera looks sunward past it, so it shows its night side and a
## sunlit crescent); 0 = half lit, like the old look.
@export_range(-1.0, 1.0) var home_min_z := -1.0

@export_group("Planet stage")
## The PLANET stage close-up (region picking) keeps at least this much front light so the
## surface stays readable: the globe's light z is max(real z, this). The approach flight
## eases into it, so there is no jump when the PLANET stage takes over.
@export_range(-1.0, 1.0) var planet_stage_min_z := 0.6


static var _default: PlanetLighting


## The shared settings (planet_lighting.tres next to this script).
static func shared() -> PlanetLighting:
	if _default == null:
		_default = load("res://world/solar_system/lighting/planet_lighting.tres")
	return _default


## Sun direction in a body's view frame (see class doc). [param right]/[param up] are the
## camera's screen axes in world space.
static func view_light(body: Vector3, sun: Vector3, cam: Vector3, right: Vector3, up: Vector3) -> Vector3:
	var to_sun := (sun - body).normalized()
	var to_cam := (cam - body).normalized()
	# screen axes made square to this body's own line of sight
	var r := (right - to_cam * right.dot(to_cam)).normalized()
	var u := to_cam.cross(r)
	if u.dot(up) < 0.0:
		u = -u
	return Vector3(to_sun.dot(r), to_sun.dot(u), to_sun.dot(to_cam))


## Deep-Fold's light point (UV space, y down) for a view light.
func deep_fold_point(light: Vector3) -> Vector2:
	var dir := Vector2(light.x, -light.y)
	dir = dir.normalized() if dir.length() > 0.001 else Vector2(-0.6, -0.4).normalized()
	var phase := acos(clampf(_floored(light).z, -1.0, 1.0))      # 0..PI
	var k: float
	if phase <= PI * 0.5:
		k = lerpf(deep_fold_offset_full, deep_fold_offset_half, phase / (PI * 0.5))
	else:
		k = lerpf(deep_fold_offset_half, deep_fold_offset_new, (phase - PI * 0.5) / (PI * 0.5))
	return Vector2(0.5, 0.5) + dir * k


## How much rim light (0..1) a body gets at this view light.
func rim_amount(light: Vector3) -> float:
	var z0 := cos(deg_to_rad(rim_start_deg))
	return clampf((z0 - light.z) / maxf(0.001, z0 + 1.0), 0.0, 1.0)


## The light with phase_floor applied (z raised so at least that much of the disc is lit).
func _floored(light: Vector3) -> Vector3:
	if phase_floor <= 0.0:
		return light
	var z := maxf(light.z, lerpf(-1.0, 1.0, phase_floor))
	var xy := Vector2(light.x, light.y)
	xy = xy.normalized() * sqrt(maxf(0.0, 1.0 - z * z)) if xy.length() > 0.001 else Vector2.ZERO
	return Vector3(xy.x, xy.y, z)


## Rim colour for a planet.
func rim_color_for(p: PlanetInfo) -> Color:
	if rim_use_atmosphere and p and p.atmosphere_color.a > 0.0:
		var c := p.atmosphere_color
		return Color(c.r, c.g, c.b, 1.0)
	return sun_tint


## Share (0..1) of a disc of radius [param r_planet] at [param planet] that covers a star
## disc of radius [param r_star] at [param star] (screen px). Cheap circle-overlap estimate.
static func coverage(planet: Vector2, r_planet: float, star: Vector2, r_star: float) -> float:
	if r_star <= 0.0:
		return 0.0
	var d := planet.distance_to(star)
	if d >= r_planet + r_star:
		return 0.0
	if d <= absf(r_planet - r_star):
		return minf(1.0, (r_planet * r_planet) / (r_star * r_star))
	# lens area of two circles, over the star's area
	var a := r_planet * r_planet * acos(clampf((d * d + r_planet * r_planet - r_star * r_star) / (2.0 * d * r_planet), -1.0, 1.0))
	var b := r_star * r_star * acos(clampf((d * d + r_star * r_star - r_planet * r_planet) / (2.0 * d * r_star), -1.0, 1.0))
	var c := 0.5 * sqrt(maxf(0.0, (-d + r_planet + r_star) * (d + r_planet - r_star) * (d - r_planet + r_star) * (d + r_planet + r_star)))
	return clampf((a + b - c) / (PI * r_star * r_star), 0.0, 1.0)
