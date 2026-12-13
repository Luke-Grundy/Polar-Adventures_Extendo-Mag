@tool
class_name RoverBlueprint
extends Control
## Top-down x-ray of the expedition rover (the blue 8-wheel arctic truck), drawn with lines so it
## stays crisp at 640x480 and picks up the hologram look from the CanvasGroup it sits in.
##
## Children (saved in rover_diagnostics.tscn):
##   Bays        holder for CargoBaySlot nodes, one per CargoBay, placed over the cabin
##   Highlights  drawn on top of the bays: the parts the current tab is about, wheel readouts,
##               the scan line
##
## Everything is measured in metres from the rover's centre (x = right, z = forward, nose up the
## screen) and turned into pixels by to_px(), so the drawing matches the 3D rover in
## world/props/art_props.gd (_rover). Change px_per_m to scale the whole drawing.

enum Focus { CARGO, DRIVE, LIFE, POWER }

# --- tuning (Inspector) -----------------------------------------------------------------------

@export var focus: Focus = Focus.CARGO:
	set(v):
		focus = v
		_redraw_all()

@export_group("Scale")
## Pixels per metre. 64 fits the 5 m rover plus callouts in the 296x380 blueprint area.
@export var px_per_m := 64.0:
	set(v):
		px_per_m = v
		_redraw_all()
## Where the rover's centre sits inside this control, in pixels.
@export var rover_center := Vector2(124, 196):
	set(v):
		rover_center = v
		_redraw_all()

## Dimension callouts. The drawing is a schematic; these are the real truck's size
## (Modelling's haul-truck rover, assets/models/props/rover.tscn).
@export var length_label := "14 m"
@export var width_label := "8 m"

@export_group("Look")
@export var line_color := Color(0.45, 0.85, 1.0, 0.9)
## Lines of parts the current tab isn't about.
@export var dim_color := Color(0.45, 0.85, 1.0, 0.32)
@export var fill_color := Color(0.1, 0.35, 0.55, 0.16)
## Faint glow drawn under every bright line.
@export var glow_color := Color(0.45, 0.85, 1.0, 0.14)
@export var grid_color := Color(0.45, 0.85, 1.0, 0.06)
@export var grid_step := 16
## Warm accent for worn parts (Art & Design: warm colours only for danger).
@export var warning_color := Color("f08a3c")
## Wheels under this condition get the warning colour.
@export_range(0.0, 1.0) var wheel_warning := 0.8
@export var text_size := 8
## Seconds for the scan line to sweep top to bottom (0 = off).
@export var scan_seconds := 3.0

# --- data from the diagnostics screen ---------------------------------------------------------

## Wheel conditions 0..1 (RoverCondition.wheels), shown on the DRIVE tab.
var wheel_conditions: PackedFloat32Array = []:
	set(v):
		wheel_conditions = v
		_redraw_all()
## Crew aboard, drawn as dots in the seats and bunks on the LIFE tab.
var crew_aboard := 5:
	set(v):
		crew_aboard = v
		_redraw_all()

## Wheel centres (x, z) in metres, front to back, left then right. Matches art_props.gd.
const WHEEL_Z := [1.9, 0.2, -0.95, -2.1]
const WHEEL_X := 1.05
const WHEEL_HALF := Vector2(0.225, 0.55)

var _scan := 0.0


func _ready() -> void:
	if has_node("Highlights"):
		var h: Control = $Highlights
		if not h.draw.is_connected(_draw_highlights):
			h.draw.connect(_draw_highlights)
	set_process(not Engine.is_editor_hint() and scan_seconds > 0.0)


func _process(delta: float) -> void:
	_scan = fmod(_scan + delta / scan_seconds, 1.0)
	if has_node("Highlights"):
		$Highlights.queue_redraw()


## Metres (x right, z forward) to pixels in this control.
func to_px(x: float, z: float) -> Vector2:
	return (rover_center + Vector2(x, -z) * px_per_m).floor()


## A rect from two corners in metres (any order), in pixels. Used to place the bay slots.
func m_rect(x0: float, z0: float, x1: float, z1: float) -> Rect2:
	var a := to_px(minf(x0, x1), maxf(z0, z1))
	var b := to_px(maxf(x0, x1), minf(z0, z1))
	return Rect2(a, b - a)


