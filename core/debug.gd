extends CanvasLayer
## Debug mode, the Godot version of the assignment's DEBUG_MODE argument.
## Turn it on with `--debug-mode` after `--` on the command line, F3 in game, or the
## "Debug overlay" setting (Settings autoload, main menu > Settings).

var enabled: bool = false
## True when the game was launched with --debug-mode (the setting can't turn that off).
var from_command_line: bool = false
var _label: Label
## Where the overlay sits by default (top-left of the window).
const DEFAULT_POSITION := Vector2(4, 4)


func _ready() -> void:
	layer = 100
	from_command_line = "--debug-mode" in OS.get_cmdline_user_args()
	enabled = from_command_line
	_label = Label.new()
	_label.position = DEFAULT_POSITION
	_label.add_theme_font_size_override("font_size", 10)
	add_child(_label)
	_label.visible = enabled
	if enabled:
		print("* * * DEBUG MODE * * *")


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_debug"):
		set_enabled(not enabled)


## Shows or hides the overlay (F3 and the Settings screen both call this).
func set_enabled(on: bool) -> void:
	enabled = on
	_label.visible = enabled


## Moves the overlay for one scene (e.g. the incident report keeps it off the wall-screen
## header). The scene calls reset_position() when it leaves.
func place_at(pos: Vector2) -> void:
	_label.position = pos


func reset_position() -> void:
	_label.position = DEFAULT_POSITION


func _process(_delta: float) -> void:
	if not enabled:
		return
	var lines := PackedStringArray(["DEBUG  fps %d" % Engine.get_frames_per_second()])
	lines.append("at: %s" % GameState.current_landmark_id)
	var inv := GameState.inventory.to_dict()
	for key in inv:
		lines.append("%s: %d" % [key, inv[key]])
	_label.text = "\n".join(lines)
