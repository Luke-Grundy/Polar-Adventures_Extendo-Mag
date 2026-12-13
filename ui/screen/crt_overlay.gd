class_name CrtOverlay
extends CanvasLayer
## The wall-screen overlay (square grid, scanlines, vignette, transition static).
## Add it to anything that should look like it's on the control-room screen.

var _rect := ColorRect.new()
var _mat := ShaderMaterial.new()


func _init() -> void:
	layer = 50


func _ready() -> void:
	_mat.shader = preload("res://ui/screen/crt_overlay.gdshader")
	_rect.material = _mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)
	var vp_size := get_viewport().get_visible_rect().size
	_mat.set_shader_parameter("screen_size", vp_size)


func set_grid(cell: float, offset := Vector2.ZERO, opacity := 1.0) -> void:
	_mat.set_shader_parameter("grid_cell", cell)
	_mat.set_shader_parameter("grid_offset", offset)
	_mat.set_shader_parameter("grid_opacity", opacity)


## A burst of static, as if the screen is switching feeds.
func flash(duration := 0.35) -> void:
	var tween := create_tween()
	tween.tween_method(func(v: float): _mat.set_shader_parameter("flicker", v), 0.8, 0.0, duration)
