class_name LensFlareDraw
extends Node2D
## Subtle lens flare for the star in OrbitView (Planets team): a soft glow round the star, a
## flare *shape* (LensFlareShape: rays, halo ring, dashes, sparkles; with no shape it is the
## original thin horizontal streak), and a few faint "ghost" discs along the line from the star
## through the screen centre, like light bouncing inside a camera lens. Drawn additively in
## hard-edged pixels so it stays pixel art. OrbitView calls show_flare() every frame.
##
## Preview every shape side by side: open world/solar_system/flare_shapes/flare_preview.tscn.

## Ghosts: (distance along star -> centre line, where 1 = the centre; radius as a fraction of the
## star's diameter; brightness).
const GHOSTS := [
	Vector3(0.55, 0.18, 0.5),
	Vector3(1.35, 0.32, 0.35),
	Vector3(1.75, 0.12, 0.6),
	Vector3(2.25, 0.5, 0.22),
]
const GHOST_TINTS := [Color(1.0, 0.75, 0.45), Color(0.55, 0.85, 1.0), Color(1.0, 0.95, 0.7), Color(0.7, 0.6, 1.0)]
## Brightness steps the shape's pixels are rounded to (pixel-art banding, not smooth fades).
const LEVELS := 4
## Rays and rings are drawn this much brighter than the glow (they are thin, so they need it to
## read at 1 px; the shape's own brightness values scale on top).
const SHAPE_GAIN := 1.8

## The shape drawn over the glow. Empty = the original horizontal streak only.
@export var shape: LensFlareShape
## Shape animation (spin, twinkle) is stepped at this rate, like hand-made animation.
@export var redraw_fps := 12.0
## Draw the ghost discs (the preview scene turns them off so shapes can sit side by side).
@export var show_ghosts := true

var _on := false
var _star := Vector2.ZERO
var _centre := Vector2.ZERO
var _diameter := 20.0
var _color := Color.WHITE
var _strength := 0.35
var _time := 0.0
var _pixels := {}   # Vector2i -> Color (alpha = brightness), rebuilt each draw


func _ready() -> void:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat


func _process(delta: float) -> void:
	var before := floorf(_time * redraw_fps)
	_time += delta
	# only redraw on a new animation step, and only if the shape moves at all
	if shape and (shape.spin_speed != 0.0 or shape.twinkle > 0.0) and floorf(_time * redraw_fps) != before:
		queue_redraw()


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
	if shape == null or shape.keep_streak:
		_draw_streak(k)
	if shape:
		_rasterise_shape(k)
		for p: Vector2i in _pixels:
			draw_rect(Rect2(Vector2(p), Vector2.ONE), _pixels[p])
	if show_ghosts:
		_draw_ghosts(k)


## The original flare: one bright pixel row, two fainter rows either side.
func _draw_streak(k: float) -> void:
	var half := _diameter * 3.0
	draw_rect(Rect2(_star + Vector2(-half, 0).floor(), Vector2(half * 2.0, 1.0)), _faded(_color, 0.45 * k))
	draw_rect(Rect2(_star + Vector2(-half * 0.6, -1).floor(), Vector2(half * 1.2, 1.0)), _faded(_color, 0.18 * k))
	draw_rect(Rect2(_star + Vector2(-half * 0.6, 1).floor(), Vector2(half * 1.2, 1.0)), _faded(_color, 0.18 * k))


## Ghost discs along the star -> centre line.
func _draw_ghosts(k: float) -> void:
	var axis := _centre - _star
	for i in GHOSTS.size():
		var g: Vector3 = GHOSTS[i]
		var pos := (_star + axis * g.x).floor()
		var r := maxf(1.0, roundf(_diameter * g.y))
		draw_circle(pos, r, _faded(GHOST_TINTS[i], 0.16 * g.z * k * 2.0), true, -1.0, false)
		draw_circle(pos, r, _faded(GHOST_TINTS[i], 0.3 * g.z * k), false, 1.0, false)   # brighter rim


# --- shape pixels -------------------------------------------------------------------------------

