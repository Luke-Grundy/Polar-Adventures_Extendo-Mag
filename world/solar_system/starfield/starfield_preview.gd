extends Node2D
## Starfield preview (Planets team): the four sky presets side by side, slowly turning like the
## wall screen camera does on its fly-in, so you can see the stars stay planted in space and a
## few twinkle. Tweak a preset by selecting a Starfield node and opening its style in the
## Inspector (or edit the .tres in this folder).

## Degrees per second the preview camera turns.
@export var turn_speed := 6.0
## Camera tilt (degrees above the horizon).
@export var tilt := -18.0
## Seed for the sky layout (same seed, same stars).
@export var sky_seed := 1405

var _yaw := 0.0
@onready var _cells: Node2D = $Cells


func _ready() -> void:
	for cell in _cells.get_children():
		var sky: Starfield = cell.get_node("Starfield")
		sky.screen_center = sky.size * 0.5
		sky.set_sky_seed(sky_seed)


func _process(delta: float) -> void:
	_yaw += deg_to_rad(turn_speed) * delta
	var b := Basis.from_euler(Vector3(deg_to_rad(tilt), _yaw, 0.0))
	# Starfield wants x = right, y = up, z = forward (Godot cameras look down -z)
	var view := Basis(b.x, b.y, -b.z)
	for cell in _cells.get_children():
		(cell.get_node("Starfield") as Starfield).set_camera(view)