func _redraw_all() -> void:
	queue_redraw()
	if is_inside_tree() and has_node("Highlights"):
		$Highlights.queue_redraw()


# --- base drawing (under the bays) ------------------------------------------------------------

func _draw() -> void:
	_draw_grid()
	var drive := focus == Focus.DRIVE
	# chassis rails and axles
	for side in [-0.55, 0.55]:
		_dashed(to_px(side, 2.3), to_px(side, -2.35), dim_color)
	for z in WHEEL_Z:
		draw_line(to_px(-WHEEL_X, z), to_px(WHEEL_X, z), dim_color)
	# wheels (bright on DRIVE, drawn again over the bays by _draw_highlights)
	for z in WHEEL_Z:
		for side in [-1, 1]:
			_wheel(side * WHEEL_X, z, line_color if drive else dim_color)
	# skirt, body, cab
	_box(-0.9, 2.2, 0.9, -2.4, dim_color, false)
	_box(-1.0, 1.25, 1.0, -2.35, line_color, true)
	_cab(line_color)
	# front bumper, headlights
	_box(-1.1, 2.55, 1.1, 2.37, line_color, false)
	for side in [-0.7, 0.7]:
		_box(side - 0.11, 2.36, side + 0.11, 2.3, line_color, true)
	# rear door
	draw_line(to_px(-0.5, -2.35) + Vector2(0, 2), to_px(0.5, -2.35) + Vector2(0, 2), line_color)
	_draw_dimensions()


func _draw_grid() -> void:
	if grid_step <= 0:
		return
	for x in range(0, int(size.x) + 1, grid_step):
		draw_line(Vector2(x + 0.5, 0), Vector2(x + 0.5, size.y), grid_color)
	for y in range(0, int(size.y) + 1, grid_step):
		draw_line(Vector2(0, y + 0.5), Vector2(size.x, y + 0.5), grid_color)


func _cab(color: Color) -> void:
	# cab with chamfered front corners and a windscreen line
	var pts := PackedVector2Array([
		to_px(-1.0, 1.25), to_px(-1.0, 2.15), to_px(-0.8, 2.35), to_px(0.8, 2.35),
		to_px(1.0, 2.15), to_px(1.0, 1.25)])
	draw_colored_polygon(pts, fill_color)
	_glow_polyline(pts, color)
	draw_line(to_px(-0.85, 2.05), to_px(0.85, 2.05), dim_color)  # windscreen base
	draw_line(to_px(-0.95, 1.25), to_px(0.95, 1.25), color)       # bulkhead


