@tool
class_name PlanetTerrain3D
extends Node3D
## A region of a generated planet as real Terrain3D ground, at landscape scale.
## Owner: Planets and Terrain team. Drop-in for RegionTerrain3D (same build / height_at /
## map_to_world), but the trail map is stretched over kilometres instead of metres.
##
## SCALE
##   The trail map is 640 x 400 px. One map pixel covers [member metres_per_px] metres
##   (default 25 m), so the region is 16 x 10 km, with tall mountains and wide plains.
##   Objects (rover, crew, props) stay real size, so the world feels vast around them.
##   Use [member px_per_m] when converting metres to map pixels (e.g. offsets near a stop).
##
## HOW IT IS BUILT (build())
##   1. sample    - ask the planet generator for height + biome on a coarse grid (one sample
##                  every SAMPLE_PX map pixels), via the region sampler from PolarTerrain.
##   2. heights   - upscale to the Terrain3D vertex grid (vertex_spacing m) and add ridged
##                  crag noise, strongest on mountains, so slopes break into cliffs.
##   3. textures  - one ground texture per vertex from the biome (TerrainStyle.Tex), with a
##                  noise wobble so biome borders are organic, not stair-steps.
##                  "Texture is the data": texture_at() reads the biome back from Terrain3D.
##   4. Terrain3D - import heights + control map; the ground gets toon_shader's 3-cut light().
##   5. water + TerrainScatter (trees, rocks and grass streamed around the camera).
##
## USE (inside any World3D, e.g. PixelWorldView.world)
##   var terrain := PlanetTerrain3D.create_for(planet, region, view.world, view.camera)
##   rover.position = terrain.map_to_world(map_pos)
##   terrain.keep_clear(Vector2(x, z), radius_m)   # no trees on stops / trails

# --- tunables (Inspector, or set in code before build()) ---------------------------------

## Metres covered by one trail-map pixel. 25 -> a 16 x 10 km region.
@export var metres_per_px := 25.0
## Height in metres of the highest generator mountains (generator height 1.0).
@export var land_height := 650.0
## Depth in metres of the deepest sea floor.
@export var sea_depth := 40.0
## Crag detail on mountains, as a fraction of land_height.
@export var crag_strength := 0.18
## Distance between Terrain3D vertices (m). Bigger = chunkier facets and faster builds.
@export var vertex_spacing := 8.0
## Extra ground around the region so the horizon never shows the edge (m).
@export var margin_m := 1000.0
## Ground texture density. 48 = one texel per screen pixel at the closest zoom; lower reads
## calmer from the wide cameras (textures are 32 x 32).
@export var texels_per_m := 8.0
## Stream trees, rocks and grass around the camera (TerrainScatter).
@export var props_enabled := true

const MAP_SIZE_PX := Vector2(640, 400)
## The generator is sampled once every SAMPLE_PX map pixels; heights are upscaled from there.
const SAMPLE_PX := 2.0
const WATER_Y := 0.0
const SEA_ICE_Y := 0.6
const REGION_SIZE := 256

## Map pixels per metre (inverse of metres_per_px), for code that turns metres into map px.
var px_per_m: float:
	get: return 1.0 / metres_per_px

var terrain: Terrain3D
var scatter: TerrainScatter
var _seed := 0
# Vertex grid: one value per Terrain3D vertex, starting at world x/z _grid_origin.
var _heights := PackedFloat32Array()
var _slots := PackedByteArray()
var _gw := 0
var _gh := 0
var _grid_origin := Vector2.ZERO


## One call: build the region's ground into [param parent] and follow [param camera].
static func create_for(planet: PlanetInfo, region: RegionInfo, parent: Node3D, camera: Camera3D = null) -> PlanetTerrain3D:
	var t := PlanetTerrain3D.new()
	t.name = "PlanetTerrain3D"
	parent.add_child(t)
	t._seed = planet.terrain_seed
	t.build(PolarTerrain.region_sampler(planet, region))
	if camera:
		t.set_camera(camera)
	return t


## [param sampler]: Callable(map_pos: Vector2) -> Vector2(height, biome), as PolarTerrain makes.
func build(sampler: Callable) -> void:
	var t0 := Time.get_ticks_msec()
	var coarse := _sample(sampler)
	_build_heights(coarse)
	_build_textures(coarse)
	_create_terrain()
	_add_water()
	if props_enabled:
		scatter = TerrainScatter.new()
		scatter.name = "Scatter"
		add_child(scatter)
		scatter.setup(self, _seed)
	print("[PlanetTerrain3D] %.1f x %.1f km region, %d x %d vertices at %.0f m, %d ms" % [
		size_m().x / 1000.0, size_m().y / 1000.0, _gw, _gh, vertex_spacing, Time.get_ticks_msec() - t0])


## Terrain3D streams detail (and the scatter streams props) around this camera.
func set_camera(camera: Camera3D) -> void:
	if terrain:
		terrain.set_camera(camera)
	if scatter:
		scatter.camera = camera


## Region size in metres.
func size_m() -> Vector2:
	return MAP_SIZE_PX * metres_per_px


