extends SceneTree
## QA gameplay matrix (logic level, headless is fine):
##   godot --headless --path . -s patches/qa_matrix.gd [-- quick]
## Prints one [MATRIX] line per check group and FAIL lines; exit 0 when everything passes.

var reg
var st
var region
var planet
var fails := PackedStringArray()
var counts := {}
var errors_before := 0


func _initialize() -> void:
	await process_frame
	reg = root.get_node("DataRegistry")
	st = root.get_node("GameState")
	region = reg.get_region(&"terra", &"polar_trail")
	planet = reg.get_planet(&"terra")
	var quick := "quick" in OS.get_cmdline_user_args()
	var seeds: Array = []
	for i in (8 if quick else 40):
		seeds.append(i * 7919 + 13)
	seeds.append_array([0, 1, 42, 1405, 2147483647, -5])

	_graph_checks(seeds)
	_determinism_checks()
	await _scene_runs(seeds.slice(0, 6 if quick else 16))
	await _quiz_exploit_check()
	await _save_load_check()
	await _end_expedition_and_new_report_check()
	await _incident_report_buttons_check()
	_zero_supplies_note()
	_finish()


# --- pure graph checks -------------------------------------------------------------------------

func _graph_checks(seeds: Array) -> void:
	for s in seeds:
		var m: TrailMap = region.make_trail_map(planet, s)
		_count("maps")
		var problems: PackedStringArray = m.validate()
		_check(problems.is_empty(), "map %d validates %s" % [s, problems])
		_check(m.landing_sites().size() >= 1, "map %d has landing sites" % s)
		for site in m.landing_sites():
			_count("sites")
			_check(_all_paths_reach_goal(m, site.id, {}), "map %d: every route from %s reaches the depot" % [s, site.id])
		for e in m.edges:
			_check(e.distance_km > 0, "map %d edge %s->%s has positive km" % [s, e.from_id, e.to_id])
			_check(m.get_landmark(e.from_id) != null and m.get_landmark(e.to_id) != null, "map %d edge endpoints exist" % s)


func _all_paths_reach_goal(m: TrailMap, id: StringName, path: Dictionary) -> bool:
	if m.is_goal(id):
		return true
	if path.has(id):
		return false  # cycle
	var out: Array = m.edges_from(id)
	if out.is_empty():
		return false  # dead end
	path[id] = true
	for e in out:
		if not _all_paths_reach_goal(m, e.to_id, path):
			return false
	path.erase(id)
	return true


func _map_signature(m: TrailMap) -> String:
	var parts := PackedStringArray()
	for l in m.landmarks:
		parts.append("%s|%s|%s|%s" % [l.id, l.display_name, l.map_position, l.icon])
	for e in m.edges:
		parts.append("%s>%s:%d" % [e.from_id, e.to_id, e.distance_km])
	return ";".join(parts)


func _determinism_checks() -> void:
	for s in [3, 99, 1405]:
		var a: String = _map_signature(region.make_trail_map(planet, s))
		randomize()
		randi()
		var b: String = _map_signature(region.make_trail_map(planet, s))
		_check(a == b, "map for seed %d is deterministic (independent of global RNG)" % s)
	var other: String = _map_signature(region.make_trail_map(planet, 4))
	_check(other != _map_signature(region.make_trail_map(planet, 5)), "different seeds give different maps")
	# events: does the run seed them? roll the deck twice from the same world seed
	var seqs := []
	for k in 2:
		st.new_run(reg.crew_roles[0], PackedStringArray(["A", "B", "C", "D", "E"]), &"spring", &"", region.make_trail_map(planet, 77), 77)
		randomize()
		var seq := PackedStringArray()
		for i in 400:
			var ev = region.event_deck.roll(&"", false)
			seq.append(ev.text.left(12) if ev else "-")
		seqs.append(",".join(seq))
	print("[MATRIX] events deterministic per world seed: %s" % (seqs[0] == seqs[1]))


# --- real scene runs -----------------------------------------------------------------------------

