extends Node3D
## Haul-truck rover (Modelling). Root of rover.tscn, which prop_factory.rover() loads.
## On ready: every surface gets the shared toon material (PixelMaterials) in its palette colour,
## and each "Light_<COLOUR>_<n>" marker in the cabin gets a dim practical OmniLight3D.
## Named nodes for other teams (search with find_child): Exterior_CabShell, Cam_Interior,
## Cam_Interior_Target, Seat_Pilot, Seat_Copilot, Station_Nav, Station_Engineer, Door_Exit,
## Screen_Wall, Screen_Diag. Faces +Z, origin at ground centre, ~14 x 8 x 7.5 m.

const LAMP_COLORS := {
	"LAMP": Color("ffc56b"), "GLOW": Color("ffe9b0"), "AURORA": Color("2fd18a"),
	"MINT": Color("9df5c4"), "SIGNAL": Color("f08a3c"), "EMBER": Color("c4472f"),
}

## Brightness of the cabin practicals.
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


## Shows or hides the removable cab roof/upper walls (the camera rig also does this itself).
func set_cab_open(open: bool) -> void:
	var shell := find_child("Exterior_CabShell", true, false) as Node3D
	if shell:
		shell.visible = not open
