@tool
class_name PlanetTerrain3D
extends Node3D
## A region of a generated planet as real Terrain3D ground, sized so mountains read against people.
## Owner: Terrain team. Drop-in for RegionTerrain3D (same build / height_at / map_to_world).
##
## SCALE (all tunable below)
##   The trail map is 640 x 400 px. One map pixel covers [member metres_per_px] metres
##   (default 4 m), so the region is 2.56 x 1.6 km: 256x the area of the first 160 x 100 m
##   stand-in. Objects stay real size: crew 1.7 m, rover 8 m.
##   What you see at each camera:
##     close (13 m across)  2 m ground facets, 4 m cliff steps, boulders, snow tufts
##     wide  (200 m+)       rolling hills ~10 m and mountains up to ~120 m
##   Use [member px_per_m] when converting metres to map pixels (e.g. offsets near a stop).
##
## HOW IT IS BUILT (build() or build_async())
##   1. sample    - ask the planet generator for height + biome on a coarse grid (one sample
##                  every sample_step_m), via the region sampler from PolarTerrain.
##   2. heights   - upscale to the 2 m vertex grid, add rolling hills, then cut terraces:
##                  flat shelves with steep 4 m risers (the low-poly cliff look). Then, if a
##                  trail_map is given, level a pad at each stop and grade a road along each trail.
##   3. textures  - one ground texture per vertex: rock where it is too steep for snow, else
##                  the generator biome, then the Arctic rule (snow, wind-scoured tundra patches).
##                  "Texture is the data": texture_at() reads the biome back from Terrain3D.
##   4. Terrain3D - import heights + control map; the ground gets toon_shader's 3-cut light().
##   5. water + TerrainScatter (snow tufts, rocks, boulders streamed around the camera).
##   Steps 1-3 are plain data work, so build_async() runs them on a worker thread and the
##   loading curtain keeps animating.
##
## TRAILS AND STOPS
##   Pass the trail map to create_for / create_for_async: stops get level pads, trails get a
##   graded road (optionally in a valley, see valley_width_m).
##   keep_clear(xz, r)      levels a flat pad (rover and crew stand level) and clears props.
##   keep_clear_line(a, b)  grades a smooth road between two stops and clears props.
##
## USE (inside any World3D, e.g. PixelWorldView.world)
##   var terrain := await PlanetTerrain3D.create_for_async(planet, region, view.world, view.camera)
##   rover.position = terrain.map_to_world(map_pos)

# --- tunables (Inspector, or set in code before build()) ---------------------------------

@export_group("Scale")
## Metres covered by one trail-map pixel. 4 -> a 2.56 x 1.6 km region.
@export var metres_per_px := 4.0
## Distance between Terrain3D vertices (m) = size of the low-poly ground facets.
@export var vertex_spacing := 2.0
## Height in metres of the highest generator mountains (generator height 1.0).
@export var land_height := 120.0
## Depth in metres of the deepest sea floor.
@export var sea_depth := 12.0
## Extra ground around the region so the wide camera never sees the edge (m).
@export var margin_m := 240.0

@export_group("Shape")
## Height (m) of the rolling hills laid over the generator's mountains.
@export var hill_height := 10.0
## Width (m) of one rolling hill.
@export var hill_size_m := 160.0
## Height (m) of one terrace step (cliff riser). Crew are 1.7 m.
@export var terrace_step := 4.0
## Fraction of each step that is flat shelf; the rest is the steep riser.
@export_range(0.0, 0.98) var terrace_flat := 0.82
## How much of the land is terraced (0 = smooth everywhere, 1 = terraced everywhere).
@export_range(0.0, 1.0) var terrace_coverage := 0.45

@export_group("Ground look")
## 0 = use the generator's biomes as they are. 1 = Arctic: snow on every flat face,
## with wind-scoured tundra patches (Art & Design terrain_look.md, landscape scale fix).
@export_range(0.0, 1.0) var snow_cover := 0.8
## Ground texture density. 48 = one texel per screen pixel at the closest zoom (style guide).
@export var texels_per_m := 48.0
## Slope (m per m) above which snow can't stick and the ground is rock (cliffs, risers).
@export var rock_slope := 0.9

@export_group("Trails and stops")
## Trails are smoothed over this distance (m), so a road climbs a cliff as a gentle ramp.
@export var grade_smoothing_m := 50.0
## Radius (m) of the flat pad levelled at every stop.
@export var pad_radius_m := 8.0
## Half-width (m) of the flat road bed.
@export var road_half_width_m := 3.0
## Beside a trail, for this many metres, the ground may rise no steeper than valley_slope:
## road cuts get sloped banks instead of sheer walls. 0 = off. Wider (40-70) also stops ridges
## hiding the rover, but walls in the Macro shot; the CameraRig clips ridges in front anyway.
@export var valley_width_m := 30.0
## Steepest bank (m per m) beside a trail. At or below tan(30 deg) = 0.58 the iso camera
## sees over it.
@export var valley_slope := 0.6
## Width (m) of the soft edge between a levelled pad or road and the natural ground.
@export var grade_falloff_m := 6.0

