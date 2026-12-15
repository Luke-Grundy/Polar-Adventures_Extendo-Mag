extends Node2D
## Lens flare shape preview (Planets team): every preset next to the others, each round its own
## small sun. Move the mouse: shapes with align_to_centre turn their rays towards it, the way the
## sun's flare turns towards the screen centre in OrbitView. Click a cell to print its file.
## Tweak a shape by selecting its Flare node and editing the LensFlareShape in the Inspector.

## Star size in pixels for every cell (OrbitView's sun is about this size at the ORBIT stage).
@export var star_diameter := 12
@export var flare_color := Color(1.0, 0.82, 0.5)
@export_range(0.0, 1.5) var flare_strength := 0.7
@export var star_seed := 7

@onready var _cells: Node2D = $Cells


func _ready() -> void:
	for cell in _cells.get_children():
		var star := StarSprite.new()
		star.name = "Star"
		star.setup(star_diameter, star_seed)
		star.position = (cell.get_node("Flare") as Node2D).position
		cell.add_child(star)
		cell.move_child(star, 0)


func _process(_delta: float) -> void:
	var target := get_local_mouse_position()
	if not get_viewport().get_visible_rect().has_point(get_viewport().get_mouse_position()):
		target = Vector2(320, 180)
	for cell in _cells.get_children():
		var flare: LensFlareDraw = cell.get_node("Flare")
		var here := (cell as Node2D).position + flare.position
		flare.show_flare(true, Vector2.ZERO, target - here, star_diameter, flare_color, flare_strength)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		for cell in _cells.get_children():
			if Rect2((cell as Node2D).position, Vector2(128, 180)).has_point(event.position):
				var flare: LensFlareDraw = cell.get_node("Flare")
				print("%s: %s" % [cell.name, flare.shape.resource_path if flare.shape else "streak (no shape)"])