func _start_run(seed_value: int, site_index: int, role_index: int, season: StringName) -> Node:
	# same derivation the game uses (GameState.build_trail_map), so saves rebuild the same map
	var m: TrailMap = region.make_trail_map(planet, Seeds.derive(seed_value, "trail_map"))
	var sites: Array = m.landing_sites()
	var site = sites[site_index % sites.size()]
	st.planet_id = &"terra"
	st.region_id = &"polar_trail"
	st.new_run(reg.crew_roles[role_index % reg.crew_roles.size()], PackedStringArray(["Rowan", "Ada", "Tomas", "Ines", "Kit"]), season, site.id, m, seed_value)
	var scene: Node = load(region.scene_path).instantiate()
	scene.km_per_second = 100000.0
	scene.arrival_panel_delay = 0.0
	root.add_child(scene)
	return scene


func _wait_world(scene: Node) -> bool:
	for i in 3000:
		await process_frame
		var curtain: Node = scene.get_node_or_null("LoadingCurtain")
		if scene.terrain != null and scene.travel.trail_map != null and (curtain == null or not curtain.visible):
			return true
	return false


## Drives to the end. policy: "first", "last", "random". Returns [finished, reached_goal, frames].
func _drive(scene: Node, policy: String, max_frames := 4000) -> Array:
	var hud = scene.hud
	var done := [false, false]
	var cb := func(ok): done[0] = true; done[1] = ok
	root.get_node("EventBus").journey_finished.connect(cb)
	var frames := 0
	var min_supply := 999999
	while frames < max_frames and not done[0]:
		await process_frame
		frames += 1
		for s in reg.supplies:
			min_supply = mini(min_supply, st.inventory.get_amount(s.id))
		match hud.mode:
			&"route":
				var n: int = st.trail_map.edges_from(st.current_landmark_id).size()
				var pick := 0 if policy == "first" else (n - 1 if policy == "last" else randi() % n)
				hud._close_panel()
				hud.route_chosen.emit(pick)
			&"landmark":
				hud._close_panel()
				hud.landmark_closed.emit()
	root.get_node("EventBus").journey_finished.disconnect(cb)
	_check(min_supply >= 0, "supplies never negative (min %d)" % min_supply)
	return [done[0], done[1], frames]


func _scene_runs(seeds: Array) -> void:
	var seasons := [&"spring", &"summer", &"fall", &"winter"]
	var policies := ["first", "last", "random"]
	var i := 0
	for s in seeds:
		var m: TrailMap = region.make_trail_map(planet, s)
		for site_i in m.landing_sites().size():
			var scene := _start_run(s, site_i, i, seasons[i % 4])
			var ok: bool = await _wait_world(scene)
			_check(ok, "seed %d site %d: world builds" % [s, site_i])
			if ok:
				var pol: String = policies[i % 3]
				var r: Array = await _drive(scene, pol)
				_count("runs")
				_check(r[0] and r[1], "seed %d site %d role %d %s policy %s: run reaches the depot (%s)" % [s, site_i, i % 3, seasons[i % 4], pol, r])
				_check(st.trail_map.is_goal(st.visited.back()), "visited path ends at goal")
				for k in range(1, st.visited.size()):
					var linked: bool = st.trail_map.edges_from(st.visited[k - 1]).any(func(e): return e.to_id == st.visited[k])
					_check(linked, "visited step %s->%s follows a trail" % [st.visited[k - 1], st.visited[k]])
				if r[1]:
					_count("runs_ok")
			scene.queue_free()
			await process_frame
			i += 1