@export_group("")
## Stream snow tufts, rocks and boulders around the camera (TerrainScatter).
@export var props_enabled := true

const MAP_SIZE_PX := Vector2(640, 400)
const WATER_Y := 0.0
const SEA_ICE_Y := 0.6
const REGION_SIZE := 256
## The generator is sampled every sample_step_m metres; the rest is upscaled + detail noise.
## Must be a whole multiple of vertex_spacing.
const SAMPLE_STEP_M := 16.0

## Map pixels per metre (inverse of metres_per_px), for code that turns metres into map px.
var px_per_m: float:
	get: return 1.0 / metres_per_px

## Stops and trails to shape the ground around (set before build()). Optional.
var trail_map: TrailMap
var terrain: Terrain3D
var scatter: TerrainScatter
var _seed := 0
var _scatter_seed := 0
# Vertex grid: one value per Terrain3D vertex, starting at world x/z _grid_origin.
var _heights := PackedFloat32Array()
var _slots := PackedByteArray()
var _gw := 0
var _gh := 0
var _grid_origin := Vector2.ZERO
var _maps_dirty := false
var _task := -1   # WorkerThreadPool task id while build_async() runs
var _locked := {}  # vertex index -> true: flat stop pads that later edits leave alone
var _view_camera: Camera3D
var _lod_focus: Camera3D
var _focus_y := 0.0
var _images := []   # [height, control, start xz], made on the worker, imported on the main thread


## One call: build the region's ground into [param parent] and follow [param camera].
## With [param trails], every stop gets a level pad and every trail a graded road.
## Blocks for a second or two; prefer create_for_async() behind a loading screen.
static func create_for(planet: PlanetInfo, region: RegionInfo, parent: Node3D, camera: Camera3D = null, trails: TrailMap = null) -> PlanetTerrain3D:
	var t := _make(planet, parent)
	t.trail_map = trails
	t.build(PolarTerrain.region_sampler(planet, region))
	if camera:
		t.set_camera(camera)
	return t


## Same as create_for(), but the heavy data work runs on a worker thread. Use with await.
static func create_for_async(planet: PlanetInfo, region: RegionInfo, parent: Node3D, camera: Camera3D = null, trails: TrailMap = null) -> PlanetTerrain3D:
	var t := _make(planet, parent)
	t.trail_map = trails
	await t.build_async(PolarTerrain.region_sampler(planet, region))
	if camera:
		t.set_camera(camera)
	return t


static func _make(planet: PlanetInfo, parent: Node3D) -> PlanetTerrain3D:
	var t := PlanetTerrain3D.new()
	t.name = "PlanetTerrain3D"
	parent.add_child(t)
	t._seed = _seed_for(planet, "terrain")
	t._scatter_seed = _seed_for(planet, "scatter")
	return t


## The run's world seed picks this planet's terrain and scatter ("terrain:<id>", "scatter:<id>"
## streams, see core/seeds.gd). Without a run (editor preview) the planet's own terrain_seed is used.
static func _seed_for(planet: PlanetInfo, stream: String) -> int:
	var state: Node = null
	if not Engine.is_editor_hint():
		state = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("GameState")
	var world_seed: int = state.world_seed if state else 0
	if world_seed == 0:
		return planet.terrain_seed
	return Seeds.derive(world_seed, "%s:%s" % [stream, planet.id])


## [param sampler]: Callable(map_pos: Vector2) -> Vector2(height, biome), as PolarTerrain makes.
func build(sampler: Callable) -> void:
	var t0 := Time.get_ticks_msec()
	_generate(sampler)
	_finish(t0)


## build() with steps 1-3 on a worker thread. Await it.
func build_async(sampler: Callable) -> void:
	var t0 := Time.get_ticks_msec()
	_task = WorkerThreadPool.add_task(_generate.bind(sampler), true, "PlanetTerrain3D")
	while is_inside_tree() and not WorkerThreadPool.is_task_completed(_task):
		await get_tree().process_frame
	_wait_for_task()
	if is_inside_tree():
		_finish(t0)


func _wait_for_task() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_wait_for_task()   # never free this node while the worker is still filling it


## Steps 1-3: data only (no nodes), safe on a worker thread.
func _generate(sampler: Callable) -> void:
	var coarse := _sample(sampler)
	var fields := _noise_fields()
	_build_heights(coarse, fields)
	_shape_trails()
	_build_textures(coarse, fields)
	_images = _padded_images()


