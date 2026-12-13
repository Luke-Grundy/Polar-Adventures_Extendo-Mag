extends Control
## Placeholder 2D control room behind the wall screen and report: dark wall panels, the desk
## and the hologram projector. The banks of blinking lights were removed (Luke, Dec 13): they
## become separate cockpit panels later. Art & Design replaces this with a painted
## background; keep the screen at SCREEN_RECT and the report at FORM_RECT.

const SCREEN_RECT := Rect2(12, 12, 400, 300)
const FORM_RECT := Rect2(424, 12, 204, 456)

# --- tuning (edit in the Inspector on the ControlRoom node) -------------------------------------

@export_group("Colours")
@export var wall_color := Color("05060c")
@export var desk_color := Color("0d1020")
@export var desk_edge_color := Color("2a3050")
@export var panel_color := Color("0b0e1a")
@export var panel_edge_color := Color("161b2e")
@export var panel_stripe_color := Color("1b2238")
## Hologram projector bar and light cone (the cone uses this colour at cone_alpha).
@export var projector_color := Color(0.45, 0.85, 1.0, 0.8)
@export_range(0.0, 1.0) var cone_alpha := 0.05

# --- lifecycle ----------------------------------------------------------------------------------

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), wall_color)
	# desk slab
	draw_rect(Rect2(8, 380, 408, 92), desk_color)
	draw_line(Vector2(8, 380), Vector2(416, 380), desk_edge_color, 1.0)
	# back wall panels behind the hologram, so the see-through screen has something to show
	for i in 6:
		var x := 20.0 + i * 66.0
		draw_rect(Rect2(x, 30, 58, 260), panel_color)
		draw_rect(Rect2(x, 30, 58, 260), panel_edge_color, false, 1.0)
		for j in 9:
			draw_rect(Rect2(x + 6, 44 + j * 26, 46, 3), panel_stripe_color)
	# hologram projector: emitter bar under the screen and a faint light cone
	var cone := PackedVector2Array([Vector2(150, 376), Vector2(274, 376), SCREEN_RECT.end, Vector2(SCREEN_RECT.position.x, SCREEN_RECT.end.y)])
	draw_colored_polygon(cone, Color(projector_color, cone_alpha))
	draw_rect(Rect2(150, 374, 124, 4), projector_color)
