class_name PropFactory
extends RefCounted
## Placeholder low-poly 3D props for map icons, built from primitives. Modelling replaces any of
## them by dropping a model at assets/models/props/<icon>.glb (or .tscn); it is used instead.

const TOON := preload("res://world/render/toon.gdshader")
const MODEL_DIR := "res://assets/models/props/"

static var _materials := {}


static func make(icon: StringName, rng_seed := 0) -> Node3D:
	for ext in [".glb", ".tscn", ".gltf"]:
		var path: String = MODEL_DIR + String(icon) + ext
		if ResourceLoader.exists(path):
			return (load(path) as PackedScene).instantiate()
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var root := Node3D.new()
	root.name = String(icon).to_pascal_case()
	match icon:
		&"crash":
			_part(root, _cyl(0.9, 4.5), Vector3(0, 0.7, 0), Vector3(0, 0, 80), Color("c9ced6"))
			_part(root, _box(Vector3(1.6, 0.2, 2.6)), Vector3(0.4, 0.3, 1.6), Vector3(10, 30, 15), Color("9aa2ad"))
			_part(root, _prism(Vector3(1.4, 1.2, 0.2)), Vector3(-2.3, 1.2, 0), Vector3(0, 0, -15), Color("d9534f"))
			for i in 5:
				_part(root, _box(Vector3(0.4, 0.3, 0.5)), Vector3(rng.randf_range(-3, 3), 0.15, rng.randf_range(-2.5, 2.5)), Vector3(0, rng.randf() * 90, 0), Color("6b7280"))
		&"depot":
			for i in 3:
				_part(root, _cyl(0.8, 2.2), Vector3(-1.8 + i * 1.8, 1.1, 0), Vector3.ZERO, Color("e8913a"))
			_part(root, _box(Vector3(6, 0.3, 2.6)), Vector3(0, 0.15, 0), Vector3.ZERO, Color("5c6370"))
			_part(root, _cyl(0.06, 4.0), Vector3(2.8, 2.0, 1.0), Vector3.ZERO, Color("d0d4da"))
			_part(root, _box(Vector3(1.0, 0.6, 0.05)), Vector3(3.3, 3.6, 1.0), Vector3.ZERO, Color("f2d16b"))
		&"station":
			_part(root, _box(Vector3(3.2, 1.8, 2.4)), Vector3(0, 0.9, 0), Vector3.ZERO, Color("b9c2cc"))
			_part(root, _prism(Vector3(3.4, 0.8, 2.6)), Vector3(0, 2.2, 0), Vector3.ZERO, Color("4f6d8f"))
			_part(root, _cyl(0.05, 3.0), Vector3(1.2, 3.2, 0.6), Vector3(0, 0, 12), Color("d0d4da"))
			_part(root, _box(Vector3(0.7, 0.5, 0.6)), Vector3(-2.2, 0.25, 0.8), Vector3(0, 20, 0), Color("6fbf73"))
		&"herd":
			for i in 6:
				var animal := Node3D.new()
				root.add_child(animal)
				animal.position = Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-2, 2))
				animal.rotation.y = rng.randf() * TAU
				_part(animal, _box(Vector3(0.5, 0.45, 1.0)), Vector3(0, 0.55, 0), Vector3.ZERO, Color("6b5544"))
				_part(animal, _box(Vector3(0.3, 0.3, 0.35)), Vector3(0, 0.8, 0.6), Vector3.ZERO, Color("4a3a2e"))
		&"cliff":
			for i in 4:
				_part(root, _box(Vector3(rng.randf_range(1.5, 3), rng.randf_range(2, 5), rng.randf_range(1.5, 3))), Vector3(i * 1.5 - 2.2, 1.0, rng.randf_range(-1, 1)), Vector3(rng.randf() * 10, rng.randf() * 60, rng.randf() * 10), Color("6e6258"))
		&"ravine":
			for side in [-1, 1]:
				for i in 3:
					_part(root, _box(Vector3(1.4, rng.randf_range(1.0, 2.2), 1.4)), Vector3(side * 1.6, 0.6, i * 1.5 - 1.5), Vector3(0, rng.randf() * 40, side * 12), Color("5d5752"))
			_part(root, _box(Vector3(1.4, 0.1, 5.0)), Vector3(0, -0.2, 0), Vector3.ZERO, Color("1c1f26"))
		&"valley":
			for i in 7:
				_part(root, _sphere(rng.randf_range(0.35, 0.6)), Vector3(rng.randf_range(-3, 3), 0.3, rng.randf_range(-2, 2)), Vector3.ZERO, Color("4f7a3a"))
			_part(root, _cyl(0.05, 1.6), Vector3(0, 0.8, 0), Vector3.ZERO, Color("d0d4da"))
			_part(root, _box(Vector3(0.6, 0.35, 0.05)), Vector3(0.3, 1.5, 0), Vector3.ZERO, Color("4fa3d9"))
		&"ice_shelf":
			for i in 5:
				_part(root, _box(Vector3(rng.randf_range(1.5, 2.5), rng.randf_range(1.5, 3.5), rng.randf_range(1.2, 2))), Vector3(i * 1.6 - 3.2, 0.9, rng.randf_range(-0.6, 0.6)), Vector3(0, rng.randf() * 20, 0), Color("dff3ff"))
		_:
			_part(root, _box(Vector3(1, 1, 1)), Vector3(0, 0.5, 0), Vector3.ZERO, Color("cccccc"))
	return root


## The expedition rover: tracked base and a cabin.
static func rover() -> Node3D:
	var root := Node3D.new()
	root.name = "Rover"
	for side in [-1, 1]:
		_part(root, _box(Vector3(0.5, 0.6, 2.6)), Vector3(side * 0.85, 0.3, 0), Vector3.ZERO, Color("2b2f36"))
	_part(root, _box(Vector3(1.4, 0.5, 2.2)), Vector3(0, 0.75, 0), Vector3.ZERO, Color("ebe1d2"))
	_part(root, _box(Vector3(1.3, 0.7, 1.2)), Vector3(0, 1.35, -0.3), Vector3.ZERO, Color("ebe1d2"))
	_part(root, _box(Vector3(1.2, 0.35, 0.05)), Vector3(0, 1.45, 0.31), Vector3.ZERO, Color("4fa3d9"))
	_part(root, _box(Vector3(0.2, 0.15, 0.2)), Vector3(0.5, 1.8, -0.6), Vector3.ZERO, Color("d9534f"))
	return root


static func _part(parent: Node3D, mesh: Mesh, pos: Vector3, rot_deg: Vector3, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = pos
	m.rotation_degrees = rot_deg
	m.material_override = _material(color)
	parent.add_child(m)
	return m


static func _material(color: Color) -> ShaderMaterial:
	var key := color.to_html()
	if not _materials.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = TOON
		mat.set_shader_parameter("use_vertex_color", false)
		mat.set_shader_parameter("albedo", color)
		_materials[key] = mat
	return _materials[key]


static func _box(s: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = s
	return m


static func _cyl(r: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 8
	m.rings = 1
	return m


static func _prism(s: Vector3) -> PrismMesh:
	var m := PrismMesh.new()
	m.size = s
	return m


static func _sphere(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 6
	m.rings = 3
	return m
