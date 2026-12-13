class_name OrbitPathDraw
extends Node2D
## Draws orbit lines for OrbitView (Planets team). OrbitView projects everything every frame and
## hands this node finished screen data; this node only draws.
##
## OrbitView keeps two of these so the star can hide the far side of the orbit by draw order
## (no masking maths):
##   OrbitPathBack  - drawn under the star: dots further away than the star, plus the faint
##                    orbit lines of the other planets (system view only)
##   OrbitPathFront - drawn over the star: dots nearer than the star
##
## Dots are Vector4(screen x, screen y, size px, alpha). Sizes are whole pixels and positions
## are floored, so every dot sits on the screen's pixel grid.

var _dots := PackedVector4Array()
var _color := Color.WHITE
var _lines: Array[PackedVector2Array] = []
var _line_color := Color(1, 1, 1, 0)


## Dots along the home orbit, already faded and sized by OrbitView.
func show_dots(dots: PackedVector4Array, color: Color) -> void:
	_dots = dots
	_color = color
	queue_redraw()


## Faint full orbits (other planets). Pass an empty array or alpha 0 to hide them.
func show_lines(lines: Array[PackedVector2Array], color: Color) -> void:
	_lines = lines
	_line_color = color
	queue_redraw()


func _draw() -> void:
	if _line_color.a > 0.004:
		for line in _lines:
			draw_polyline(line, _line_color, 1.0, false)
	for d in _dots:
		var c := _color
		c.a *= d.w
		if c.a < 0.02:
			continue
		draw_rect(Rect2(Vector2(d.x, d.y).floor(), Vector2.ONE * d.z), c)
