extends SceneTree
## Camera & Rendering check: Micro/Macro shots, the blend between them, and texel snapping.
## Screenshots (Forward+):
##   xvfb-run godot --rendering-driver vulkan --resolution 640x480 -s tests/camera_check.gd
## Saves to /tmp/camera_check/. Prints "Camera checks passed." when the numbers add up.

const OUT := "/tmp/camera_check/"
var failures := 0


func _initialize() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute(OUT)
	var registry = root.get_node("DataRegistry")
	var state = root.get_node("GameState")
	var region: RegionInfo = registry.get_region(&"terra", &"polar_trail")
	state.new_run(registry.crew_roles[0], PackedStringArray(["A", "B", "C", "D", "E"]), &"spring", &"mountain_pass", region.trail_map)
	var scene: Node = load(region.scene_path).instantiate()
	root.add_child(scene)
	# the scene builds the landscape behind a loading curtain: wait for it
	for i in 900:
		await process_frame
		if scene.terrain != null and scene.is_processing():
			break
	await _frames(3)
	var rig: CameraRig = scene.camera_rig
	var view: PixelWorldView = scene.view
	scene.travel.paused = true
	scene.hud.visible = false
	rig.set_mode(CameraRig.Mode.MICRO, true)
	rig.objectives = [scene.terrain.map_to_world(scene.trail_map.landmarks[-1].map_position)]
	await _frames(4)
	_shot("micro")

	# --- texel snapping: nudge the rover in tiny steps; the rover must stay put on screen ------
	var start: Vector3 = scene.rover.position
	var home := view.project(start)
	var texel := view.view_height / PixelWorldView.RENDER_SIZE.y
	var basis := view.camera.global_transform.basis
	var worst := 0.0
	for i in 40:
		scene.rover.position = start + Vector3(0.0137, 0.0, -0.0091) * i
		await process_frame
		# camera position in camera space must sit on whole texels
		var local := basis.inverse() * view.camera.global_position
		worst = maxf(worst, absf(local.x / texel - round(local.x / texel)))
		worst = maxf(worst, absf(local.y / texel - round(local.y / texel)))
		if i == 20:
			_shot("micro_moved")
	_check(worst < 0.1, "camera stays on the texel grid (float32 at km coordinates) (worst %.4f texel)" % worst)
	var drift := view.project(scene.rover.position).distance_to(home)
	_check(drift <= 1.01, "followed rover stays within one pixel of screen centre (%.2f px)" % drift)
	scene.rover.position = start

	# --- the Micro -> Macro move ----------------------------------------------------------
	for t in [0.15, 0.4, 0.7]:
		rig.macro_amount = t
		await _frames(2)
		_shot("blend_%02d" % int(t * 100))
	rig.macro_amount = 1.0
	await _frames(3)
	_shot("macro")
	_check(view.camera.projection == Camera3D.PROJECTION_PERSPECTIVE, "Macro uses a perspective lens")
	var flat := Vector2(view.camera.global_position.x - start.x, view.camera.global_position.z - start.z).length()
	_check(absf(flat - rig.macro_orbit_radius) < 0.5, "Macro camera sits on the orbit circle (%.2f m)" % flat)
	var to_goal: Vector3 = rig.objectives[0] - start
	var look := -view.camera.global_transform.basis.z
	_check(Vector2(look.x, look.z).normalized().dot(Vector2(to_goal.x, to_goal.z).normalized()) > 0.9,
		"Macro looks toward the objective")
	scene.hud.visible = true
	_shot("macro_hud")

	# timed transition back
	rig.set_mode(CameraRig.Mode.MICRO)
	await create_timer(rig.transition_seconds + 0.3).timeout
	_check(rig.macro_amount == 0.0 and view.camera.projection == Camera3D.PROJECTION_ORTHOGONAL,
		"set_mode(MICRO) returns to the orthographic iso view")

	# --- driving through the hills: the rover must not vanish behind a ridge -------------------
	var edge = scene.trail_map.edges_from(state.current_landmark_id)[0]
	rig.micro_zoom = scene.drive_zoom
	for f in [0.3, 0.6]:
		scene._on_progressed(edge, edge.distance_km * f)
		await _frames(3)
		_shot("driving_%02d" % int(f * 100))

	# --- real driving: Macro travel shot, rover in frame every frame ---------------------------
	scene.travel.km_per_second = 2.0
	scene._drive(edge)
	scene.travel.paused = false
	var off_frames := 0
	for i in 90:
		await process_frame
		if i > 50 and not view.is_visible_point(scene.rover.global_position + Vector3.UP):
			off_frames += 1
		if i == 30 or i == 89:
			_shot("travel_%02d" % i)
	_check(rig.mode == CameraRig.Mode.MACRO, "driving uses the Macro travel camera")
	_check(off_frames == 0, "rover stays in the Macro frame while driving (%d frames off)" % off_frames)

	# --- cabin view at stops ---------------------------------------------------------------
	scene.travel.paused = true
	rig.set_mode(CameraRig.Mode.CABIN, true)
	await _frames(3)
	_shot("cabin")
	var box := CameraRig._local_bounds(scene.rover)
	var cam_local: Vector3 = scene.rover.global_transform.affine_inverse() * view.camera.global_position
	_check(box.grow(0.01).has_point(cam_local), "Cabin camera sits inside the rover")
	_check(view.camera.projection == Camera3D.PROJECTION_PERSPECTIVE and is_equal_approx(view.camera.fov, rig.cabin_fov),
		"Cabin uses the cabin lens")
	_check(scene.stop_camera == CameraRig.Mode.CABIN, "stops use the Cabin camera")
	var marker: Node3D = scene.rover.find_child(String(rig.cabin_marker_name), true, false)
	_check(rig.use_rover_markers and marker != null and view.camera.global_position.distance_to(marker.global_position) < 0.01,
		"Cabin camera stands on the rover's Cam_Interior marker")
	# the cabin is cramped: the eye must stand in free air (not inside a pipe, rib or console),
	# the view to the console must be clear, and the drop in through the roof must touch nothing
	var parts := _cabin_parts(scene.rover)
	_check(parts.size() > 20, "rover has a cabin interior to test against (%d parts)" % parts.size())
	_check(_hit_part(parts, Vector3(-2.4, 5.35, 2.1)) != "", "the old Cam_Interior spot counts as blocked (it is inside a pipe)")
	_check(_hit_part(parts, cam_local) == "", "Cabin camera stands in free air (inside: %s)" % _hit_part(parts, cam_local))
	var rover_inv: Transform3D = scene.rover.global_transform.affine_inverse()
	var shot: Array = rig._cabin_shot()
	var look_local: Vector3 = rover_inv * (shot[1] as Vector3)
	var blocked := ""
	for i in 20:
		var p: Vector3 = cam_local.lerp(look_local, i / 20.0 * 0.7)
		if blocked == "":
			blocked = _hit_part(parts, p)
	_check(blocked == "", "Cabin camera sees the console (blocked by: %s)" % blocked)
	var crossed := ""
	for i in 40:
		rig.cabin_amount = 0.5 + 0.5 * i / 39.0
		await process_frame
		var at: Vector3 = scene.rover.global_transform.affine_inverse() * view.camera.global_position
		if crossed == "":
			crossed = _hit_part(parts, at)
	_check(crossed == "", "fly-in drops into the cabin without passing through anything (hit: %s)" % crossed)
	_shot("cabin_settled")

	print("Camera checks passed." if failures == 0 else "Camera checks FAILED: %d" % failures)
	quit(failures)


## Boxes (rover space) of every mesh in the rover's cabin interior, by node name.
func _cabin_parts(rover: Node3D) -> Dictionary:
	var parts := {}
	var interior := rover.find_child("Interior", true, false)
	if interior == null:
		return parts
	var inv := rover.global_transform.affine_inverse()
	for mesh: MeshInstance3D in interior.find_children("*", "MeshInstance3D", true, false):
		parts[mesh.name] = inv * mesh.global_transform * mesh.get_aabb()
	return parts


## Name of the cabin part whose box holds [param p] (grown by a 5 cm margin), or "".
func _hit_part(parts: Dictionary, p: Vector3) -> String:
	for name in parts:
		if (parts[name] as AABB).grow(0.05).has_point(p):
			return name
	return ""


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	if img:
		img.save_png(OUT + name + ".png")


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1
