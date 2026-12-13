@tool
class_name TerrainGenerator
extends RefCounted
## Samples an Earth-like surface on the unit sphere.
##
## The key idea: every view (pixel planet texture, isometric game world, effect
## layer, minimap marker) asks this one function "what is at (lon, lat)?".
## Because noise is sampled in 3D on the sphere, the map wraps seamlessly at the
## date line and has no seams at the poles, and the 2D map and the spinning
## planet can never disagree.

const RADIUS := 100.0

var profile: PlanetProfile
var seed_value: int
var _continent := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()
var _moisture := FastNoiseLite.new()
var _temperature := FastNoiseLite.new()


func _init(p_profile: PlanetProfile, p_seed: int) -> void:
	profile = p_profile
	seed_value = p_seed

	_continent.seed = p_seed
	_continent.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_continent.frequency = 0.012 * profile.continent_scale
	_continent.fractal_type = FastNoiseLite.FRACTAL_FBM
	_continent.fractal_octaves = 6
	_continent.domain_warp_enabled = true
	_continent.domain_warp_type = FastNoiseLite.DOMAIN_WARP_SIMPLEX
	_continent.domain_warp_amplitude = 24.0
	_continent.domain_warp_frequency = 0.012
	_continent.domain_warp_fractal_type = FastNoiseLite.DOMAIN_WARP_FRACTAL_PROGRESSIVE
	_continent.domain_warp_fractal_octaves = 3

	_detail.seed = p_seed + 1
	_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_detail.frequency = 0.07
	_detail.fractal_octaves = 3

	_ridge.seed = p_seed + 2
	_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_ridge.frequency = 0.03 * profile.continent_scale
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge.fractal_octaves = 4

	_moisture.seed = p_seed + 3
	_moisture.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_moisture.frequency = 0.02
	_moisture.fractal_octaves = 4

	_temperature.seed = p_seed + 4
	_temperature.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_temperature.frequency = 0.02
	_temperature.fractal_octaves = 3


static func lonlat_to_vec(lon: float, lat: float) -> Vector3:
	var c := cos(lat)
	return Vector3(c * cos(lon), sin(lat), c * sin(lon))


## Returns (height, temperature, moisture). height < 0 is underwater.
func sample(lon: float, lat: float) -> Vector3:
	var p := lonlat_to_vec(lon, lat) * RADIUS
	var h := _continent.get_noise_3dv(p) * 1.3 + _detail.get_noise_3dv(p) * 0.16 - profile.sea_level
	if h > 0.0:
		var r := _ridge.get_noise_3dv(p) * 0.5 + 0.5
		h += r * r * profile.mountain_strength * smoothstep(0.0, 0.2, h) * 0.75
	var abs_lat := absf(lat) / (PI * 0.5)
	var t := 1.0 - pow(abs_lat, 1.35) + _temperature.get_noise_3dv(p) * 0.15 \
			+ profile.temperature_bias - maxf(h, 0.0) * 0.55
	var m := _moisture.get_noise_3dv(p) * 0.6 + 0.5 + profile.moisture_bias
	if h > 0.0:
		m += clampf(0.12 - h, 0.0, 0.12)  # coasts are wetter
	return Vector3(h, t, m)


func classify(s: Vector3) -> int:
	var h := s.x
	var t := s.y
	var m := s.z
	if h < 0.0:
		if t < profile.ice_cap_size + 0.04:
			return Biomes.SEA_ICE
		if h < -0.3:
			return Biomes.DEEP_OCEAN
		if h < -0.07:
			return Biomes.OCEAN
		return Biomes.SHALLOWS
	if t < profile.ice_cap_size:
		return Biomes.ICE_CAP
	if h > 0.6:
		return Biomes.SNOW
	if h > 0.42:
		return Biomes.SNOW if t < 0.3 else Biomes.MOUNTAIN
	if h < 0.03 and t > 0.3:
		return Biomes.BEACH
	if t < 0.3:
		return Biomes.TUNDRA
	if t < 0.42:
		return Biomes.TAIGA
	if m < 0.34:
		return Biomes.DESERT if t > 0.55 else Biomes.GRASSLAND
	if m < 0.46:
		return Biomes.SAVANNA if t > 0.62 else Biomes.GRASSLAND
	if m < 0.66:
		return Biomes.FOREST
	return Biomes.JUNGLE if t > 0.64 else Biomes.FOREST


static func level_for(h: float) -> int:
	if h < 0.0:
		return 0
	if h < 0.14:
		return 1
	if h < 0.28:
		return 2
	if h < 0.44:
		return 3
	return 4


## Samples a w x h grid. odd_row_shift = 0 gives a plain equirectangular map;
## +-1 gives the stacked-isometric layout used by GameWorld.
func generate(w: int, h: int, odd_row_shift := 0.0) -> TerrainMap:
	var map := TerrainMap.new(w, h, odd_row_shift)
	for y in h:
		var lat := map.cell_lat(y)
		for x in w:
			var s := sample(map.cell_lon(x, y), lat)
			var i := y * w + x
			map.heights[i] = s.x
			var b := classify(s)
			map.biomes[i] = b
			map.levels[i] = 0 if Biomes.is_water(b) else maxi(1, level_for(s.x))
	return map


## Planet surface texture: biome colour with a light/dark shade by altitude.
func build_color_image(map: TerrainMap) -> Image:
	var data := PackedByteArray()
	data.resize(map.width * map.height * 4)
	for i in map.biomes.size():
		var b := map.biomes[i]
		var c: Color = Biomes.COLORS[b]
		var h := map.heights[i]
		if not Biomes.is_water(b) and not Biomes.is_icy(b):
			if h > 0.22:
				c = c.darkened(0.12)
			elif h < 0.07:
				c = c.lightened(0.06)
		data[i * 4] = c.r8
		data[i * 4 + 1] = c.g8
		data[i * 4 + 2] = c.b8
		data[i * 4 + 3] = 255
	return Image.create_from_data(map.width, map.height, false, Image.FORMAT_RGBA8, data)


## Grey cratered moon surface, also sampled on the sphere.
func generate_moon_image(w: int, h: int, moon_seed: int) -> Image:
	var base := FastNoiseLite.new()
	base.seed = moon_seed
	base.frequency = 0.03
	base.fractal_octaves = 4
	var craters := FastNoiseLite.new()
	craters.seed = moon_seed + 7
	craters.noise_type = FastNoiseLite.TYPE_CELLULAR
	craters.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	craters.frequency = 0.06
	var palette := [Color(0.28, 0.27, 0.3), Color(0.45, 0.44, 0.47), Color(0.62, 0.61, 0.63), Color(0.78, 0.77, 0.78)]
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var lat := (0.5 - (y + 0.5) / h) * PI
		for x in w:
			var lon := ((x + 0.5) / w - 0.5) * TAU
			var p := lonlat_to_vec(lon, lat) * RADIUS
			var v := base.get_noise_3dv(p) * 0.5 + 0.5
			var cd := craters.get_noise_3dv(p)
			var idx := clampi(int(v * 3.2), 0, 3)
			if cd < -0.75:
				idx = maxi(idx - 1, 0)
			elif cd < -0.62:
				idx = mini(idx + 1, 3)
			img.set_pixel(x, y, palette[idx])
	return img
