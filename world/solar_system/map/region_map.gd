class_name RegionMap
extends RefCounted
## Top-down map images for the control-room wall screen, built from the planet's TerrainGenerator
## so the map shows the same ground the 3D game area (PlanetTerrain3D) is built from.
## Owner: Planets team (map).
##
##   polar_image(planet, region)  REGION stage: the north pole, same projection and turn as
##                                PolarTerrain.image_for (turned to [param region]'s bearing),
##                                with every region of the planet outlined.
##   site_image(planet, region)   SITE stage: the 640 x 400 trail area, one pixel per trail-map
##                                pixel, sampled through PolarTerrain.region_sampler (the exact
##                                call the 3D ground makes).
##   poi_markers(trail_map)       [{map_position, icon, name, kind}] to draw icons on the site map.
##
## HOW A PIXEL IS COLOURED
##   1. sample   - generator height + biome at the pixel.
##   2. ground   - the TerrainStyle texture slot that spot gets in 3D (ground_slot()).
##   3. shade    - hillshade from the heights in metres (height_m()), light from the upper left,
##                 snapped to the slot's 4-step colour ramp: no blending, so it stays pixel art.
##   4. water    - seabed ramp, darker with depth.
##   5. extras   - contour lines (site) and the game-area outline (polar).
## Results are cached per planet / terrain seed / region / size.

# --- tunables -------------------------------------------------------------------------------

## Light comes from the upper left of the map, fairly low so gentle slopes still show.
const LIGHT_DIR := Vector3(-1.0, -1.0, 1.1)
## Hillshade exaggeration. The generator's hills are wide, so slopes are gentle at map scale;
## raise this for stronger relief. Polar pixels are bigger, so they get their own value.
const SITE_RELIEF := 6.0
const POLAR_RELIEF := 4.0
## Light (relative to flat ground = 1.0) below which a pixel drops to a darker ramp step.
## ramp[0] deep shadow < SHADOW_DEEP <= ramp[1] shadow < SHADOW <= ramp[2] base < LIT <= ramp[3]
const SHADOW_DEEP := 0.55
const SHADOW := 0.88
const LIT := 1.1
## Contour line every N metres of height on the site map (0 = off).
const SITE_CONTOUR_M := 20.0
## Outline of the game area on the polar map.
const OUTLINE_COLOR := Color("ffc56b")
## Sample the generator every N pixels and repeat (nearest) in between. 1 = every pixel exact.
const SITE_STEP := 1
const POLAR_STEP := 1

# --- 3D height mapping (must stay in step with PlanetTerrain3D) -----------------------------
# Copied from PlanetTerrain3D's exported defaults and _height_for(), without the crag noise
# (crags are 3D detail, not generator data). Swap height_m() for a shared helper when the
# terrain team has one.

# Updated Dec 13 to the terrain team's rework (PR 7): 4 m per trail px, land 1 + h^1.3 * 120 m.
const METRES_PER_PX := 4.0    # PlanetTerrain3D.metres_per_px
const LAND_HEIGHT := 120.0    # PlanetTerrain3D.land_height
const LAND_POWER := 1.3
const SEA_DEPTH := 40.0       # PlanetTerrain3D.sea_depth
const SEA_ICE_Y := 0.6        # PlanetTerrain3D.SEA_ICE_Y


## Generator height (-1..1) + biome -> metres above sea level, as PlanetTerrain3D builds it.
static func height_m(h: float, biome: int) -> float:
	if biome == Biomes.SEA_ICE:
		return SEA_ICE_Y
	if h <= 0.0:
		return -2.0 + h * SEA_DEPTH
	return 1.0 + pow(h, LAND_POWER) * LAND_HEIGHT


## The ground texture (TerrainStyle.Tex) a spot gets in 3D, before the 3D border wobble.
static func ground_slot(biome: int, metres: float) -> int:
	var slot: int = TerrainStyle.BIOME_TEXTURE.get(biome, TerrainStyle.Tex.TUNDRA)
	if slot == TerrainStyle.Tex.SAND and metres > 3.0:
		slot = TerrainStyle.Tex.TUNDRA   # PlanetTerrain3D: sand only on real shores
	return slot


# --- Arctic ground (the terrain team's rule for the polar regions) ------------------------
# Land is SNOW, ROCK where the slope is over ARCTIC_ROCK_SLOPE (metres per metre), with
# TUNDRA patches where a noise field is high. Sea ice is SNOW, open water stays SEABED.

