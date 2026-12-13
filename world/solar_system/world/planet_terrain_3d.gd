class_name PlanetTerrain3D
extends Node3D
## A region of a generated planet as real Terrain3D ground (Planets and Terrain team).
## Drop-in for RegionTerrain3D: same build(sampler) / height_at(map_pos) / map_to_world(map_pos),
## same scale (trail map 640x400 px, 4 px = 1 m, so the region is 160 x 100 m).
##
## Heights and biomes come from the planet's TerrainGenerator through the region sampler, so the
## ground matches the pixel planet and the polar map. "Texture is the data": the Terrain3D control
## map stores one ground texture per metre (TerrainStyle.Tex, from the biome), and gameplay reads it
## back with texture_at(). Ground, props and grass all use Luke's shader stack:
##   ground -> Terrain3D's shader + the same 3-cut toon light() as toon_shader
##   props  -> PixelMaterials.toon, grass -> PixelMaterials.grass, water -> PixelMaterials.water
##
## Usage (inside any World3D, e.g. PixelWorldView.world):
##   var terrain := PlanetTerrain3D.new()
##   view.world.add_child(terrain)          # add first: Terrain3D needs to be in the tree
##   terrain.build(PolarTerrain.region_sampler(planet, region))
##   terrain.set_camera(view.camera)        # clipmap follows the view
## or in one call: PlanetTerrain3D.create_for(planet, region, view.world, view.camera)

const PX_PER_M := 4.0
const SIZE_M := Vector2(160, 100)
## Extra ground sampled past each edge so the view never sees the end of the world.
const MARGIN_M := 48
const WATER_Y := -0.25
const SEA_ICE_Y := 0.12
const GRASS_TEXELS_PER_M := 48.0

## Relief: land height in metres for generator height 1.0 (RegionTerrain3D used 5).
@export var land_height := 9.0
@export var detail_height := 0.6
@export var grass_per_m2 := 2
@export var props_enabled := true

var terrain: Terrain3D
var _heights := PackedFloat32Array()   # 1 m grid over SIZE_M + margins
var _slots := PackedByteArray()        # TerrainStyle.Tex per metre
var _w := 0
var _h := 0
var _seed := 0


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
	_w = int(SIZE_M.x) + 2 * MARGIN_M
	_h = int(SIZE_M.y) + 2 * MARGIN_M
	_heights.resize(_w * _h)
	_slots.resize(_w * _h)
	var biomes := PackedInt32Array()
	biomes.resize(_w * _h)
	var detail := FastNoiseLite.new()
	detail.seed = _seed + 99
	detail.frequency = 0.09
	detail.fractal_octaves = 2
	for y in _h:
		for x in _w:
			var m := Vector2(x - MARGIN_M, y - MARGIN_M)   # pixel = Terrain3D vertex
			var s: Vector2 = sampler.call(m * PX_PER_M)
			var b := int(s.y)
			var i := y * _w + x
			biomes[i] = b
			_heights[i] = _height_for(s.x, b, detail.get_noise_2d(m.x, m.y))
			_slots[i] = TerrainStyle.BIOME_TEXTURE.get(b, TerrainStyle.Tex.TUNDRA)
	_build_terrain(biomes)
	_add_water()
	var n_grass := _scatter_grass()
	var n_props := _scatter_props() if props_enabled else 0
	print("[PlanetTerrain3D] %dx%d m, %d grass, %d props, %d ms" % [_w, _h, n_grass, n_props, Time.get_ticks_msec() - t0])


## Terrain3D streams detail around a camera; point it at the view's camera.
func set_camera(camera: Camera3D) -> void:
	if terrain:
		terrain.set_camera(camera)


func _height_for(h: float, biome: int, n: float) -> float:
	if biome == Biomes.SEA_ICE:
		return SEA_ICE_Y
	if Biomes.is_water(biome):
		return WATER_Y - 1.0 + clampf(h, -1.0, 0.0) * 2.0
	var land := 0.2 + pow(maxf(h, 0.0), 1.3) * land_height
	return land + n * detail_height * clampf(h * 4.0, 0.2, 1.0)


