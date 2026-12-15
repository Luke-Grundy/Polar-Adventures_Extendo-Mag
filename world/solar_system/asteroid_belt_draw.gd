class_name AsteroidBeltDraw
extends Node2D
## Draws asteroid belt rocks for OrbitView (Planets team). OrbitView projects the rocks of its
## AsteroidBelt every frame and hands this node finished screen data; this node only draws.
## Like the orbit dots there are two of these: AsteroidsBack (rocks further than the star,
## under it) and AsteroidsFront (nearer rocks, over it).
##
## Rocks are Vector4(screen x, screen y, size px, shade 0..1). Each is a little pixel blob on
## whole screen pixels: lit side light, far side dark, from the star's direction. A rock smaller
## than one pixel (size < 1) is a single pixel that fades with its size, so far rocks thin out
## into a faint dust ring instead of popping in and out at a cut-off distance.

## Rock colours from dark to light; a rock's shade picks where it sits between them.
@export var dark_color := Color("5a5262")
@export var mid_color := Color("8c7f84")
@export var light_color := Color("cdbca6")

var _rocks := PackedVector4Array()
var _star := Vector2.ZERO


func show_rocks(rocks: PackedVector4Array, star_position: Vector2) -> void:
	_rocks = rocks
	_star = star_position
	queue_redraw()


func _draw() -> void:
	for r in _rocks:
		var px := int(roundf(r.z))
		var base := Vector2(r.x, r.y).floor()
		var body := dark_color.lerp(mid_color, 0.4 + r.w * 0.6)
		if px <= 1:
			# sub-pixel rocks: one pixel, as opaque as the share of it the rock would cover
			body.a *= clampf(r.z, 0.0, 1.0)
			draw_rect(Rect2(base, Vector2.ONE), body)
			continue
		var lit := mid_color.lerp(light_color, r.w)
		var to_star := (_star - base).normalized()
		var half := px * 0.5
		# a rough disc of px x px pixels, the pixels facing the star lit
		for y in px:
			for x in px:
				var o := Vector2(x + 0.5 - half, y + 0.5 - half)
				if o.length() > half + 0.1 and px > 2:
					continue
				var c := lit if o.dot(to_star) > 0.0 else body
				draw_rect(Rect2(base + Vector2(x, y) - Vector2(half, half).floor(), Vector2.ONE), c)
