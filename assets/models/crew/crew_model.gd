@tool
class_name CrewModel
extends RefCounted
## Loads a crew glb (assets/models/crew/<role>.glb), gives every surface the shared toon
## material (keeping its painted texture or flat colour), and loops idle/walk/run.
## Usage: var c := CrewModel.spawn("scientist"); add_child(c); CrewModel.play(c, "walk")

const ROLES := ["scientist", "historian", "ship_engineer"]
const LOOPING := ["idle", "walk", "run"]


static func spawn(role: String) -> Node3D:
	var scene: PackedScene = load("res://assets/models/crew/%s.glb" % role)
	var root: Node3D = scene.instantiate()
	root.name = role
	stylize(root)
	return root


## Gives an already-instanced crew model the shared toon material and looping clips
## (used for crew saved in scenes, e.g. trail_world_3d.tscn's Crew node).
static func stylize(root: Node) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = mi.mesh
		for s in mesh.get_surface_count():
			var mat := mesh.surface_get_material(s)
			if mat is BaseMaterial3D:
				mi.set_surface_override_material(s, PixelMaterials.toon(mat.albedo_color, mat.albedo_texture))
	var ap := anim_player(root)
	if ap:
		for n in LOOPING:
			if ap.has_animation(n):
				ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR


static func anim_player(root: Node) -> AnimationPlayer:
	var found := root.find_children("*", "AnimationPlayer", true, false)
	return found[0] if found.size() > 0 else null


static func play(root: Node, anim: String, speed := 1.0) -> void:
	var ap := anim_player(root)
	if ap and ap.has_animation(anim) and ap.current_animation != anim:
		ap.play(anim, 0.15, speed)
