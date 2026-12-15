extends VBoxContainer
## Draws a CodexTable: a header row and striped rows. Column widths fit the text; if the table
## is wider than the page, the widest columns shrink and their text wraps.

const CELL_PAD := 3
const MIN_COL := 36

var table: CodexTable
var look: CodexLook


func setup(t: CodexTable, l: CodexLook, width: int) -> Control:
	table = t
	look = l
	add_theme_constant_override("separation", 0)
	var widths := _column_widths(width)
	_add_row(table.columns, widths, look.header_fill_color, look.heading_color, "Header")
	for r in table.rows.size():
		var fill := look.row_alt_color if r % 2 == 1 else Color(0, 0, 0, 0)
		_add_row(table.cells(r), widths, fill, look.text_color, "Row%d" % r)
	return self


func _column_widths(width: int) -> PackedInt32Array:
	var font := ThemeDB.fallback_font
	var theme_font: Font = _theme_font()
	if theme_font:
		font = theme_font
	var n := table.columns.size()
	var widths := PackedInt32Array()
	widths.resize(n)
	for c in n:
		widths[c] = _text_w(font, table.columns[c])
	for r in table.rows.size():
		var cells := table.cells(r)
		for c in mini(n, cells.size()):
			widths[c] = maxi(widths[c], _text_w(font, cells[c]))
	for c in n:
		widths[c] = maxi(widths[c] + CELL_PAD * 2, MIN_COL)
	# Shrink the widest column a pixel at a time until the table fits the page.
	var total := 0
	for w in widths:
		total += w
	while total > width:
		var widest := 0
		for c in n:
			if widths[c] > widths[widest]:
				widest = c
		if widths[widest] <= MIN_COL:
			break
		widths[widest] -= 1
		total -= 1
	# Give spare room to the last column so the stripes reach the page edge.
	if total < width:
		widths[n - 1] += width - total
	return widths


func _add_row(cells: PackedStringArray, widths: PackedInt32Array, fill: Color, color: Color, row_name: String) -> void:
	var panel := PanelContainer.new()
	panel.name = row_name
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	panel.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	for c in widths.size():
		var l := Label.new()
		l.text = cells[c] if c < cells.size() else ""
		l.add_theme_color_override("font_color", color)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = widths[c] - CELL_PAD * 2
		var margin := MarginContainer.new()
		margin.add_theme_constant_override("margin_left", CELL_PAD)
		margin.add_theme_constant_override("margin_right", CELL_PAD)
		margin.add_theme_constant_override("margin_top", 1)
		margin.add_theme_constant_override("margin_bottom", 1)
		margin.add_child(l)
		row.add_child(margin)
	panel.add_child(row)
	add_child(panel)


func _theme_font() -> Font:
	var theme: Theme = load("res://ui/theme/pixel_text_theme.tres")
	return theme.default_font if theme else null


static func _text_w(font: Font, text: String) -> int:
	return ceili(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x)
