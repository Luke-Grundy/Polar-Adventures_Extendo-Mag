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
	_check(region.event_deck.events.size() >= 9, "at least 9 travel events")

	# Solar system: one landable Earth-like planet, every other planet a distinct look.
	_check(registry.planets.size() == 5, "5 planets in the system")
	var looks := {}
	var landable := 0
	for p in registry.planets:
		looks[p.look] = true
		if p.is_landable():
			landable += 1
			_check(p.look == PlanetInfo.Look.EARTH_LIKE and p.terrain_seed != 0, "landable planet is Earth-like with a terrain seed")
	_check(looks.size() == 5, "each planet has its own look")
	_check(landable == 1, "exactly one landable planet (the beacon)")
	var image_rect := Rect2(0, 0, PolarTerrain.IMAGE_SIZE, PolarTerrain.IMAGE_SIZE)
	_check(image_rect.encloses(PolarTerrain.region_rect(region)), "trail region fits on the polar map")
	_check(GridRef.label(Vector2(236, 366)) == "F10", "grid refs: Frozen Sea is F10")

	# Systems codex: every page in data/codex/ draws, and the screen lists each one.
	var codex: Control = load("res://ui/main_menu/codex/codex_screen.tscn").instantiate()
	root.add_child(codex)
	await process_frame
	_check(codex.pages.size() >= 10, "codex has its system pages (%d)" % codex.pages.size())
	# A page that fails to parse is skipped silently by the screen, so count the files too.
	var page_files := Array(ResourceLoader.list_directory("res://data/codex")).filter(func(f): return f.ends_with(".tres"))
	_check(codex.pages.size() == page_files.size(), "codex loads every page file (%d of %d)" % [codex.pages.size(), page_files.size()])
	for page in codex.pages:
		var page_problems: PackedStringArray = page.validate()
		_check(page_problems.is_empty(), "codex page %s draws: %s" % [page.id, page_problems])
		codex.show_page(page.id)
		_check(codex.current == page and codex._blocks.get_child_count() == page.blocks.size(), "codex shows every block of " + String(page.id))
	var closed := [false]
	codex.closed.connect(func(): closed[0] = true)
	codex.close()
	_check(closed[0], "codex BACK emits closed")
	codex.queue_free()

	# Every landing site must reach the depot by always taking the first trail.
	for site in region.trail_map.landing_sites():
		var here: StringName = site.id
		var steps := 0
		while not region.trail_map.is_goal(here) and steps < 20:
			here = region.trail_map.edges_from(here)[0].to_id
			steps += 1
		_check(region.trail_map.is_goal(here), site.display_name + " reaches the depot")

	# Generated maps: valid for many seeds, with crash sites, POIs and a single goal on the grid.
	var planet: PlanetInfo = registry.get_planet(&"terra")
	for seed_value in [1, 2, 3, 42, 1405, 99999, 123456, 7777777]:
		var generated: TrailMap = region.make_trail_map(planet, seed_value)
		var gp: PackedStringArray = generated.validate()
		_check(gp.is_empty(), "generated map %d valid %s" % [seed_value, gp])
		_check(generated.landing_sites().size() >= 3, "generated map %d has crash sites" % seed_value)
		_check(generated.landmarks.size() >= 9, "generated map %d has points of interest" % seed_value)
		var cells := {}
		for landmark in generated.landmarks:
			var c := GridRef.cell_of(landmark.map_position)
			_check(not cells.has(c), "one place per grid cell (%d, %s)" % [seed_value, c])
			cells[c] = true
			_check(landmark.icon != &"", "icon for " + landmark.display_name)
	# Narrative: arrival text on generated maps fills every token and names the real trails.
	var copy: NarrativeText = NarrativeFill.copy()
	_check(copy != null and copy.route_many != "" and copy.incident_line != "", "narrative copy loads")
	for template in region.landmark_templates:
		if template.kind == Landmark.Kind.LANDMARK:
			for specialty in ["wildlife", "fossils", "repairs"]:
				_check(template.role_notes.has(specialty), "%s has a %s note" % [template.id, specialty])
	var names := PackedStringArray(["Lead", "B", "C", "D", "E"])
	for seed_value in [1, 42, 1405]:
		var narrated: TrailMap = region.make_trail_map(planet, seed_value)
		for landmark in narrated.landmarks:
			if landmark.kind == Landmark.Kind.LANDING_SITE:
				continue
			for role in registry.crew_roles:
				var text: String = NarrativeFill.arrival_text(landmark, narrated, names, role)
				_check(not text.contains("{") and not text.contains("}"), "tokens filled at %s: %s" % [landmark.id, text.left(60)])
			for edge in narrated.edges_from(landmark.id):
				var target_name: String = narrated.get_landmark(edge.to_id).display_name
				_check(NarrativeFill.arrival_text(landmark, narrated, names, null).contains(target_name),
					"arrival at %s names trail to %s" % [landmark.id, target_name])

	var again: TrailMap = region.make_trail_map(planet, 42)
	var first: TrailMap = region.make_trail_map(planet, 42)
	_check(again.landmarks.size() == first.landmarks.size() and again.edges.size() == first.edges.size() \
		and again.landmarks[3].map_position == first.landmarks[3].map_position, "same seed, same map")

	# Route pathing (#32): every trail has a planned road that starts and ends at its stops,
	# stays off open water, bends with the ground, and gives the trail its km.
	var sampler := PolarTerrain.region_sampler(planet, region)
	for seed_value in [1, 42, 1405, 2026]:
		var routed: TrailMap = region.make_trail_map(planet, seed_value)
		var bent := 0
		for edge in routed.edges:
			var a := routed.get_landmark(edge.from_id).map_position
			var b := routed.get_landmark(edge.to_id).map_position
			var label := "seed %d trail %s -> %s" % [seed_value, edge.from_id, edge.to_id]
			_check(edge.path.size() >= 2 and edge.path[0] == a and edge.path[edge.path.size() - 1] == b,
				label + " has a path from stop to stop")
			var length := RoutePlanner.path_length(edge.path)
			_check(absi(edge.distance_km - int(round(length * TrailGenerator.KM_PER_PX / 10.0) * 10)) <= 10,
				label + " km measured along the path")
			var wet := 0
			for p in RoutePlanner.resample(edge.path, 2.0):
				var biome := int(sampler.call(p).y)
				if Biomes.is_water(biome) and biome != Biomes.SEA_ICE and p.distance_to(a) > 8.0 and p.distance_to(b) > 8.0:
					wet += 1
			_check(wet == 0, label + " stays off open water (%d wet samples)" % wet)
			if length > a.distance_to(b) * 1.02:
				bent += 1
		_check(bent > 0, "seed %d: some trails bend around the ground" % seed_value)
	var path_a: TrailMap = region.make_trail_map(planet, 42)
	var path_b: TrailMap = region.make_trail_map(planet, 42)
	var same_paths := path_a.edges.size() == path_b.edges.size()
	for i in mini(path_a.edges.size(), path_b.edges.size()):
		same_paths = same_paths and path_a.edges[i].path == path_b.edges[i].path
	_check(same_paths, "same seed, same trail paths")
	var straight := TrailMap.new()
	straight.landmarks = region.trail_map.landmarks
	var plain := TrailEdge.new()
	plain.from_id = straight.landmarks[0].id
	plain.to_id = straight.landmarks[1].id
	_check(straight.path_of(plain).size() == 2 and straight.point_along(plain, 0.5) == \
		straight.landmarks[0].map_position.lerp(straight.landmarks[1].map_position, 0.5),
		"hand-made trails without a path drive straight")

	# Universal world seed: every stream is derived from one number, deterministically.
	_check(Seeds.derive(7, "trail_map") == Seeds.derive(7, "trail_map"), "derive is stable")
	_check(Seeds.derive(7, "trail_map") != Seeds.derive(8, "trail_map"), "different world seeds, different streams")
	_check(Seeds.derive(7, "trail_map") != Seeds.derive(7, "events"), "streams are independent")
	_check(Seeds.parse("1405") == 1405 and Seeds.parse("Aurora") == Seeds.parse("aurora"), "typed seeds parse")
	var seen := {}
	for w in 2000:
		seen[Seeds.derive(w, "trail_map")] = true
	_check(seen.size() == 2000, "2000 world seeds give 2000 different map seeds")
	var picks := []
	for attempt in 2:
		var events_rng := Seeds.rng(99, "events")
		var quiz_rng := Seeds.rng(99, "quiz")
		var log := []
		for km in 400:
			var ev = region.event_deck.roll(&"tundra", false, events_rng)
			log.append(ev.text if ev else "")
		for q in region.question_bank.pick(3, quiz_rng):
			log.append(q.prompt if "prompt" in q else str(q))
		picks.append(log)
	_check(picks[0] == picks[1], "same world seed, same events and quiz")

	# Rover cargo: every role's starting supplies fit, bays fill in order, the roof rack overflows,
	# totals and bays stay in step, and the bidding hooks answer sensibly.
	var rover: RoverSpec = registry.get_rover(&"expedition_8x8")
	_check(rover != null and rover.bays.size() >= 6, "expedition rover with its cabin bays")
	for role in registry.crew_roles:
		var c := RoverCargo.new(rover, registry.supplies)
		c.apply_effects(role.starting_supplies)
		var ok := true
		for id in role.starting_supplies:
			ok = ok and c.get_amount(StringName(id)) == int(role.starting_supplies[id])
		_check(ok and c.bay_contents(&"roof_rack").is_empty(), "%s's supplies fit their own bays" % role.display_name)
	var cargo := RoverCargo.new(rover, registry.supplies)
	cargo.add(&"fuel", 30)
	_check(cargo.bay_contents(&"fuel_left").get(&"fuel", 0) == 20 and cargo.bay_contents(&"fuel_right").get(&"fuel", 0) == 10, "fuel fills port tank first")
	cargo.add(&"food", 250)
	_check(cargo.bay_contents(&"galley").get(&"food", 0) == 224 and cargo.bay_contents(&"roof_rack").get(&"food", 0) == 26, "food past the galley goes on the roof rack")
	cargo.remove(&"food", 30)
	_check(cargo.bay_contents(&"roof_rack").is_empty() and cargo.bay_contents(&"galley").get(&"food", 0) == 220, "food comes off the roof rack first")
	var space_before := cargo.space_for(&"equipment")
	_check(space_before == 13 + 15, "equipment room = equipment bay + roof rack (%d)" % space_before)
	_check(not cargo.fits({"equipment": 30}) and cargo.lot_overflow({"equipment": 30}) == {&"equipment": 2}, "lot_overflow predicts what won't fit")
	_check(cargo.get_amount(&"equipment") == 0, "lot_overflow doesn't change the cargo")
	var left := cargo.stow_lot({"equipment": 30})
	_check(left == {&"equipment": 2} and cargo.get_amount(&"equipment") == 28, "stow_lot loads what fits and returns the rest")
	var saved := cargo.to_dict()
	var reloaded := RoverCargo.new(rover, registry.supplies)
	reloaded.from_dict(saved)
	_check(reloaded.to_dict() == saved and reloaded.bay_contents(&"roof_rack") == cargo.bay_contents(&"roof_rack"), "save round trip keeps totals and bays")
	_check(is_equal_approx(cargo.value_of({"fuel": 2}), 80.0), "value_of uses SupplyType.price")
	var wear_a := RoverCondition.roll(rover, 1405)
	var wear_b := RoverCondition.roll(rover, 1405)
	var wear_c := RoverCondition.roll(rover, 7)
	_check(wear_a.wheels == wear_b.wheels and wear_a.call_sign == wear_b.call_sign and wear_a.wheels.size() == 8, "same seed, same rover wear")
	_check(wear_a.wheels != wear_c.wheels, "different seed, different rover wear")
	# Wear in travel (#38): wheels wear per km, worn wheels slow the rover and raise breakdown odds.
	var start_avg := wear_a.average_wheel()
	wear_a.wear(500.0, rover)
	wear_b.wear(500.0, rover)
	_check(wear_a.wheels == wear_b.wheels and wear_a.average_wheel() < start_avg, "driving wears the wheels the same way for the same seed")
	_check(wear_a.speed_factor(rover) < 1.0 and wear_a.speed_factor(rover) >= rover.worn_out_speed, "worn wheels slow the rover")
	var breakdown := TravelEvent.new()
	breakdown.wear_weight = 4.0
	_check(breakdown.weight_for(0.5) > breakdown.weight_for(1.0), "worn wheels make breakdowns likelier")
	var engineer: CrewRole = null
	for role in registry.crew_roles:
		if role.field_repair > 0.0:
			engineer = role
	_check(engineer != null and engineer.specialty == &"repairs", "the engineer can repair in the field")
	state.new_run(engineer, PackedStringArray(["A", "B", "C", "D", "E"]), &"spring", &"mountain_pass", region.trail_map, 1405)
	var worn: RoverCondition = state.rover_condition()
	for i in worn.wheels.size():
		worn.wheels[i] = 0.3
	var equipment_before: int = state.inventory.get_amount(&"equipment")
	var drive = load("res://systems/travel/rover_travel.gd").new()
	var repairs := [0]
	drive.repaired.connect(func(_t, _w): repairs[0] += 1)
	var leg := TrailEdge.new()
	leg.distance_km = 20
	drive.start_edge(leg)
	drive.km_done = 20.0
	drive._roll_events()
	_check(repairs[0] > 0 and state.inventory.get_amount(&"equipment") < equipment_before and worn.average_wheel() > 0.3, "the engineer patches worn wheels with equipment")
	var save: Dictionary = state.to_dict()
	var wheels_before: PackedFloat32Array = worn.wheels
	state.from_dict(save)
	_check(state.rover_condition().wheels == wheels_before, "save keeps the rover's wheel wear")
	drive.free()

	# Field journal (#37): role-only events roll only for their role; finds and arrival notes log.
	var only_fossils := EventDeck.new()
	only_fossils.chance_per_km = 1.0
	var dig := TravelEvent.new()
	dig.text = "dig"
	dig.roles = [&"fossils"]
	dig.find = &"fossils"
	only_fossils.events = [dig]
	_check(only_fossils.roll(&"", false, Seeds.rng(1, "events"), 1.0, &"wildlife") == null, "role events skip other roles")
	_check(only_fossils.roll(&"", false, Seeds.rng(1, "events"), 1.0, &"fossils") == dig, "role events roll for their role")
	var deck_kinds := {}
	for event in region.event_deck.events:
		if event.find != &"":
			deck_kinds[event.find] = true
	_check(deck_kinds.has(&"wildlife") and deck_kinds.has(&"fossils") and deck_kinds.has(&"repairs"), "every specialty has journal events in the deck")
	_check(state.journal.count(&"repairs") > 0, "field repairs are logged in the journal")
	var book := FieldJournal.new()
	book.add(&"wildlife", "Valley", "fox")
	book.add(&"wildlife", "Ravine", "owl")
	book.add(&"fossils", "Ravine", "shell")
	var copy_book := FieldJournal.new()
	copy_book.from_array(book.to_array())
	_check(copy_book.entries == book.entries, "journal save round trip")
	# Seasons (#36): each season has light data, and shifts event odds.
	for season_id in [&"spring", &"summer", &"fall", &"winter"]:
		_check(registry.get_season(season_id) != null, "season data for " + season_id)
	var winter: SeasonInfo = registry.get_season(&"winter")
	var summer: SeasonInfo = registry.get_season(&"summer")
	_check(winter.event_chance_scale > summer.event_chance_scale and winter.sun_energy < summer.sun_energy, "winter is darker and rougher than summer")
	var aurora: TravelEvent = null
	for event in region.event_deck.events:
		if event.text.contains("northern lights"):
			aurora = event
	_check(aurora != null and aurora.weight_for(1.0, &"summer") == 0.0 and aurora.weight_for(1.0, &"winter") > aurora.weight, "no aurora under the midnight sun, more in polar night")
	var aurora_deck := EventDeck.new()
	aurora_deck.chance_per_km = 1.0
	aurora_deck.events = [aurora]
	_check(aurora_deck.roll(&"", false, Seeds.rng(1, "events"), 1.0, &"", summer) == null, "a season weight of 0 keeps the event out of the pool")
	var summary := NarrativeFill.journal_summary(book, {"leader": "Rowan"})
	_check(summary.contains("2 wildlife sightings") and summary.contains("1 fossil find") and not summary.contains("{"), "journal summary: " + summary)
	var diag = load("res://ui/rover_diagnostics/rover_diagnostics.tscn").instantiate()
	root.add_child(diag)
	await process_frame
	_check(diag.get_node("Hologram/Blueprint/Bays").get_child_count() == rover.bays.size(), "a blueprint slot for every bay")
	diag.queue_free()

	# Drive the real scene end to end with the rover sped up (classic hand-made map).
	state.new_run(registry.crew_roles[0], PackedStringArray(["A", "B", "C", "D", "E"]), &"spring", &"mountain_pass", region.trail_map)
	var scene: Node = load(region.scene_path).instantiate()
	scene.km_per_second = 100000.0
	scene.arrival_panel_delay = 0.0
	root.add_child(scene)
	await process_frame
	await _wait_for_world(scene)
	scene.travel.km_per_second = 100000.0
	scene.arrival_panel_delay = 0.0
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
	scene.queue_free()
	await process_frame

	# And a generated map, from its first crash site.
	var gen_map: TrailMap = region.make_trail_map(planet, Seeds.derive(1405, "trail_map"))
	state.new_run(registry.crew_roles[1], PackedStringArray(["A", "B", "C", "D", "E"]), &"winter", gen_map.landing_sites()[0].id, gen_map, 1405)
	scene = load(region.scene_path).instantiate()
	scene.km_per_second = 100000.0
	scene.arrival_panel_delay = 0.0
	root.add_child(scene)
	await process_frame
	await _wait_for_world(scene)
	scene.travel.km_per_second = 100000.0
	scene.arrival_panel_delay = 0.0
	hud = scene.hud
	finished[0] = false
	for i in 200:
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
	_check(finished[0], "generated map run reaches the depot " + str(state.visited))
	_check(is_equal_approx(scene.view.sun.light_energy, registry.get_season(&"winter").sun_energy), "the winter run is lit by the winter season")
	_check(state.journal.count(state.crew_role.specialty) > 0, "the leader's specialty logs finds during the run (%d entries)" % state.journal.entries.size())
	_check(state.inventory is RoverCargo, "the run's inventory is the rover's cargo")
	hud._close_panel()
	hud.open_diagnostics()
	await process_frame
	_check(hud._diagnostics != null and hud._diagnostics.spec == state.rover_spec(), "diagnostics open from the HUD on the run's rover")
	hud._diagnostics.close()
	await process_frame
	_check(hud._diagnostics == null, "diagnostics close")

	# HUD popups live in the band under the 640x360 world view, so the cabin at stops stays clear
	var band_bottom := 480.0
	hud.ask_route("Ice Shelf Edge", PackedStringArray(["Pressure Ridge (40 km)", "Walrus Herd (55 km)", "Frozen Lake (70 km)"]))
	await process_frame
	await process_frame
	var panel: Control = hud._panel
	_check(is_equal_approx(panel.get_global_rect().end.y, band_bottom) and hud.panel_rise() == 0.0,
		"route choice sits in the HUD band, off the world view (rise %d px)" % hud.panel_rise())
	hud._close_panel()
	var worst := 0.0
	for template in region.landmark_templates:
		hud.show_landmark("%s (grid C4)" % template.display_name, template.description, false)
		await process_frame
		await process_frame
		worst = maxf(worst, hud.panel_rise())
		_check(is_equal_approx(panel.get_global_rect().end.y, band_bottom), "landmark panel is docked to the bottom (%s)" % template.display_name)
		_check(hud._body.max_lines_visible == -1, "landmark text fits without cutting lines (%s): shorten it or raise panel_max_rise" % template.display_name)
		hud._close_panel()
	_check(worst <= hud.panel_max_rise, "landmark panels rise at most %d px over the world view (worst %d)" % [hud.panel_max_rise, worst])
	print("  longest landmark panel rises %d px over the world view" % worst)
	await _check_regions(registry, state, hud)
	await _check_main_menu()
	# Celestial Body data (Planets team): types, generation limits, seeds, binaries, scaling,
	# save/load, and the bridge giving the wall screen SolarSystemGen's exact planets.
	for problem in CelestialCheck.run():
		_check(false, "celestial: " + problem)
	# 3D celestial renderer (Planets team, #165): shared tree, data untouched, pixel-exact
	# billboards, layouts, scale modes, handlers, static vs simulation, orbit path cache.
	for problem in CelestialRenderCheck.run(root):
		_check(false, "celestial 3D: " + problem)
	_finish()