const ARCTIC_ROCK_SLOPE := 0.9
const ARCTIC_TUNDRA_NOISE := 0.35
const ARCTIC_TUNDRA_FREQ := 1.0 / 90.0   # per metre


## Re-picks g.slots with the Arctic rule. px_m = metres per image pixel.
static func _arctic_slots(g: Dictionary, px_m: float, noise_seed: int) -> void:
	var w: int = g.w
	var h: int = g.h
	var metres: PackedFloat32Array = g.metres
	var biomes: PackedByteArray = g.biomes
	var slots: PackedByteArray = g.slots
	var patches := FastNoiseLite.new()
	patches.seed = noise_seed
	patches.frequency = ARCTIC_TUNDRA_FREQ
	for y in h:
		for x in w:
			var i := y * w + x
			var b := biomes[i]
			if b == Biomes.SEA_ICE:
				slots[i] = TerrainStyle.Tex.SNOW
				continue
			if Biomes.is_water(b):
				slots[i] = TerrainStyle.Tex.SEABED
				continue
			var dx := (metres[y * w + mini(x + 1, w - 1)] - metres[i]) / px_m
			var dy := (metres[mini(y + 1, h - 1) * w + x] - metres[i]) / px_m
			if sqrt(dx * dx + dy * dy) > ARCTIC_ROCK_SLOPE:
				slots[i] = TerrainStyle.Tex.ROCK
			elif patches.get_noise_2d(x * px_m, y * px_m) > ARCTIC_TUNDRA_NOISE:
				slots[i] = TerrainStyle.Tex.TUNDRA
			else:
				slots[i] = TerrainStyle.Tex.SNOW
	g.slots = slots


# --- public API -----------------------------------------------------------------------------

static var _cache := {}
## Builds running on the WorkerThreadPool (key -> task id), started by prewarm().
static var _tasks := {}
static var _mutex := Mutex.new()


## Performance: builds both wall-screen maps on worker threads so the REGION and SITE stages
## open without a hitch (each map takes 0.25-0.8 s on the main thread). MapScreen calls this as
## soon as the seed is known; the SYSTEM/ORBIT/PLANET fly-ins give the workers seconds to finish.
## Safe to call often: cached or running maps are skipped.
static func prewarm(planet: PlanetInfo, region: RegionInfo, polar_size: int, site_size: Vector2i) -> void:
	_start(_key("polar", planet, region, Vector2i(polar_size, polar_size)),
			_build_polar.bind(planet, region, polar_size))
	prewarm_site(planet, region, site_size)


## Starts only the SITE map of [param region] (the REGION map is shared by every region).
static func prewarm_site(planet: PlanetInfo, region: RegionInfo, site_size: Vector2i) -> void:
	_start(_key("site", planet, region, site_size), _build_site.bind(planet, region, site_size))


## Top-down polar map ([param size] x [param size]), drop-in for PolarTerrain.image_for at the
## REGION stage. Draw it unscaled at POLAR_ORIGIN when size is 288.
static func polar_image(planet: PlanetInfo, region: RegionInfo, size := 288) -> Image:
	return _cached_map(_key("polar", planet, region, Vector2i(size, size)),
			_build_polar.bind(planet, region, size)).image


## The trail area at trail-map resolution: pixel (x, y) is trail-map point (x, y).
static func site_image(planet: PlanetInfo, region: RegionInfo, size := Vector2i(640, 400)) -> Image:
	return site_data(planet, region, size).image


## Site map plus its data: {image, slots (TerrainStyle.Tex per pixel), metres (height per pixel),
## biomes, w, h}. Row-major, index = y * w + x.
static func site_data(planet: PlanetInfo, region: RegionInfo, size := Vector2i(640, 400)) -> Dictionary:
	return _cached_map(_key("site", planet, region, size), _build_site.bind(planet, region, size))


## Cached map for [param key]: waits for a prewarm() build if one is running, else builds now.
static func _cached_map(key: String, build: Callable) -> Dictionary:
	_mutex.lock()
	var task: int = _tasks.get(key, -1)
	_tasks.erase(key)
	_mutex.unlock()
	if task != -1:
		WorkerThreadPool.wait_for_task_completion(task)
	_mutex.lock()
	var done: Dictionary = _cache.get(key, {})
	_mutex.unlock()
	if done.is_empty():
		done = build.call()
		_mutex.lock()
		_cache[key] = done
		_mutex.unlock()
	return done