# --- 1. sample the generator on a coarse grid ---------------------------------------------

## Returns {w, h, origin (map px), step (map px), height[], biome[]}.
func _sample(sampler: Callable) -> Dictionary:
	var margin_px := margin_m / metres_per_px
	var origin := -Vector2(margin_px, margin_px)
	var w := int((MAP_SIZE_PX.x + 2 * margin_px) / SAMPLE_PX) + 2
	var h := int((MAP_SIZE_PX.y + 2 * margin_px) / SAMPLE_PX) + 2
	var heights := PackedFloat32Array()
	var biomes := PackedInt32Array()
	heights.resize(w * h)
	biomes.resize(w * h)
	for y in h:
		for x in w:
			var s: Vector2 = sampler.call(origin + Vector2(x, y) * SAMPLE_PX)
			heights[y * w + x] = s.x
			biomes[y * w + x] = int(s.y)
	return {"w": w, "h": h, "origin": origin, "step": SAMPLE_PX, "height": heights, "biome": biomes}


## Fractional coarse-grid coordinates of a world x/z point.
func _coarse_coord(c: Dictionary, x: float, z: float) -> Vector2:
	return (Vector2(x, z) / metres_per_px - c.origin) / c.step


## Biome of the nearest coarse sample.
func _coarse_biome(c: Dictionary, x: float, z: float) -> int:
	var cc := _coarse_coord(c, x, z)
	var biomes: PackedInt32Array = c.biome
	return biomes[clampi(int(cc.y + 0.5), 0, c.h - 1) * c.w + clampi(int(cc.x + 0.5), 0, c.w - 1)]


# --- 2. heights on the vertex grid ----------------------------------------------------------

func _build_heights(c: Dictionary) -> void:
	_grid_origin = Vector2(-margin_m, -margin_m)
	_gw = int((size_m().x + 2 * margin_m) / vertex_spacing) + 1
	_gh = int((size_m().y + 2 * margin_m) / vertex_spacing) + 1
	# Upscale the coarse heights smoothly (cubic) so one image pixel = one vertex.
	var cw: int = c.w
	var ch: int = c.h
	var small := Image.create_from_data(cw, ch, false, Image.FORMAT_RF, (c.height as PackedFloat32Array).to_byte_array())
	var vertices_per_sample := SAMPLE_PX * metres_per_px / vertex_spacing
	var big_w := int(round(cw * vertices_per_sample))
	var big_h := int(round(ch * vertices_per_sample))
	small.resize(big_w, big_h, Image.INTERPOLATE_CUBIC)
	var up := small.get_data().to_float32_array()
	# Image.resize maps pixel centres, so coarse sample i sits at big pixel (i + 0.5) * k - 0.5.
	var shift := 0.5 * vertices_per_sample - 0.5

	var crags := FastNoiseLite.new()
	crags.seed = _seed + 99
	crags.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	crags.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	crags.fractal_octaves = 4
	crags.frequency = 1.0 / 900.0
	# coarse-grid position of vertex (gx, gy) = base + g * per_vertex (in coarse samples)
	var per_vertex := vertex_spacing / (metres_per_px * SAMPLE_PX)
	var base := _coarse_coord(c, _grid_origin.x, _grid_origin.y)
	var biomes: PackedInt32Array = c.biome
	_heights.resize(_gw * _gh)
	for gy in _gh:
		var z := _grid_origin.y + gy * vertex_spacing
		var cy := base.y + gy * per_vertex
		var by := clampi(int(round(cy * vertices_per_sample + shift)), 0, big_h - 1)
		var brow := clampi(int(cy + 0.5), 0, ch - 1) * cw
		for gx in _gw:
			var cx := base.x + gx * per_vertex
			var bx := clampi(int(round(cx * vertices_per_sample + shift)), 0, big_w - 1)
			var b := biomes[brow + clampi(int(cx + 0.5), 0, cw - 1)]
			var x := _grid_origin.x + gx * vertex_spacing
			_heights[gy * _gw + gx] = _height_for(up[by * big_w + bx], b, crags.get_noise_2d(x, z))


## Generator height (-1..1) + biome + crag noise -> metres.
func _height_for(h: float, biome: int, crag: float) -> float:
	if biome == Biomes.SEA_ICE:
		return SEA_ICE_Y
	if h <= 0.0:
		return WATER_Y - 2.0 + h * sea_depth
	var land := 1.0 + pow(h, 1.4) * land_height
	# crags grow with altitude: calm plains, broken ridges on the mountains
	var mountain := smoothstep(0.15, 0.6, h)
	return land + crag * crag_strength * land_height * mountain


# --- 3. one ground texture per vertex -------------------------------------------------------

