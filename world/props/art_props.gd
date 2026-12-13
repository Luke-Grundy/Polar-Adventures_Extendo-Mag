@tool
class_name ArtProps
extends RefCounted
## Palette-true low-poly props from the Art & Design design docs (docs/design/polar_trail/).
## Built from primitives so they work before Modelling's .glb files exist; trail-map scale
## (footprints of ~6 to 8 m, see the style guide's scale cheats). Light comes from the toon stack.

const P := preload("res://world/props/art_palette.gd")


static func build(kind: StringName, root: Node3D, seed_value := 0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	match kind:
		&"station": _station(root)
		&"depot": _depot(root, rng)
		&"crash": _crash(root, rng)
		&"ice_shelf": _ice_shelf(root, rng)
		&"rover": _rover(root)
		&"herd": _herd(root, rng)
		&"cliff": _cliff(root, rng)
		&"ravine": _ravine(root, rng)
		&"valley": _valley(root, rng)
		_: push_warning("ArtProps: unknown kind %s" % kind)


# Brutalist research station: low wing, tall core with a cantilevered observation block,
# slim tower, snow caps on every top face, warm window band, masts with ember beacons.
static func _station(r: Node3D) -> void:
	_block(r, Vector3(5.0, 2.2, 2.6), Vector3(-2.6, 0, 0.3), P.ASH)          # low wing
	_block(r, Vector3(3.0, 3.6, 3.0), Vector3(0.6, 0, 0), P.ASH)             # core
	_block(r, Vector3(5.2, 1.3, 3.2), Vector3(-0.1, 3.6, 0), P.BONE)         # cantilever
	_block(r, Vector3(1.4, 4.8, 1.4), Vector3(3.2, 0, -0.6), P.CEMENT)       # tower
	_block(r, Vector3(2.2, 1.8, 2.0), Vector3(2.9, 0, 1.3), P.CEMENT)        # annex
	# shadow gap under the cantilever overhang
	_part(r, _box(Vector3(2.2, 0.12, 3.0)), Vector3(-1.6, 3.55, 0), Vector3.ZERO, P.CHAR)
	# warm observation window band and door
	_part(r, _box(Vector3(4.4, 0.45, 0.05)), Vector3(-0.1, 4.25, 1.62), Vector3.ZERO, P.LAMP)
	_part(r, _box(Vector3(0.9, 1.5, 0.05)), Vector3(0.6, 0.75, 1.52), Vector3.ZERO, P.LAMP)
	_part(r, _box(Vector3(1.8, 0.35, 0.05)), Vector3(2.9, 1.1, 2.32), Vector3.ZERO, P.LAMP)
	# small windows on the wing, one dark
	for i in 5:
		_part(r, _box(Vector3(0.3, 0.45, 0.05)), Vector3(-4.2 + i * 0.7, 1.2, 1.62), Vector3.ZERO, P.ABYSS if i == 2 else P.LAMP)
	# station livery panel
	_part(r, _box(Vector3(0.8, 1.1, 0.05)), Vector3(-4.6, 1.2, 1.62), Vector3.ZERO, P.EMBER)
	# masts (one leaning, from the assignment's "leaning antenna") and a dish
	_mast(r, Vector3(-0.8, 4.9, 0.4), 2.6, 0.0)
	_mast(r, Vector3(-0.2, 4.9, -0.6), 1.8, 0.0)
	_mast(r, Vector3(3.2, 4.8, -0.6), 1.6, 12.0)
	_part(r, _cyl(0.55, 0.12, 10), Vector3(2.9, 2.2, 1.3), Vector3(35, 0, 0), P.BONE)
	# drifts banked on the windward (left / -X) side
	_drift(r, Vector3(-5.3, 0, 0.3), Vector3(1.4, 0.6, 2.8))
	_drift(r, Vector3(-1.4, 0, 1.9), Vector3(2.0, 0.35, 0.8))


# North Pole Fuel Depot: ribbed drum under a snow-loaded dome lid, faded band, tank farm.
static func _depot(r: Node3D, rng: RandomNumberGenerator) -> void:
	_part(r, _cyl(2.6, 2.0, 16), Vector3(0, 1.0, 0), Vector3.ZERO, P.ASH)
	_part(r, _cyl(2.62, 0.25, 16), Vector3(0, 1.45, 0), Vector3.ZERO, P.EMBER)   # faded band
	_part(r, _cyl(2.8, 0.18, 16), Vector3(0, 2.05, 0), Vector3.ZERO, P.BONE)     # eave
	var lid := _part(r, _sphere(2.7, 12, 4), Vector3(0, 2.1, 0), Vector3.ZERO, P.WHITE)
	lid.scale = Vector3(1, 0.32, 1)
	# vertical ribs
	for i in 16:
		var a := TAU * i / 16.0
		_part(r, _box(Vector3(0.08, 1.9, 0.08)), Vector3(cos(a) * 2.63, 1.0, sin(a) * 2.63), Vector3(0, -rad_to_deg(a), 0), P.CEMENT)
	# door with steps facing +Z
	_part(r, _box(Vector3(0.9, 1.4, 0.2)), Vector3(0, 0.7, 2.58), Vector3.ZERO, P.ABYSS)
	_part(r, _box(Vector3(1.6, 0.2, 0.6)), Vector3(0, 0.1, 2.9), Vector3.ZERO, P.CEMENT)
	_part(r, _box(Vector3(0.35, 0.25, 0.05)), Vector3(1.4, 1.2, 2.25), Vector3(0, 30, 0), P.LAMP)
	# tank farm: two horizontal tanks on saddles, pipe to the drum
	for t in 2:
		var pos := Vector3(4.2, 0.65 + t * 1.15, -0.6 + t * 0.1)
		_part(r, _cyl(0.55, 3.6, 10), pos, Vector3(90, 0, 0), P.BONE)
		_part(r, _cyl(0.57, 0.18, 10), pos, Vector3(90, 0, 0), P.EMBER if t == 0 else P.SIGNAL)
		_part(r, _box(Vector3(1.1, 0.12, 0.2)), pos + Vector3(0, -0.6, 1.2), Vector3.ZERO, P.BASALT)
		_part(r, _box(Vector3(1.1, 0.12, 0.2)), pos + Vector3(0, -0.6, -1.2), Vector3.ZERO, P.BASALT)
	_part(r, _box(Vector3(1.6, 0.12, 0.12)), Vector3(3.0, 0.4, 0.4), Vector3.ZERO, P.BASALT)
	# half-buried barrels and an old sled
	for i in 3:
		_part(r, _cyl(0.3, 0.8, 8), Vector3(-3.6 + i * 0.55, 0.3, 1.6 + rng.randf_range(-0.2, 0.2)), Vector3(0, 0, rng.randf_range(-8, 8)), P.CEMENT if i == 1 else P.EMBER)
	_part(r, _box(Vector3(0.9, 0.12, 1.8)), Vector3(-3.4, 0.15, -1.8), Vector3(0, 25, 0), P.SHALE)
	_drift(r, Vector3(-3.3, 0, 1.6), Vector3(1.5, 0.4, 1.0))
	_drift(r, Vector3(-2.6, 0, -0.4), Vector3(0.8, 0.5, 2.2))
	# marker poles
	for p in [Vector3(-3.0, 0, 3.4), Vector3(3.2, 0, 2.6), Vector3(5.8, 0, -2.4)]:
		_pole(r, p, 1.6)


# Crash site: broken fuselage, snapped wing, ember tail fin, scorch and debris.
static func _crash(r: Node3D, rng: RandomNumberGenerator) -> void:
	var scorch := _part(r, _cyl(2.8, 0.04, 10), Vector3(0.2, 0.02, 0), Vector3.ZERO, P.CHAR)
	scorch.scale = Vector3(1.3, 1, 0.8)
	_part(r, _cyl(0.85, 3.6, 10), Vector3(-0.6, 0.75, 0), Vector3(0, 0, 82), P.ASH)
	_part(r, _cyl(0.86, 0.25, 10), Vector3(-0.2, 0.8, 0), Vector3(0, 0, 82), P.ROVER)   # expedition livery band
	_part(r, _sphere(0.85, 8, 4), Vector3(-2.4, 0.95, 0), Vector3.ZERO, P.BONE)        # nose
	_part(r, _box(Vector3(0.5, 0.3, 0.05)), Vector3(-2.6, 1.15, 0.7), Vector3(0, -20, 0), P.ABYSS)
	_part(r, _cyl(0.8, 1.4, 10), Vector3(2.4, 0.6, 0.5), Vector3(10, 30, 70), P.CEMENT)  # broken tail
	_part(r, _prism(Vector3(1.3, 1.2, 0.15)), Vector3(3.0, 1.3, 0.8), Vector3(0, 30, -10), P.EMBER)
	_part(r, _box(Vector3(1.6, 0.15, 3.2)), Vector3(0.4, 0.3, 2.0), Vector3(8, 25, 12), P.BASALT)
	for i in 7:
		_part(r, _box(Vector3(rng.randf_range(0.2, 0.5), 0.15, rng.randf_range(0.2, 0.6))),
			Vector3(rng.randf_range(-3.5, 3.5), 0.08, rng.randf_range(-2.5, 2.5)),
			Vector3(0, rng.randf() * 90, rng.randf_range(-15, 15)), [P.CEMENT, P.BASALT, P.ASH][i % 3])
	# a supply crate thrown clear, signal flag planted by survivors
	_part(r, _box(Vector3(0.8, 0.8, 0.8)), Vector3(1.6, 0.4, -1.8), Vector3(0, 20, 0), P.CRATES[&"fuel"])
	_pole(r, Vector3(-1.2, 0, -2.2), 2.0, true)
	_drift(r, Vector3(-1.8, 0, -0.9), Vector3(1.4, 0.45, 0.8))


# Ice shelf edge: stepped wall of layered blue ice with white caps.
static func _ice_shelf(r: Node3D, rng: RandomNumberGenerator) -> void:
	for i in 6:
		var h := rng.randf_range(1.6, 3.8)
		var s := Vector3(rng.randf_range(1.4, 2.2), h, rng.randf_range(1.4, 2.2))
		var pos := Vector3(i * 1.5 - 3.8, 0, rng.randf_range(-0.5, 0.5))
		var rot := Vector3(0, rng.randf_range(-12, 12), 0)
		_part(r, _box(s), pos + Vector3(0, h * 0.5, 0), rot, P.BERG)
		_part(r, _box(Vector3(s.x + 0.04, h * 0.25, s.z + 0.04)), pos + Vector3(0, h * 0.62, 0), rot, P.MELT)
		_part(r, _box(Vector3(s.x + 0.08, 0.22, s.z + 0.08)), pos + Vector3(0, h + 0.08, 0), rot, P.WHITE)
	# loose floes in front
	for i in 4:
		_part(r, _box(Vector3(rng.randf_range(0.5, 1.1), 0.18, rng.randf_range(0.5, 1.0))),
			Vector3(rng.randf_range(-3.5, 3.5), 0.09, rng.randf_range(1.6, 2.8)), Vector3(0, rng.randf() * 90, 0), P.RIME)


# Expedition rover: 8-wheel blue arctic truck (reference: Luke's blue 8x8), ~6 m long, faces +Z.
static func _rover(r: Node3D) -> void:
	for side in [-1, 1]:
		for z in [1.9, 0.2, -0.95, -2.1]:
			_part(r, _cyl(0.55, 0.45, 10), Vector3(side * 1.05, 0.55, z), Vector3(0, 0, 90), P.CHAR)
			_part(r, _cyl(0.24, 0.47, 8), Vector3(side * 1.05, 0.55, z), Vector3(0, 0, 90), P.BONE)
	_part(r, _box(Vector3(1.8, 0.35, 4.6)), Vector3(0, 0.75, -0.1), Vector3.ZERO, P.CEMENT)        # grey skirt
	_part(r, _box(Vector3(2.0, 1.45, 3.6)), Vector3(0, 1.65, -0.55), Vector3.ZERO, P.ROVER)         # body
	_part(r, _box(Vector3(2.0, 1.05, 1.2)), Vector3(0, 1.45, 1.75), Vector3.ZERO, P.ROVER)          # cab
	_part(r, _box(Vector3(1.9, 0.75, 0.6)), Vector3(0, 2.05, 1.45), Vector3(-25, 0, 0), P.ROVER)    # sloped hood
	_part(r, _box(Vector3(1.7, 0.5, 0.05)), Vector3(0, 2.05, 1.78), Vector3(-25, 0, 0), P.ABYSS)    # windscreen
	_part(r, _box(Vector3(2.02, 0.4, 0.8)), Vector3(0, 1.95, 0.6), Vector3.ZERO, P.ABYSS)           # side windows
	_part(r, _box(Vector3(2.04, 0.08, 3.4)), Vector3(0, 1.15, -0.55), Vector3.ZERO, P.WHITE)        # livery stripe
	_part(r, _box(Vector3(2.0, 0.08, 3.6)), Vector3(0, 2.41, -0.55), Vector3.ZERO, P.ROVER_SKY)     # roof light edge
	_part(r, _box(Vector3(1.4, 0.12, 1.8)), Vector3(0, 2.5, -1.0), Vector3.ZERO, P.BASALT)          # roof rack
	_part(r, _box(Vector3(1.2, 0.1, 0.12)), Vector3(0, 2.48, 1.2), Vector3.ZERO, P.GLOW)            # light bar
	_part(r, _box(Vector3(2.2, 0.18, 0.2)), Vector3(0, 0.95, 2.45), Vector3.ZERO, P.CHAR)           # bumper
	for side in [-0.7, 0.7]:
		_part(r, _box(Vector3(0.22, 0.22, 0.05)), Vector3(side, 1.35, 2.37), Vector3.ZERO, P.GLOW)  # headlights
	_part(r, _cyl(0.025, 1.6, 4), Vector3(0.8, 3.2, -1.8), Vector3(0, 0, -6), P.BONE)              # antenna
	_part(r, _box(Vector3(0.05, 0.35, 0.35)), Vector3(1.02, 1.7, -1.2), Vector3.ZERO, P.EMBER)      # emblem


# Herd (caribou / walrus stops): a loose group of low-poly animals with snow scuffs.
static func _herd(r: Node3D, rng: RandomNumberGenerator) -> void:
	for i in 7:
		var a := Node3D.new()
		r.add_child(a)
		a.position = Vector3(rng.randf_range(-3.2, 3.2), 0, rng.randf_range(-2.2, 2.2))
		a.rotation.y = rng.randf_range(-0.5, 0.5) + 0.8
		var body := P.FLINT if i % 3 else P.SHALE
		_part(a, _box(Vector3(0.55, 0.5, 1.15)), Vector3(0, 0.75, 0), Vector3.ZERO, body)
		_part(a, _box(Vector3(0.57, 0.18, 0.5)), Vector3(0, 0.82, 0.32), Vector3.ZERO, P.BONE)   # pale neck ruff
		_part(a, _box(Vector3(0.28, 0.3, 0.42)), Vector3(0, 1.05, 0.72), Vector3(-20, 0, 0), body)
		for side in [-0.18, 0.18]:
			_part(a, _cyl(0.025, 0.5, 4), Vector3(side, 1.38, 0.66), Vector3(-15, 0, side * 120), P.BONE)  # antlers
		for lx in [-0.18, 0.18]:
			for lz in [-0.4, 0.4]:
				_part(a, _box(Vector3(0.1, 0.5, 0.1)), Vector3(lx, 0.25, lz), Vector3.ZERO, P.COAL)
		_part(r, _box(Vector3(0.5, 0.03, 0.4)), a.position + Vector3(0.3, 0.01, -0.6), Vector3(0, rng.randf() * 90, 0), P.POWDER)  # dug snow / lichen


# Cliff face: dark rock columns, snow only on the flat tops, a narrow trail at the foot.
static func _cliff(r: Node3D, rng: RandomNumberGenerator) -> void:
	for i in 6:
		var h := rng.randf_range(2.5, 5.5)
		var s := Vector3(rng.randf_range(1.2, 2.0), h, rng.randf_range(1.2, 2.2))
		var pos := Vector3(i * 1.3 - 3.4, 0, rng.randf_range(-0.8, -0.2))
		var rot := Vector3(rng.randf_range(-4, 4), rng.randf_range(-20, 20), rng.randf_range(-4, 4))
		_part(r, _box(s), pos + Vector3(0, h * 0.5, 0), rot, [P.SHALE, P.COAL, P.FLINT][i % 3])
		_part(r, _box(Vector3(s.x + 0.06, 0.16, s.z + 0.06)), pos + Vector3(0, h + 0.05, 0), rot, P.WHITE)
	for i in 5:
		_part(r, _box(Vector3(0.35, 0.25, 0.3)), Vector3(rng.randf_range(-3.5, 3.5), 0.12, rng.randf_range(0.6, 1.4)), Vector3(0, rng.randf() * 90, 0), P.FLINT)  # fallen debris
	_part(r, _box(Vector3(8.0, 0.04, 0.7)), Vector3(0, 0.02, 1.0), Vector3.ZERO, P.POWDER)  # trail


# Ravine: two rock walls with snow lips over a dark gap, and a snow bridge across it.
static func _ravine(r: Node3D, rng: RandomNumberGenerator) -> void:
	_part(r, _box(Vector3(1.6, 0.1, 7.0)), Vector3(0, -0.3, 0), Vector3.ZERO, P.ABYSS)
	for side in [-1, 1]:
		for i in 4:
			var h := rng.randf_range(1.0, 2.0)
			var pos := Vector3(side * (1.3 + rng.randf_range(0, 0.3)), h * 0.5 - 0.3, i * 1.7 - 2.6)
			var rot := Vector3(0, rng.randf_range(-15, 15), side * -8)
			_part(r, _box(Vector3(1.0, h, 1.7)), pos, rot, P.SHALE if (i + side) % 2 else P.COAL)
			_part(r, _box(Vector3(1.6, 0.25, 1.75)), Vector3(side * 1.6, h - 0.25, i * 1.7 - 2.6), Vector3(0, rot.y, 0), P.WHITE)
	var bridge := _part(r, _box(Vector3(3.2, 0.3, 1.2)), Vector3(0, 0.95, 0.4), Vector3.ZERO, P.RIME)
	bridge.scale = Vector3(1, 1, 1)
	_part(r, _box(Vector3(3.0, 0.08, 1.0)), Vector3(0, 1.12, 0.4), Vector3.ZERO, P.WHITE)
	_pole(r, Vector3(-2.2, 0.9, 1.2), 1.4)
	_pole(r, Vector3(2.2, 0.9, -0.4), 1.4)


# Sheltered valley: snow hollow with low shrubs and moss, an Arctic fox, a survey flag.
static func _valley(r: Node3D, rng: RandomNumberGenerator) -> void:
	for side in [-1, 1]:
		_drift(r, Vector3(side * 3.2, 0, 0), Vector3(2.2, 1.4, 6.0))
	for i in 9:
		_part(r, _sphere(rng.randf_range(0.25, 0.45), 6, 3), Vector3(rng.randf_range(-2.2, 2.2), 0.15, rng.randf_range(-2.5, 2.5)), Vector3.ZERO, P.DEEPGREEN if i % 3 else P.FLINT)
	for i in 5:
		var m := _part(r, _cyl(rng.randf_range(0.3, 0.6), 0.03, 6), Vector3(rng.randf_range(-2, 2), 0.02, rng.randf_range(-2.5, 2.5)), Vector3.ZERO, P.DEEPGREEN)
	var fox := Node3D.new()
	r.add_child(fox)
	fox.position = Vector3(1.0, 0, 1.4)
	fox.rotation.y = 2.2
	_part(fox, _box(Vector3(0.22, 0.22, 0.5)), Vector3(0, 0.3, 0), Vector3.ZERO, P.WHITE)
	_part(fox, _box(Vector3(0.18, 0.18, 0.22)), Vector3(0, 0.42, 0.3), Vector3.ZERO, P.WHITE)
	_part(fox, _box(Vector3(0.12, 0.12, 0.4)), Vector3(0, 0.38, -0.38), Vector3(30, 0, 0), P.RIME)
	_part(fox, _box(Vector3(0.04, 0.04, 0.04)), Vector3(0, 0.42, 0.42), Vector3.ZERO, P.CHAR)
	_pole(r, Vector3(-0.6, 0, -1.0), 1.6, true)


# ---------- helpers ----------

static func _block(r: Node3D, size: Vector3, base: Vector3, color: Color) -> void:
	_part(r, _box(size), base + Vector3(0, size.y * 0.5, 0), Vector3.ZERO, color)
	_part(r, _box(Vector3(size.x + 0.06, 0.14, size.z + 0.06)), base + Vector3(0, size.y + 0.05, 0), Vector3.ZERO, P.WHITE)
	_part(r, _box(Vector3(size.x + 0.02, size.y * 0.12, size.z + 0.02)), base + Vector3(0, size.y * 0.06, 0), Vector3.ZERO, P.CEMENT if color != P.CEMENT else P.BASALT)


static func _mast(r: Node3D, base: Vector3, h: float, lean_deg: float) -> void:
	var m := _part(r, _cyl(0.04, h, 4), base + Vector3(0, h * 0.5, 0), Vector3(0, 0, lean_deg), P.BONE)
	var tip := base + Vector3(-sin(deg_to_rad(lean_deg)) * h, cos(deg_to_rad(lean_deg)) * h, 0)
	_part(r, _box(Vector3(0.14, 0.14, 0.14)), tip, Vector3.ZERO, P.EMBER)


static func _pole(r: Node3D, base: Vector3, h: float, flag := false) -> void:
	var bands := 4
	for i in bands:
		_part(r, _cyl(0.04, h / bands, 4), base + Vector3(0, h / bands * (i + 0.5), 0), Vector3.ZERO, P.SIGNAL if i % 2 == 0 else P.WHITE)
	if flag:
		_part(r, _prism(Vector3(0.6, 0.35, 0.03)), base + Vector3(0.3, h - 0.2, 0), Vector3(0, 0, -90), P.SIGNAL)


static func _drift(r: Node3D, center: Vector3, size: Vector3) -> void:
	var d := _part(r, _sphere(0.5, 8, 3), center, Vector3.ZERO, P.RIME)
	d.scale = Vector3(size.x, size.y * 2.0, size.z)


static func _part(parent: Node3D, mesh: Mesh, pos: Vector3, rot_deg: Vector3, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = pos
	m.rotation_degrees = rot_deg
	m.material_override = PixelMaterials.toon(color)
	parent.add_child(m)
	return m


static func _box(s: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = s
	return m


static func _cyl(radius: float, h: float, segments := 8) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = h
	m.radial_segments = segments
	m.rings = 1
	return m


static func _prism(s: Vector3) -> PrismMesh:
	var m := PrismMesh.new()
	m.size = s
	return m


static func _sphere(radius: float, segments := 8, rings := 4) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = segments
	m.rings = rings
	return m