func _build_terrain(biomes: PackedInt32Array) -> void:
	# control map: base = biome texture, overlay = rock, blend = slope (steep ground shows rock)
	var levels := 8
	var nslots := TerrainStyle.TEX_NAMES.size()
	var table := PackedFloat32Array()
	table.resize(nslots * levels)
	for b in nslots:
		for l in levels:
			var u: int = Terrain3DUtil.enc_base(b) | Terrain3DUtil.enc_overlay(TerrainStyle.Tex.ROCK) \
					| Terrain3DUtil.enc_blend(int(l * 255.0 / (levels - 1)))
			table[b * levels + l] = Terrain3DUtil.as_float(u)
	var control := PackedFloat32Array()
	control.resize(_w * _h)
	for y in _h:
		for x in _w:
			var i := y * _w + x
			var lvl := 0
			if not Biomes.is_water(biomes[i]):
				var hx := _heights[y * _w + mini(x + 1, _w - 1)] - _heights[i]
				var hy := _heights[mini(y + 1, _h - 1) * _w + x] - _heights[i]
				lvl = clampi(int((sqrt(hx * hx + hy * hy) - 0.6) * 8.0), 0, levels - 1)
			control[i] = table[_slots[i] * levels + lvl]
	# Terrain3D 1.0.2 only fills every region when the import starts on a region corner, so pad
	# the grid out to whole 256 m regions starting at (-256, -256), edge pixels repeated.
	var rs := 256
	var pw := (ceili(float(_w - MARGIN_M) / rs) + 1) * rs
	var ph := (ceili(float(_h - MARGIN_M) / rs) + 1) * rs
	var off := rs - MARGIN_M
	var hp := PackedFloat32Array()
	var cp := PackedFloat32Array()
	hp.resize(pw * ph)
	cp.resize(pw * ph)
	for y in ph:
		var sy := clampi(y - off, 0, _h - 1)
		for x in pw:
			var sx := clampi(x - off, 0, _w - 1)
			hp[y * pw + x] = _heights[sy * _w + sx]
			cp[y * pw + x] = control[sy * _w + sx]
	var himg := Image.create_from_data(pw, ph, false, Image.FORMAT_RF, hp.to_byte_array())
	var cimg := Image.create_from_data(pw, ph, false, Image.FORMAT_RF, cp.to_byte_array())

	terrain = Terrain3D.new()
	terrain.name = "Terrain3D"
	terrain.region_size = 256
	terrain.vertex_spacing = 1.0
	terrain.mesh_size = 48
	terrain.mesh_lods = 5
	terrain.collision_mode = 0   # height_at() reads our own grid
	add_child(terrain)
	terrain.material.world_background = Terrain3DMaterial.NONE
	terrain.material.texture_filtering = 1   # nearest
	terrain.material.auto_shader = false
	terrain.assets = Terrain3DAssets.new()
	for slot in nslots:
		terrain.assets.set_texture(slot, TerrainStyle.make_texture_asset(slot, _seed))
	terrain.data.import_images([himg, cimg, null], Vector3(-rs, 0, -rs), 0.0, 1.0)
	_apply_toon()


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