## Steps 4-5: nodes, on the main thread.
func _finish(t0: int) -> void:
	_create_terrain()
	_add_water()
	if props_enabled:
		scatter = TerrainScatter.new()
		scatter.name = "Scatter"
		add_child(scatter)
		scatter.setup(self, _scatter_seed)
	print("[PlanetTerrain3D] %.2f x %.2f km region, %d x %d vertices at %.0f m, %d ms" % [
		size_m().x / 1000.0, size_m().y / 1000.0, _gw, _gh, vertex_spacing, Time.get_ticks_msec() - t0])


## Terrain3D streams detail (and the scatter streams props) around where this camera looks.
## The iso camera sits kilometres back from what it looks at, so Terrain3D gets a stand-in
## camera (LodFocus) kept on the ground at the centre of the view: full detail is drawn
## there, not under the real camera.
func set_camera(camera: Camera3D) -> void:
	_view_camera = camera
	if _lod_focus == null:
		_lod_focus = Camera3D.new()
		_lod_focus.name = "LodFocus"
		_lod_focus.current = false
		add_child(_lod_focus)
	_follow_view()
	if terrain:
		terrain.set_camera(_lod_focus)
	if scatter:
		scatter.camera = camera


func _process(_delta: float) -> void:
	_follow_view()


func _follow_view() -> void:
	if _view_camera and _lod_focus:
		var f := focus_point()
		_lod_focus.global_position = Vector3(f.x, height_at_world(f.x, f.y) + 10.0, f.y)


## Where detail is needed (world x/z): for the orthographic iso view, the ground point at the
## centre of the view; for a perspective view (the Macro shot), the camera itself.
func focus_point() -> Vector2:
	if _view_camera == null:
		return size_m() * 0.5
	var t := _view_camera.global_transform
	if _view_camera.projection == Camera3D.PROJECTION_PERSPECTIVE:
		return Vector2(t.origin.x, t.origin.z)
	var forward := -t.basis.z
	var p := t.origin
	if forward.y < -0.01:
		p += forward * ((t.origin.y - _focus_y) / -forward.y)
	_focus_y = height_at_world(p.x, p.z)
	return Vector2(p.x, p.z)


## Region size in metres.
func size_m() -> Vector2:
	return MAP_SIZE_PX * metres_per_px


# --- 1. sample the generator on a coarse grid ---------------------------------------------

## Returns {w, h, origin (world m), height[], biome[]}, one sample every SAMPLE_STEP_M.
func _sample(sampler: Callable) -> Dictionary:
	# chosen so the vertex grid made from these samples starts exactly on a vertex
	# (see _build_heights): our grid then lines up 1:1 with Terrain3D's vertices
	var k := int(round(SAMPLE_STEP_M / vertex_spacing))
	var origin := -Vector2.ONE * snappedf(margin_m, vertex_spacing) + Vector2.ONE * (k - 1) * 0.5 * vertex_spacing
	var w := int((size_m().x + 2 * margin_m) / SAMPLE_STEP_M) + 2
	var h := int((size_m().y + 2 * margin_m) / SAMPLE_STEP_M) + 2
	var heights := PackedFloat32Array()
	var biomes := PackedInt32Array()
	heights.resize(w * h)
	biomes.resize(w * h)
	for y in h:
		for x in w:
			var s: Vector2 = sampler.call((origin + Vector2(x, y) * SAMPLE_STEP_M) * px_per_m)
			heights[y * w + x] = s.x
			biomes[y * w + x] = int(s.y)
	return {"w": w, "h": h, "origin": origin, "height": heights, "biome": biomes}


# --- 2. heights on the vertex grid ----------------------------------------------------------

## Detail noise as whole images (fast, C++), one value per vertex, 0..1.
## hills: rolling hills. terrace: where terraces are cut. patch: snow vs scoured tundra.
## wobble_x / wobble_z: how far biome borders wander.
func _noise_fields() -> Dictionary:
	# the vertex grid is the coarse grid upscaled by k, pixel centres aligned (see _build_heights)
	var k := int(round(SAMPLE_STEP_M / vertex_spacing))
	var w := (int((size_m().x + 2 * margin_m) / SAMPLE_STEP_M) + 2) * k
	var h := (int((size_m().y + 2 * margin_m) / SAMPLE_STEP_M) + 2) * k
	var fields := {"w": w, "h": h}
	var specs := {   # name: [seed offset, size in metres, octaves]
		"hills": [11, hill_size_m, 3],
		"terrace": [23, 260.0, 2],
		"patch": [37, 70.0, 3],
		"wobble_x": [41, 40.0, 2],
		"wobble_z": [53, 40.0, 2],
	}
	for key in specs:
		var n := FastNoiseLite.new()
		n.seed = _seed + specs[key][0]
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.fractal_octaves = specs[key][2]
		n.frequency = vertex_spacing / specs[key][1]   # image pixels are vertices
		fields[key] = n.get_image(w, h, false, false, false).get_data()   # L8 bytes
	return fields


