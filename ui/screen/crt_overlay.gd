class_name CrtOverlay
extends CanvasLayer
## The wall-screen overlay (square grid, scanlines, vignette, transition static).
## Add it to anything that should look like it's on the control-room screen.

const SHADER := preload("res://ui/screen/crt_overlay.gdshader")

# --- tuning (edit in the Inspector) -----------------------------------------------------------

@export_group("Overlay")
## Canvas layer the overlay draws on (above the screen content).
@export var overlay_layer := 50
## Starting strength of the static burst played by flash().
@export_range(0.0, 1.0) var flash_strength := 0.8
## Default length (s) of the static burst.
@export var flash_duration := 0.35

# --- nodes (built in _ready) --------------------------------------------------------------------

var _rect := ColorRect.new()
var _mat := ShaderMaterial.new()


# --- lifecycle ----------------------------------------------------------------------------------

func _init() -> void:
	layer = overlay_layer


func _ready() -> void:
	layer = overlay_layer
	_mat.shader = SHADER
	_rect.material = _mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)
	var vp_size := get_viewport().get_visible_rect().size
	_mat.set_shader_parameter("screen_size", vp_size)


# --- public API ---------------------------------------------------------------------------------

func set_grid(cell: float, grid_offset := Vector2.ZERO, opacity := 1.0) -> void:
	_mat.set_shader_parameter("grid_cell", cell)
	_mat.set_shader_parameter("grid_offset", grid_offset)
	_mat.set_shader_parameter("grid_opacity", opacity)


## A burst of static, as if the screen is switching feeds. A negative duration uses flash_duration.
func flash(duration := -1.0) -> void:
	if duration < 0.0:
		duration = flash_duration
	var tween := create_tween()
	tween.tween_method(func(v: float): _mat.set_shader_parameter("flicker", v), flash_strength, 0.0, duration)
