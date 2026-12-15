class_name CodexBlockView
extends RefCounted
## Turns a CodexBlock into the Control that draws it. The views are built at runtime because
## pages are data: the saved CodexScreen tree holds the empty %Blocks box they go into.

const TableView := preload("res://ui/main_menu/codex/views/codex_table_view.gd")
const BarsView := preload("res://ui/main_menu/codex/views/codex_bars_view.gd")
const FlowView := preload("res://ui/main_menu/codex/views/codex_flow_view.gd")


## A VBox with the block's heading, its body and its caption. width = room on the page.
static func make(block: CodexBlock, look: CodexLook, width: int) -> Control:
	var box := VBoxContainer.new()
	box.name = block.get_script().get_global_name().trim_prefix("Codex")
	box.add_theme_constant_override("separation", 3)
	if not block.heading.is_empty():
		var h := label(block.heading.to_upper(), look.heading_color)
		h.theme_type_variation = &"Heading"
		h.name = "Heading"
		box.add_child(h)
	var body := _body(block, look, width)
	body.name = "Body"
	box.add_child(body)
	if not block.caption.is_empty():
		var c := label(block.caption, look.dim_color, width)
		c.name = "Caption"
		box.add_child(c)
	return box


static func _body(block: CodexBlock, look: CodexLook, width: int) -> Control:
	if block is CodexTable:
		return TableView.new().setup(block, look, width)
	if block is CodexBars:
		return BarsView.new().setup(block, look, width)
	if block is CodexFlow:
		return FlowView.new().setup(block, look, width)
	if block is CodexStats:
		return _stats(block, look, width)
	if block is CodexText:
		return label(block.text, look.text_color, width)
	return label("(unknown block type)", look.marker_color, width)


## Big-number tiles in a row; they wrap if there are many.
static func _stats(block: CodexStats, look: CodexLook, width: int) -> Control:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	flow.custom_minimum_size.x = width
	for i in block.values.size():
		var tile := PanelContainer.new()
		tile.name = "Tile%d" % i
		tile.add_theme_stylebox_override("panel", box_style(look, look.fill_color, 4, 3))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		var value := label(block.values[i], look.number_color)
		value.theme_type_variation = &"Heading"
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var cap := label(block.labels[i] if i < block.labels.size() else "", look.dim_color)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(value)
		v.add_child(cap)
		tile.add_child(v)
		flow.add_child(tile)
	return flow


## A label at the theme's native 8 px. width > 0 wraps the text to that width.
static func label(text: String, color: Color, width := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	if width > 0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = width
	return l


static func box_style(look: CodexLook, fill: Color, pad_x := 3, pad_y := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = look.line_color
	s.set_border_width_all(1)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s
