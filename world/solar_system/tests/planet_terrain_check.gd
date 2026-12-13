extends SceneTree
## Headless check for PlanetTerrain3D (Planets and Terrain team).
##   godot --headless --path . -s world/solar_system/tests/planet_terrain_check.gd
## With --shot (not headless; Vulkan) it also saves user://planet_terrain.png through PixelWorldView.

var _fail := 0


func _initialize() -> void:
	await process_frame
	var registry = root.get_node("DataRegistry")
	var planet = registry.get_planet(&"terra")
	var region = registry.get_region(&"terra", &"polar_trail")
	var shot := "--shot" in OS.get_cmdline_user_args() or "--shot" in OS.get_cmdline_args()
	var parent: Node3D
	var view = null
	if shot:
		view = PixelWorldView.new()
		root.add_child(view)
		await process_frame
		parent = view.world
	else:
		parent = Node3D.new()
		root.add_child(parent)
	var t = PlanetTerrain3D.create_for(planet, region, parent, view.camera if view else null)
	if "--nowater" in OS.get_cmdline_user_args():
		t.get_node("Water").visible = false
	await process_frame

	# our height grid agrees with Terrain3D's own heights
	var worst := 0.0
	for p in [Vector2(10, 10), Vector2(80, 50), Vector2(150, 90), Vector2(33, 71)]:
		var mine: float = t.height_at_world(p.x, p.y)
		var theirs: float = t.terrain.data.get_height(Vector3(p.x, 0, p.y))
		if not is_nan(theirs) and theirs > PlanetTerrain3D.WATER_Y:
			worst = maxf(worst, absf(mine - theirs))
	_check(worst < 0.05, "height_at matches Terrain3D (worst %.3f m)" % worst)
	# texture is the data: control map = biome texture
	var bad := 0
	for y in range(0, 100, 7):
		for x in range(0, 160, 7):
			var expect: int = t._slots[(y + PlanetTerrain3D.MARGIN_M) * t._w + x + PlanetTerrain3D.MARGIN_M]
			if t.texture_at(Vector3(x, 0, y)) != expect:
				if bad < 5: print("  at ", x, ",", y, " got ", t.texture_at(Vector3(x, 0, y)), " want ", expect, " ctrl ", t.terrain.data.get_control(Vector3(x,0,y)))
				bad += 1
	_check(bad == 0, "control map texture matches biome (%d off)" % bad)
	for lm in region.trail_map.landmarks:
		var w: Vector3 = t.map_to_world(lm.map_position)
		_check(is_finite(w.y), "landmark %s on the ground" % lm.id)
	if shot:
		view.target = t.map_to_world(Vector2(320, 200))
		view.zoom = 2
		for i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		view.viewport.get_texture().get_image().save_png("user://planet_terrain.png")
		view.zoom = 1
		view.target = t.map_to_world(region.trail_map.landmarks[0].map_position)
		for i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		view.viewport.get_texture().get_image().save_png("user://planet_terrain_close.png")
		print("saved ", ProjectSettings.globalize_path("user://planet_terrain.png"))
	print("PlanetTerrain3D checks: %s" % ("passed" if _fail == 0 else "%d failed" % _fail))
	quit(1 if _fail else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fail += 1
		print("FAIL: ", what)