static func _start(key: String, build: Callable) -> void:
	_mutex.lock()
	# reap finished builds nobody asked for (e.g. a seed the player typed over)
	for old in _tasks.keys():
		if WorkerThreadPool.is_task_completed(_tasks[old]):
			WorkerThreadPool.wait_for_task_completion(_tasks[old])
			_tasks.erase(old)
	var skip := _cache.has(key) or _tasks.has(key)
	_mutex.unlock()
	if skip:
		return
	var task := WorkerThreadPool.add_task(func():
		var done: Dictionary = build.call()
		_mutex.lock()
		_cache[key] = done
		_mutex.unlock(), false, "RegionMap " + key)
	_mutex.lock()
	_tasks[key] = task
	_mutex.unlock()


## Where to draw landmark icons on the site map (positions in trail-map px).
static func poi_markers(trail_map: TrailMap) -> Array:
	var out := []
	if trail_map == null:
		return out
	for landmark in trail_map.landmarks:
		var icon := landmark.icon
		if landmark.kind == Landmark.Kind.LANDING_SITE:
			icon = &"crash"   # the screen draws every landing site as a crash marker
		out.append({"map_position": landmark.map_position, "icon": icon,
				"name": landmark.display_name, "kind": landmark.kind, "landmark": landmark})
	return out


static func texture(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)


static func clear_cache() -> void:
	_mutex.lock()
	var running := _tasks.values()
	_tasks.clear()
	_mutex.unlock()
	for task in running:   # a pool task must be waited on once; finish them before clearing
		WorkerThreadPool.wait_for_task_completion(task)
	_mutex.lock()
	_cache.clear()
	_mutex.unlock()


static func _key(kind: String, planet: PlanetInfo, region: RegionInfo, size: Vector2i) -> String:
	return "%s_%s_%s_%d_%s_%dx%d" % [kind, planet.id, planet.profile_name, planet.terrain_seed, region.id, size.x, size.y]


# --- 1. sample ------------------------------------------------------------------------------

static func _build_polar(planet: PlanetInfo, region: RegionInfo, size: int) -> Dictionary:
	var generator := planet.make_generator()
	var big := PolarTerrain.IMAGE_SIZE
	var k := float(big) / size   # PolarTerrain pixels per map pixel
	var g := _sample_grid(size, size, POLAR_STEP, func(x: int, y: int) -> Vector2:
		var lonlat := PolarTerrain.pixel_to_lonlat(Vector2(x + 0.5, y + 0.5) * k, big, planet.polar_span_deg, region.lon)
		var s := generator.sample(lonlat.x, lonlat.y)
		return Vector2(s.x, generator.classify(s)))
	# one polar pixel = k / polar_scale trail-map px
	var px_m := k / region.polar_scale * METRES_PER_PX
	_arctic_slots(g, px_m, planet.terrain_seed)
	_paint(g, px_m, POLAR_RELIEF, 0.0)
	# 5. outline every game area on this planet (PolarTerrain.region_outline, scaled to this
	# image). The map is turned to [param region]'s bearing; other regions are rotated to match.
	for other in planet.regions:
		var corners := PolarTerrain.region_outline(other, region.lon)
		for i in corners.size():
			corners[i] /= k
		_outline_polygon(g.image, corners, OUTLINE_COLOR)
	return g


static func _build_site(planet: PlanetInfo, region: RegionInfo, size: Vector2i) -> Dictionary:
	var sampler := PolarTerrain.region_sampler(planet, region)
	var to_map := Vector2(640, 400) / Vector2(size)   # trail-map px per image px
	var g := _sample_grid(size.x, size.y, SITE_STEP, func(x: int, y: int) -> Vector2:
		return sampler.call(Vector2(x, y) * to_map))
	_arctic_slots(g, METRES_PER_PX * to_map.x, planet.terrain_seed)
	_paint(g, METRES_PER_PX * to_map.x, SITE_RELIEF, SITE_CONTOUR_M)
	return g


