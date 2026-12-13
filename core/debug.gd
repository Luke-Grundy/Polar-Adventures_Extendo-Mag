extends CanvasLayer
## Debug mode, the Godot version of the assignment's DEBUG_MODE argument.
## Turn it on with `--debug-mode` after `--` on the command line, or F3 in game.

var enabled: bool = false
var _label: Label


func _ready() -> void:
	layer = 100
	enabled = "--debug-mode" in OS.get_cmdline_user_args()
	_label = Label.new()
	_label.position = Vector2(4, 4)
	_label.add_theme_font_size_override("font_size", 10)
	add_child(_label)
	_label.visible = enabled
	if enabled:
		print("* * * DEBUG MODE * * *")


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_debug"):
		enabled = not enabled
		_label.visible = enabled


func _process(_delta: float) -> void:
	if not enabled:
		return
	var lines := PackedStringArray(["DEBUG  fps %d" % Engine.get_frames_per_second()])
	lines.append("at: %s" % GameState.current_landmark_id)
	var inv := GameState.inventory.to_dict()
	for key in inv:
		lines.append("%s: %d" % [key, inv[key]])
	_label.text = "\n".join(lines)
