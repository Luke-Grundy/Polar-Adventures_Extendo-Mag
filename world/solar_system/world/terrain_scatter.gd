@tool
class_name TerrainScatter
extends Node3D
## Trees, rocks and grass on a PlanetTerrain3D, streamed in rings around the camera.
## Owner: Planets and Terrain team.
##
## The region is a few kilometres wide, so props only exist near where the camera looks.
## Each RING covers a radius around that point with one kind of scatter; when the camera
## moves a quarter of a ring's radius, that ring is rebuilt. Placement is seeded per grid
## cell, so a tree is always in the same spot when you come back.
##
##   ring      radius   grid   what
##   grass       32 m    1 m   Luke's grass masks (PixelMaterials.grass) as snow tufts on snow
##                             and lichen tufts on tundra; leafy tufts on temperate ground
##   props      160 m    3 m   PropMeshes picked by ground texture (trees, bushes, rocks, ice)
##   boulders   900 m   20 m   1.5-5 m rocks on rock/tundra/snow: human scale, seen from wide
##
## Keep-clear areas (stops, trails, landmark props) are marked on an 8 m grid; nothing is
## placed in a marked cell.

const CLEAR_CELL_M := 8.0
const GRASS_TEXELS_PER_M := 48.0
## Ground texture -> [chance a 1 m cell gets a tuft, tint ramp step]. Arctic tufts are sparse
## (A&D: about a third of the temperate density).
const GRASS_SLOTS := {
	TerrainStyle.Tex.GRASS: [1.0, 3], TerrainStyle.Tex.FOREST: [1.0, 3], TerrainStyle.Tex.SAVANNA: [1.0, 3],
	TerrainStyle.Tex.JUNGLE: [1.0, 3], TerrainStyle.Tex.TAIGA: [1.0, 3],
	TerrainStyle.Tex.TUNDRA: [0.4, 2], TerrainStyle.Tex.SNOW: [0.18, 3],
}
const BOULDER_SLOTS := [TerrainStyle.Tex.ROCK, TerrainStyle.Tex.TUNDRA, TerrainStyle.Tex.SNOW]

## Ring settings. Edit here to change how far and how dense things reach.
var rings := {
	"grass": {"radius": 32.0, "cell": 1.0, "chance": 0.8},
	"props": {"radius": 160.0, "cell": 3.0, "chance": 0.35},
	"boulders": {"radius": 900.0, "cell": 20.0, "chance": 0.12},
}

var camera: Camera3D
var _terrain: PlanetTerrain3D
var _seed := 0
var _centres := {}       # ring name -> Vector2 xz it was last built around
var _clear := {}         # Vector2i (8 m cell) -> true


func setup(terrain: PlanetTerrain3D, seed_value: int) -> void:
	_terrain = terrain
	_seed = seed_value


## Marks a circle where nothing is placed. Rebuilds rings so the change shows at once.
func keep_clear(xz: Vector2, radius_m: float) -> void:
	var r := ceili(radius_m / CLEAR_CELL_M)
	var c := Vector2i((xz / CLEAR_CELL_M).floor())
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cell := c + Vector2i(dx, dy)
			var cell_centre := (Vector2(cell) + Vector2(0.5, 0.5)) * CLEAR_CELL_M
			if cell_centre.distance_to(xz) <= radius_m + CLEAR_CELL_M * 0.7:
				_clear[cell] = true
	_centres.clear()


## Keeps a straight strip clear (e.g. a trail between two stops).
func keep_clear_line(a: Vector2, b: Vector2, radius_m: float) -> void:
	var steps := maxi(1, int(a.distance_to(b) / CLEAR_CELL_M))
	for i in steps + 1:
		keep_clear(a.lerp(b, float(i) / steps), radius_m)


func is_clear_blocked(xz: Vector2) -> bool:
	return _clear.has(Vector2i((xz / CLEAR_CELL_M).floor()))


func _process(_delta: float) -> void:
	if camera == null or _terrain == null:
		return
	var focus := _focus_point()
	for ring_name in rings:
		var radius: float = rings[ring_name].radius
		if not _centres.has(ring_name) or (_centres[ring_name] as Vector2).distance_to(focus) > radius * 0.25:
			_centres[ring_name] = focus
			_rebuild(ring_name, focus)
			# Performance: one ring per frame. A camera cut moves every ring at once, and three
			# rebuilds in one frame made a 15 ms hitch on Luke's PC; the rest follow next frames.
			return


