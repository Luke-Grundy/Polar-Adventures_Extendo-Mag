class_name CodexScreen
extends Control
## The Systems codex: every game system as a page of tables, charts and diagrams, read from
## data/codex/*.tres (CodexPage). Opened from the main menu's Systems button; emits `closed`
## on BACK or Esc and the menu frees it. Run this scene alone (F6) to browse the pages.
##
## Add a page: duplicate any data/codex/*.tres, change id/title/blocks in the Inspector. The
## list, filter and page view pick it up with no code change.

signal closed

@export_group("Pages")
## Folder scanned for CodexPage resources.
@export_dir var pages_dir := "res://data/codex"
## Page shown first (its id). Empty = the first page in the list.
@export var start_page: StringName
## Sidebar order of categories. Categories not listed here come after, A to Z.
@export var category_order := PackedStringArray(["Overview", "World", "Trail", "Rover", "Rendering", "Art", "Story", "Tools"])

@export_group("Look")
## Colours and spacing for every table, chart and diagram (codex_look.tres).
@export var look: CodexLook
## Width the sidebar keeps for page titles.
@export var sidebar_width := 148

var pages: Array[CodexPage] = []
var current: CodexPage
var _buttons := {}  ## page id -> Button
var _shown_width := -1

@onready var _filter: LineEdit = %Filter
@onready var _back: Button = %BackButton
@onready var _sidebar: ScrollContainer = %Sidebar
@onready var _list: VBoxContainer = %PageList
@onready var _title: Label = %PageTitle
@onready var _meta: Label = %PageMeta
@onready var _summary: Label = %PageSummary
@onready var _scroll: ScrollContainer = %PageScroll
@onready var _blocks: VBoxContainer = %Blocks
@onready var _files: Label = %PageFiles
@onready var _footer: Label = %Footer


func _ready() -> void:
	if look == null:
		look = CodexLook.new()
	_sidebar.custom_minimum_size.x = sidebar_width
	_blocks.add_theme_constant_override("separation", look.block_gap)
	_back.pressed.connect(close)
	_filter.text_changed.connect(func(_t): _build_list())
	_scroll.resized.connect(_on_page_resized)
	load_pages()
	_build_list()
	var first := find_page(start_page) if start_page != &"" else null
	if first == null and not visible_pages().is_empty():
		first = visible_pages()[0]
	if first:
		show_page.call_deferred(first.id)
	_footer.text = "UP/DOWN page   WHEEL scroll   ESC back   %d pages in %s" % [pages.size(), pages_dir.trim_prefix("res://")]


## Loads every CodexPage in pages_dir, sorted by category, then order, then title.
func load_pages() -> void:
	pages.clear()
	var files := Array(ResourceLoader.list_directory(pages_dir))
	files.sort()
	for file_name in files:
		if file_name.ends_with(".tres") or file_name.ends_with(".res"):
			var res := load(pages_dir.path_join(file_name))
			if res is CodexPage:
				pages.append(res)
	pages.sort_custom(_page_before)


func find_page(id: StringName) -> CodexPage:
	for p in pages:
		if p.id == id:
			return p
	return null


## Pages that match the filter box (title, category, team or summary).
func visible_pages() -> Array[CodexPage]:
	var needle := _filter.text.strip_edges().to_lower() if _filter else ""
	var out: Array[CodexPage] = []
	for p in pages:
		if needle.is_empty() or needle in ("%s %s %s %s" % [p.title, p.category, p.team, p.summary]).to_lower():
			out.append(p)
	return out


func show_page(id: StringName) -> void:
	var page := find_page(id)
	if page == null:
		return
	current = page
	for pid in _buttons:
		_buttons[pid].set_pressed_no_signal(pid == id)
	_title.text = page.title.to_upper()
	var meta := PackedStringArray([page.category])
	if not page.team.is_empty():
		meta.append("owner: " + page.team)
	if not page.updated.is_empty():
		meta.append("checked " + page.updated)
	_meta.text = "   ".join(meta)
	_summary.text = page.summary
	_summary.visible = not page.summary.is_empty()
	_files.text = "FILES  " + "   ".join(page.files) if not page.files.is_empty() else ""
	_files.visible = not page.files.is_empty()
	_render_blocks()
	_scroll.scroll_vertical = 0
	if _buttons.has(id):
		_sidebar.ensure_control_visible(_buttons[id])