func _add_water() -> void:
	var water := MeshInstance3D.new()
	water.name = "Water"
	var plane := PlaneMesh.new()
	plane.size = Vector2(_w, _h) + Vector2(80, 80)
	water.mesh = plane
	water.position = Vector3(SIZE_M.x * 0.5, WATER_Y, SIZE_M.y * 0.5)
	water.material_override = PixelMaterials.water(Color("1d3f78"), Color(0.33, 0.6, 0.85, 0.75), plane.size / 6.0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


const GRASS_SLOTS := [TerrainStyle.Tex.GRASS, TerrainStyle.Tex.FOREST, TerrainStyle.Tex.TUNDRA,
		TerrainStyle.Tex.SAVANNA, TerrainStyle.Tex.JUNGLE, TerrainStyle.Tex.TAIGA]

## Luke's grass masks (white) on Shadow_grass billboards, tinted to the ground texture's ramp.
func _scatter_grass() -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed + 1405
	var batches := {}   # Vector2i(texture index, slot) -> Array[Vector3]
	for y in _h:
		for x in _w:
			var slot := _slots[y * _w + x]
			if not GRASS_SLOTS.has(slot):
				continue
			for k in grass_per_m2:
				var p := Vector3(x - MARGIN_M + rng.randf(), 0.0, y - MARGIN_M + rng.randf())
				p.y = height_at_world(p.x, p.z) - 0.02
				if p.y < 0.1:
					continue
				var key := Vector2i(rng.randi_range(1, 2) if rng.randf() < 0.25 else 0, slot)
				if not batches.has(key):
					batches[key] = []
				batches[key].append(p)
	var total := 0
	for key: Vector2i in batches:
		var items: Array = batches[key]
		var tex: Texture2D = PixelMaterials.GRASS_TEXTURES[key.x]
		var quad := QuadMesh.new()
		quad.size = Vector2(tex.get_width(), tex.get_height()) / GRASS_TEXELS_PER_M
		quad.center_offset = Vector3(0, quad.size.y * 0.5, 0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = quad
		mm.instance_count = items.size()
		for i in items.size():
			mm.set_instance_transform(i, Transform3D(Basis(), items[i]))
		var inst := MultiMeshInstance3D.new()
		inst.name = "Grass%d_%s" % [key.x, TerrainStyle.TEX_NAMES[key.y]]
		inst.multimesh = mm
		inst.material_override = PixelMaterials.grass(tex, Color(TerrainStyle.RAMPS[key.y][3]))
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)
		total += items.size()
	return total


## Low-poly props from the ground texture (PropMeshes), one MultiMesh per kind.
func _scatter_props() -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed + 7
	var buckets := {}
	for y in range(0, _h, 2):
		for x in range(0, _w, 2):
			var spec := PropMeshes.prop_for_texture(_slots[y * _w + x])
			if spec.is_empty() or rng.randf() > float(spec[1]) * 0.35:
				continue
			var p := Vector3(x - MARGIN_M + rng.randf() * 2.0, 0.0, y - MARGIN_M + rng.randf() * 2.0)
			p.y = height_at_world(p.x, p.z)
			if p.y < 0.1:
				continue
			var s := rng.randf_range(0.7, 1.2)
			if not buckets.has(spec[0]):
				buckets[spec[0]] = []
			buckets[spec[0]].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), p))
	var total := 0
	for kind in buckets:
		var list: Array = buckets[kind]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = PropMeshes.get_mesh(kind)
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var inst := MultiMeshInstance3D.new()
		inst.name = "Props_%s" % kind
		inst.multimesh = mm
		add_child(inst)
		total += list.size()
	return total


# --- queries (RegionTerrain3D API + extras) -------------------------------------------------

## Ground height in metres at world x/z (bilinear on the 1 m grid; water counts as WATER_Y).
func height_at_world(x: float, z: float) -> float:
	if _w == 0:
		return 0.0
	var gx := x + MARGIN_M
	var gz := z + MARGIN_M
	var c := clampi(int(floor(gx)), 0, _w - 2)
	var r := clampi(int(floor(gz)), 0, _h - 2)
	var fx := clampf(gx - c, 0.0, 1.0)
	var fz := clampf(gz - r, 0.0, 1.0)
	var h00 := _heights[r * _w + c]
	var h10 := _heights[r * _w + c + 1]
	var h01 := _heights[(r + 1) * _w + c]
	var h11 := _heights[(r + 1) * _w + c + 1]
	return maxf(lerpf(lerpf(h00, h10, fx), lerpf(h01, h11, fx), fz), WATER_Y)


## Ground height under a trail-map point (map px, 4 px = 1 m).
func height_at(map_pos: Vector2) -> float:
	var m := map_pos / PX_PER_M
	return height_at_world(m.x, m.y)


func map_to_world(map_pos: Vector2) -> Vector3:
	return Vector3(map_pos.x / PX_PER_M, height_at(map_pos), map_pos.y / PX_PER_M)


## The ground texture (TerrainStyle.Tex) at a world point: the biome data, read from the control map.
func texture_at(p: Vector3) -> int:
	if terrain:
		return terrain.data.get_control_base_id(Vector3(p.x, 0.0, p.z))
	return -1


func texture_name_at(p: Vector3) -> String:
	var t := texture_at(p)
	return TerrainStyle.TEX_NAMES[t] if t >= 0 and t < TerrainStyle.TEX_NAMES.size() else ""
