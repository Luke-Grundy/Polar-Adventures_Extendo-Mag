extends SceneTree
## Saves code-built default node trees as editable .tscn scenes.
## Run: godot --headless --path . -s tools/bake_scenes.gd
## Each entry builds the nodes with the script's own build function, sets owners and packs.

func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var diag := Control.new()
	diag.name = "RoverDiagnostics"
	diag.set_script(load("res://ui/rover_diagnostics/rover_diagnostics.gd"))
	diag.build_default_nodes()
	_save(diag, "res://ui/rover_diagnostics/rover_diagnostics.tscn")

	var view = load("res://world/render/pixel_world_view.gd").new()
	view.name = "PixelWorldView"
	view.build_default_nodes()
	_save(view, "res://world/render/pixel_world_view.tscn")

	var map := Node2D.new()
	map.name = "MapScreen"
	map.set_script(load("res://ui/incident_report/map_screen.gd"))
	map.build_default_nodes()
	_save(map, "res://ui/incident_report/map_screen.tscn")

	var report := Control.new()
	report.name = "IncidentReport"
	report.set_script(load("res://ui/incident_report/incident_report.gd"))
	report.build_default_nodes()
	_save(report, "res://ui/incident_report/incident_report.tscn")

	var hud := CanvasLayer.new()
	hud.name = "TrailHud"
	hud.set_script(load("res://ui/hud/trail_hud.gd"))
	hud.build_default_nodes()
	_save(hud, "res://ui/hud/trail_hud.tscn")

	var trail := Control.new()
	trail.name = "TrailWorld3D"
	trail.set_script(load("res://world/planets/terra/regions/polar_trail/trail_world_3d.gd"))
	trail.build_default_nodes()
	_save(trail, "res://world/planets/terra/regions/polar_trail/trail_world_3d.tscn")

	var menu := Control.new()
	menu.name = "MainMenu"
	menu.set_script(load("res://ui/main_menu/main_menu.gd"))
	menu.build_default_nodes()
	_save(menu, "res://ui/main_menu/main_menu.tscn")

	var settings := Control.new()
	settings.name = "SettingsScreen"
	settings.set_script(load("res://ui/main_menu/settings/settings_screen.gd"))
	settings.build_default_nodes()
	_save(settings, "res://ui/main_menu/settings/settings_screen.tscn")

	var pause := CanvasLayer.new()
	pause.name = "PauseMenu"
	pause.set_script(load("res://ui/main_menu/pause/pause_menu.gd"))
	pause.build_default_nodes()
	_save(pause, "res://ui/main_menu/pause/pause_menu.tscn")
	quit()


func _save(root: Node, path: String) -> void:
	_own(root, root)
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed, path)
	print("baked ", path, " -> ", error_string(err))
	# unset shader parameters pack as null, which would override the shader defaults
	var text := FileAccess.get_file_as_string(path)
	# and nodes inside an instanced sub-scene get packed as property overrides of the same
	# values; drop those blocks so edits to the sub-scene keep flowing through
	var kept := PackedStringArray()
	var skipping := false
	for line in text.split("\n"):
		if line.begins_with("["):
			skipping = line.begins_with("[node ") and line.contains(" parent=") \
				and not line.contains(" type=") and not line.contains(" instance=")
		if skipping:
			continue
		if not (line.begins_with("shader_parameter/") and line.ends_with("= null")):
			kept.append(line)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("\n".join(kept))
	f.close()
	root.free()


## Owns every node that has no owner yet; nodes inside instanced sub-scenes keep theirs, so
## the sub-scene stays an instance and only nodes added under it are saved here.
func _own(node: Node, owner_node: Node) -> bool:
	var added := false
	for child in node.get_children():
		if child.owner == null:
			child.owner = owner_node
			added = true
		var added_inside := _own(child, owner_node)
		# nodes saved under an instanced sub-scene need its children marked editable
		if added_inside and child.scene_file_path != "":
			owner_node.set_editable_instance(child, true)
		added = added or added_inside
	return added