func _build_heights(c: Dictionary, f: Dictionary) -> void:
	# Upscale the coarse heights smoothly (cubic) by k = vertices per sample. Image.resize maps
	# pixel centres, so vertex j sits (k - 1) / 2 vertices before coarse sample j / k.
	var k := int(round(SAMPLE_STEP_M / vertex_spacing))
	var cw: int = c.w
	var ch: int = c.h
	_gw = cw * k
	_gh = ch * k
	_grid_origin = (c.origin as Vector2) - Vector2.ONE * (k - 1) * 0.5 * vertex_spacing
	var img := Image.create_from_data(cw, ch, false, Image.FORMAT_RF, (c.height as PackedFloat32Array).to_byte_array())
	img.resize(_gw, _gh, Image.INTERPOLATE_CUBIC)
	var up := img.get_data().to_float32_array()
	# sea ice as a smooth 0..1 mask (upscaled like the heights), so floes have round edges
	var biomes: PackedInt32Array = c.biome
	var ice_small := PackedFloat32Array()
	ice_small.resize(cw * ch)
	for i in cw * ch:
		ice_small[i] = 1.0 if biomes[i] == Biomes.SEA_ICE else 0.0
	var ice_img := Image.create_from_data(cw, ch, false, Image.FORMAT_RF, ice_small.to_byte_array())
	ice_img.resize(_gw, _gh, Image.INTERPOLATE_CUBIC)
	var ice := ice_img.get_data().to_float32_array()
	var hills: PackedByteArray = f.hills
	var terr: PackedByteArray = f.terrace
	var wob: PackedByteArray = f.wobble_x
	var step := terrace_step
	var flat := terrace_flat
	_heights.resize(_gw * _gh)
	for gy in _gh:
		for gx in _gw:
			var i := gy * _gw + gx
			var g := up[i]
			if g <= 0.02 and ice[i] + (wob[i] / 255.0 - 0.5) * 0.6 > 0.5:
				_heights[i] = SEA_ICE_Y
				continue
			if g <= 0.0:
				_heights[i] = WATER_Y - 1.0 + g * sea_depth
				continue
			var inland := clampf(g * 10.0, 0.0, 1.0)   # calm, low shores
			var hv := 1.0 + pow(g, 1.3) * land_height + (hills[i] / 255.0 - 0.5) * 2.0 * hill_height * inland
			# terraces: flat shelves, then a steep riser up to the next step
			var t := hv / step
			var fl := floorf(t)
			var riser := clampf((t - fl - flat) / (1.0 - flat), 0.0, 1.0)
			var stepped := (fl + riser) * step
			var mask := clampf((terr[i] / 255.0 - (1.0 - terrace_coverage)) * 5.0, 0.0, 1.0) * inland
			_heights[i] = lerpf(hv, stepped, mask)


# --- 3. one ground texture per vertex -------------------------------------------------------

func _build_textures(c: Dictionary, f: Dictionary) -> void:
	var k := int(round(SAMPLE_STEP_M / vertex_spacing))
	var biomes: PackedInt32Array = c.biome
	var cw: int = c.w
	var ch: int = c.h
	var wob_x: PackedByteArray = f.wobble_x
	var wob_z: PackedByteArray = f.wobble_z
	var patch: PackedByteArray = f.patch
	var wobble := 24.0 / vertex_spacing   # how far a biome border wanders, in vertices
	# patch noise above this -> wind-scoured tundra instead of snow (noise sits around 0.5)
	var scour := 0.5 + (snow_cover - 0.5) * 0.6
	_slots.resize(_gw * _gh)
	for gy in _gh:
		for gx in _gw:
			var i := gy * _gw + gx
			@warning_ignore("integer_division")
			var jx := int(gx + (wob_x[i] / 255.0 - 0.5) * 2.0 * wobble) / k
			@warning_ignore("integer_division")
			var jz := int(gy + (wob_z[i] / 255.0 - 0.5) * 2.0 * wobble) / k
			var b := biomes[clampi(jz, 0, ch - 1) * cw + clampi(jx, 0, cw - 1)]
			var slot: int = TerrainStyle.BIOME_TEXTURE.get(b, TerrainStyle.Tex.TUNDRA)
			var h := _heights[i]
			if slot == TerrainStyle.Tex.SAND and h > 3.0:
				slot = TerrainStyle.Tex.TUNDRA   # sand only on real shores: no orange rims inland
			if is_equal_approx(h, SEA_ICE_Y):
				slot = TerrainStyle.Tex.SNOW   # sea ice
			elif snow_cover > 0.0 and h <= WATER_Y:
				slot = TerrainStyle.Tex.SEABED   # no orange shallows under Arctic water
			elif h > WATER_Y + 0.7 and _slope_at(gx, gy) > rock_slope:
				slot = TerrainStyle.Tex.ROCK   # too steep for snow: cliffs and terrace risers
			elif snow_cover > 0.0:
				# Arctic: all land is snow, except gentle south-facing or wind-scoured patches
				# (rock on steep ground is added later as an overlay, in _padded_images)
				var south := (_heights[maxi(gy - 1, 0) * _gw + gx] - _heights[mini(gy + 1, _gh - 1) * _gw + gx]) / (2.0 * vertex_spacing)
				var scoured := patch[i] / 255.0 + clampf(south, 0.0, 0.5) * 0.3 > scour
				slot = TerrainStyle.Tex.TUNDRA if scoured else TerrainStyle.Tex.SNOW
			_slots[i] = slot