func _build_textures(c: Dictionary) -> void:
	var wobble := FastNoiseLite.new()
	wobble.seed = _seed + 5
	wobble.frequency = 1.0 / 120.0
	wobble.fractal_octaves = 3
	var wobble_m := 60.0   # how far a biome border can wander (m)
	var biomes: PackedInt32Array = c.biome
	var cw: int = c.w
	var ch: int = c.h
	var to_coarse := 1.0 / (metres_per_px * SAMPLE_PX)   # metres -> coarse samples
	var origin: Vector2 = c.origin / SAMPLE_PX
	_slots.resize(_gw * _gh)
	for gy in _gh:
		var z := _grid_origin.y + gy * vertex_spacing
		for gx in _gw:
			var x := _grid_origin.x + gx * vertex_spacing
			var jx := (x + wobble.get_noise_2d(x, z) * wobble_m) * to_coarse - origin.x
			var jz := (z + wobble.get_noise_2d(z + 777.0, x) * wobble_m) * to_coarse - origin.y
			var b := biomes[clampi(int(jz + 0.5), 0, ch - 1) * cw + clampi(int(jx + 0.5), 0, cw - 1)]
			var slot: int = TerrainStyle.BIOME_TEXTURE.get(b, TerrainStyle.Tex.TUNDRA)
			if slot == TerrainStyle.Tex.SAND and _heights[gy * _gw + gx] > 3.0:
				slot = TerrainStyle.Tex.TUNDRA   # sand only on real shores: no orange rims inland
			_slots[gy * _gw + gx] = slot


# --- 4. Terrain3D -------------------------------------------------------------------------

func _create_terrain() -> void:
	terrain = Terrain3D.new()
	terrain.name = "Terrain3D"
	terrain.region_size = REGION_SIZE
	terrain.vertex_spacing = vertex_spacing
	terrain.mesh_size = 48
	terrain.mesh_lods = 5
	terrain.collision_mode = 0   # height_at() reads Terrain3D's data directly
	add_child(terrain)
	terrain.material.world_background = Terrain3DMaterial.NONE
	terrain.material.texture_filtering = 1   # nearest
	terrain.material.auto_shader = false
	terrain.assets = Terrain3DAssets.new()
	for slot in TerrainStyle.TEX_NAMES.size():
		var tex := TerrainStyle.make_texture_asset(slot, _seed)
		tex.uv_scale = texels_per_m / 32.0
		tex.detiling_rotation = 0.0   # rotation detiling swirls at this scale
		terrain.assets.set_texture(slot, tex)
	var images := _padded_images()
	var start: Vector2 = images[2]
	terrain.data.import_images([images[0], images[1], null], Vector3(start.x, 0, start.y), 0.0, 1.0)
	_apply_toon()


## Heights + control map as images, padded so the import starts on a region corner
## (Terrain3D 1.0.2 only fills every region when it does). Returns [height, control, start xz].
func _padded_images() -> Array:
	var levels := 8
	var nslots := TerrainStyle.TEX_NAMES.size()
	var table := PackedFloat32Array()   # pre-encoded control values: base slot x rock level
	table.resize(nslots * levels)
	for b in nslots:
		for l in levels:
			var u: int = Terrain3DUtil.enc_base(b) | Terrain3DUtil.enc_overlay(TerrainStyle.Tex.ROCK) \
					| Terrain3DUtil.enc_blend(int(l * 255.0 / (levels - 1)))
			table[b * levels + l] = Terrain3DUtil.as_float(u)
	var region_m := REGION_SIZE * vertex_spacing
	var start := (_grid_origin / region_m).floor() * region_m
	var off := Vector2i(((_grid_origin - start) / vertex_spacing).round())
	var pw := ceili(float(off.x + _gw) / REGION_SIZE) * REGION_SIZE
	var ph := ceili(float(off.y + _gh) / REGION_SIZE) * REGION_SIZE
	# control value per vertex: base texture + rock overlay where the ground is steep
	var control := PackedFloat32Array()
	control.resize(_gw * _gh)
	for y in _gh:
		for x in _gw:
			var i := y * _gw + x
			var h := _heights[i]
			var dx := _heights[y * _gw + mini(x + 1, _gw - 1)] - h
			var dz := _heights[mini(y + 1, _gh - 1) * _gw + x] - h
			var slope := sqrt(dx * dx + dz * dz) / vertex_spacing   # metres per metre
			var lvl := 0 if h <= WATER_Y else clampi(int((slope - 0.45) * 10.0), 0, levels - 1)
			control[i] = table[_slots[i] * levels + lvl]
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
	plane.size = size_m() + Vector2(4, 4) * margin_m
	water.mesh = plane
	water.position = Vector3(size_m().x * 0.5, WATER_Y, size_m().y * 0.5)
	water.material_override = PixelMaterials.water(Color("1d3f78"), Color(0.33, 0.6, 0.85, 0.75), plane.size / 24.0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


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


## Keeps trees, rocks and grass out of a circle (stops, landmark props, trails).
func keep_clear(xz: Vector2, radius_m: float) -> void:
	if scatter:
		scatter.keep_clear(xz, radius_m)


## Keeps a strip clear between two world x/z points (a trail).
func keep_clear_line(a: Vector2, b: Vector2, radius_m: float) -> void:
	if scatter:
		scatter.keep_clear_line(a, b, radius_m)
