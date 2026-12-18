class_name BodyVisual
extends Node2D
## The on-screen stand-in for one Body (Planets team), made by BodyRenderer. Picks its look
## from the Body's Type (VisualSettings.draw_as): a real StarSprite / PlanetSprite where the
## wall screen has one, otherwise a flat pixel disc, black hole or marker. Redrawn at a whole
## pixel diameter with set_diameter(), never scaled.

var body: Body
var draw_as: VisualSettings.DrawAs = VisualSettings.DrawAs.DISC
var diameter_px := 1
var _sprite: Node2D


func setup(p_body: Body) -> void:
	body = p_body
	name = String(body.id).replace("/", "_")
	draw_as = body.get_setting("visual.draw_as", VisualSettings.DrawAs.DISC)


func _ready() -> void:
	# real sprites only once in a tree (headless tests skip them)
	if draw_as == VisualSettings.DrawAs.STAR:
		var star := StarSprite.new()
		star.setup(diameter_px, body.body_seed)
		_sprite = star
	elif draw_as == VisualSettings.DrawAs.PIXEL_PLANET and body.planet_info:
		var planet := PlanetSprite.new()
		planet.setup(body.planet_info, diameter_px)
		_sprite = planet
	if _sprite:
		add_child(_sprite)


func set_diameter(px: int) -> void:
	var v: VisualSettings = body.type.visual_or_default() if body and body.type else VisualSettings.fallback()
	px = clampi(px, v.min_px, v.max_px)
	if px == diameter_px:
		return
	diameter_px = px
	if _sprite and _sprite.has_method("set_diameter"):
		_sprite.set_diameter(px)
	queue_redraw()


func _draw() -> void:
	if _sprite or body == null:
		return
	var color: Color = body.properties.get("color", body.get_setting("visual.color", Color.WHITE))
	var r := diameter_px * 0.5
	match draw_as:
		VisualSettings.DrawAs.NONE:
			pass
		VisualSettings.DrawAs.MARKER:
			# organizational bodies: a small pixel diamond
			var k := maxi(1, diameter_px / 2)
			for i in range(-k, k + 1):
				draw_rect(Rect2(i, -(k - absi(i)), 1, 1), color)
				draw_rect(Rect2(i, k - absi(i), 1, 1), color)
		VisualSettings.DrawAs.BLACK_HOLE:
			if body.properties.get("accretion_disk", false):
				draw_arc(Vector2.ZERO, r + 1.5, 0.0, TAU, maxi(12, diameter_px * 2),
						body.get_setting("visual.secondary_color", Color.ORANGE), 1.0, false)
			draw_circle(Vector2.ZERO, r, color, true, -1.0, false)
		_:
			draw_circle(Vector2.ZERO, maxf(0.5, r), color, true, -1.0, false)