func _quiz_exploit_check() -> void:
	var scene := _start_run(1405, 0, 0, &"spring")
	await _wait_world(scene)
	var hud = scene.hud
	# Esc must not open the menu over a modal route/landmark panel
	if hud.mode == &"":
		hud.ask_route("Test", PackedStringArray(["a", "b"]))
	var mode_before = hud.mode
	var esc := InputEventAction.new()
	esc.action = &"pause_menu"
	esc.pressed = true
	hud._unhandled_input(esc)
	_check(hud.mode == mode_before, "Esc is ignored while a route/landmark panel is up (%s -> %s)" % [mode_before, hud.mode])
	hud._close_panel()
	var food_before: int = st.inventory.get_amount(&"food")
	var gains := []
	for round in 3:
		hud._open_pause()
		hud._start_quiz()
		for q in hud._quiz.size():
			var qq = hud._quiz[hud._quiz_index]
			var btns: Array = hud._panel_box.get_children().filter(func(c): return c is Button)
			btns[qq.answer_index].pressed.emit()
		await process_frame
		gains.append(st.inventory.get_amount(&"food") - food_before)
		food_before = st.inventory.get_amount(&"food")
		hud._close_pause()
	print("[MATRIX] perfect-quiz food gains over 3 retakes at one stop: %s" % [gains])
	_check(gains[1] == 0 and gains[2] == 0, "quiz reward can't be farmed by retaking it at the same stop (gains %s)" % [gains])
	scene.queue_free()
	await process_frame


func _save_load_check() -> void:
	var scene := _start_run(4242, 0, 1, &"winter")
	await _wait_world(scene)
	scene.km_per_second = 100000.0
	var hud = scene.hud
	# get to the first stop after the landing site
	for f in 600:
		await process_frame
		if st.visited.size() >= 2:
			break
		if hud.mode == &"route":
			hud._close_panel(); hud.route_chosen.emit(0)
	st.inventory.add(&"food", -7)
	var before: Dictionary = st.to_dict()
	var sig_before: String = _map_signature(st.trail_map)
	root.get_node("SaveSystem").save_game()
	st.new_run(reg.crew_roles[2], PackedStringArray(["X", "Y", "Z", "W", "V"]), &"summer", &"nowhere", region.make_trail_map(planet, 1), 1)
	var loaded: bool = root.get_node("SaveSystem").load_game()
	_check(loaded, "save loads")
	_check(JSON.stringify(st.to_dict()) == JSON.stringify(before), "loaded state equals saved state\n  %s\n  %s" % [before, st.to_dict()])
	_check(_map_signature(st.trail_map) == sig_before, "loaded run rebuilds the same trail map from its seed")
	var any_load_ui := false
	for path in ["res://ui/incident_report/incident_report.gd", "res://ui/hud/trail_hud.gd"]:
		if FileAccess.get_file_as_string(path).contains("load_game"):
			any_load_ui = true
	print("[MATRIX] a Load/Continue button exists in the UI: %s" % any_load_ui)
	scene.queue_free()
	await process_frame


func _end_expedition_and_new_report_check() -> void:
	var bus = root.get_node("EventBus")
	var conn_before := 0
	for s in bus.get_signal_list():
		conn_before += bus.get_signal_connection_list(s.name).size()
	# End the expedition from the pause menu
	var scene := _start_run(808, 0, 2, &"fall")
	await _wait_world(scene)
	var hud = scene.hud
	var ended := [null]
	var cb := func(ok): ended[0] = ok
	bus.journey_finished.connect(cb)
	if hud.mode == &"route":
		hud._close_panel(); hud.route_chosen.emit(0)
	await process_frame
	hud._open_pause()
	var end_btn = hud._panel_box.get_children().filter(func(c): return c is Button and c.text.begins_with("End"))[0]
	end_btn.pressed.emit()
	await process_frame
	bus.journey_finished.disconnect(cb)
	_check(ended[0] == false, "End the expedition finishes the journey (not reached)")
	_check(hud.mode == &"finish", "finish panel shows after ending (mode %s)" % hud.mode)
	_check(scene.travel.paused, "rover stops after ending")
	scene.queue_free()
	await process_frame

	# End during the arrival walk-out, then file a new report before the panel timer fires
	scene = _start_run(808, 0, 2, &"fall")
	scene.arrival_panel_delay = 1.0
	await _wait_world(scene)
	scene.arrival_panel_delay = 1.0
	hud = scene.hud
	for f in 600:
		await process_frame
		if st.visited.size() >= 2:
			break
		if hud.mode == &"route":
			hud._close_panel(); hud.route_chosen.emit(0)
	hud._open_pause()
	hud._panel_box.get_children().filter(func(c): return c is Button and c.text.begins_with("End"))[0].pressed.emit()
	await process_frame
	var orphans_before := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	hud._panel_box.get_children().filter(func(c): return c is Button and c.text.begins_with("File"))[0].pressed.emit()
	for f in 90:  # > 1 s at headless frame rate
		await process_frame
	await create_timer(1.3).timeout
	_check(current_scene != null and current_scene.scene_file_path.ends_with("incident_report.tscn"), "File a new report returns to the incident report")
	# this driver added the trail scene by hand (not as current_scene), so free it like a scene change would
	if is_instance_valid(scene):
		scene.free()
	await process_frame
	var conn_after := 0
	for s in bus.get_signal_list():
		conn_after += bus.get_signal_connection_list(s.name).size()
	_check(conn_after == conn_before, "no EventBus connections leak across runs (%d -> %d)" % [conn_before, conn_after])
	print("[MATRIX] orphan nodes before/after new report: %d / %d" % [orphans_before, Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])


