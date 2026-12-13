extends SceneTree
var frame := 0
func _initialize() -> void:
	call_deferred("_go")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
		frame += 1
func _key(n: String) -> void:
	root.get_texture().get_image().save_png("/tmp/play/seed_%s.png" % n)
func _go() -> void:
	root.get_node("WorldSeed").set_seed(1405)
	var ir = load("res://ui/incident_report/incident_report.tscn").instantiate()
	root.add_child(ir); current_scene = ir
	await _wait(30)
	ir._seed_field.text = "aurora"; ir._seed_field.text_submitted.emit("aurora")
	await _wait(10)
	for s in 4:
		ir._map.refine(); await _wait(80)
	var site = ir._map.trail_map.landing_sites()[0]
	print("SEED ", ir._seed_field.text, " form ", ir.get_node("%FormCode").text, " site ", site.id, " ", site.map_position)
	ir._map.selected_site = site; ir._map._announce_site(site); ir._map.site_selected.emit(site)
	await _wait(20); _key("report")
	ir._submit.pressed.emit()
	for i in 300:
		await _wait(1)
		if current_scene != ir and current_scene != null and current_scene.get("hud") != null and current_scene.get("travel") != null:
			break
	var sc = current_scene
	if OS.get_environment("CAM") == "micro": sc.travel_camera = 0
	await _wait(200); _key("trail")
	var hud = sc.hud
	for i in 300:
		await _wait(1)
		if hud.mode == &"route":
			hud._close_panel(); hud.route_chosen.emit(0); break
	sc.travel.km_per_second = 8.0
	await _wait(25); _key("drive1")
	await _wait(25); _key("drive2")
	quit()
