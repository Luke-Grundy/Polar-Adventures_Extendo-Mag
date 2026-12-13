class_name OrbitPathDraw
extends Node2D
## Draws the home planet's orbit in OrbitView: a dotted path line along the whole orbit and a
## fading trail behind the planet, so you can tell which way it is going (Planets team).
## OrbitView projects the points every frame and passes them to show_path(); this node only draws.
## Points are (screen x, screen y, depth); depth <= 0 means behind the camera (skipped).

var _path := PackedVector3Array()
var _trail := PackedVector3Array()
var _home_radius := 56.0
var _path_color := Color.WHITE
var _spacing := 6.0
var _trail_color := Color.WHITE
var _trail_width := 6.0
var _sun := Vector3(0, 0, -1)   # star (screen x, screen y, depth); far-side dots hide behind it
var _sun_radius := 0.0


func show_path(path: PackedVector3Array, trail: PackedVector3Array, home_radius: float,
		path_color: Color, spacing: float, trail_color: Color, trail_width: float) -> void:
	_path = path
	_trail = trail
	_home_radius = home_radius
	_path_color = path_color
	_spacing = maxf(2.0, spacing)
	_trail_color = trail_color
	_trail_width = trail_width
	queue_redraw()


## The star, so the far side of the orbit can pass behind it.
func set_sun(sun: Vector3, radius: float) -> void:
	_sun = sun
	_sun_radius = radius


func _draw() -> void:
	if _path.is_empty():
		return
	var home := Vector2(_path[0].x, _path[0].y)   # path starts at the planet
	# --- dotted path: walk along the projected orbit and drop a dot every _spacing px
	var carry := 0.0
	for i in range(1, _path.size()):
		var a := _path[i - 1]
		var b := _path[i]
		if a.z <= 0.0 or b.z <= 0.0:
			continue
		var pa := Vector2(a.x, a.y)
		var pb := Vector2(b.x, b.y)
		var seg := pa.distance_to(pb)
		if seg > 400.0:      # very close to the camera: the segment flies off screen
			continue
		var d := _spacing - carry
		while d <= seg:
			var p := pa.lerp(pb, d / seg).floor()
			var behind_sun := b.z > _sun.z and _sun.z > 0.0 and p.distance_to(Vector2(_sun.x, _sun.y)) < _sun_radius + 2.0
			if p.distance_to(home) > _home_radius + 2.0 and not behind_sun:
				draw_rect(Rect2(p, Vector2.ONE * 2.0), _path_color)
			d += _spacing
		carry = seg - (d - _spacing)
	# --- trail: thick and bright at the planet, thin and faded at the tail
	var n := _trail.size()
	for i in range(1, n):
		var a := _trail[i - 1]
		var b := _trail[i]
		if a.z <= 0.0 or b.z <= 0.0:
			continue
		var f := 1.0 - float(i) / n                 # 1 at the planet, 0 at the tail
		var c := _trail_color
		c.a *= f * f
		var w := maxf(1.0, roundf(_trail_width * f))
		draw_line(Vector2(a.x, a.y).floor(), Vector2(b.x, b.y).floor(), c, w, false)
