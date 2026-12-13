extends Control
## Placeholder 2D control room behind the wall screen and report: dark consoles and banks of
## small blinking lights, after Luke's reference. Art & Design replaces this with a painted
## background; keep the screen at SCREEN_RECT and the report at FORM_RECT.

const SCREEN_RECT := Rect2(12, 12, 400, 300)
const FORM_RECT := Rect2(424, 12, 204, 456)
const LIGHT_COLORS := [Color("d9534f"), Color("e8913a"), Color("f2d16b"), Color("4fa3d9"), Color("6fbf73"), Color("c86bd9")]

var _lights: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_rng.seed = 6
	# Console desk under the screen: rows of buttons and lights
	for row in 5:
		for i in 46:
			_add_light(Vector2(16 + i * 8.6, 392 + row * 16), Vector2(6, 4 + (row % 2) * 2))
	# Light bank between the screen and the report
	for row in 36:
		for col in 1:
			_add_light(Vector2(415, 20 + row * 12), Vector2(5, 8))
	var timer := Timer.new()
	timer.wait_time = 0.25
	timer.autostart = true
	timer.timeout.connect(_blink)
	add_child(timer)


func _add_light(pos: Vector2, size: Vector2) -> void:
	_lights.append({
		"rect": Rect2(pos, size),
		"color": LIGHT_COLORS[_rng.randi() % LIGHT_COLORS.size()],
		"on": _rng.randf() < 0.6,
		"blinks": _rng.randf() < 0.15,
	})


func _blink() -> void:
	for light in _lights:
		if light.blinks and _rng.randf() < 0.3:
			light.on = not light.on
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("05060c"))
	# desk slab
	draw_rect(Rect2(8, 380, 408, 92), Color("0d1020"))
	draw_line(Vector2(8, 380), Vector2(416, 380), Color("2a3050"), 1.0)
	# back wall panels behind the hologram, so the see-through screen has something to show
	for i in 6:
		var x := 20.0 + i * 66.0
		draw_rect(Rect2(x, 30, 58, 260), Color("0b0e1a"))
		draw_rect(Rect2(x, 30, 58, 260), Color("161b2e"), false, 1.0)
		for j in 9:
			draw_rect(Rect2(x + 6, 44 + j * 26, 46, 3), Color("1b2238"))
	# hologram projector: emitter bar under the screen and a faint light cone
	var cone := PackedVector2Array([Vector2(150, 376), Vector2(274, 376), SCREEN_RECT.end, Vector2(SCREEN_RECT.position.x, SCREEN_RECT.end.y)])
	draw_colored_polygon(cone, Color(0.45, 0.85, 1.0, 0.05))
	draw_rect(Rect2(150, 374, 124, 4), Color(0.45, 0.85, 1.0, 0.8))
	for light in _lights:
		var c: Color = light.color
		draw_rect(light.rect, c if light.on else c.darkened(0.8))
