@tool
class_name PropMeshes
extends RefCounted
## Low-poly prop meshes built in code (NatureBlocks-style shapes, placeholder
## until Modelling delivers real ones). Each returns an ArrayMesh with flat
## palette materials.

static var _cache := {}


## Toon material from the shared render stack (PixelMaterials, Luke's toon_shader).
static func _mat(hex: String) -> ShaderMaterial:
	return PixelMaterials.toon(Color(hex))


static func _add(st_mesh: ArrayMesh, prim: PrimitiveMesh, xform: Transform3D, hex: String) -> void:
	var st := SurfaceTool.new()
	st.append_from(prim, 0, xform)
	st.set_material(_mat(hex))
	st.commit(st_mesh)


static func _cone(r: float, h: float, segs := 6) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	return c


static func _cyl(r: float, h: float, segs := 5) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	return c


static func _blob(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 6
	s.rings = 3
	return s


static func get_mesh(kind: String) -> ArrayMesh:
	if _cache.has(kind):
		return _cache[kind]
	var m := ArrayMesh.new()
	var T := func(x: float, y: float, z: float) -> Transform3D: return Transform3D(Basis(), Vector3(x, y, z))
	match kind:
		"pine":
			_add(m, _cyl(0.15, 0.8), T.call(0, 0.4, 0), "433a4a")
			_add(m, _cone(1.1, 1.8), T.call(0, 1.5, 0), "1f3a2e")
			_add(m, _cone(0.8, 1.5), T.call(0, 2.4, 0), "2b4a3c")
			_add(m, _cone(0.45, 1.0), T.call(0, 3.1, 0), "4a6a58")
		"tree":
			_add(m, _cyl(0.18, 1.2), T.call(0, 0.6, 0), "6b4a3a")
			_add(m, _blob(1.1), T.call(0, 1.9, 0), "2f5a37")
			_add(m, _blob(0.7), T.call(0.4, 2.5, 0.2), "4f7f3a")
		"jungle":
			_add(m, _cyl(0.2, 2.0), T.call(0, 1.0, 0), "6b4a3a")
			_add(m, _blob(1.5), T.call(0, 2.6, 0), "1d4a2e")
			_add(m, _blob(1.0), T.call(-0.6, 3.1, 0.3), "2f6f3a")
		"bush":
			_add(m, _blob(0.6), T.call(0, 0.4, 0), "4f7f3a")
		"acacia":
			_add(m, _cyl(0.15, 1.6), T.call(0, 0.8, 0), "6b4a3a")
			var top := _cyl(1.3, 0.4, 7)
			_add(m, top, T.call(0, 1.8, 0), "8a7a3e")
		"cactus":
			_add(m, _cyl(0.22, 1.8, 6), T.call(0, 0.9, 0), "2f5a37")
			_add(m, _cyl(0.14, 0.7, 6), T.call(0.4, 1.0, 0), "4f7f3a")
		"rock":
			var r := _blob(0.8)
			_add(m, r, Transform3D(Basis().scaled(Vector3(1.2, 0.7, 1.0)), Vector3(0, 0.3, 0)), "6a5e6b")
		"ice":
			_add(m, _cone(0.6, 1.6, 4), T.call(0, 0.8, 0), "c9def0")
			_add(m, _cone(0.4, 1.0, 4), T.call(0.5, 0.5, 0.2), "9cbde0")
		"city":
			var house := BoxMesh.new()
			house.size = Vector3(1.6, 1.4, 1.6)
			for p in [Vector3(-1.9, 0.7, -1.2), Vector3(1.6, 0.7, -1.6), Vector3(0.0, 0.7, 1.9)]:
				_add(m, house, Transform3D(Basis(), p), "c3c1ba")
				var roof := PrismMesh.new()
				roof.size = Vector3(1.8, 0.8, 1.8)
				_add(m, roof, Transform3D(Basis(), p + Vector3(0, 1.1, 0)), "c4472f")
			_add(m, _cyl(0.15, 4.0, 4), T.call(0.2, 2.0, 0.0), "9499a3")
			_add(m, _blob(0.25), T.call(0.2, 4.1, 0.0), "ffc56b")
		"landmark":
			_add(m, _cyl(0.7, 5.0, 6), T.call(0, 2.5, 0), "6b7180")
			_add(m, _cone(0.9, 1.4, 6), T.call(0, 5.7, 0), "3d9cc4")
			_add(m, _blob(0.3), T.call(0, 6.6, 0), "f08a3c")
	_cache[kind] = m
	return m


## Which prop (if any) a terrain texture slot grows, and how densely.
static func prop_for_texture(slot: int) -> Array:
	match slot:
		TerrainStyle.Tex.FOREST: return ["tree", 0.7]
		TerrainStyle.Tex.JUNGLE: return ["jungle", 0.8]
		TerrainStyle.Tex.TAIGA: return ["pine", 0.7]
		TerrainStyle.Tex.GRASS: return ["bush", 0.12]
		TerrainStyle.Tex.SAVANNA: return ["acacia", 0.1]
		TerrainStyle.Tex.DESERT: return ["cactus", 0.08]
		TerrainStyle.Tex.ROCK: return ["rock", 0.15]
		TerrainStyle.Tex.TUNDRA: return ["rock", 0.06]
		TerrainStyle.Tex.SNOW: return ["ice", 0.04]
	return []
