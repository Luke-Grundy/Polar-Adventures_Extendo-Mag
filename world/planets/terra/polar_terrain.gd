@tool
class_name PolarTerrain
extends RefCounted
## Top-down (azimuthal) view of a planet's north pole, sampled from the same TerrainGenerator the
## pixel planet uses, so the landing-site map, the trail map and the spinning planet all agree.
##
## Image pixel (x, y) -> distance r from the centre (the pole) -> colatitude r * span_deg.
## The image is turned so that longitude [param bearing] points straight down the screen. A region
## is centred on the pole (RegionInfo.polar_anchor, the fuel depot); the map is turned so its
## bearing points down the screen.

const IMAGE_SIZE := 512

static var _cache := {}


## Returns a cached polar image for a planet.
static func image_for(planet: PlanetInfo, bearing: float) -> Image:
	var key := "%s_%d_%d_%d" % [planet.id, planet.terrain_seed, int(planet.polar_span_deg * 10), int(bearing * 1000)]
	if not _cache.has(key):
		_cache[key] = build(planet.make_generator(), planet.polar_span_deg, IMAGE_SIZE, bearing)
	return _cache[key]


static func texture_for(planet: PlanetInfo, bearing: float) -> ImageTexture:
	return ImageTexture.create_from_image(image_for(planet, bearing))


## The part of the polar image a region's trail map covers (in IMAGE_SIZE pixels).
static func region_rect(region: RegionInfo, map_size := Vector2(640, 400)) -> Rect2:
	var centre := Vector2(IMAGE_SIZE, IMAGE_SIZE) * 0.5
	return Rect2(centre - region.polar_anchor * region.polar_scale, map_size * region.polar_scale)


## The corners of a region's area (region_rect) on a polar image turned to [param view_bearing],
## in IMAGE_SIZE pixels. Each region's own image is turned to its own [member RegionInfo.lon], so
## on a shared map (the wall screen's REGION stage) a region with another bearing is rotated
## about the pole by the difference.
static func region_outline(region: RegionInfo, view_bearing: float) -> PackedVector2Array:
	var rect := region_rect(region)
	var centre := Vector2(IMAGE_SIZE, IMAGE_SIZE) * 0.5
	var turn := region.lon - view_bearing
	var out := PackedVector2Array()
	for corner in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
		var d: Vector2 = corner - centre
		# pixel_to_lonlat measures angles with atan2(x, y), so this turns by +turn in that sense
		out.append(centre + Vector2(d.x * cos(turn) + d.y * sin(turn), d.y * cos(turn) - d.x * sin(turn)))
	return out


## Trail map's background: the region's crop of the polar image, at trail-map resolution.
static func region_texture(planet: PlanetInfo, region: RegionInfo, map_size := Vector2i(640, 400)) -> ImageTexture:
	var rect := Rect2i(region_rect(region, Vector2(map_size)))
	var crop := image_for(planet, region.lon).get_region(rect)
	crop.resize(map_size.x, map_size.y, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(crop)


## A Callable(map_pos: Vector2) -> String giving the terrain biome name under a trail-map point.
static func region_biome_sampler(planet: PlanetInfo, region: RegionInfo) -> Callable:
	var generator := planet.make_generator()
	var rect := region_rect(region)
	var span := planet.polar_span_deg
	var bearing := region.lon
	return func(map_pos: Vector2) -> String:
		var p := rect.position + map_pos * region.polar_scale
		var lonlat := pixel_to_lonlat(p, IMAGE_SIZE, span, bearing)
		return Biomes.NAMES[generator.classify(generator.sample(lonlat.x, lonlat.y))]


## A Callable(map_pos: Vector2) -> Vector2(height, biome index) for a trail-map point.
static func region_sampler(planet: PlanetInfo, region: RegionInfo) -> Callable:
	var generator := planet.make_generator()
	var rect := region_rect(region)
	var span := planet.polar_span_deg
	var bearing := region.lon
	return func(map_pos: Vector2) -> Vector2:
		var p := rect.position + map_pos * region.polar_scale
		var lonlat := pixel_to_lonlat(p, IMAGE_SIZE, span, bearing)
		var s := generator.sample(lonlat.x, lonlat.y)
		return Vector2(s.x, generator.classify(s))


static func build(generator: TerrainGenerator, span_deg: float, size: int, bearing := 0.0) -> Image:
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var lonlat := pixel_to_lonlat(Vector2(x + 0.5, y + 0.5), size, span_deg, bearing)
			var s := generator.sample(lonlat.x, lonlat.y)
			var b := generator.classify(s)
			var c: Color = Biomes.COLORS[b]
			if not Biomes.is_water(b) and not Biomes.is_icy(b):
				if s.x > 0.22:
					c = c.darkened(0.12)
				elif s.x < 0.07:
					c = c.lightened(0.06)
			img.set_pixel(x, y, c)
	return img


static func pixel_to_lonlat(p: Vector2, size: int, span_deg: float, bearing := 0.0) -> Vector2:
	var d := (p - Vector2(size, size) * 0.5) / (size * 0.5)
	var colat := d.length() * deg_to_rad(span_deg)
	var lon := wrapf(atan2(d.x, d.y) + bearing, -PI, PI)
	return Vector2(lon, PI * 0.5 - colat)


static func lonlat_to_pixel(lon: float, lat: float, size: int, span_deg: float, bearing := 0.0) -> Vector2:
	var r := (PI * 0.5 - lat) / deg_to_rad(span_deg)
	var a := lon - bearing
	return Vector2(size, size) * 0.5 + Vector2(sin(a), cos(a)) * r * size * 0.5