## The ground point at the centre of the camera's view (the terrain works it out).
func _focus_point() -> Vector2:
	return _terrain.focus_point()


# --- building one ring --------------------------------------------------------------------

func _rebuild(ring_name: String, focus: Vector2) -> void:
	for child in get_children():
		if child.name.begins_with(ring_name.capitalize()):
			child.free()
	var batches := {}   # batch key -> Array[Transform3D]
	var ring: Dictionary = rings[ring_name]
	var cell: float = ring.cell
	var radius: float = ring.radius
	var lo := Vector2i(((focus - Vector2.ONE * radius) / cell).floor())
	var hi := Vector2i(((focus + Vector2.ONE * radius) / cell).ceil())
	var rng := RandomNumberGenerator.new()
	for cz in range(lo.y, hi.y):
		for cx in range(lo.x, hi.x):
			rng.seed = hash(Vector3i(cx, cz, _seed + ring_name.length()))
			if rng.randf() > ring.chance:
				continue
			var xz := (Vector2(cx, cz) + Vector2(rng.randf(), rng.randf())) * cell
			if xz.distance_to(focus) > radius or is_clear_blocked(xz):
				continue
			var y := _terrain.height_at_world(xz.x, xz.y)
			if y <= PlanetTerrain3D.WATER_Y + 0.2:
				continue
			var slot := _terrain.slot_at(xz.x, xz.y)
			var placed := _place(ring_name, slot, Vector3(xz.x, y, xz.y), rng)
			if placed.is_empty():
				continue
			if not batches.has(placed[0]):
				batches[placed[0]] = []
			batches[placed[0]].append(placed[1])
	for key in batches:
		_add_batch(ring_name, key, batches[key])


## Decides what one ring puts at a spot. Returns [batch key, Transform3D] or [] for nothing.
func _place(ring_name: String, slot: int, p: Vector3, rng: RandomNumberGenerator) -> Array:
	match ring_name:
		"grass":
			if not GRASS_SLOTS.has(slot) or rng.randf() > float(GRASS_SLOTS[slot][0]):
				return []
			var tex_index := rng.randi_range(1, 2) if rng.randf() < 0.25 else 0
			return ["%d_%d" % [tex_index, slot], Transform3D(Basis(), p - Vector3(0, 0.02, 0))]
		"props":
			var spec := PropMeshes.prop_for_texture(slot)
			if spec.is_empty() or rng.randf() > float(spec[1]):
				return []
			var s := rng.randf_range(0.8, 1.4)
			return [spec[0], Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), p)]
		"boulders":
			if not BOULDER_SLOTS.has(slot):
				return []
			var s := rng.randf_range(1.5, 5.0)
			for side in [Vector2(s, 0), Vector2(-s, 0), Vector2(0, s), Vector2(0, -s)]:
				if is_clear_blocked(Vector2(p.x, p.z) + side):
					return []   # a big rock must not reach onto a trail or stop
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.6, 1.3), s))
			return ["rock", Transform3D(b, p - Vector3(0, s * 0.2, 0))]
	return []


func _add_batch(ring_name: String, key: String, items: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var inst := MultiMeshInstance3D.new()
	inst.name = "%s_%s" % [ring_name.capitalize(), key]
	if ring_name == "grass":
		var parts := key.split("_")
		var tex: Texture2D = PixelMaterials.GRASS_TEXTURES[int(parts[0])]
		var quad := QuadMesh.new()
		quad.size = Vector2(tex.get_width(), tex.get_height()) / GRASS_TEXELS_PER_M
		quad.center_offset = Vector3(0, quad.size.y * 0.5, 0)
		mm.mesh = quad
		inst.material_override = PixelMaterials.grass(tex, Color(TerrainStyle.RAMPS[int(parts[1])][int(GRASS_SLOTS[int(parts[1])][1])]))
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		mm.mesh = PropMeshes.get_mesh(key)
	mm.instance_count = items.size()
	for i in items.size():
		mm.set_instance_transform(i, items[i])
	inst.multimesh = mm
	add_child(inst)