func _draw_dimensions() -> void:
	var font := ThemeDB.fallback_font
	# length, down the left side
	var top := to_px(-1.85, 2.55)
	var bottom := to_px(-1.85, -2.4)
	draw_line(top, bottom, dim_color)
	draw_line(top - Vector2(3, 0), top + Vector2(3, 0), dim_color)
	draw_line(bottom - Vector2(3, 0), bottom + Vector2(3, 0), dim_color)
	_text(Vector2(top.x - 6, (top.y + bottom.y) / 2.0 + 18), length_label, dim_color, true)
	# width, across the top
	var l := to_px(-1.275, 2.75)
	var r := to_px(1.275, 2.75)
	draw_line(l, r, dim_color)
	draw_line(l - Vector2(0, 3), l + Vector2(0, 3), dim_color)
	draw_line(r - Vector2(0, 3), r + Vector2(0, 3), dim_color)
	var w := font.get_string_size(width_label, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
	_text(Vector2((l.x + r.x - w) / 2.0, l.y - 3), width_label, dim_color)
	_text(to_px(-1.85, -2.75) - Vector2(0, -2), "FWD ^", dim_color)


# --- highlights (over the bays) -----------------------------------------------------------------

func _draw_highlights() -> void:
	var h: Control = $Highlights
	match focus:
		Focus.CARGO:
			_roof_rack_outline(h)
		Focus.DRIVE:
			for i in WHEEL_Z.size() * 2:
				_wheel_readout(h, i)
			for side in [-0.55, 0.55]:
				_glow_line_on(h, to_px(side, 2.3), to_px(side, -2.35), line_color)
		Focus.LIFE:
			_seats(h, line_color)
			_bunks(h, line_color)
			_heater(h, line_color)
		Focus.POWER:
			_battery(h, line_color)
			_box_on(h, -0.6, 1.24, 0.6, 1.16, Color("ffe9b0"), true)   # roof light bar
			var mast := to_px(0.8, -1.8)
			h.draw_circle(mast, 3, line_color, false)
			h.draw_circle(mast, 7, dim_color, false)
			h.draw_circle(mast, 11, glow_color, false)
	if focus != Focus.LIFE:
		_seats(h, dim_color)
	if scan_seconds > 0.0 and not Engine.is_editor_hint():
		var y := floorf(lerpf(to_px(0, 2.6).y, to_px(0, -2.45).y, _scan)) + 0.5
		h.draw_line(Vector2(to_px(-1.3, 0).x, y), Vector2(to_px(1.3, 0).x, y), glow_color * 2.0)


func _roof_rack_outline(h: Control) -> void:
	# the rack sits on the roof over the rear half; its slot is the callout box to the right
	var r := m_rect(-0.7, -0.1, 0.7, -1.9)
	_dashed_rect(h, r, dim_color)
	var slot := get_node_or_null("Bays/RoofRack") as Control
	if slot:
		var from := Vector2(r.end.x, r.get_center().y).floor()
		var to := Vector2(slot.position.x, slot.position.y + slot.size.y / 2.0).floor()
		h.draw_line(from, Vector2(from.x + 8, from.y), dim_color)
		h.draw_line(Vector2(from.x + 8, from.y), to, dim_color)


func _wheel_readout(h: Control, i: int) -> void:
	var z: float = WHEEL_Z[i / 2]
	var side := -1 if i % 2 == 0 else 1
	var cond := wheel_conditions[i] if i < wheel_conditions.size() else 1.0
	var color := warning_color if cond < wheel_warning else line_color
	_wheel_on(h, side * WHEEL_X, z, color)
	var label := "%d%%" % roundi(cond * 100.0)
	var w := ThemeDB.fallback_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
	var anchor := to_px(side * 1.36, z)
	var at := Vector2(anchor.x + 2 if side > 0 else anchor.x - w - 2, anchor.y + 3)
	h.draw_string(ThemeDB.fallback_font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, color)
	# condition tick bar under the label
	var bar := Rect2(Vector2(at.x, at.y + 2), Vector2(w, 2))
	h.draw_rect(bar, dim_color)
	h.draw_rect(Rect2(bar.position, Vector2(floorf(w * cond), 2)), color)


func _seats(h: Control, color: Color) -> void:
	for side in [-0.45, 0.45]:
		var r := m_rect(side - 0.3, 1.95, side + 0.3, 1.4)
		h.draw_rect(r, fill_color)
		h.draw_rect(r.grow(-0.5), color, false)
		h.draw_line(Vector2(r.position.x + 2, r.end.y - 6), Vector2(r.end.x - 2, r.end.y - 6), color)
		if focus == Focus.LIFE and crew_aboard > (0 if side < 0 else 1):
			h.draw_circle(r.get_center().floor(), 3, Color("ffc56b"))
	h.draw_circle(to_px(-0.45, 2.12), 4, color, false)  # steering wheel


func _bunks(h: Control, color: Color) -> void:
	# fold-down bunks along the starboard wall (drawn where the O2 rack's neighbour space is)
	var r := m_rect(0.05, 0.36, 0.9, -0.3)
	h.draw_rect(r, fill_color)
	h.draw_rect(r.grow(-0.5), color, false)
	h.draw_line(Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y), color)
	for i in maxi(crew_aboard - 2, 0):
		h.draw_circle(Vector2(r.position.x + 7 + i * 8, r.position.y + 7), 2, Color("ffc56b"))
	_text_on(h, Vector2(r.position.x + 3, r.end.y - 3), "BUNKS", color)


func _heater(h: Control, color: Color) -> void:
	# heater coil along the floor, front to back
	var pts := PackedVector2Array()
	for i in 17:
		var z := 1.1 - i * 0.2
		pts.append(to_px(-0.02 + (0.06 if i % 2 else -0.06), z))
	h.draw_polyline(pts, Color("f08a3c", 0.8))