# --- 4. Terrain3D -------------------------------------------------------------------------

func _create_terrain() -> void:
	terrain = Terrain3D.new()
	terrain.name = "Terrain3D"
	terrain.region_size = REGION_SIZE as Terrain3D.RegionSize
	terrain.vertex_spacing = vertex_spacing
	terrain.mesh_size = 48
	terrain.mesh_lods = 5   # 7 crashes Vulkan on llvmpipe
	terrain.free_editor_textures = false   # assets are made at runtime, not saved (set before add_child)
	add_child(terrain)
	# after add_child: Terrain3D 1.1 makes its collision object on entering the tree and drops
	# an earlier collision_mode (it fell back to DYNAMIC_GAME). height_at() reads the data directly.
	terrain.collision_mode = Terrain3DCollision.DISABLED
	terrain.material.world_background = Terrain3DMaterial.NONE
	terrain.material.texture_filtering = Terrain3DMaterial.NEAREST   # 1.1 renumbered this enum: 1 is now LINEAR
	terrain.material.auto_shader_enabled = false
	terrain.assets = Terrain3DAssets.new()
	for slot in TerrainStyle.TEX_NAMES.size():
		var tex := TerrainStyle.make_texture_asset(slot, _seed)
		tex.uv_scale = texels_per_m / 32.0
		tex.detiling_rotation = 0.0   # rotated texels break the pixel grid
		terrain.assets.set_texture_asset(slot, tex)
	var start: Vector2 = _images[2]
	terrain.data.import_images([_images[0], _images[1], null], Vector3(start.x, 0, start.y), 0.0, 1.0)
	_images.clear()
	_apply_toon()


## Steepest slope (metres per metre) at a vertex, from its four neighbours.
func _slope_at(gx: int, gy: int) -> float:
	var dx := absf(_heights[gy * _gw + mini(gx + 1, _gw - 1)] - _heights[gy * _gw + maxi(gx - 1, 0)])
	var dz := absf(_heights[mini(gy + 1, _gh - 1) * _gw + gx] - _heights[maxi(gy - 1, 0) * _gw + gx])
	return maxf(dx, dz) / (2.0 * vertex_spacing)


## Heights + control map as images, padded so the import starts on a region corner
## (Terrain3D 1.0.2 only filled every region when it did; kept for 1.1.0). Returns [height, control, start xz].
func _padded_images() -> Array:
	var nslots := TerrainStyle.TEX_NAMES.size()
	var table := PackedFloat32Array()   # pre-encoded control value per texture slot
	table.resize(nslots)
	for b in nslots:
		table[b] = Terrain3DUtil.as_float(Terrain3DUtil.enc_base(b))
	var region_m := REGION_SIZE * vertex_spacing
	var start := (_grid_origin / region_m).floor() * region_m
	var off := Vector2i(((_grid_origin - start) / vertex_spacing).round())
	var pw := ceili(float(off.x + _gw) / REGION_SIZE) * REGION_SIZE
	var ph := ceili(float(off.y + _gh) / REGION_SIZE) * REGION_SIZE
	var control := PackedFloat32Array()
	control.resize(_gw * _gh)
	for i in _gw * _gh:
		control[i] = table[_slots[i]]
	var hp := _pad(_heights, off, pw, ph)
	var cp := _pad(control, off, pw, ph)
	return [
		Image.create_from_data(pw, ph, false, Image.FORMAT_RF, hp.to_byte_array()),
		Image.create_from_data(pw, ph, false, Image.FORMAT_RF, cp.to_byte_array()),
		start,
	]


