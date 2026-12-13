class_name RegionTerrain3D
extends Node3D
## The region's ground as a 3D mesh, sampled from the planet's TerrainGenerator (the same terrain
## the pixel planet and the polar map show). Smooth rolling heights, flat-shaded low-poly faces,
## biome vertex colours, a water plane, and sea ice as floating flats.
##
## Scale: the trail map is 640x400 px; 1 grid cell (40 px) = 10 m, so the region is 160 x 100 m.
## This is the swap point for a Terrain3D-based world later: keep height_at() and map_to_world().

const PX_PER_M := 4.0
const SIZE_M := Vector2(160, 100)
const STEP_M := 1.0
const HEIGHT_SCALE := 14.0
const WATER_Y := -0.25
const SEA_ICE_Y := 0.12

var _heights := PackedFloat32Array()
var _cols := 0
var _rows := 0


func build(sampler: Callable) -> void:
	_cols = int(SIZE_M.x / STEP_M) + 1
	_rows = int(SIZE_M.y / STEP_M) + 1
	_heights.resize(_cols * _rows)
	var colors := PackedColorArray()
	colors.resize(_cols * _rows)
	for r in _rows:
		for c in _cols:
			var map_pos := Vector2(c, r) * STEP_M * PX_PER_M
			var s: Vector2 = sampler.call(map_pos)
			var biome := int(s.y)
			_heights[r * _cols + c] = _height_for(s.x, biome)
			# slightly muted so snow doesn't blow out under the sun
			colors[r * _cols + c] = _tone(Biomes.COLORS[biome])

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in _rows - 1:
		for c in _cols - 1:
			var i00 := r * _cols + c
			var corners := [Vector2i(c, r), Vector2i(c + 1, r), Vector2i(c + 1, r + 1), Vector2i(c, r + 1)]
			var v: Array[Vector3] = []
			for k in corners:
				v.append(Vector3(k.x * STEP_M, _heights[k.y * _cols + k.x], k.y * STEP_M))
			var face_color: Color = colors[i00]
			# two flat triangles per cell, each a single colour (low-poly look)
			for tri in [[0, 1, 2], [0, 2, 3]]:
				st.set_color(face_color)
				st.set_smooth_group(-1)
				for idx in tri:
					st.add_vertex(v[idx])
	st.generate_normals()
	var ground := MeshInstance3D.new()
	ground.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/render/toon.gdshader")
	ground.material_override = mat
	add_child(ground)

	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = SIZE_M + Vector2(80, 80)
	water.mesh = plane
	water.position = Vector3(SIZE_M.x * 0.5, WATER_Y, SIZE_M.y * 0.5)
	var water_mat := ShaderMaterial.new()
	water_mat.shader = preload("res://world/render/toon.gdshader")
	water_mat.set_shader_parameter("use_vertex_color", false)
	water_mat.set_shader_parameter("albedo", Color("1d3f78"))
	water.material_override = water_mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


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
