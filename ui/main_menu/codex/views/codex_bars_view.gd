extends Control
## Draws a CodexBars chart in whole pixels: label column, bar, value. An optional marker line
## (a budget or target) is drawn across every bar.

const FONT_SIZE := 8
const LABEL_MAX := 150

var chart: CodexBars
var look: CodexLook
var font: Font
var label_w := 0
var value_w := 0


func setup(c: CodexBars, l: CodexLook, width: int) -> Control:
	chart = c
	look = l
	font = load("res://ui/theme/pixel_text_theme.tres").default_font
	for t in chart.labels:
		label_w = maxi(label_w, _w(t))
	label_w = mini(label_w, LABEL_MAX) + 6
	for v in chart.values:
		value_w = maxi(value_w, _w(_fmt(v)))
	value_w += 6
	var rows := chart.labels.size()
	var extra := 10 if chart.marker > 0.0 else 0
	custom_minimum_size = Vector2(width, rows * look.bar_pitch + extra)
	return self


func _draw() -> void:
	var x0 := label_w
	var span := int(size.x) - label_w - value_w
	var end := chart.scale_end()
	var ascent := int(font.get_ascent(FONT_SIZE))
	for i in chart.labels.size():
		var y := i * look.bar_pitch
		var text_y := y + ascent
		draw_string(font, Vector2(0, text_y), chart.labels[i], HORIZONTAL_ALIGNMENT_LEFT, LABEL_MAX, FONT_SIZE, look.text_color)
		# Track, then the bar, then the value.
		var bar_y := y + int((look.bar_pitch - look.bar_height) / 2.0) - 1
		draw_rect(Rect2(x0, bar_y, span, look.bar_height), look.row_alt_color)
		var v: float = chart.values[i] if i < chart.values.size() else 0.0
		var w := clampi(roundi(span * v / end), 0, span)
		draw_rect(Rect2(x0, bar_y, w, look.bar_height), look.bar_color(chart.color))
		draw_rect(Rect2(x0, bar_y, w, 1), look.bar_color(chart.color).lightened(0.35))
		draw_string(font, Vector2(x0 + w + 3, text_y), _fmt(v), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, look.number_color)
	if chart.marker > 0.0:
		var mx := x0 + clampi(roundi(span * chart.marker / end), 0, span)
		var bottom := chart.labels.size() * look.bar_pitch
		for yy in range(0, bottom, 2):
			draw_rect(Rect2(mx, yy, 1, 1), look.marker_color)
		var tag := chart.marker_label if not chart.marker_label.is_empty() else _fmt(chart.marker)
		var tx := clampi(mx - _w(tag) / 2, 0, int(size.x) - _w(tag))
		draw_string(font, Vector2(tx, bottom + ascent + 1), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, look.marker_color)


func _fmt(v: float) -> String:
	var s := str(int(v)) if is_equal_approx(v, roundf(v)) else ("%.2f" % v).rstrip("0")
	return s + chart.unit


func _w(t: String) -> int:
	return ceili(font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
