extends Control
## Main menu backdrop: night sky, stars, a faint aurora and an ice horizon, drawn in place at
## whole pixels (no textures, no scaling). Stars come from the fixed "menu_backdrop" stream so
## the menu looks the same every launch.

@export_group("Sky")
@export var sky_top := Color("0b1026")
@export var sky_bottom := Color("1d2b53")
## Number of stars above the horizon.
@export_range(0, 600) var star_count := 160
@export var star_color := Color("c9def0")
## Fixed seed for the star pattern (not the world seed: the menu isn't part of any world).
@export var star_seed := 1405

@export_group("Aurora")
@export var aurora_color := Color(0.18, 0.82, 0.54, 0.18)
## Height of the aurora band's centre, in pixels from the top.
@export var aurora_y := 150

@export_group("Ice")
## Height of the horizon line, in pixels from the top.
@export var horizon_y := 360
@export var ice_far := Color("2b3f73")
@export var ice_near := Color("3d5a99")
@export var ice_cap := Color("c9def0")


func _ready() -> void:
	resized.connect(queue_redraw)


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)
	# sky in flat bands (pixel art: no smooth gradient)
	var bands := 8
	for i in bands:
		var y0 := horizon_y * i / bands
		var y1 := horizon_y * (i + 1) / bands
		draw_rect(Rect2(0, y0, w, y1 - y0), sky_top.lerp(sky_bottom, float(i) / (bands - 1)))
	# aurora: a stepped sine ribbon
	for x in range(0, w, 2):
		var mid := aurora_y + int(round(sin(x * 0.012) * 18.0 + sin(x * 0.031) * 6.0))
		draw_rect(Rect2(x, mid - 10, 2, 20), aurora_color)
		draw_rect(Rect2(x, mid - 4, 2, 8), aurora_color)
	var rng := Seeds.rng(star_seed, "menu_backdrop")
	for i in star_count:
		var p := Vector2(rng.randi_range(0, w - 1), rng.randi_range(0, horizon_y - 8))
		var c := star_color
		c.a = rng.randf_range(0.35, 1.0)
		draw_rect(Rect2(p, Vector2.ONE), c)
	# far ice ridge, then the near shelf with a snow cap on top
	for x in range(0, w, 4):
		var ridge := horizon_y - 10 - int(round(absf(sin(x * 0.02)) * 14.0 + sin(x * 0.007) * 6.0))
		draw_rect(Rect2(x, ridge, 4, horizon_y - ridge + 1), ice_far)
	draw_rect(Rect2(0, horizon_y, w, h - horizon_y), ice_near)
	draw_rect(Rect2(0, horizon_y, w, 2), ice_cap)
