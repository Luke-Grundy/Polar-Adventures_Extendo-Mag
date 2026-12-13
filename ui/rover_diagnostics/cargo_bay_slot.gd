@tool
class_name CargoBaySlot
extends Control
## One cabin bay on the rover blueprint: outline, a fill gauge stacked in crate colours, the bay's
## short name and what's inside ("FOOD 200"). Click to select it.
##
## Place and size these nodes in the editor (Blueprint/Bays/<Name>); bay_id links each one to a
## CargoBay in data/rovers/<rover>.tres. The diagnostics screen pushes contents in with show_bay().

signal pressed(bay_id: StringName)

## Which CargoBay this slot shows (CargoBay.id in the rover's .tres).
@export var bay_id: StringName

@export_group("Look")
@export var line_color := Color(0.45, 0.85, 1.0, 0.9)
@export var fill_color := Color(0.1, 0.35, 0.55, 0.22)
@export var selected_color := Color(0.8, 0.97, 1.0, 1.0)
## Alpha of the crate-colour gauge.
@export_range(0.0, 1.0) var gauge_alpha := 0.9
## Height in pixels of the fill gauge along the bottom of the slot.
@export var gauge_height := 4
@export var text_size := 8
## Fill fraction where the gauge turns the warning colour (bay nearly full).
@export_range(0.0, 1.0) var full_warning := 0.95
@export var warning_color := Color("f08a3c")

var short_name := ""
var capacity := 1.0
## supply id -> amount
var contents: Dictionary = {}
## supply id -> space used (amount * bulk), for the gauge
var space: Dictionary = {}
## supply id -> crate colour, and display name for the text
var colors: Dictionary = {}
var names: Dictionary = {}
var selected := false:
	set(v):
		selected = v
		queue_redraw()
var _hover := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit(bay_id)
		accept_event()


## Updates what the slot shows. [param types] maps supply id -> SupplyType.
func show_bay(bay: CargoBay, bay_contents: Dictionary, types: Dictionary) -> void:
	short_name = bay.short_name if bay.short_name != "" else bay.display_name.to_upper()
	capacity = maxf(bay.capacity, 0.001)
	contents = bay_contents
	space.clear()
	for supply_id in contents:
		var t = types.get(supply_id)
		space[supply_id] = contents[supply_id] * (t.bulk if t else 1.0)
		colors[supply_id] = t.color if t else line_color
		names[supply_id] = t.display_name.to_upper() if t else String(supply_id).to_upper()
	tooltip_text = "%s\n%s" % [bay.display_name, bay.description]
	queue_redraw()


func used_fraction() -> float:
	var used := 0.0
	for s in space.values():
		used += s
	return used / capacity


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, fill_color if not _hover else Color(fill_color, fill_color.a * 1.8))
	# gauge: a strip along the bottom, one crate-colour band per supply by space used
	var strip := Rect2(2, size.y - 2 - gauge_height, size.x - 4, gauge_height)
	draw_rect(strip, Color(line_color, 0.12))
	var x := strip.position.x
	for supply_id in space:
		var w := floorf(strip.size.x * space[supply_id] / capacity)
		if w <= 0.0:
			continue
		draw_rect(Rect2(x, strip.position.y, w, strip.size.y), Color(colors[supply_id], gauge_alpha))
		x += w
	# outline (double when selected, warning colour when nearly full)
	var fraction := used_fraction()
	var edge := selected_color if selected else line_color
	if fraction >= full_warning:
		edge = warning_color
	draw_rect(r.grow(-0.5), edge, false)
	if selected:
		draw_rect(r.grow(1.5), Color(selected_color, 0.5), false)
	# text: name, then one line per supply with a crate swatch, fill % above the gauge
	var font := ThemeDB.fallback_font
	var line := text_size + 2
	var at := Vector2(3, 2 + text_size)
	draw_string(font, at, short_name, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, selected_color)
	if contents.is_empty():
		draw_string(font, at + Vector2(0, line), "EMPTY", HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, Color(line_color, 0.6))
	var row := 1
	for supply_id in contents:
		var y := at.y + line * row
		if y > strip.position.y - 1:
			break
		draw_rect(Rect2(3, y - text_size + 2, 5, 5), colors[supply_id])
		var label := "%s %d" % [names.get(supply_id, String(supply_id)), contents[supply_id]]
		if font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x > size.x - 14:
			label = "%d" % contents[supply_id]
		draw_string(font, Vector2(11, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, line_color)
		row += 1
	var pct := "%d%%" % roundi(fraction * 100.0)
	var w := font.get_string_size(pct, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
	draw_string(font, Vector2(size.x - w - 3, strip.position.y - 2), pct, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, edge)


## Text with a dark 1 px outline so it reads over the crate-colour gauge.
func _outlined(font: Font, at: Vector2, s: String, color: Color) -> void:
	draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, 2, Color(0.02, 0.06, 0.12, 0.85))
	draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, color)
