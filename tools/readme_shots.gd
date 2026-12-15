extends SceneTree
## Renders the screenshots used by README.md into docs/media/ (a folder Godot ignores).
## Plays one seeded run: the incident report through every wall-screen stage, the 3D trail in the
## Micro camera, the rover on the trail and the rover diagnostics screen.
##
##   xvfb-run -a godot --path . --rendering-driver vulkan --resolution 640x480 -s tools/readme_shots.gd
##
## Optional: SEED=<word or number> picks the world (default "aurora"). The trail uses the Micro
## camera because cloud llvmpipe can crash with Terrain3D under a moving perspective camera.

const OUT := "res://docs/media/"


func _initialize() -> void:
	call_deferred("_go")


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _save(name: String) -> void:
	var image := root.get_texture().get_image()
	# 2x nearest so the pixel art stays crisp when GitHub scales the page
	image.resize(image.get_width() * 2, image.get_height() * 2, Image.INTERPOLATE_NEAREST)
	image.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	print("saved ", name)


func _go() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var seed_text := OS.get_environment("SEED") if OS.has_environment("SEED") else "aurora"

	# --- incident report: one shot per wall-screen stage -----------------------------------
	var report = load("res://ui/incident_report/incident_report.tscn").instantiate()
	root.add_child(report)
	current_scene = report
	await _wait(30)
	report._seed_field.text = seed_text
	report._seed_field.text_submitted.emit(seed_text)
	await _wait(40)
	_save("01_system")
	var stage_names := ["02_orbit", "03_planet", "04_region", "05_site"]
	for name in stage_names:
		report._map.refine()
		# each stage animates in (fly-in, fades); wait for it to settle before the shot
		await _wait(2)
		while report._map._busy:
			await process_frame
		await create_timer(1.0).timeout
		_save(name)
	var site = report._map.trail_map.landing_sites()[0]
	report._map.selected_site = site
	report._map._announce_site(site)
	report._map.site_selected.emit(site)
	await _wait(20)
	_save("06_report")

	# --- the 3D trail ------------------------------------------------------------------------
	# Submit records the run in GameState; then load the trail ourselves (instead of the report's
	# zoom-and-change-scene) so the Micro camera is set before the scene's first frame.
	report._on_submit()
	var scene_path: String = report._map.region.scene_path
	report.queue_free()
	await _wait(2)
	var trail: Node = load(scene_path).instantiate()
	trail.travel_camera = CameraRig.Mode.MICRO
	root.add_child(trail)
	current_scene = trail
	for i in 900:
		await process_frame
		if trail.terrain != null and trail.is_processing():
			break
	# hold the rover and keep the orthographic Micro camera (see note at the top)
	trail.travel.paused = true
	trail.camera_rig.set_mode(CameraRig.Mode.MICRO, true)
	# zoomed out (play starts at micro_zoom 1, a close-up) so the stop shot shows the rover and its surroundings
	trail.camera_rig.micro_zoom = 3
	await _wait(30)
	_save("07_trail")
	var hud = trail.hud
	var edge = trail.trail_map.edges_from(root.get_node("GameState").current_landmark_id)[0]
	hud._close_panel()
	trail._on_progressed(edge, edge.distance_km * 0.4)
	# zoomed out further than in play (drive_zoom) so the shot shows the terrain around the rover
	trail.camera_rig.micro_zoom = 5
	await _wait(10)
	_save("08_driving")
	hud.open_diagnostics()
	await _wait(30)
	_save("09_diagnostics")
	quit()
