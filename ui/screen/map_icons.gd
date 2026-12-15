class_name MapIcons
extends RefCounted
## Small pixel icons for places on the hologram maps, drawn with primitives so they stay crisp at
## any zoom. Art & Design can swap these for a sprite atlas keyed by the same icon names.

static func draw(canvas: CanvasItem, icon: StringName, pos: Vector2, color: Color, s := 1.0) -> void:
	var p := pos.round()
	match icon:
		&"crash", &"landing_site":  # broken ship: an X with a ring
			canvas.draw_arc(p, 5 * s, 0, TAU, 12, color, 1.0)
			canvas.draw_line(p + Vector2(-3, -3) * s, p + Vector2(3, 3) * s, color, 1.0)
			canvas.draw_line(p + Vector2(3, -3) * s, p + Vector2(-3, 3) * s, color, 1.0)
		&"depot":  # fuel tank with a flag
			canvas.draw_rect(Rect2(p + Vector2(-4, -2) * s, Vector2(8, 6) * s), color)
			canvas.draw_line(p + Vector2(2, -2) * s, p + Vector2(2, -8) * s, color, 1.0)
			canvas.draw_rect(Rect2(p + Vector2(2, -8) * s, Vector2(4, 3) * s), color)
		&"station":  # hut with an antenna
			canvas.draw_rect(Rect2(p + Vector2(-3, -1) * s, Vector2(6, 4) * s), color)
			canvas.draw_line(p + Vector2(0, -1) * s, p + Vector2(0, -5) * s, color, 1.0)
			canvas.draw_line(p + Vector2(-2, -5) * s, p + Vector2(2, -5) * s, color, 1.0)
		&"herd":  # three animals
			for o in [Vector2(-3, 1), Vector2(0, -1), Vector2(3, 1)]:
				canvas.draw_rect(Rect2(p + o * s - Vector2(1, 1) * s, Vector2(2, 2) * s), color)
		&"cliff":  # stepped rock
			canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-4, 3) * s, p + Vector2(-1, -4) * s, p + Vector2(1, -1) * s, p + Vector2(4, 3) * s]), color)
		&"ravine":  # V split
			canvas.draw_line(p + Vector2(-4, -3) * s, p + Vector2(0, 3) * s, color, 1.0)
			canvas.draw_line(p + Vector2(0, 3) * s, p + Vector2(4, -3) * s, color, 1.0)
		&"valley":  # U between hills
			canvas.draw_line(p + Vector2(-4, -3) * s, p + Vector2(-2, 2) * s, color, 1.0)
			canvas.draw_line(p + Vector2(-2, 2) * s, p + Vector2(2, 2) * s, color, 1.0)
			canvas.draw_line(p + Vector2(2, 2) * s, p + Vector2(4, -3) * s, color, 1.0)
		&"ice_shelf":  # ice wall over a wave
			canvas.draw_rect(Rect2(p + Vector2(-4, -4) * s, Vector2(8, 3) * s), color)
			canvas.draw_polyline(PackedVector2Array([p + Vector2(-4, 2) * s, p + Vector2(-2, 1) * s, p + Vector2(0, 2) * s, p + Vector2(2, 1) * s, p + Vector2(4, 2) * s]), color, 1.0)
		&"dome_habitat":  # dome with a beacon
			canvas.draw_arc(p + Vector2(0, 2) * s, 4 * s, PI, TAU, 8, color, 1.0)
			canvas.draw_line(p + Vector2(-5, 2) * s, p + Vector2(5, 2) * s, color, 1.0)
			canvas.draw_rect(Rect2(p + Vector2(0, -3) * s, Vector2(1, 1) * s), color)
		&"frozen_lake":  # ice oval with a crack
			canvas.draw_arc(p, 5 * s, 0, TAU, 12, color, 1.0)
			canvas.draw_polyline(PackedVector2Array([p + Vector2(-3, -1) * s, p + Vector2(-1, 1) * s, p + Vector2(1, 0) * s, p + Vector2(3, 2) * s]), color, 1.0)
		&"depot_outbuilding":  # drum and tank
			canvas.draw_rect(Rect2(p + Vector2(-4, -2) * s, Vector2(5, 5) * s), color)
			canvas.draw_rect(Rect2(p + Vector2(2, 0) * s, Vector2(3, 3) * s), color)
		_:
			canvas.draw_rect(Rect2(p - Vector2(2, 2) * s, Vector2(4, 4) * s), color)
