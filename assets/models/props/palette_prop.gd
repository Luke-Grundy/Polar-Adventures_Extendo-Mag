extends Node3D
## Generic root for Modelling props built by tools/character-pipeline (e.g. depot.tscn).
## On ready: every surface gets the shared toon material (PixelMaterials) in its palette colour,
## and each "Light_<COLOUR>_<n>" marker gets a practical OmniLight3D.

const LAMP_COLORS := {
	"LAMP": Color("ffc56b"), "GLOW": Color("ffe9b0"), "AURORA": Color("2fd18a"),
	"MINT": Color("9df5c4"), "SIGNAL": Color("f08a3c"), "EMBER": Color("c4472f"),
}

## Brightness of the practical lights.
@export var lamp_energy := 0.9
## Reach of each practical light (metres).
@export var lamp_range := 2.8


func _ready() -> void:
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var src := mi.get_active_material(s) as BaseMaterial3D
			if src:
				mi.set_surface_override_material(s, PixelMaterials.toon(src.albedo_color, src.albedo_texture))
	for n: Node in find_children("Light_*", "Node3D", true, false):
		var parts := n.name.split("_")
		var key := parts[1] if parts.size() > 1 else "LAMP"
		var light := OmniLight3D.new()
		light.light_color = LAMP_COLORS.get(key, Color.WHITE)
		light.light_energy = lamp_energy
		light.omni_range = lamp_range
		light.shadow_enabled = false
		n.add_child(light)


