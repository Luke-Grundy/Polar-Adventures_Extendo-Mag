extends SceneTree
## QA playtest driver: plays the full flow with real mouse/keyboard input and records frames.
## xvfb-run godot --rendering-driver vulkan --resolution 640x480 --fixed-fps 30 -s tests/qa_playtest.gd

const OUT := "/tmp/pt/"
var frame := 0
var record := true
var notes := PackedStringArray()

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT + "frames")
	seed(1405)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await wait(40)
	shot("01_incident_report")
	var map = current_scene._map
	# Walk the wall screen down to the crash sites with the REFINE button (works for any number
	# of stages: System > Orbit > Planet > Region > Site).
	var site_stage: int = map.Stage.SITE
	for step in 8:
		if map.stage == site_stage:
			break
		var before: int = map.stage
		await click_button("REFINE")
		for f in 120:
			await wait(1)
			if map.stage != before and not map._busy:
				break
		await wait(10)
		note("stage after refine=%s" % map.stage)
		shot("0%d_stage_%d" % [2 + step, map.stage])
	if map.stage != site_stage:
		note("BUG? REFINE never reached the crash-site stage")
		quit(1)
		return
	var site = map.trail_map.landing_sites()[0]
	await click(Vector2(12, 12) + map._site_to_screen(site.map_position))
	await wait(20)
	note("selected site via mouse: %s" % (map.selected_site.display_name if map.selected_site else "NONE"))
	if map.selected_site == null:
		map.selected_site = site
		map.site_selected.emit(site)
		await wait(5)
	shot("05_site_selected")
	await click_button("SUBMIT REPORT")
	await wait(12)
	shot("06_zoom_in")
	for i in 120:
		await wait(1)
		if current_scene and current_scene.has_method("_next_leg"):
			break
	note("trail scene: %s" % (current_scene.scene_file_path if current_scene else "none"))
	var trail = current_scene
	# wait for the PLOTTING ROUTE curtain to lift (input is ignored while the world builds)
	var curtain = trail.get_node_or_null("LoadingCurtain")
	for i in 600:
		if curtain == null or not curtain.visible:
			break
		await wait(1)
	trail.travel.km_per_second = 120.0
	await wait(10)
	shot("07_trail_start")
	var hud = trail.hud
	var shots := 0
	var finished := [false]
	root.get_node("EventBus").journey_finished.connect(func(ok): finished[0] = true)
	var paused_once := false
	for i in 2500:
		await wait(1)
		if hud.mode == &"" and not paused_once and i > 60:
			paused_once = true
			shot("08_driving")
			await key(KEY_ESCAPE)
			await wait(8)
			shot("09_pause_menu")
			await click_button("Take the field quiz")
			await wait(8)
			shot("10_quiz")
			for q in 3:
				var b = find_button_prefix(hud, "A. ")
				if b: await click_at(b)
				await wait(6)
			shot("11_quiz_result")
			await click_button("Back to the menu")
			await wait(4)
			await click_button("Continue the journey")
			await wait(4)
		match hud.mode:
			&"route":
				shots += 1
				if shots == 1: shot("12_route_choice")
				var b = find_button_prefix(hud, "")
				await click_at(b)
			&"landmark":
				await wait(45)  # let crew walk out
				shot("13_landmark_%02d" % trail.GameState.visited.size() if false else "13_landmark_%02d" % i)
				var b = find_button_prefix(hud, "")
				await click_at(b)
			&"finish":
				await wait(10)
				shot("14_finish")
				break
	note("visited: %s" % str(root.get_node("GameState").visited))
	note("finished=%s" % finished[0])
	var f := FileAccess.open(OUT + "notes.txt", FileAccess.WRITE)
	f.store_string("\n".join(notes))
	quit()

func note(t: String) -> void:
	notes.append(t); print("[QA] " + t)

func wait(n: int) -> void:
	for i in n:
		if frame > 12000:  # watchdog: a stuck run must not hang CI
			note("BUG? run did not finish within 12000 frames")
			quit(2)
			return
		await process_frame
		if record and frame % 2 == 0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OUT + "frames/%05d.png" % (frame / 2))
		frame += 1

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + name + ".png")
	note("shot " + name)

func click(pos: Vector2) -> void:
	var m := InputEventMouseMotion.new(); m.position = pos; m.global_position = pos
	root.push_input(m)
	await wait(2)
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT; e.pressed = pressed; e.position = pos; e.global_position = pos
		root.push_input(e)
		await wait(2)

func click_at(c: Control) -> void:
	if c == null:
		note("BUG? expected button missing"); return
	await click(c.get_global_rect().get_center())

func key(k: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = pressed
		root.push_input(e)
		await wait(1)

func click_button(prefix: String) -> void:
	var b = find_button_prefix(root, prefix)
	if b == null:
		note("BUG? no button '%s'" % prefix); return
	if b.disabled: note("button '%s' is disabled" % prefix)
	await click_at(b)

func find_button_prefix(node: Node, prefix: String) -> Button:
	for c in node.find_children("*", "Button", true, false):
		if c.is_visible_in_tree() and c.text.begins_with(prefix):
			return c
	return null