## Every region on the landable planet: own area on the polar map, a generated map whose goal
## every landing site reaches, the wall screen can pick it, and a full 3D run in the second
## region (backlog #9: list a planet's regions and enter one).
func _check_regions(registry, state, hud) -> void:
	var planet: PlanetInfo = registry.get_planet(&"terra")
	_check(planet.regions.size() >= 2, "terra has at least two regions (%d)" % planet.regions.size())
	var view := planet.regions[0].lon
	var outlines := []
	for r in planet.regions:
		_check(r.short_name != "" and r.scene_path != "" and ResourceLoader.exists(r.scene_path), "region %s has a name and a scene" % r.id)
		var outline := PolarTerrain.region_outline(r, view)
		for p in outline:
			_check(p.distance_to(Vector2.ONE * PolarTerrain.IMAGE_SIZE * 0.5) <= PolarTerrain.IMAGE_SIZE * 0.5 * 1.42, "region %s is on the polar map" % r.id)
		for other in outlines:
			_check(Geometry2D.intersect_polygons(outline, other).is_empty(), "region %s does not overlap another region" % r.id)
		outlines.append(outline)
		var maps := {}
		for seed_value in [1405, 7, 99]:
			var m: TrailMap = r.make_trail_map(planet, Seeds.derive(seed_value, "trail_map"))
			_check(m.validate().is_empty(), "region %s seed %d: map valid %s" % [r.id, seed_value, m.validate()])
			var goal := m.goal()
			_check(goal != null and goal.map_position == r.goal_position, "region %s seed %d: goal at goal_position" % [r.id, seed_value])
			_check(m.landing_sites().size() >= 3, "region %s seed %d: at least 3 crash sites" % [r.id, seed_value])
			maps[seed_value] = m
		var again: TrailMap = r.make_trail_map(planet, Seeds.derive(1405, "trail_map"))
		_check(again.landmarks.map(func(l): return l.map_position) == maps[1405].landmarks.map(func(l): return l.map_position),
			"region %s: same seed, same map" % r.id)
		for template in r.landmark_templates:
			hud.show_landmark("%s (grid C4)" % template.display_name, template.description, template.kind == Landmark.Kind.GOAL)
			await process_frame
			await process_frame
			_check(hud._body.max_lines_visible == -1 and hud.panel_rise() <= hud.panel_max_rise, "landmark text fits (%s, %s)" % [r.id, template.display_name])
			hud._close_panel()

	# The wall screen lists the regions and switching rebuilds the survey for that region.
	var second: RegionInfo = planet.regions[1]
	var map_screen = load("res://ui/incident_report/map_screen.tscn").instantiate()
	root.add_child(map_screen)
	await process_frame
	var first_map: TrailMap = map_screen.trail_map
	map_screen._show_stage(3)   # MapScreen.Stage.REGION (MapScreen uses autoloads: untyped here)
	var centre := Vector2.ZERO
	for p in map_screen._region_outline_on_screen(second):
		centre += p / 4.0
	_check(map_screen._region_at(centre) == second, "REGION stage: clicking inside the second region finds it")
	map_screen._click(centre)
	_check(map_screen.region == second and map_screen.trail_map != first_map, "REGION stage: clicking a region picks it and rebuilds its survey")
	_check(map_screen.trail_map.goal().display_name == second.make_trail_map(planet, map_screen.map_seed).goal().display_name, "picked region's survey uses its own templates")
	map_screen.queue_free()
	await process_frame

	# Play the second region end to end in the real 3D scene.
	var gen_map: TrailMap = second.make_trail_map(planet, Seeds.derive(1405, "trail_map"))
	state.planet_id = planet.id
	state.region_id = second.id
	state.new_run(registry.crew_roles[2], PackedStringArray(["A", "B", "C", "D", "E"]), &"summer", gen_map.landing_sites()[0].id, gen_map, 1405)
	var scene: Node = load(second.scene_path).instantiate()
	scene.km_per_second = 100000.0
	scene.arrival_panel_delay = 0.0
	root.add_child(scene)
	await process_frame
	await _wait_for_world(scene)
	_check(scene.region == second, "3D trail world loads the picked region")
	scene.travel.km_per_second = 100000.0
	scene.arrival_panel_delay = 0.0
	var run_hud = scene.hud
	var finished := [false]
	root.get_node("EventBus").journey_finished.connect(func(ok): finished[0] = ok, CONNECT_ONE_SHOT)
	for i in 200:
		await process_frame
		if finished[0]:
			break
		match run_hud.mode:
			&"route":
				run_hud._close_panel()
				run_hud.route_chosen.emit(0)
			&"landmark":
				run_hud._close_panel()
				run_hud.landmark_closed.emit()
	_check(finished[0], "%s run reaches %s %s" % [second.id, gen_map.goal().display_name, state.visited])
	_check(state.visited.back() == gen_map.goal().id, "%s run ends at its goal" % second.id)
	scene.queue_free()
	state.region_id = planet.regions[0].id
	await process_frame