func _incident_report_buttons_check() -> void:
	# current scene is the incident report from the previous check
	var ir = current_scene
	if ir == null or not ir.has_method("crew_names"):
		change_scene_to_file("res://ui/incident_report/incident_report.tscn")
		for f in 10:
			await process_frame
		ir = current_scene
	var map = ir._map
	_check(map.stage == 0, "report opens at the system stage")
	map.back()
	_check(map.stage == 0, "BACK at system stage is a no-op")
	for target in [1, 2, 3]:
		map.refine()
		for f in 200:
			await process_frame
			if map.stage == target:
				break
		_check(map.stage == target, "REFINE reaches stage %d" % target)
	var seed1: int = map.map_seed
	root.get_node("WorldSeed").reroll()
	_check(map.map_seed != seed1, "RESCAN picks a new seed")
	_check(map.trail_map.validate().is_empty() and map.trail_map.landing_sites().size() >= 1, "RESCAN map is valid")
	for target in [2, 1, 0]:
		map.back()
		await process_frame
		_check(map.stage == target, "BACK reaches stage %d" % target)
	# submit is disabled until a site is chosen
	_check(ir._submit.disabled, "SUBMIT disabled with no site")
	# second full run from the report: pick a site and submit
	for target in [1, 2, 3]:
		map.refine()
		for f in 200:
			await process_frame
			if map.stage == target:
				break
	var site = map.trail_map.landing_sites()[0]
	map.selected_site = site
	map.site_selected.emit(site)
	await process_frame
	_check(not ir._submit.disabled, "SUBMIT enabled after a site")
	ir._on_submit()
	for f in 600:
		await process_frame
		if current_scene and current_scene.has_method("_next_leg"):
			break
	var trail = current_scene
	_check(trail != null and trail.has_method("_next_leg"), "second run loads the trail")
	if trail and trail.has_method("_next_leg"):
		trail.km_per_second = 100000.0
		trail.arrival_panel_delay = 0.0
		await _wait_world(trail)
		trail.travel.km_per_second = 100000.0
		_check(st.visited[0] == site.id and st.inventory.get_amount(&"food") > 0, "state reset for the second run (visited %s)" % [st.visited])
		var r: Array = await _drive(trail, "random")
		_check(r[0] and r[1], "second run reaches the depot")


func _zero_supplies_note() -> void:
	var consumes := FileAccess.get_file_as_string("res://systems/travel/rover_travel.gd").contains("remove(")
	print("[MATRIX] supplies are consumed while driving: %s; a run can fail from empty supplies: %s" % [consumes, false])


# --- helpers --------------------------------------------------------------------------------------

func _count(key: String) -> void:
	counts[key] = counts.get(key, 0) + 1


func _check(ok: bool, what: String) -> void:
	_count("checks")
	if not ok:
		fails.append(what)
		printerr("FAIL: " + what)


func _finish() -> void:
	print("[MATRIX] counts %s" % [counts])
	print("[MATRIX] %d failure(s)" % fails.size())
	quit(0 if fails.is_empty() else 1)
