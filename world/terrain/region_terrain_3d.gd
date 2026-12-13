@tool
class_name RegionTerrain3D
extends Node3D
## The region's ground as a 3D mesh, sampled from the planet's TerrainGenerator (the same terrain
## the pixel planet and the polar map show). Smooth rolling heights, flat-shaded low-poly faces,
## biome colours (one texel per cell), a water plane, and sea ice as floating flats.
##
## Scale: the trail map is 640x400 px; 1 grid cell (40 px) = 10 m, so the region is 160 x 100 m.
## This is the swap point for a Terrain3D-based world later: keep height_at() and map_to_world().

const PX_PER_M := 4.0
const SIZE_M := Vector2(160, 100)
const STEP_M := 1.0
const HEIGHT_SCALE := 5.0
const WATER_Y := -0.25
const SEA_ICE_Y := 0.12
## Grass billboards: texture pixels per metre (48 = style guide density) and count per 1 m cell.
const GRASS_TEXELS_PER_M := 48.0
const GRASS_PER_CELL := 3
const GRASS_LIGHTEN := 0.08

## Map pixels per metre (same property as PlanetTerrain3D, for metre offsets near a stop).
var px_per_m: float:
	get: return PX_PER_M

var _heights := PackedFloat32Array()
var _biomes := PackedInt32Array()
var _cols := 0
var _rows := 0


func build(sampler: Callable) -> void:
	_cols = int(SIZE_M.x / STEP_M) + 1
	_rows = int(SIZE_M.y / STEP_M) + 1
	_heights.resize(_cols * _rows)
	_biomes.resize(_cols * _rows)
	var colors := PackedColorArray()
	colors.resize(_cols * _rows)
	for r in _rows:
		for c in _cols:
			var map_pos := Vector2(c, r) * STEP_M * PX_PER_M
			var s: Vector2 = sampler.call(map_pos)
			var biome := int(s.y)
			_heights[r * _cols + c] = _height_for(s.x, biome)
			_biomes[r * _cols + c] = biome
			# slightly muted so snow doesn't blow out under the sun
			colors[r * _cols + c] = _tone(Biomes.COLORS[biome])

	# one texel per terrain cell, so toon_shader colours each low-poly face flat
	var cells := Image.create(_cols - 1, _rows - 1, false, Image.FORMAT_RGB8)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var green_cells: Array[Vector2i] = []
	for r in _rows - 1:
		for c in _cols - 1:
			var i00 := r * _cols + c
			cells.set_pixel(c, r, colors[i00])
			if Biomes.is_green(_biomes[i00]) or _biomes[i00] == Biomes.TUNDRA:
				green_cells.append(Vector2i(c, r))
			var uv := Vector2((c + 0.5) / (_cols - 1), (r + 0.5) / (_rows - 1))
			var corners := [Vector2i(c, r), Vector2i(c + 1, r), Vector2i(c + 1, r + 1), Vector2i(c, r + 1)]
			var v: Array[Vector3] = []
			for k in corners:
				v.append(Vector3(k.x * STEP_M, _heights[k.y * _cols + k.x], k.y * STEP_M))
			for tri in [[0, 1, 2], [0, 2, 3]]:
				st.set_uv(uv)
				st.set_smooth_group(-1)
				for idx in tri:
					st.add_vertex(v[idx])
	st.generate_normals()
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = st.commit()
	ground.material_override = PixelMaterials.toon(Color.WHITE, ImageTexture.create_from_image(cells))
	add_child(ground)

	var water := MeshInstance3D.new()
	water.name = "Water"
	var plane := PlaneMesh.new()
	plane.size = SIZE_M + Vector2(80, 80)
	water.mesh = plane
	water.position = Vector3(SIZE_M.x * 0.5, WATER_Y, SIZE_M.y * 0.5)
	water.material_override = PixelMaterials.water(Color("1d3f78"), Color(0.33, 0.6, 0.85, 0.75), plane.size / 6.0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

	_scatter_grass(green_cells)


## Billboard grass (Luke's grass textures + Shadow_grass shader) on the green cells, a few per
## square metre, tinted to the ground colour like Luke's reference scene.
func _scatter_grass(green_cells: Array[Vector2i]) -> void:
	if green_cells.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 1405
	# the grass PNGs are white masks: one batch per (texture, biome), tinted to that ground colour
	var batches := {}
	for cell in green_cells:
		var biome := _biomes[cell.y * _cols + cell.x]
		for i in GRASS_PER_CELL:
			var p := Vector2(cell.x + rng.randf(), cell.y + rng.randf()) * STEP_M
			var t := rng.randi_range(1, 2) if rng.randf() < 0.25 else 0
			var key := Vector2i(t, biome)
			if not batches.has(key):
				batches[key] = []
			batches[key].append(p)
	for key: Vector2i in batches:
		var items: Array = batches[key]
		var t := key.x
		var tint := _tone(Biomes.COLORS[key.y]).lightened(GRASS_LIGHTEN)
		var tex: Texture2D = PixelMaterials.GRASS_TEXTURES[t]
		var quad := QuadMesh.new()
		quad.size = Vector2(tex.get_width(), tex.get_height()) / GRASS_TEXELS_PER_M
		quad.center_offset = Vector3(0, quad.size.y * 0.5, 0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = quad
		mm.instance_count = items.size()
		for i in items.size():
			var p: Vector2 = items[i]
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3(p.x, height_at(p * PX_PER_M) - 0.02, p.y)))
		var inst := MultiMeshInstance3D.new()
		inst.name = "Grass%d_%d" % [t, key.y]
		inst.multimesh = mm
		inst.material_override = PixelMaterials.grass(tex, tint)
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)


func _height_for(h: float, biome: int) -> float:
	if biome == Biomes.SEA_ICE:
		return SEA_ICE_Y
	if Biomes.is_water(biome):
		return WATER_Y - 1.0 + clampf(h, -1.0, 0.0)
	return 0.2 + h * HEIGHT_SCALE


## Ground height under a trail-map point (bilinear).
func height_at(map_pos: Vector2) -> float:
	if _cols == 0:
		return 0.0
	var g := map_pos / PX_PER_M / STEP_M
	var c := clampi(int(floor(g.x)), 0, _cols - 2)
	var r := clampi(int(floor(g.y)), 0, _rows - 2)
	var fx := clampf(g.x - c, 0.0, 1.0)
	var fy := clampf(g.y - r, 0.0, 1.0)
	var h00 := _heights[r * _cols + c]
	var h10 := _heights[r * _cols + c + 1]
	var h01 := _heights[(r + 1) * _cols + c]
	var h11 := _heights[(r + 1) * _cols + c + 1]
	return maxf(lerpf(lerpf(h00, h10, fx), lerpf(h01, h11, fx), fy), WATER_Y)


func map_to_world(map_pos: Vector2) -> Vector3:
	return Vector3(map_pos.x / PX_PER_M, height_at(map_pos), map_pos.y / PX_PER_M)


## Pulls bright snow/ice down so it doesn't blow out under the sun, and
## gives it a cool blue cast like the reference art.
static func _tone(col: Color) -> Color:
	var lum := col.get_luminance()
	if lum > 0.75:
		return col.darkened(0.3).lerp(Color(0.55, 0.68, 0.85), 0.25)
	return col.darkened(0.12)


## PlanetTerrain3D API: keep scattered props clear of a point / a trail. The stand-in only
## scatters grass, so there is nothing to clear.
func keep_clear(_xz: Vector2, _radius_m: float) -> void:
	pass


func keep_clear_line(_a: Vector2, _b: Vector2, _radius_m: float) -> void:
	pass
