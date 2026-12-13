class_name LensFlareDraw
extends Node2D
## Subtle lens flare for the star in OrbitView (Planets team): a soft glow round the star, a thin
## horizontal streak, and a few faint "ghost" discs along the line from the star through the
## screen centre, like light bouncing inside a camera lens. Drawn additively in hard-edged
## pixel circles so it stays pixel art. OrbitView calls show_flare() every frame.

## Ghosts: (distance along star -> centre line, where 1 = the centre; radius as a fraction of the
## star's diameter; brightness).
const GHOSTS := [
	Vector3(0.55, 0.18, 0.5),
	Vector3(1.35, 0.32, 0.35),
	Vector3(1.75, 0.12, 0.6),
	Vector3(2.25, 0.5, 0.22),
]
const GHOST_TINTS := [Color(1.0, 0.75, 0.45), Color(0.55, 0.85, 1.0), Color(1.0, 0.95, 0.7), Color(0.7, 0.6, 1.0)]

var _on := false
var _star := Vector2.ZERO
var _centre := Vector2.ZERO
var _diameter := 20.0
var _color := Color.WHITE
var _strength := 0.35


func _ready() -> void:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat


func show_flare(on: bool, star: Vector2, centre: Vector2, star_diameter: float, color: Color, strength: float) -> void:
	_on = on
	_star = star
	_centre = centre
	_diameter = maxf(4.0, star_diameter)
	_color = color
	_strength = strength
	queue_redraw()


func _draw() -> void:
	if not _on or _strength <= 0.0:
		return
	var k := _strength
	# glow: a few stepped rings, fainter further out
	for ring in [Vector2(1.6, 0.10), Vector2(2.3, 0.06), Vector2(3.2, 0.035)]:
		draw_circle(_star, _diameter * 0.5 * ring.x, _faded(_color, ring.y * k), true, -1.0, false)
	# streak: one bright pixel row, two fainter rows either side
	var half := _diameter * 3.0
	draw_rect(Rect2(_star + Vector2(-half, 0).floor(), Vector2(half * 2.0, 1.0)), _faded(_color, 0.45 * k))
	draw_rect(Rect2(_star + Vector2(-half * 0.6, -1).floor(), Vector2(half * 1.2, 1.0)), _faded(_color, 0.18 * k))
	draw_rect(Rect2(_star + Vector2(-half * 0.6, 1).floor(), Vector2(half * 1.2, 1.0)), _faded(_color, 0.18 * k))
	# ghosts along the star -> centre line
	var axis := _centre - _star
	for i in GHOSTS.size():
		var g: Vector3 = GHOSTS[i]
		var pos := (_star + axis * g.x).floor()
		var r := maxf(1.0, roundf(_diameter * g.y))
		draw_circle(pos, r, _faded(GHOST_TINTS[i], 0.16 * g.z * k * 2.0), true, -1.0, false)
		draw_circle(pos, r, _faded(GHOST_TINTS[i], 0.3 * g.z * k), false, 1.0, false)   # brighter rim


static func _faded(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, clampf(a, 0.0, 1.0))