func _rasterise_shape(k: float) -> void:
	_pixels.clear()
	var s := shape
	k *= SHAPE_GAIN
	var t := floorf(_time * redraw_fps) / maxf(1.0, redraw_fps)   # stepped animation time
	var base_col := _color * s.tint
	var centre := _star.floor() + Vector2(0.5, 0.5)
	var turn := deg_to_rad(s.ray_angle + s.spin_speed * t)
	if s.align_to_centre and (_centre - _star).length() > 1.0:
		turn += (_centre - _star).angle()
	# rays
	for i in s.ray_count:
		var ang := turn + TAU * i / s.ray_count
		var length := s.ray_length * (s.alt_ray_length if i % 2 == 1 else 1.0)
		length *= 1.0 - s.ray_jitter * _hash01(i, 1)
		if s.twinkle > 0.0:
			length *= 1.0 - s.twinkle * 0.5 * (0.5 + 0.5 * sin(t * (2.0 + 3.0 * _hash01(i, 2)) + 6.0 * _hash01(i, 3)))
		var col := _ray_colour(base_col, i)
		_ray(centre, ang, _diameter * 0.35, _diameter * length, s.ray_width, s.ray_brightness * k, col, false)
	# halo ring(s)
	if s.ring_radius > 0.0:
		_ring(centre, _diameter * s.ring_radius, turn, s.ring_brightness * k, base_col)
		if s.inner_ring > 0.0:
			_ring(centre, _diameter * s.ring_radius * s.inner_ring, -turn * 0.5, s.ring_brightness * 0.7 * k, base_col)
	# detached dashes, sitting between the rays
	for i in s.dash_count:
		var ang := turn + TAU * (i + 0.5) / s.dash_count + 0.3 * (_hash01(i, 4) - 0.5)
		var from := _diameter * s.dash_distance * (0.85 + 0.3 * _hash01(i, 5))
		_ray(centre, ang, from, from + _diameter * s.dash_length, 1, s.ray_brightness * 0.6 * k, _ray_colour(base_col, i + 1), true)
	# sparkles: tiny 4-point stars round the sun, each twinkling on its own
	for i in s.sparkle_count:
		var ang := TAU * _hash01(i, 6)
		var dist := _diameter * s.sparkle_distance * lerpf(0.5, 1.0, _hash01(i, 7))
		var p := (centre + Vector2.from_angle(ang) * dist).floor()
		var flick := 1.0 if s.twinkle <= 0.0 else 0.55 + 0.45 * sin(t * 4.0 + 6.0 * _hash01(i, 8))
		var size := maxi(1, roundi(s.sparkle_size * (0.6 + 0.4 * _hash01(i, 9))))
		_sparkle(Vector2i(p), size, s.ray_brightness * flick * k, base_col)


## A spike from radius r0 to r1 round the centre. Fades towards the tip (or towards both ends for
## a dash); a wide ray tapers to 1 px.
func _ray(centre: Vector2, ang: float, r0: float, r1: float, width: int, bright: float, col: Color, dash: bool) -> void:
	var dir := Vector2.from_angle(ang)
	var side := dir.orthogonal()
	var steps := int(ceilf(r1 - r0))
	for n in steps + 1:
		var u := float(n) / maxf(1.0, steps)
		var fade := (1.0 - absf(u * 2.0 - 1.0)) if dash else 1.0 - u
		var w := maxi(1, ceili(width * (1.0 - u * 1.5)))
		var p := centre + dir * lerpf(r0, r1, u)
		for o in w:
			var off := float(o) - (w - 1) * 0.5
			_plot(p + side * off, bright * fade * (1.0 if absf(off) < 0.6 else 0.55), col)


## A halo circle, whole or broken into arcs.
func _ring(centre: Vector2, radius: float, turn: float, bright: float, col: Color) -> void:
	if radius < 2.0:
		return
	var steps := int(ceilf(TAU * radius))
	var arcs := shape.ring_arcs
	for n in steps:
		var a := TAU * n / steps
		if arcs > 0:
			var share := fposmod(a - turn, TAU) / (TAU / arcs)
			var frac := share - floorf(share)
			if frac > shape.ring_arc_fill:
				continue
		_plot(centre + Vector2.from_angle(a) * radius, bright, col)


## Tiny plus-shaped star: bright centre pixel, arms fading out.
func _sparkle(p: Vector2i, size: int, bright: float, col: Color) -> void:
	_plot(Vector2(p) + Vector2(0.5, 0.5), bright, col)
	for d in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
		for n in range(1, size + 1):
			_plot(Vector2(p + d * n) + Vector2(0.5, 0.5), bright * (1.0 - float(n) / (size + 1)), col)


## Adds one pixel, keeping the brightest value where shapes overlap, rounded to LEVELS steps.
func _plot(pos: Vector2, bright: float, col: Color) -> void:
	var a := ceilf(clampf(bright, 0.0, 1.0) * LEVELS) / LEVELS
	if a <= 0.0:
		return
	var key := Vector2i(floori(pos.x), floori(pos.y))
	if _pixels.has(key) and _pixels[key].a >= a:
		return
	_pixels[key] = Color(col.r, col.g, col.b, a)


func _ray_colour(base: Color, i: int) -> Color:
	if not shape.prismatic:
		return base
	return base.lerp(GHOST_TINTS[i % GHOST_TINTS.size()], 0.5)


## Fixed pseudo-random 0..1 per (index, salt): the same shape always looks the same. This is
## look-only variation inside one shape, not world content, so it does not use WorldSeed.
static func _hash01(i: int, salt: int) -> float:
	return float(posmod(hash([i, salt, 7919]), 10007)) / 10007.0


static func _faded(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, clampf(a, 0.0, 1.0))
