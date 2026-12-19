extends SceneTree
## Headless check for the debug launcher: every part launches with a stubbed run, trail parts
## honour hold / events / camera settings, cargo presets work, and F10 returns to the launcher.
## Run: godot --headless --path . -s ui/main_menu/debug/debug_launcher_check.gd
## Prints "Debug launcher checks passed." and exits 0 when all good.
## (Variables stay untyped: these scripts use autoloads, which -s scripts compile before.)

const LAUNCHER := "res://ui/main_menu/debug/debug_launcher.tscn"

var _failures := PackedStringArray()


func _initialize() -> void:
	await process_frame
	var state = root.get_node("GameState")
	var registry = root.get_node("DataRegistry")
	root.get_node("WorldSeed").set_seed(1405)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://debug_launch.tres"))

	var launcher = (load(LAUNCHER) as PackedScene).instantiate()
	root.add_child(launcher)
	current_scene = launcher
	await process_frame
	_check(launcher.get_node("%StartStop").item_count > 3, "launcher lists this seed's stops")
	_check(launcher.find_child("LaunchHudBench", true, false) != null, "launch buttons built from TARGETS")

	# cargo presets on the stubbed run
	var session_script = load("res://ui/main_menu/debug/debug_session.gd")
	var cfg = load("res://ui/main_menu/debug/debug_launch_config.gd").new()
	cfg.cargo = 3   # EMPTY
	session_script.stub_run(cfg)
	_check(_total(state.inventory, registry) == 0, "empty cargo preset")
	cfg.cargo = 1   # FULL
	session_script.stub_run(cfg)
	var room := 0
	for supply in registry.supplies:
		room += state.inventory.space_for(supply.id)
	_check(room <= registry.supplies.size(), "full cargo preset leaves no room (%d units free)" % room)
	cfg.cargo = 0   # ROLE_START
	session_script.stub_run(cfg)
	_check(state.crew_role != null and state.trail_map != null, "stub run has a crew role and trail map")

	# every part, launched from the launcher's own button handler
	var stop_id: StringName = launcher.get_node("%StartStop").get_item_metadata(2)
	launcher.get_node("%StartStop").select(2)
	launcher.get_node("%HoldAtStart").button_pressed = true
	launcher.get_node("%Events").select(1)   # OFF
	for target in [1, 5, 6, 7, 2, 3, 4]:   # wall screen, diagnostics, HUD bench, 3D sky, trail, cabin, camera
		var expected: String = session_script.TARGET_SCENES[target]
		launcher.launch(target)
		await _frames(3)
		_check(current_scene != null and current_scene.scene_file_path == expected,
			"target %d opens %s" % [target, expected.get_file()])
		_check(state.current_landmark_id == stop_id, "target %d starts at the chosen stop" % target)
		var session = root.get_node_or_null("DebugSession")
		_check(session != null and session._tag_text.text.begins_with("DEBUG"), "target %d shows its debug tag (no crash naming it)" % target)
		if target in session_script.TRAIL_TARGETS:
			var trail = current_scene
			for i in 900:   # the terrain takes a few seconds to build headless
				if trail.travel.trail_map != null:
					break
				await process_frame
			await _frames(3)
			_check(trail.travel.paused, "target %d holds the rover at the start" % target)
			_check(trail.travel.event_deck == null, "target %d has events off" % target)
			if target == 3:
				_check(trail.camera_rig.mode == 2, "rover cabin uses the Cabin camera")
		if target == 6:
			var bench = current_scene
			var before: int = bench.get_node("%LogText").text.length()
			bench._on_next_event()
			bench._on_roll_event()
			bench._on_arrival_text()
			bench._on_route_choice()
			bench._on_field_quiz()
			bench._on_ending_depot()
			_check(bench.get_node("%LogText").text.length() > before, "HUD bench logs events")
			await _frames(5)   # let the HUD finish fitting its panels before the bench is freed
		# F10: back to the launcher
		root.get_node("DebugSession").back_to_launcher()
		await _frames(3)
		launcher = current_scene
		_check(launcher != null and launcher.scene_file_path == LAUNCHER, "F10 returns to the launcher")
		if launcher == null:
			break
		_check(launcher.get_node("%StartStop").get_item_metadata(launcher.get_node("%StartStop").selected) == stop_id,
			"launcher remembers the start stop")

	if _failures.is_empty():
		print("Debug launcher checks passed.")
	else:
		print("FAILED:\n  " + "\n  ".join(_failures))
	quit(0 if _failures.is_empty() else 1)


func _total(inventory, registry) -> int:
	var sum := 0
	for supply in registry.supplies:
		sum += inventory.get_amount(supply.id)
	return sum


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
		printerr("FAIL ", what)