func _battery(h: Control, color: Color) -> void:
	# battery pack under the floor between the rails, in 6 cells
	var r := m_rect(-0.45, 0.9, 0.45, -1.7)
	h.draw_rect(r, Color(fill_color, 0.5))
	h.draw_rect(r.grow(-0.5), color, false)
	var cells := 6
	for i in range(1, cells):
		var y := floorf(r.position.y + r.size.y * i / cells) + 0.5
		h.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), dim_color)
	_text_on(h, Vector2(r.position.x + 3, r.position.y + 10), "BATT", color)
	# cable to each wheel hub
	for z in WHEEL_Z:
		h.draw_line(to_px(-0.45, z), to_px(-WHEEL_X, z), color)
		h.draw_line(to_px(0.45, z), to_px(WHEEL_X, z), color)


# --- primitives ---------------------------------------------------------------------------------

func _wheel(x: float, z: float, color: Color) -> void:
	_wheel_on(self, x, z, color)


func _wheel_on(ci: CanvasItem, x: float, z: float, color: Color) -> void:
	var r := m_rect(x - WHEEL_HALF.x, z + WHEEL_HALF.y, x + WHEEL_HALF.x, z - WHEEL_HALF.y)
	ci.draw_rect(r, fill_color)
	ci.draw_rect(r.grow(1), Color(color, color.a * 0.2), false)
	ci.draw_rect(r.grow(-0.5), color, false)
	# tread lines
	var y := r.position.y + 3
	while y < r.end.y - 1:
		ci.draw_line(Vector2(r.position.x + 1, y + 0.5), Vector2(r.end.x - 1, y + 0.5), Color(color, color.a * 0.5))
		y += 4
	ci.draw_circle(r.get_center().floor(), 2, color)  # hub motor


func _box(x0: float, z0: float, x1: float, z1: float, color: Color, filled: bool) -> void:
	_box_on(self, x0, z0, x1, z1, color, filled)


func _box_on(ci: CanvasItem, x0: float, z0: float, x1: float, z1: float, color: Color, filled: bool) -> void:
	var r := m_rect(x0, z0, x1, z1)
	if filled:
		ci.draw_rect(r, fill_color)
	ci.draw_rect(r.grow(1), glow_color, false)
	ci.draw_rect(r.grow(-0.5), color, false)


func _glow_polyline(pts: PackedVector2Array, color: Color) -> void:
	var offset := PackedVector2Array()
	for p in pts:
		offset.append(p + Vector2(0.5, 0.5))
	draw_polyline(offset, glow_color, 3.0)
	draw_polyline(offset, color, 1.0)


func _glow_line_on(ci: CanvasItem, a: Vector2, b: Vector2, color: Color) -> void:
	ci.draw_line(a, b, glow_color, 3.0)
	ci.draw_line(a, b, color)


func _dashed(a: Vector2, b: Vector2, color: Color) -> void:
	draw_dashed_line(a + Vector2(0.5, 0.5), b + Vector2(0.5, 0.5), color, 1.0, 3.0)


func _dashed_rect(ci: CanvasItem, r: Rect2, color: Color) -> void:
	var p := r.position + Vector2(0.5, 0.5)
	var e := r.end - Vector2(0.5, 0.5)
	ci.draw_dashed_line(p, Vector2(e.x, p.y), color, 1.0, 3.0)
	ci.draw_dashed_line(Vector2(e.x, p.y), e, color, 1.0, 3.0)
	ci.draw_dashed_line(e, Vector2(p.x, e.y), color, 1.0, 3.0)
	ci.draw_dashed_line(Vector2(p.x, e.y), p, color, 1.0, 3.0)


func _text(at: Vector2, s: String, color: Color, vertical := false) -> void:
	if vertical:
		draw_set_transform(at, -PI / 2.0)
		draw_string(ThemeDB.fallback_font, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, color)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_string(ThemeDB.fallback_font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, color)


func _text_on(ci: CanvasItem, at: Vector2, s: String, color: Color) -> void:
	ci.draw_string(ThemeDB.fallback_font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, color)
