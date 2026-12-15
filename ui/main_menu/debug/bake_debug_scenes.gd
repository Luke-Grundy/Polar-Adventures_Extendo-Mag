extends SceneTree
## Saves the debug launcher's code-built node trees as editable .tscn scenes.
## Run: godot --headless --path . -s ui/main_menu/debug/bake_debug_scenes.gd
## Overwrites hand edits to these scenes: change the build_default_nodes() functions with them.
## (Same recipe as tools/bake_scenes.gd, kept here so the debug screens stay in this folder.)

const SCENES := [
	["DebugLauncher", "Control", "res://ui/main_menu/debug/debug_launcher"],
	["DebugSession", "CanvasLayer", "res://ui/main_menu/debug/debug_session"],
	["HudBench", "Control", "res://ui/main_menu/debug/hud_bench"],
	["WallScreenBench", "Control", "res://ui/main_menu/debug/wall_screen_bench"],
]


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	for spec in SCENES:
		var node: Node = ClassDB.instantiate(spec[1])
		node.name = spec[0]
		node.set_script(load(spec[2] + ".gd"))
		node.build_default_nodes()
		_save(node, spec[2] + ".tscn")
	quit()


func _save(root: Node, path: String) -> void:
	_own(root, root)
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed, path)
	print("baked ", path, " -> ", error_string(err))
	# nodes inside an instanced sub-scene get packed as overrides of the same values: drop
	# those blocks so edits to the sub-scene (trail HUD, map screen) keep flowing through
	var kept := PackedStringArray()
	var skipping := false
	for line in FileAccess.get_file_as_string(path).split("\n"):
		if line.begins_with("["):
			skipping = line.begins_with("[node ") and line.contains(" parent=") \
				and not line.contains(" type=") and not line.contains(" instance=")
		if not skipping:
			kept.append(line)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("\n".join(kept))
	f.close()
	root.free()


## Owns every node that has no owner yet; instanced sub-scenes keep their own insides.
func _own(node: Node, owner_node: Node) -> void:
	for child in node.get_children():
		if child.owner == null:
			child.owner = owner_node
		_own(child, owner_node)