## Calls [param sample](x, y) -> Vector2(height, biome) every [param step] pixels; fills the
## rest by nearest. Returns {w, h, metres, biomes, slots}.
static func _sample_grid(w: int, h: int, step: int, sample: Callable) -> Dictionary:
	var metres := PackedFloat32Array()
	var raw := PackedFloat32Array()
	var biomes := PackedByteArray()
	var slots := PackedByteArray()
	metres.resize(w * h)
	raw.resize(w * h)
	biomes.resize(w * h)
	slots.resize(w * h)
	for y in range(0, h, step):
		for x in range(0, w, step):
			var s: Vector2 = sample.call(x, y)
			var b := int(s.y)
			var m := height_m(s.x, b)
			var slot := ground_slot(b, m)
			for yy in range(y, mini(y + step, h)):
				for xx in range(x, mini(x + step, w)):
					var i := yy * w + xx
					metres[i] = m
					raw[i] = s.x
					biomes[i] = b
					slots[i] = slot
	return {"w": w, "h": h, "metres": metres, "raw": raw, "biomes": biomes, "slots": slots}


# --- 2-5. colour ----------------------------------------------------------------------------

## Writes g.image: ground ramp + hillshade bands, water by depth, optional contours.
static func _paint(g: Dictionary, px_m: float, relief: float, contour_m: float) -> void:
	var w: int = g.w
	var h: int = g.h
	var metres: PackedFloat32Array = g.metres
	var raw: PackedFloat32Array = g.raw
	var biomes: PackedByteArray = g.biomes
	var slots: PackedByteArray = g.slots
	var ramps := _ramp_colors()
	var light := LIGHT_DIR.normalized()
	var flat := light.z   # light on flat ground, so bands are relative to it
	var bytes := PackedByteArray()
	bytes.resize(w * h * 4)
	for y in h:
		var y0 := maxi(y - 1, 0)
		var y1 := mini(y + 1, h - 1)
		for x in w:
			var i := y * w + x
			var c: Color
			if Biomes.is_water(biomes[i]) and biomes[i] != Biomes.SEA_ICE:
				c = _water_color(raw[i], ramps[TerrainStyle.Tex.SEABED])
			else:
				# 3. hillshade: slope from neighbours (metres per metre), image y points down = south
				var x0 := maxi(x - 1, 0)
				var x1 := mini(x + 1, w - 1)
				var dx := (_land(metres[y * w + x1]) - _land(metres[y * w + x0])) / ((x1 - x0) * px_m) * relief
				var dy := (_land(metres[y1 * w + x]) - _land(metres[y0 * w + x])) / ((y1 - y0) * px_m) * relief
				var n := Vector3(-dx, -dy, 1.0).normalized()
				var lit := n.dot(light) / flat
				var ramp: Array = ramps[slots[i]]
				var step := 3 if lit >= LIT else (2 if lit >= SHADOW else (1 if lit >= SHADOW_DEEP else 0))
				c = ramp[step]
				# contour lines: where the height crosses a multiple of contour_m
				if contour_m > 0.0 and metres[i] > 0.0:
					var lvl := floori(metres[i] / contour_m)
					if lvl != floori(metres[y * w + x1] / contour_m) or lvl != floori(metres[y1 * w + x] / contour_m):
						c = ramp[maxi(step - 2, 0)] if step >= 2 else ramp[0].darkened(0.3)
			var o := i * 4
			bytes[o] = c.r8
			bytes[o + 1] = c.g8
			bytes[o + 2] = c.b8
			bytes[o + 3] = 255
	g.image = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, bytes)


## Water surface is flat in 3D: land shading ignores depth so coasts don't light up oddly.
static func _land(m: float) -> float:
	return maxf(m, 0.0)


## Seabed ramp, darker with depth (generator height thresholds as in TerrainGenerator.classify).
static func _water_color(h: float, ramp: Array) -> Color:
	if h > -0.07:
		return ramp[2]   # shallows
	if h > -0.3:
		return ramp[1]   # ocean
	return ramp[0]       # deep ocean


static func _ramp_colors() -> Array:
	var out := []
	for ramp in TerrainStyle.RAMPS:
		out.append(ramp.map(func(hx: String) -> Color: return Color(hx)))
	return out


## 1 px closed outline through [param corners] (image px), clipped to the image. Edges are
## stepped one pixel at a time, so a turned region still reads as crisp pixel lines.
static func _outline_polygon(img: Image, corners: PackedVector2Array, color: Color) -> void:
	var size := img.get_size()
	for i in corners.size():
		var a := corners[i]
		var b := corners[(i + 1) % corners.size()]
		var steps := maxi(1, ceili(maxf(absf(b.x - a.x), absf(b.y - a.y))))
		for t in steps + 1:
			var p := Vector2i(a.lerp(b, float(t) / steps).floor())
			if p.x >= 0 and p.y >= 0 and p.x < size.x and p.y < size.y:
				img.set_pixelv(p, color)
