class_name PlanetSprite
extends Sprite2D
## Draws one PlanetInfo as a live, animated pixel planet at any size.
##   Earth-like -> pixel_planet.gdshader, which samples the real terrain map (same as the 3D world).
##   Everything else -> Deep-Fold's Pixel Planets scene for its look (pixel_planets/, MIT),
##   added as a child "DeepFold" node; each of its layers animates on its own.

const EARTH_SHADER := preload("res://world/solar_system/shaders/pixel_planet.gdshader")
const SURFACE_SIZE := Vector2i(256, 128)
const RING_EXTENT := 2.0
const DEEP_FOLD := "res://world/solar_system/pixel_planets/"
## PlanetInfo.Look -> Deep-Fold scene. GAS_GIANT with a ring uses GasPlanetLayers.
const DEEP_FOLD_SCENES := {
	PlanetInfo.Look.BARREN: "NoAtmosphere/NoAtmosphere.tscn",
	PlanetInfo.Look.GAS_GIANT: "GasPlanet/GasPlanet.tscn",
	PlanetInfo.Look.LAVA: "LavaWorld/LavaWorld.tscn",
	PlanetInfo.Look.ICE: "IceWorld/IceWorld.tscn",
	PlanetInfo.Look.DRY: "DryTerran/DryTerran.tscn",
	PlanetInfo.Look.OCEAN: "Rivers/Rivers.tscn",
	PlanetInfo.Look.ISLANDS: "LandMasses/LandMasses.tscn",
	PlanetInfo.Look.ASTEROID: "Asteroids/Asteroid.tscn",
}

static var _surface_cache := {}
static var _no_effects: ImageTexture

var planet: PlanetInfo
var diameter: int = 24
var spin_speed: float = 0.15
## Asteroids tumble (Luke, Dec 15: "have the asteroid rotate around"): Deep-Fold's Asteroid has
## no spin of its own, so this turns it. Turns per second, range; each rock gets a seeded speed
## and direction from its "planet:<id>" stream.
var asteroid_tumble := Vector2(0.04, 0.09)
var _tumble_speed := 0.0
var _tumble := 0.0
var _mat := ShaderMaterial.new()
var _lon := 0.0
var _spinning := true
## The Deep-Fold planet (a Control) for non-Earth looks; null for Earth-like planets.
var deep_fold: Control
## Rim light / eclipse corona drawn over the planet (child "RimLight").
var rim_light: PlanetRimLight


