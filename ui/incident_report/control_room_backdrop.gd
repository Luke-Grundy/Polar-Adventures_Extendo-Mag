extends Control
## Placeholder 2D control room behind the wall screen and report: dark consoles and banks of
## small blinking lights, after Luke's reference. Art & Design replaces this with a painted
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
@export var light_colors: Array[Color] = [Color("d9534f"), Color("e8913a"), Color("f2d16b"), Color("4fa3d9"), Color("6fbf73"), Color("c86bd9")]

@export_group("Lights")
## Seed for the light layout, so the room looks the same every run.
@export var light_seed := 6
## Seconds between blink updates.
@export var blink_interval := 0.25
## Share of lights lit at start, share that blink, and chance a blinking light toggles per update.
@export_range(0.0, 1.0) var lit_share := 0.6
@export_range(0.0, 1.0) var blinking_share := 0.15
@export_range(0.0, 1.0) var toggle_chance := 0.3
## How dark an unlit light is drawn (0 = same as lit, 1 = black).
@export_range(0.0, 1.0) var unlit_darken := 0.8

# --- state --------------------------------------------------------------------------------------

var _lights: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


# --- lifecycle ----------------------------------------------------------------------------------

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_rng.seed = light_seed
	# Console desk under the screen: rows of buttons and lights
	for row in 5:
		for i in 46:
			_add_light(Vector2(16 + i * 8.6, 392 + row * 16), Vector2(6, 4 + (row % 2) * 2))
	# Light bank between the screen and the report
	for row in 36:
		_add_light(Vector2(415, 20 + row * 12), Vector2(5, 8))
	var timer := Timer.new()
	timer.name = "BlinkTimer"
	timer.wait_time = blink_interval
	timer.autostart = true
	timer.timeout.connect(_blink)
	add_child(timer)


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
	for light in _lights:
		var c: Color = light.color
		draw_rect(light.rect, c if light.on else c.darkened(unlit_darken))


# --- helpers ------------------------------------------------------------------------------------

func _add_light(pos: Vector2, light_size: Vector2) -> void:
	_lights.append({
		"rect": Rect2(pos, light_size),
		"color": light_colors[_rng.randi() % light_colors.size()],
		"on": _rng.randf() < lit_share,
		"blinks": _rng.randf() < blinking_share,
	})


func _blink() -> void:
	for light in _lights:
		if light.blinks and _rng.randf() < toggle_chance:
			light.on = not light.on
	queue_redraw()
