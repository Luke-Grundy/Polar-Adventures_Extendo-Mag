extends Control
## Main menu backdrop: night sky, stars, a faint aurora and an ice horizon, drawn in place at
## whole pixels (no textures, no scaling).
##
## Layers (children in main_menu.tscn, back to front):
##   (this node)  sky bands
##   Starfield    the wall screen's star shader (Luke, Dec 15), a fixed camera looking up a
##                little; same Settings > Stars choice, seeded from star_seed (not the world)
##   Foreground   aurora ribbon and ice horizon, drawn by this script via its draw signal
## With use_starfield off, the old flat dots come from the fixed "menu_backdrop" stream.

@export_group("Sky")
@export var sky_top := Color("0b1026")
@export var sky_bottom := Color("1d2b53")
## Draw the Starfield shader sky. Off = the old flat dots below.
@export var use_starfield := true
## How far the starfield camera looks up from the horizon (degrees).
@export_range(0.0, 80.0) var starfield_pitch := 20.0
## Number of old flat stars above the horizon (use_starfield off).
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


var _starfield: Starfield
var _foreground: Control


func _ready() -> void:
	_starfield = get_node_or_null(^"Starfield")
	if _starfield == null:
		_starfield = Starfield.new()
		_starfield.name = "Starfield"
		add_child(_starfield)
	_foreground = get_node_or_null(^"Foreground")
	if _foreground == null:
		_foreground = Control.new()
		_foreground.name = "Foreground"
		_foreground.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_foreground)
	_foreground.set_anchors_preset(Control.PRESET_FULL_RECT)
	_foreground.draw.connect(_draw_foreground)
	_starfield.visible = use_starfield
	_starfield.set_sky_seed(star_seed)
	var pitch := deg_to_rad(starfield_pitch)
	var forward := Vector3(0.0, sin(pitch), -cos(pitch))
	_starfield.set_camera(Basis(Vector3.RIGHT, Vector3.RIGHT.cross(forward), forward))
	resized.connect(_layout)
	_layout()


## Sizes the starfield to the sky above the ice ridge and redraws.
func _layout() -> void:
	_starfield.position = Vector2.ZERO
	_starfield.size = Vector2(size.x, horizon_y)
	_starfield.screen_center = Vector2(size.x * 0.5, horizon_y * 0.5)
	queue_redraw()
	_foreground.queue_redraw()


func _draw() -> void:
	var w := int(size.x)
	var h := int(size.y)
	# sky in flat bands (pixel art: no smooth gradient)
	var bands := 8
	for i in bands:
		var y0 := horizon_y * i / bands
		var y1 := horizon_y * (i + 1) / bands
		draw_rect(Rect2(0, y0, w, y1 - y0), sky_top.lerp(sky_bottom, float(i) / (bands - 1)))
	if use_starfield:
		return
	var rng := Seeds.rng(star_seed, "menu_backdrop")
	for i in star_count:
		var p := Vector2(rng.randi_range(0, w - 1), rng.randi_range(0, horizon_y - 8))
		var c := star_color
		c.a = rng.randf_range(0.35, 1.0)
		draw_rect(Rect2(p, Vector2.ONE), c)


## Aurora and ice, drawn over the stars (on the Foreground child).
func _draw_foreground() -> void:
	var w := int(size.x)
	var h := int(size.y)
	var fg := _foreground
	# aurora: a stepped sine ribbon
	for x in range(0, w, 2):
		var mid := aurora_y + int(round(sin(x * 0.012) * 18.0 + sin(x * 0.031) * 6.0))
		fg.draw_rect(Rect2(x, mid - 10, 2, 20), aurora_color)
		fg.draw_rect(Rect2(x, mid - 4, 2, 8), aurora_color)
	# far ice ridge, then the near shelf with a snow cap on top
	for x in range(0, w, 4):
		var ridge := horizon_y - 10 - int(round(absf(sin(x * 0.02)) * 14.0 + sin(x * 0.007) * 6.0))
		fg.draw_rect(Rect2(x, ridge, 4, horizon_y - ridge + 1), ice_far)
	fg.draw_rect(Rect2(0, horizon_y, w, h - horizon_y), ice_near)
	fg.draw_rect(Rect2(0, horizon_y, w, 2), ice_cap)
