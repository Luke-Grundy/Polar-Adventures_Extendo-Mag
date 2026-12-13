extends SceneTree
## Headless check for PlanetTerrain3D + TerrainScatter (Planets and Terrain team).
##   godot --headless --path . -s world/solar_system/tests/planet_terrain_check.gd
## Screenshots (Vulkan, not headless):
##   xvfb-run godot --path . --rendering-driver vulkan -s world/solar_system/tests/planet_terrain_check.gd -- --shot
## saves user://terrain_micro.png (close to a stop) and user://terrain_macro.png (wide view).

var _fail := 0
const GRASS_OR_TUNDRA := [TerrainStyle.Tex.TUNDRA, TerrainStyle.Tex.TAIGA, TerrainStyle.Tex.GRASS, TerrainStyle.Tex.FOREST]


func _initialize() -> void:
	await process_frame
	var registry = root.get_node("DataRegistry")
	var planet = registry.get_planet(&"terra")
	var region = registry.get_region(&"terra", &"polar_trail")
	var shot := "--shot" in OS.get_cmdline_user_args()
	var view = null
	var parent: Node3D
	var camera: Camera3D
	if shot:
		view = PixelWorldView.new()
		root.add_child(view)
		await process_frame
		parent = view.world
		camera = view.camera
	else:
		parent = Node3D.new()
		root.add_child(parent)
		camera = Camera3D.new()
		parent.add_child(camera)
	var t = PlanetTerrain3D.new()
	for arg in OS.get_cmdline_user_args():   # e.g. -- metres_per_px=10 vertex_spacing=4
		if "=" in arg:
			t.set(arg.get_slice("=", 0), float(arg.get_slice("=", 1)))
	parent.add_child(t)
	t._seed = planet.terrain_seed
	t.build(PolarTerrain.region_sampler(planet, region))
	t.set_camera(camera)

	# scale: the trail map spans kilometres, but mountains stay in scale with 1.7 m people
	_check(t.size_m().x >= 2000.0, "region is km-scale (%.0f m wide)" % t.size_m().x)
	var lo := INF
	var hi := -INF
	for y in range(0, 400, 20):
		for x in range(0, 640, 20):
			var h: float = t.height_at(Vector2(x, y))
			lo = minf(lo, h)
			hi = maxf(hi, h)
	_check(hi - lo > 30.0, "relief over 30 m (%.0f..%.0f m)" % [lo, hi])
	_check(hi < 250.0, "no peak taller than 250 m (%.0f m)" % hi)
	# our grid agrees with Terrain3D's mesh
	var worst := 0.0
	for f in [Vector2(0.1, 0.1), Vector2(0.5, 0.5), Vector2(0.9, 0.9), Vector2(0.2, 0.7)]:
		var p: Vector2 = t.size_m() * f
		var a: float = t.terrain.data.get_height(Vector3(p.x, 0, p.y))
		if a > PlanetTerrain3D.WATER_Y:
			worst = maxf(worst, absf(a - t._grid_height(p.x, p.y)))
	_check(worst < 0.5, "vertex grid matches Terrain3D (worst %.3f m)" % worst)
	# texture is the data: control map = our biome texture
	var bad := 0
	for y in range(0, int(t.size_m().y), 110):
		for x in range(0, int(t.size_m().x), 110):
			if t.texture_at(Vector3(x, 0, y)) != t.slot_at(x, y):
				bad += 1
	_check(bad == 0, "control map texture matches biome (%d off)" % bad)
	for lm in region.trail_map.landmarks:
		var w: Vector3 = t.map_to_world(lm.map_position)
		_check(is_finite(w.y) and t.world_to_map(w).distance_to(lm.map_position) < 0.01, "landmark %s round-trips" % lm.id)

	# scatter streams around the camera, and keep_clear works
	# a land spot on a slope (the hand-made trail map has stops at sea; real runs generate one)
	var stop: Vector3 = t.map_to_world(Vector2(404, 366))
	for y in range(40, 400, 9):
		for x in range(40, 600, 9):
			var p: Vector3 = t.map_to_world(Vector2(x, y))
			if p.y > 5.0 and p.y < 60.0 and absf(t.height_at(Vector2(x + 1, y)) - p.y) < 3.0 and GRASS_OR_TUNDRA.has(t.texture_at(p)):
				stop = p
				break
		if stop.y > 5.0 and stop.y < 60.0:
			break
	t.keep_clear(Vector2(stop.x, stop.z), 10.0)
	if view:
		view.target = stop
	else:
		_aim(camera, stop)
	for i in 3:
		await process_frame
	var count := 0
	var inside := 0
	for inst: MultiMeshInstance3D in t.scatter.get_children():
		count += inst.multimesh.instance_count
		for i in inst.multimesh.instance_count:
			var o := inst.multimesh.get_instance_transform(i).origin
			if Vector2(o.x, o.z).distance_to(Vector2(stop.x, stop.z)) < 9.0:
				inside += 1
	_check(count > 0, "scatter placed %d things near the camera" % count)
	_check(inside == 0, "nothing inside a keep-clear circle (%d)" % inside)

	if shot:
		view.target = stop
		view.zoom = 4
		await _save(view, "user://terrain_micro.png")
		# wide view: our own placement, far back so tall mountains stay in front of the camera
		view.set_process(false)
		var centre: Vector3 = t.map_to_world(Vector2(320, 200))
		view.camera.size = 900.0
		view.camera.far = 12000.0
		view.camera.position = centre + view.camera.global_transform.basis.z * 5000.0
		await _save(view, "user://terrain_macro.png")
		view.camera.size = 60.0
		view.camera.position = stop + view.camera.global_transform.basis.z * 3000.0
		await _save(view, "user://terrain_mid.png")
		print("saved ", ProjectSettings.globalize_path("user://terrain_micro.png"))
	print("PlanetTerrain3D checks: %s" % ("passed" if _fail == 0 else "%d failed" % _fail))
	quit(1 if _fail else 0)


func _aim(camera: Camera3D, at: Vector3) -> void:
	camera.rotation_degrees = Vector3(-30, 45, 0)
	camera.position = at + camera.basis.z * 150.0


func _save(view, path: String) -> void:
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	view.viewport.get_texture().get_image().save_png(path)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fail += 1
		print("FAIL: ", what)