## Copies a _gw x _gh grid into a pw x ph image at offset [param off], repeating edge pixels.
func _pad(grid: PackedFloat32Array, off: Vector2i, pw: int, ph: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for y in ph:
		var sy := clampi(y - off.y, 0, _gh - 1)
		var row := grid.slice(sy * _gw, (sy + 1) * _gw)
		var left := PackedFloat32Array()
		left.resize(off.x)
		left.fill(row[0])
		var right := PackedFloat32Array()
		right.resize(pw - off.x - _gw)
		right.fill(row[_gw - 1])
		out.append_array(left)
		out.append_array(row)
		out.append_array(right)
	return out


## Ground toon bands: Terrain3D's own generated shader plus toon_shader's light() (3 cuts).
func _apply_toon() -> void:
	var mat: Terrain3DMaterial = terrain.material
	mat.shader_override_enabled = true
	var base: Shader = mat.shader_override
	if base == null or base.code.find("void light()") != -1:
		return
	var sh := Shader.new()
	sh.code = base.code + TOON_LIGHT
	mat.shader_override = sh
	mat.set_shader_param("toon_cuts", 3)
	mat.set_shader_param("toon_wrap", 0.0)
	mat.set_shader_param("toon_steepness", 1.0)


const TOON_LIGHT := """

// --- toon light, same maths as assets/shaders/toon_shader.gdshader ---
uniform int toon_cuts : hint_range(1, 8) = 3;
uniform float toon_wrap : hint_range(-2.0, 2.0) = 0.0;
uniform float toon_steepness : hint_range(1.0, 8.0) = 1.0;
void light() {
	float NdotL = dot(NORMAL, LIGHT);
	float d = (NdotL + (ATTENUATION - 1.0) + toon_wrap) * toon_steepness;
	float inv = 1.0 / float(toon_cuts);
	float stepped = clamp(d + mod(1.0 - d, inv), 0.0, 1.0);
	DIFFUSE_LIGHT += ALBEDO.rgb * LIGHT_COLOR / PI * stepped;
}
"""


# --- 5. water -----------------------------------------------------------------------------

func _add_water() -> void:
	var water := MeshInstance3D.new()
	water.name = "Water"
	var plane := PlaneMesh.new()
	plane.size = Vector2(40000, 40000)   # to the horizon of the Macro shot
	water.mesh = plane
	water.position = Vector3(size_m().x * 0.5, WATER_Y, size_m().y * 0.5)
	water.material_override = PixelMaterials.water(Color("1d3f78"), Color(0.33, 0.6, 0.85, 0.75), plane.size / 24.0)
	water.extra_cull_margin = 16384.0
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


# --- trails and stops: level pads, graded roads -------------------------------------------

## Step 2b: graded roads, then level pads at every stop (data only, on the worker).
## Pads go last so no road ramp tilts a stop.
func _shape_trails() -> void:
	if trail_map == null:
		return
	for edge in trail_map.edges:
		var road := PackedVector2Array()
		for p in trail_map.path_of(edge):   # the planned road (RoutePlanner), map px -> metres
			road.append(p * metres_per_px)
		grade_path(road, road_half_width_m, valley_width_m)
	for landmark in trail_map.landmarks:
		level_pad(landmark.map_position * metres_per_px, pad_radius_m, true)


## Levels a round pad at the height of its centre, blending out over grade_falloff_m.
## Stops and landmark props sit on these, so the rover and crew stand level. A pad on the
## shore fills in the water under it. With [param lock], later edits (props, roads) leave the
## flat part alone, so a stop stays level.
func level_pad(xz: Vector2, radius_m: float, lock := false) -> void:
	var target := height_at_world(xz.x, xz.y)
	if target <= WATER_Y + 0.05:
		return   # on water or sea ice: already flat
	var reach := radius_m + grade_falloff_m
	var box := Rect2(xz - Vector2.ONE * reach, Vector2.ONE * reach * 2.0)
	_edit_heights(box, func(p: Vector2, h: float) -> float:
		var w := 1.0 - smoothstep(radius_m, reach, p.distance_to(xz))
		return lerpf(maxf(h, WATER_Y), target, w), null, true)
	if lock:
		_for_vertices(box, func(i: int, p: Vector2) -> void:
			if p.distance_to(xz) <= radius_m:
				_locked[i] = true)


## Grades a straight road from a to b. See grade_path.
func grade_trail(a: Vector2, b: Vector2, half_width_m: float, valley_m := 0.0) -> void:
	grade_path(PackedVector2Array([a, b]), half_width_m, valley_m)


## Grades a road along [param road] (points in metres): the ground's own profile along the
## road, smoothed over grade_smoothing_m, with both ends pinned to the ground at the stops.
## With [param valley_m] > 0, the ground within that distance may rise no steeper than
## valley_slope from the road, so the trail sits in a valley the camera can see into.
func grade_path(road: PackedVector2Array, half_width_m: float, valley_m := 0.0) -> void:
	# cut the road into short straight pieces: [start, end, distance along the road at start]
	var piece_m := 16.0
	var pts := RoutePlanner.resample(road, piece_m)
	var length := RoutePlanner.path_length(pts)
	if length < vertex_spacing:
		return
	var starts := PackedFloat32Array()
	var along := 0.0
	for i in pts.size() - 1:
		starts.append(along)
		along += pts[i].distance_to(pts[i + 1])
	# height profile every vertex_spacing along the road
	var n := maxi(2, int(length / vertex_spacing))
	var profile := PackedFloat32Array()
	profile.resize(n + 1)
	for i in n + 1:
		var p := RoutePlanner.point_along(pts, float(i) / n)
		profile[i] = height_at_world(p.x, p.y)
	var ends := Vector2(profile[0], profile[n])
	var r := maxi(1, int(grade_smoothing_m * 0.5 / vertex_spacing))
	for pass_i in 3:   # three box blurs ~ a smooth bell
		profile = _box_blur(profile, r)
	var drift := Vector2(profile[0], profile[n]) - ends
	for i in n + 1:
		profile[i] = maxf(profile[i] - lerpf(drift.x, drift.y, float(i) / n), WATER_Y)
	var reach := maxf(half_width_m + grade_falloff_m, half_width_m + valley_m)
	var step := length / n
	# a vertex near piece k may be closest to a neighbouring piece on a bend: check those too
	var window := ceili(reach / piece_m) + 1
	var count := pts.size() - 1
	var done := {}
	for k in count:
		var k0 := maxi(k - window, 0)
		var k1 := mini(k + window, count - 1)
		var edit := func(p: Vector2, h: float) -> float:
			var best_d := INF
			var best_t := 0.0
			for j in range(k0, k1 + 1):
				var a := pts[j]
				var seg := pts[j + 1] - a
				var seg_len := seg.length()
				var u := clampf((p - a).dot(seg) / maxf(seg_len * seg_len, 0.0001), 0.0, 1.0)
				var d := p.distance_to(a + seg * u)
				if d < best_d:
					best_d = d
					best_t = starts[j] + u * seg_len
			if best_d >= reach:
				return h
			var level := profile[clampi(int(round(best_t / step)), 0, n)]
			var w := 1.0 - smoothstep(half_width_m, half_width_m + grade_falloff_m, best_d)
			h = lerpf(h, level, w)
			if valley_m > 0.0:
				h = minf(h, level + maxf(best_d - half_width_m, 0.0) * valley_slope)
			return h
		# only the strip around this piece is visited, never the whole bounding box
		_edit_heights(Rect2(pts[k], Vector2.ZERO).expand(pts[k + 1]).grow(reach), edit, done)


static func _box_blur(v: PackedFloat32Array, r: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(v.size())
	var last := v.size() - 1
	for i in v.size():
		var s := 0.0
		for j in range(i - r, i + r + 1):
			s += v[clampi(j, 0, last)]
		out[i] = s / (2 * r + 1)
	return out


## Calls [param fn](vertex index, world xz) for every grid vertex inside [param box].
func _for_vertices(box: Rect2, fn: Callable) -> void:
	var lo := Vector2i(((box.position - _grid_origin) / vertex_spacing).floor()).clamp(Vector2i.ZERO, Vector2i(_gw - 1, _gh - 1))
	var hi := Vector2i(((box.end - _grid_origin) / vertex_spacing).ceil()).clamp(Vector2i.ZERO, Vector2i(_gw - 1, _gh - 1))
	for gy in range(lo.y, hi.y + 1):
		for gx in range(lo.x, hi.x + 1):
			fn.call(gy * _gw + gx, _grid_origin + Vector2(gx, gy) * vertex_spacing)


## Runs [param fn](world xz, height) -> new height on every land vertex in [param box],
## writing into our grid and into Terrain3D. The mesh refreshes once, at the end of the frame.
## Skips locked stop pads. [param done]: vertex indices already edited in this pass (skipped),
## for overlapping boxes. [param fill_water]: also edit sea-floor vertices (shore pads).
func _edit_heights(box: Rect2, fn: Callable, done: Variant = null, fill_water := false) -> void:
	if done == null:
		done = {}
	var lo := Vector2i(((box.position - _grid_origin) / vertex_spacing).floor()).clamp(Vector2i.ZERO, Vector2i(_gw - 1, _gh - 1))
	var hi := Vector2i(((box.end - _grid_origin) / vertex_spacing).ceil()).clamp(Vector2i.ZERO, Vector2i(_gw - 1, _gh - 1))
	for gy in range(lo.y, hi.y + 1):
		for gx in range(lo.x, hi.x + 1):
			var i := gy * _gw + gx
			var old := _heights[i]
			if (old <= WATER_Y and not fill_water) or done.has(i) or _locked.has(i):
				continue
			done[i] = true
			var p := _grid_origin + Vector2(gx, gy) * vertex_spacing
			var h: float = fn.call(p, old)
			if absf(h - old) < 0.01:
				continue
			_heights[i] = h
			# a cut through a cliff after the textures exist: packed snow, not rock
			var repaint := _slots.size() > i and _slots[i] == TerrainStyle.Tex.ROCK
			if repaint:
				_slots[i] = TerrainStyle.Tex.SNOW
			if terrain:
				terrain.data.set_height(Vector3(p.x, 0.0, p.y), h)
				if repaint:
					terrain.data.set_control_base_id(Vector3(p.x, 0.0, p.y), TerrainStyle.Tex.SNOW)
	if terrain and not _maps_dirty:
		_maps_dirty = true
		_refresh_maps.call_deferred()


func _refresh_maps() -> void:
	_maps_dirty = false
	terrain.data.update_maps(Terrain3DRegion.TYPE_HEIGHT, true, false)
	terrain.data.update_maps(Terrain3DRegion.TYPE_CONTROL, true, false)


# --- queries (RegionTerrain3D API + extras) -----------------------------------------------

## Ground height in metres at world x/z (the water surface counts as ground).
func height_at_world(x: float, z: float) -> float:
	var h := NAN
	if terrain:
		h = terrain.data.get_height(Vector3(x, 0.0, z))   # exact: matches the drawn mesh
	if is_nan(h):
		h = _grid_height(x, z)
	return maxf(h, WATER_Y)


## Bilinear height from our own vertex grid (fallback outside Terrain3D's regions).
func _grid_height(x: float, z: float) -> float:
	if _gw == 0:
		return 0.0
	var g := (Vector2(x, z) - _grid_origin) / vertex_spacing
	var c := clampi(int(floor(g.x)), 0, _gw - 2)
	var r := clampi(int(floor(g.y)), 0, _gh - 2)
	var fx := clampf(g.x - c, 0.0, 1.0)
	var fz := clampf(g.y - r, 0.0, 1.0)
	var h0 := lerpf(_heights[r * _gw + c], _heights[r * _gw + c + 1], fx)
	var h1 := lerpf(_heights[(r + 1) * _gw + c], _heights[(r + 1) * _gw + c + 1], fx)
	return lerpf(h0, h1, fz)


## Ground height under a trail-map point (map px).
func height_at(map_pos: Vector2) -> float:
	var m := map_pos * metres_per_px
	return height_at_world(m.x, m.y)


## Trail-map point (map px) -> world position on the ground.
func map_to_world(map_pos: Vector2) -> Vector3:
	var m := map_pos * metres_per_px
	return Vector3(m.x, height_at_world(m.x, m.y), m.y)


## World position -> trail-map point (map px).
func world_to_map(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z) * px_per_m


## The ground texture (TerrainStyle.Tex) at a world point: the biome data, read from Terrain3D.
func texture_at(p: Vector3) -> int:
	if terrain:
		return terrain.data.get_control_base_id(Vector3(p.x, 0.0, p.z))
	return -1


func texture_name_at(p: Vector3) -> String:
	var t := texture_at(p)
	return TerrainStyle.TEX_NAMES[t] if t >= 0 and t < TerrainStyle.TEX_NAMES.size() else ""


## Texture slot from our own grid (fast; the scatter uses it).
func slot_at(x: float, z: float) -> int:
	var g := ((Vector2(x, z) - _grid_origin) / vertex_spacing).round()
	return _slots[clampi(int(g.y), 0, _gh - 1) * _gw + clampi(int(g.x), 0, _gw - 1)]


## The built ground under a trail-map point: {height_m, slot}. For maps drawn after the
## terrain exists (they then match the 3D world exactly).
func ground_at(map_pos: Vector2) -> Dictionary:
	var m := map_pos * metres_per_px
	return {"height_m": height_at_world(m.x, m.y), "slot": slot_at(m.x, m.y)}


## Keeps a stop or landmark prop clear: levels a pad there and keeps scatter out of it.
func keep_clear(xz: Vector2, radius_m: float) -> void:
	level_pad(xz, radius_m)
	if scatter:
		scatter.keep_clear(xz, radius_m)


## Keeps a trail clear: grades a smooth road between two stops (unless the trail_map already
## shaped the roads at build time) and keeps scatter off it.
func keep_clear_line(a: Vector2, b: Vector2, radius_m: float) -> void:
	if trail_map == null:
		grade_trail(a, b, radius_m)
	if scatter:
		scatter.keep_clear_line(a, b, radius_m)
