class_name CrewFactory
extends RefCounted
## Crew members in the 3D world. Loads Modelling's model at assets/models/crew/<role>.glb
## (1 unit = 1 m, about 1.8 m tall, Mixamo clips such as idle / walking), swaps its materials
## for the shared toon material (keeping the painted texture), and starts a looping clip.

const MODEL_DIR := "res://assets/models/crew/"


static func make(role_id: StringName, clip := &"idle") -> Node3D:
	var path := MODEL_DIR + String(role_id) + ".glb"
	if not ResourceLoader.exists(path):
		return _stand_in()
	var model: Node3D = (load(path) as PackedScene).instantiate()
	model.name = String(role_id).to_pascal_case()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for s in mesh.mesh.get_surface_count():
			var src := mesh.get_active_material(s) as BaseMaterial3D
			if src:
				mesh.set_surface_override_material(s, PixelMaterials.toon(src.albedo_color, src.albedo_texture))
	play(model, clip)
	return model


## Plays a looping clip on a crew model ("idle", "walking", "running"...). Missing clips are ignored.
static func play(model: Node, clip: StringName) -> void:
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	var player: AnimationPlayer = players[0]
	if not player.has_animation(clip):
		return
	player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	player.play(clip)


static func _stand_in() -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.3
	capsule.height = 1.8
	body.mesh = capsule
	body.position.y = 0.9
	body.material_override = PixelMaterials.toon(Color("d9534f"))
	root.add_child(body)
	return root
