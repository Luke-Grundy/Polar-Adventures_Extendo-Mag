extends SceneTree
## Renders each Art & Design prop through the pixel camera (640x360, ortho, pitch 30, yaw 45)
## to user://art_props_<kind>.png. Run: godot --path . -s tests/art_props_render.gd

const KINDS := [&"station", &"depot", &"crash", &"ice_shelf", &"rover", &"herd", &"cliff", &"ravine", &"valley"]

func _initialize() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(640, 360)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = ArtPalette.FROST
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = ArtPalette.POWDER
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -135, 0)
	sun.shadow_enabled = true
	vp.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(40, 40)
	ground.mesh = pm
	ground.material_override = PixelMaterials.toon(ArtPalette.POWDER)
	vp.add_child(ground)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 7.5
	vp.add_child(cam)
	# pitch 30, yaw 45: horizontal distance d*sqrt(2), height = that * tan(30)
	cam.look_at_from_position(Vector3(14, 14 * sqrt(2.0) * tan(deg_to_rad(30)) + 1.2, 14), Vector3(0, 1.2, 0))
	for kind in KINDS:
		var prop := (load("res://assets/models/props/%s.tscn" % kind) as PackedScene).instantiate()
		vp.add_child(prop)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.save_png("user://art_props_%s.png" % kind)
		print("saved ", kind, " children=", prop.get_child_count())
		prop.queue_free()
		await process_frame
	quit()
