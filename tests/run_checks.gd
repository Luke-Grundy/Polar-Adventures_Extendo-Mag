extends SceneTree
## Headless checks for data and the trail loop. Run from the project folder:
##   godot --headless -s tests/run_checks.gd
## Exit code 0 = all good.

var _failures := PackedStringArray()


func _initialize() -> void:
	await process_frame
	var registry = root.get_node("DataRegistry")
	var state = root.get_node("GameState")

	_check(registry.supplies.size() == 5, "5 supply types")
	_check(registry.crew_roles.size() == 3, "3 crew roles")
	var region: RegionInfo = registry.get_region(&"terra", &"polar_trail")
	_check(region != null, "polar_trail region registered on terra")
	if region == null:
		return _finish()

	var problems: PackedStringArray = region.trail_map.validate()
	_check(problems.is_empty(), "trail map valid " + str(problems))
	for landmark in region.trail_map.landmarks:
		if landmark.kind != Landmark.Kind.LANDING_SITE:
			_check(landmark.description != "", "description for " + landmark.display_name)
	for q in region.question_bank.questions:
		_check(q.choices.size() == 4 and q.answer_index >= 0 and q.answer_index < 4, "quiz answer valid: " + q.prompt.left(30))
	_check(region.question_bank.reward_for(3, 3) == {"food": 30, "water": 15, "equipment": 1}, "quiz reward matches assignment")
	_check(region.event_deck.events.size() == 9, "9 travel events")

	# Every landing site must reach the depot by always taking the first trail.
	for site in region.trail_map.landing_sites():
		var here: StringName = site.id
		var steps := 0
		while not region.trail_map.is_goal(here) and steps < 20:
			here = region.trail_map.edges_from(here)[0].to_id
			steps += 1
		_check(region.trail_map.is_goal(here), site.display_name + " reaches the depot")

	# Drive the real scene end to end with the rover sped up.
	state.new_run(registry.crew_roles[0], PackedStringArray(["A", "B", "C", "D", "E"]), &"spring", &"mountain_pass")
	var scene: Node = load(region.scene_path).instantiate()
	root.add_child(scene)
	await process_frame
	scene.travel.km_per_second = 100000.0
	var hud = scene.hud  # untyped: classes that use autoloads can't be typed in -s scripts
	var finished := [false]
	root.get_node("EventBus").journey_finished.connect(func(ok): finished[0] = ok)
	for i in 120:
		await process_frame
		if finished[0]:
			break
		match hud.mode:
			&"route":
				hud._close_panel()
				hud.route_chosen.emit(0)
			&"landmark":
				hud._close_panel()
				hud.landmark_closed.emit()
	_check(finished[0], "Mountain Pass run reaches the depot")
	_check(state.visited == [&"mountain_pass", &"ice_shelf_edge", &"cliff_face", &"north_pole_fuel_depot"], "visited path recorded " + str(state.visited))
	_finish()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
		printerr("FAIL: " + what)


func _finish() -> void:
	if _failures.is_empty():
		print("All checks passed.")
		quit(0)
	else:
		printerr("%d check(s) failed." % _failures.size())
		quit(1)