func setup(p_planet: PlanetInfo, p_diameter: int) -> void:
	planet = p_planet
	diameter = p_diameter
	var extent := RING_EXTENT if planet.has_ring else 1.0
	if planet.look == PlanetInfo.Look.EARTH_LIKE:
		extent = 1.0 + 0.1  # atmosphere
	var tex_size := maxi(8, int(diameter * extent))
	var img := Image.create_empty(tex_size, tex_size, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	texture = ImageTexture.create_from_image(img)
	material = _mat
	if planet.look == PlanetInfo.Look.EARTH_LIKE:
		_mat.shader = EARTH_SHADER
		_mat.set_shader_parameter("surface_map", surface_texture(planet))
		_mat.set_shader_parameter("effect_map", empty_effects())
		_mat.set_shader_parameter("marker_map", empty_effects())
		_mat.set_shader_parameter("pixels", float(tex_size))
		_mat.set_shader_parameter("atmosphere_color", planet.atmosphere_color)
		_mat.set_shader_parameter("cloud_seed", float(planet.terrain_seed % 1000))
		_mat.set_shader_parameter("cloud_cover", 0.6)
		_mat.set_shader_parameter("light_dir", Vector2(-0.6, -0.4))
	else:
		_add_deep_fold()
	if planet.look != PlanetInfo.Look.ASTEROID:     # a rock is not round: no ring of light
		rim_light = PlanetRimLight.new()
		add_child(rim_light)            # added last: draws over the planet
		rim_light.set_diameter(diameter)


## Redraw at a new on-screen size, keeping one texel per screen pixel (used when a planet's
## apparent size changes, e.g. in the orbit view). Never scale a PlanetSprite: that makes its
## pixels bigger than everyone else's. Cheap; does nothing if the size is unchanged.
func set_diameter(p_diameter: int) -> void:
	p_diameter = maxi(2, p_diameter)
	if p_diameter == diameter:
		return
	diameter = p_diameter
	if rim_light:
		rim_light.set_diameter(diameter)
	if deep_fold:
		deep_fold.set_pixels(diameter)
		deep_fold.position = -Vector2(diameter, diameter) * 0.5
		return
	var extent := 1.1 if planet.look == PlanetInfo.Look.EARTH_LIKE else (RING_EXTENT if planet.has_ring else 1.0)
	var tex_size := maxi(2, int(diameter * extent))
	var img := Image.create_empty(tex_size, tex_size, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	texture = ImageTexture.create_from_image(img)
	_mat.set_shader_parameter("pixels", float(tex_size))


## Non-Earth planets: instance Deep-Fold's scene, sized to [member diameter], centred here.
func _add_deep_fold() -> void:
	texture = null
	var path: String = DEEP_FOLD_SCENES.get(planet.look, DEEP_FOLD_SCENES[PlanetInfo.Look.BARREN])
	if planet.look == PlanetInfo.Look.GAS_GIANT and planet.has_ring:
		path = "GasPlanetLayers/GasPlanetLayers.tscn"
	deep_fold = (load(DEEP_FOLD + path) as PackedScene).instantiate()
	deep_fold.name = "DeepFold"
	deep_fold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deep_fold.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# The scenes are saved full-rect anchored to a 512 px editor window; under a Sprite2D that
	# layout would move them off the planet, so pin them top-left and place them by hand.
	deep_fold.set_anchors_preset(Control.PRESET_TOP_LEFT)
	deep_fold.custom_minimum_size = Vector2.ZERO
	for layer in deep_fold.get_children():
		if layer is Control:
			(layer as Control).set_anchors_preset(Control.PRESET_TOP_LEFT)
			(layer as Control).position = Vector2.ZERO
	# Deep-Fold's scenes keep their shader materials as shared sub-resources, so two planets
	# of the same kind would share one "pixels" uniform: the bigger one came out blocky in the
	# orbit view. Give every instance its own copies. Their layers are Controls that would also
	# swallow clicks meant for the wall screen (clicking a planet did nothing): let them through.
	_prepare_deep_fold(deep_fold)
	add_child(deep_fold)
	deep_fold.set_pixels(diameter)
	deep_fold.position = -Vector2(diameter, diameter) * 0.5
	# one seeded generator per planet: same world seed -> same colours, pattern and tilt
	deep_fold.rng = planet_rng(planet)
	deep_fold.randomize_colors()
	# a large belt asteroid brings its own rock colours (AsteroidBelt.build_large): Deep-Fold's
	# random schemes come out teal or green, which reads as a tiny planet, not a rock
	if planet.look == PlanetInfo.Look.ASTEROID and planet.palette.size() >= 3:
		deep_fold.set_colors(Array(planet.palette))
	deep_fold.set_seed(deep_fold.rng.randi())
	if planet.look == PlanetInfo.Look.ASTEROID:
		# a tumbling rock has no spin axis to lean on
		deep_fold.set_rotates(deep_fold.rng.randf() * TAU)
		_tumble = deep_fold.rng.randf()
		_tumble_speed = deep_fold.rng.randf_range(asteroid_tumble.x, asteroid_tumble.y) \
				* (1.0 if deep_fold.rng.randf() < 0.5 else -1.0)
		deep_fold.override_time = true
		deep_fold.set_custom_time(_tumble)
	else:
		deep_fold.set_rotates(screen_lean(planet))
	# Deep-Fold turns its ring an extra 0.7 rad for looks; ours sits on the equator instead,
	# square to the seeded spin axis
	var ring := deep_fold.get_node_or_null("Ring") as CanvasItem
	if ring and ring.material is ShaderMaterial:
		(ring.material as ShaderMaterial).set_shader_parameter("rotation", screen_lean(planet))
	set_light_dir(Vector2(-0.6, -0.4))


static func _prepare_deep_fold(node: Node) -> void:
	if node is CanvasItem and (node as CanvasItem).material:
		(node as CanvasItem).material = (node as CanvasItem).material.duplicate()
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_prepare_deep_fold(child)


## Deep-Fold "rotation" for the planet's spin axis (radians; Deep-Fold turns counter-clockwise
## on screen, so a positive value leans the top of the axis left), from its seeded axial tilt (PlanetInfo.axial_tilt_deg / axial_tilt_toward_deg), the same
## axis PlanetGlobe spins round. A flat sprite can only show the sideways part of the lean:
## a tilt toward the camera leans less. Deep-Fold's "rotation" uniform turns the surface
## pattern by this angle, so its bands scroll round that axis.
static func screen_lean(p: PlanetInfo) -> float:
	var tilt := deg_to_rad(p.axial_tilt_deg)
	var toward := deg_to_rad(p.axial_tilt_toward_deg)
	var lean_right := atan2(sin(tilt) * cos(toward), cos(tilt))   # 0 = upright, + = top to the right
	return wrapf(-lean_right, 0.0, TAU)


## Seeded generator for one planet's look, from the world seed's "planet:<id>" stream.
## Read through the WorldSeed autoload by name so this script also loads in tests and tools.
static func planet_rng(p: PlanetInfo) -> RandomNumberGenerator:
	var tree := Engine.get_main_loop() as SceneTree
	var world_seed = tree.root.get_node_or_null("WorldSeed") if tree else null
	if world_seed:
		return world_seed.rng("planet:%s" % p.id)
	var rng := RandomNumberGenerator.new()   # no WorldSeed (old base): still repeatable per planet
	rng.seed = hash("planet:%s:%d" % [p.id, p.system_seed])
	return rng


## Light from this screen direction (towards the star), side-on. Kept for callers with no 3D
## positions; OrbitView uses set_sun().
func set_light_dir(dir: Vector2) -> void:
	var d := dir.normalized()
	set_sun(Vector3(d.x, -d.y, 0.25), 0.0)


## Light from the star in 3D: [param light] is the sun direction in this planet's view frame
## (PlanetLighting.view_light: x right, y up, z towards the camera), so the planet shows
## phases, from a full disc (z = 1) to a backlit rim (z = -1). [param eclipse] = share of the
## star this planet covers on screen (adds the corona round its silhouette).
## [param rim_on] = false skips the rim light and corona (Settings > Visuals > Eclipse rim).
func set_sun(light: Vector3, eclipse := 0.0, rim_on := true) -> void:
	var l := PlanetLighting.shared()
	if deep_fold:
		deep_fold.set_light(l.deep_fold_point(light))  # Deep-Fold wants a point in UV space
	else:
		var f := l._floored(light)
		_mat.set_shader_parameter("light_dir", Vector2(f.x, -f.y))
		_mat.set_shader_parameter("light_depth", f.z)
	if rim_light:
		rim_light.set_sun(light, eclipse, l.rim_color_for(planet), deep_fold != null, rim_on)


## Earth-like surface map (equirectangular), cached per planet.
static func surface_texture(p: PlanetInfo) -> ImageTexture:
	if not _surface_cache.has(p.id):
		var gen := p.make_generator()
		var map := gen.generate(SURFACE_SIZE.x, SURFACE_SIZE.y)
		_surface_cache[p.id] = ImageTexture.create_from_image(gen.build_color_image(map))
	return _surface_cache[p.id]


## The Earth shader blends EffectField and marker textures on top; an unset sampler reads as opaque white,
## so give it a transparent one until events are hooked up.
static func empty_effects() -> ImageTexture:
	if _no_effects == null:
		var img := Image.create_empty(4, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		_no_effects = ImageTexture.create_from_image(img)
	return _no_effects


func _process(delta: float) -> void:
	if _tumble_speed != 0.0 and deep_fold:
		_tumble = fposmod(_tumble + delta * _tumble_speed, 1.0)
		deep_fold.set_custom_time(_tumble)
	if _spinning and planet and planet.look == PlanetInfo.Look.EARTH_LIKE:
		_lon = wrapf(_lon + delta * spin_speed, -PI, PI)
		_mat.set_shader_parameter("center_lon", _lon)


## Earth-like only: turn the planet so (lon, lat) faces the viewer. Stops the spin.
func face(lon: float, lat: float) -> void:
	_spinning = false
	_lon = lon
	_mat.set_shader_parameter("center_lon", lon)
	_mat.set_shader_parameter("center_lat", lat)


func set_spinning(on: bool) -> void:
	_spinning = on


func set_grid(on: bool) -> void:
	_mat.set_shader_parameter("show_grid", on)


func set_marker(on: bool, lon := 0.0, lat := 0.0, radius := 0.08) -> void:
	_mat.set_shader_parameter("show_marker", on)
	_mat.set_shader_parameter("marker_lonlat", Vector2(lon, lat))
	_mat.set_shader_parameter("marker_radius", radius)
	_mat.set_shader_parameter("marker_color", Color("f2d16b"))


func current_lon() -> float:
	return _lon
