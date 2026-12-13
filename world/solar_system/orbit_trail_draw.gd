class_name OrbitTrailDraw
extends Node2D
## The home planet's trail in OrbitView (Planets team): a wide, wind-blown streak along the
## orbit behind the planet, so you can tell which way it is going.
##
## Pixel art rules: it is rasterised one screen pixel at a time (no anti-aliased lines, no
## scaling), and brightness is quantised to a few levels with an ordered (Bayer) dither, so its
## pixels are the same size and style as every other pixel on the wall screen.
##
## Wind: the trail is split into lanes across its width; each lane has gusts that travel down
## the trail, and the whole tail sways side to side, more towards the end.
##
## OrbitView projects the trail every frame and calls show_trail() with samples
## Vector4(screen x, screen y, width px, u), where u = 0 at the planet and 1 at the tail
## (width <= 0 means the point is behind the camera). The pixels are rebuilt at redraw_fps.

const BAYER_4 := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

## Colour at the planet (bright) and at the tail (faded). Alpha is the peak opacity.
var head_color := Color(0.82, 0.94, 1.0, 0.95)
var tail_color := Color(0.4, 0.62, 0.95, 0.6)
## Brightness steps (fewer = chunkier pixel art).
var levels := 4
## Lanes across the trail that gust on their own.
var lanes := 3
## Wind: how fast gusts run down the trail (px/s), gust length (px) and sideways sway (0..1 of
## the half-width, at the tail).
var gust_speed := 38.0
var gust_length := 22.0
var sway := 0.45
## Minimum gust at the centre line (fading out to the edges), so the core never goes dark.
var core := 0.75
## How often the pixels are rebuilt. Lower is cheaper and steppier, like hand-made animation.
var redraw_fps := 20.0
## Widest the trail may get (px), to keep it a trail and not a wall.
var max_width_px := 40.0

var _samples := PackedVector4Array()
var _home := Vector2.ZERO
var _home_radius := 0.0
var _time := 0.0
var _since_redraw := 1.0
var _pixels := {}   # Vector2i -> brightness 0..1


func show_trail(samples: PackedVector4Array, home: Vector2, home_radius: float) -> void:
	_samples = samples
	_home = home
	_home_radius = home_radius


func _process(delta: float) -> void:
	_time += delta
	_since_redraw += delta
	if _since_redraw >= 1.0 / maxf(1.0, redraw_fps):
		_since_redraw = 0.0
		_rasterise()
		queue_redraw()


func _rasterise() -> void:
	_pixels.clear()
	var arc := 0.0   # px travelled along the trail from the planet
	for i in range(1, _samples.size()):
		var a := _samples[i - 1]
		var b := _samples[i]
		if a.z <= 0.0 or b.z <= 0.0:
			continue
		var pa := Vector2(a.x, a.y)
		var pb := Vector2(b.x, b.y)
		var seg := pa.distance_to(pb)
		if seg > 400.0:      # passes right by the camera: skip
			continue
		var normal := (pb - pa).orthogonal().normalized() if seg > 0.001 else Vector2.UP
		var steps := maxi(1, ceili(seg))
		for j in steps:
			var f := float(j) / steps
			var c := pa.lerp(pb, f)
			var u := lerpf(a.w, b.w, f)
			var half := minf(lerpf(a.z, b.z, f), max_width_px) * 0.5
			var s := arc + seg * f
			_stamp(c, normal, half, u, s)
		arc += seg


## One cross-section of the trail at centre [param c].
func _stamp(c: Vector2, normal: Vector2, half: float, u: float, s: float) -> void:
	var fade := pow(1.0 - u, 1.4)
	if fade <= 0.01:
		return
	half = maxf(0.6, half * (1.0 - 0.35 * u))          # narrows a little towards the tail
	var shift := sin(s / (gust_length * 3.0) - _time * 1.6) * sway * half * u
	var reach := ceili(half)
	for k in range(-reach, reach + 1):
		var across := float(k) / half                  # -1 .. 1 across the trail
		if absf(across) > 1.0:
			continue
		var lane := floori((across + 1.0) * 0.5 * lanes * 0.999)
		var gust := 0.55 + 0.45 * sin((s - _time * gust_speed) / gust_length * TAU * 0.5 + lane * 2.4)
		gust = maxf(gust, core * (1.0 - absf(across)))
		var bright := (1.0 - across * across) * fade * gust
		var p := Vector2i((c + normal * (k + shift)).floor())
		if Vector2(p).distance_to(_home) < _home_radius:
			continue      # the planet is in front of its own trail
		if bright > _pixels.get(p, 0.0):
			_pixels[p] = bright


func _draw() -> void:
	for p: Vector2i in _pixels:
		var bright: float = _pixels[p]
		var threshold: float = BAYER_4[(p.y & 3) * 4 + (p.x & 3)] / 16.0
		var level := floorf(bright * levels + threshold) / levels
		if level <= 0.0:
			continue
		var col := tail_color.lerp(head_color, level)
		col.a *= minf(1.0, level)
		draw_rect(Rect2(Vector2(p), Vector2.ONE), col)