func close() -> void:
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif _filter.has_focus():
		return
	elif event.is_action_pressed("ui_down"):
		get_viewport().set_input_as_handled()
		_step(1)
	elif event.is_action_pressed("ui_up"):
		get_viewport().set_input_as_handled()
		_step(-1)
	elif event.is_action_pressed("ui_page_down"):
		_scroll.scroll_vertical += int(_scroll.size.y) - 20
	elif event.is_action_pressed("ui_page_up"):
		_scroll.scroll_vertical -= int(_scroll.size.y) - 20


func _step(dir: int) -> void:
	var list := visible_pages()
	if list.is_empty():
		return
	var at := list.find(current)
	show_page(list[clampi(at + dir, 0, list.size() - 1) if at >= 0 else 0].id)


## Rebuilds the sidebar: a dim category heading, then a button per page.
func _build_list() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_buttons.clear()
	var group := ButtonGroup.new()
	group.allow_unpress = false
	var last_category := ""
	for page in visible_pages():
		if page.category != last_category:
			last_category = page.category
			var head := CodexBlockView.label(page.category.to_upper(), look.dim_color)
			head.name = "Category_" + page.category.validate_node_name()
			if _list.get_child_count() > 0:
				head.custom_minimum_size.y = 14
				head.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			_list.add_child(head)
		var b := Button.new()
		b.name = "Page_" + String(page.id)
		b.text = page.title
		b.toggle_mode = true
		b.button_group = group
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.custom_minimum_size.x = sidebar_width - 10
		b.focus_mode = Control.FOCUS_NONE
		_style_list_button(b)
		b.button_pressed = current != null and page == current
		b.pressed.connect(show_page.bind(page.id))
		_list.add_child(b)
		_buttons[page.id] = b


func _style_list_button(b: Button) -> void:
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 4
	empty.content_margin_top = 1
	empty.content_margin_bottom = 1
	b.add_theme_stylebox_override("normal", empty)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var hover := CodexBlockView.box_style(look, look.row_alt_color, 4, 1)
	hover.set_border_width_all(0)
	b.add_theme_stylebox_override("hover", hover)
	var on := CodexBlockView.box_style(look, look.header_fill_color, 3, 1)
	on.set_border_width_all(0)
	on.border_width_left = 1
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	b.add_theme_color_override("font_pressed_color", look.heading_color)
	b.add_theme_color_override("font_hover_pressed_color", look.heading_color)
	b.add_theme_color_override("font_color", look.text_color)


func _render_blocks() -> void:
	for child in _blocks.get_children():
		_blocks.remove_child(child)
		child.queue_free()
	if current == null:
		return
	var width := _page_width()
	_shown_width = width
	for i in current.blocks.size():
		var block := current.blocks[i]
		if block == null:
			continue
		var view := CodexBlockView.make(block, look, width)
		view.name = "%02d_%s" % [i, view.name]
		_blocks.add_child(view)


## Room for blocks: the scroll area minus its scrollbar.
func _page_width() -> int:
	var w := int(_scroll.size.x) - 14
	return w if w > 100 else 440


func _on_page_resized() -> void:
	if current and _page_width() != _shown_width:
		_render_blocks()


func _page_before(a: CodexPage, b: CodexPage) -> bool:
	var ca := _category_rank(a.category)
	var cb := _category_rank(b.category)
	if ca != cb:
		return ca < cb
	if a.category != b.category:
		return a.category < b.category
	if a.order != b.order:
		return a.order < b.order
	return a.title < b.title


func _category_rank(category: String) -> int:
	var i := category_order.find(category)
	return i if i >= 0 else category_order.size()