## Main menu, Settings autoload and pause menu (ui/main_menu/, core/settings.gd).
func _check_main_menu() -> void:
	var settings = root.get_node_or_null("Settings")
	_check(settings != null, "Settings autoload registered")
	if settings == null:
		return
	# work on a copy: the player's real settings file is put back at the end
	var saved := {}
	for key in settings.SETTINGS:
		saved[key] = settings.get_value(key)
	settings.set_value(&"text_speed", 60)
	settings.load_settings()
	_check(settings.get_value(&"text_speed") == 60, "settings save and load back (text speed)")
	settings.set_value(&"window_scale", 3)
	settings.load_settings()
	_check(settings.get_value(&"window_scale") == 2, "window size starts at 1280x960 every launch")
	settings.set_value(&"seed_mode", 1)
	settings.set_value(&"locked_seed", "aurora")
	settings.prepare_run_seed()
	_check(root.get_node("WorldSeed").label() == "aurora", "locked seed: PLAY builds the locked world")
	settings.set_value(&"seed_mode", 0)
	settings.prepare_run_seed()
	_check(root.get_node("WorldSeed").label() != "aurora", "random seed: PLAY rolls a new world")

	var menu: Control = load("res://ui/main_menu/main_menu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	for button_name in ["PlayButton", "SettingsButton", "DebugButton", "SystemsButton", "QuitButton"]:
		_check(menu.get_node_or_null("%" + button_name) != null, "main menu has " + button_name)
	_check(not menu.get_node("%SettingsButton").disabled, "main menu Settings button is live")
	var screen: Control = menu.open_screen_scene(menu.settings_scene)
	await process_frame
	_check(screen != null and screen.get_parent() == menu.get_node("%ScreenHolder"), "Settings opens over the menu")
	screen.get_node("%TextSpeed").select(2)
	screen.get_node("%TextSpeed").item_selected.emit(2)
	_check(settings.get_value(&"text_speed") == settings.TEXT_SPEEDS.values()[2], "settings screen writes to Settings")
	# seed driven is the first item of the one Sun flare / Stars list (Luke, Dec 17)
	var flare_list: OptionButton = screen.get_node("%SunFlare")
	flare_list.select(3)
	flare_list.item_selected.emit(3)
	_check(settings.get_value(&"sun_flare_mode") == 1 and settings.get_value(&"sun_flare_shape") == 2,
		"picking a flare shape from the list sets pick mode + that shape")
	flare_list.select(0)
	flare_list.item_selected.emit(0)
	_check(settings.get_value(&"sun_flare_mode") == 0, "Seed driven item puts the flare back on the seed")
	_check(screen.get_node("%StarSky").get_item_text(0) == "Seed driven", "Stars list starts with Seed driven")
	screen.back_requested.emit()
	await process_frame
	_check(menu.open_screen == null and menu.get_node("%Buttons").visible, "Settings BACK returns to the menu")
	menu.queue_free()

	# the incident report's right panel: REPORT and a docked SETTINGS tab (Luke, Dec 17)
	var report: Control = load("res://ui/incident_report/incident_report.tscn").instantiate()
	root.add_child(report)
	await process_frame
	var form_tabs: TabContainer = report.get_node_or_null("%FormTabs")
	var settings_tab: Control = report.get_node_or_null("%FormTabs/SettingsTab")
	_check(form_tabs != null and settings_tab != null and settings_tab.docked,
		"incident report panel has a docked SETTINGS tab")
	if settings_tab:
		_check(not settings_tab.get_node("Shade").visible and not settings_tab.get_node("PreviewPanel").visible,
			"docked settings drop the shade and preview (the wall screen is the preview)")
		# a map line that arrives while SETTINGS is open is the one shown after leaving it
		form_tabs.current_tab = 1
		report.get_node("%MapScreen").status.emit("test line")
		form_tabs.current_tab = 0
		_check(report.get_node("%Prompt").text == "> test line", "leaving SETTINGS shows the newest map line")
	# full-screen wall screen; F (set_report_view) pops both tabs out and shrinks it into the room
	var map_node = report.get_node("%MapScreen")   # untyped: MapScreen mentions autoloads
	_check(map_node.screen_size == Vector2(640, 480) and not report.is_report_view(),
		"incident report starts with the wall screen full screen (rendered 640x480)")
	report.set_report_view(true, false)
	_check(map_node.screen_size == Vector2(400, 300) and report.get_node("%ScreenViewport").size == Vector2i(400, 300),
		"report view puts the 400x300 screen back in the room")
	report.set_tabs(false, true)
	_check(not report.is_report_view() and map_node.screen_size == Vector2(640, 480),
		"tucking a tab in the report view goes back to full screen")
	report.queue_free()
	await process_frame

	var pause: CanvasLayer = load("res://ui/main_menu/pause/pause_menu.tscn").instantiate()
	root.add_child(pause)
	await process_frame
	_check(paused, "pause menu pauses the game")
	pause.resume()
	await process_frame
	_check(not paused, "RESUME unpauses")

	for key in saved:
		settings.set_value(key, saved[key])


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


## The landscape is built on a worker thread behind the loading curtain: wait until it lifts.
func _wait_for_world(scene: Node) -> void:
	var curtain: Node = scene.get_node_or_null("LoadingCurtain")
	for i in 3000:
		if scene.terrain != null and (curtain == null or not curtain.visible):
			return
		await process_frame
