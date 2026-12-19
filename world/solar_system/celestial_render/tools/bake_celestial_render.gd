extends SceneTree
## Writes the 3D celestial renderer's data files and saved scenes from code (Planets team, #165).
## Run: godot --headless --path . -s world/solar_system/celestial_render/tools/bake_celestial_render.gd
## Overwrites hand edits to these files: change the defaults here when you change them there.
##   data/system_compressed_level.tres  ScaleLevel for COMPRESSED (closer orbits, even sizes)
##   data/scale_apparent.tres           RenderScaleProfile = the wall screen's system.tres
##   data/scale_compressed.tres         RenderScaleProfile for COMPRESSED
##   data/system_display.tres           the default RenderContext (SYSTEM_DISPLAY)
##   presentation/celestial_system_view.tscn, presentation/celestial_compare_bench.tscn

const DIR := "res://world/solar_system/celestial_render/"


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	_bake_data()
	_bake_scene("CelestialSystemView", "Control", DIR + "presentation/celestial_system_view")
	_bake_scene("CelestialCompareBench", "Control", DIR + "presentation/celestial_compare_bench")
	quit()


func _curve(ref_km: float, ref_units: float, exponent: float) -> ScaleCurve:
	var c := ScaleCurve.new()
	c.ref_km = ref_km
	c.ref_units = ref_units
	c.exponent = exponent
	return c


func _bake_data() -> void:
	var level := ScaleLevel.new()
	level.level_id = &"system_compressed"
	level.distance_curve = _curve(149597870.7, 100.0, 0.35)   # 1 AU = 100 units, gentler growth
	level.satellite_curve = _curve(384400.0, 20.0, 0.3)
	level.size_curve = _curve(12742.0, 22.0, 0.22)             # planets closer in size
	level.type_size_curves = {"star": _curve(1392700.0, 40.0, 0.35)}
	level.min_units = 1.0
	_save(level, DIR + "data/system_compressed_level.tres")

	var apparent := RenderScaleProfile.new()
	apparent.level = load("res://world/solar_system/celestial/data/scale/system.tres")
	apparent.satellite_clearance = 2.0   # moons just outside their planet (the classic view has none)
	_save(apparent, DIR + "data/scale_apparent.tres")

	var compressed := RenderScaleProfile.new()
	compressed.level = load(DIR + "data/system_compressed_level.tres")
	compressed.min_diameter_units = 3.0
	compressed.max_diameter_units = 44.0
	compressed.type_size_multipliers = {"moon": 0.6}
	compressed.satellite_clearance = 3.0
	_save(compressed, DIR + "data/scale_compressed.tres")

	var ctx := RenderContext.new()
	_save(ctx, DIR + "data/system_display.tres")


func _save(res: Resource, path: String) -> void:
	print("baked ", path, " -> ", error_string(ResourceSaver.save(res, path)))
	res.take_over_path(path)


func _bake_scene(node_name: String, base: String, path: String) -> void:
	var node: Node = ClassDB.instantiate(base)
	node.name = node_name
	node.set_script(load(path + ".gd"))
	node.build_default_nodes()
	_own(node, node)
	var packed := PackedScene.new()
	var err := packed.pack(node)
	if err == OK:
		err = ResourceSaver.save(packed, path + ".tscn")
	print("baked ", path, ".tscn -> ", error_string(err))
	node.free()


## Owns every node that has no owner yet; instanced sub-scenes keep their own insides.
func _own(node: Node, owner_node: Node) -> void:
	for child in node.get_children():
		if child.owner == null:
			child.owner = owner_node
		if child.scene_file_path == "":
			_own(child, owner_node)
