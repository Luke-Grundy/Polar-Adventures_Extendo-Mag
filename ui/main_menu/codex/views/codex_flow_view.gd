extends Control
## Draws a CodexFlow: boxes joined by arrows, left to right, wrapping onto new rows. A wrapped
## row is joined by an elbow arrow; loop_to draws a return arrow under the whole diagram.

const FONT_SIZE := 8
const LINE := 9  ## pixel pitch of one text line inside a box
const PAD := 4
const ROW_GAP := 14

var flow: CodexFlow
var look: CodexLook
var font: Font
var boxes: Array[Rect2i] = []
var details: Array[PackedStringArray] = []
var rows := PackedInt32Array()  ## row index of each box


func setup(f: CodexFlow, l: CodexLook, width: int) -> Control:
	flow = f
	look = l
	font = load("res://ui/theme/pixel_text_theme.tres").default_font
	_layout(width)
	return self


func _layout(width: int) -> void:
	var sizes: Array[Vector2i] = []
	for i in flow.steps.size():
		var title_w := _w(flow.title_of(i))
		var inner := maxi(title_w, mini(_w(flow.detail_of(i)), look.flow_box_max))
		inner = mini(inner, width - PAD * 2)
		var lines := _wrap(flow.detail_of(i), inner)
		details.append(lines)
		sizes.append(Vector2i(inner + PAD * 2, PAD + LINE + lines.size() * LINE + PAD - 1))
	# Pack boxes into rows.
	var x := 0
	var y := 0
	var row_h := 0
	var row_start := 0
	var row := 0
	for i in sizes.size():
		if x > 0 and x + sizes[i].x > width:
			_center_row(row_start, i, row_h)
			y += row_h + ROW_GAP
			x = 0
			row_h = 0
			row_start = i
			row += 1
		rows.append(row)
		boxes.append(Rect2i(Vector2i(x, y), sizes[i]))
		x += sizes[i].x + look.flow_gap
		row_h = maxi(row_h, sizes[i].y)
	_center_row(row_start, sizes.size(), row_h)
	var h := y + row_h
	if flow.loop_to >= 0:
		h += 14
	custom_minimum_size = Vector2(width, h + 1)


## Vertically centre the boxes of one row on the row's tallest box.
func _center_row(from: int, to: int, row_h: int) -> void:
	for i in range(from, to):
		boxes[i].position.y += (row_h - boxes[i].size.y) / 2


func _draw() -> void:
	var ascent := int(font.get_ascent(FONT_SIZE))
	for i in boxes.size():
		var b := boxes[i]
		draw_rect(b, look.fill_color)
		draw_rect(b, look.line_color, false, 1.0)
		draw_string(font, Vector2(b.position.x + PAD, b.position.y + PAD + ascent - 1), flow.title_of(i),
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, look.heading_color)
		for li in details[i].size():
			draw_string(font, Vector2(b.position.x + PAD, b.position.y + PAD + ascent - 1 + LINE * (li + 1)),
				details[i][li], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, look.text_color)
		if i + 1 < boxes.size():
			_join(b, boxes[i + 1], rows[i] == rows[i + 1])
	if flow.loop_to >= 0 and boxes.size() > 0:
		_loop(boxes[boxes.size() - 1], boxes[flow.loop_to])


func _join(a: Rect2i, b: Rect2i, same_row: bool) -> void:
	if same_row:
		# Same row: straight arrow between the boxes.
		var y := a.get_center().y
		_hline(a.end.x + 1, b.position.x - 2, y)
		_arrow_right(b.position.x - 2, y)
	else:
		# Next row: down from a, across, down into b.
		var ax := a.get_center().x
		var mid := b.position.y - ROW_GAP / 2
		_vline(ax, a.end.y + 1, mid)
		_hline(mini(ax, b.get_center().x), maxi(ax, b.get_center().x), mid)
		_vline(b.get_center().x, mid, b.position.y - 2)
		_arrow_down(b.get_center().x, b.position.y - 2)


func _loop(last: Rect2i, target: Rect2i) -> void:
	var bottom := int(custom_minimum_size.y) - 6
	var lx := last.get_center().x
	var tx := target.get_center().x
	_vline(lx, last.end.y + 1, bottom)
	_hline(mini(lx, tx), maxi(lx, tx), bottom)
	_vline(tx, target.end.y + 2, bottom)
	_arrow_up(tx, target.end.y + 2)
	if not flow.loop_label.is_empty():
		var w := _w(flow.loop_label) + 4
		var cx := (lx + tx) / 2 - w / 2
		draw_rect(Rect2(cx, bottom - 4, w, 9), Color(0.01, 0.03, 0.07))
		draw_string(font, Vector2(cx + 2, bottom - 4 + int(font.get_ascent(FONT_SIZE)) - 1), flow.loop_label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, look.dim_color)


func _hline(x0: int, x1: int, y: int) -> void:
	draw_rect(Rect2(x0, y, x1 - x0 + 1, 1), look.line_color)


func _vline(x: int, y0: int, y1: int) -> void:
	draw_rect(Rect2(x, y0, 1, y1 - y0 + 1), look.line_color)


func _arrow_right(x: int, y: int) -> void:
	for k in 3:
		draw_rect(Rect2(x - k, y - k, 1, k * 2 + 1), look.line_color)


func _arrow_down(x: int, y: int) -> void:
	for k in 3:
		draw_rect(Rect2(x - k, y - k, k * 2 + 1, 1), look.line_color)


func _arrow_up(x: int, y: int) -> void:
	for k in 3:
		draw_rect(Rect2(x - k, y + k, k * 2 + 1, 1), look.line_color)


## Greedy word wrap to max_w pixels.
func _wrap(text: String, max_w: int) -> PackedStringArray:
	var lines := PackedStringArray()
	if text.is_empty():
		return lines
	var line := ""
	for word in text.split(" ", false):
		var trial := word if line.is_empty() else line + " " + word
		if _w(trial) > max_w and not line.is_empty():
			lines.append(line)
			line = word
		else:
			line = trial
	lines.append(line)
	return lines


func _w(t: String) -> int:
	return ceili(font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
