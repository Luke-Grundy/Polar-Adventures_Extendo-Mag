class_name SettingsPreview
extends PanelContainer
## The right half of the settings screen (Luke, Dec 15): hover a setting and this panel shows
## its name, a description and, for look settings, a small live preview with labels. Previews
## follow the sliders as you drag (VisualTuning applies values live; the lighting bench is
## rebuilt a moment after a change).
##
## Preview kinds:
##   &"lighting"  planet phase bench: rows of planet looks, columns of sun angles + an eclipse
##   &"stars"     the star sky turning slowly (the style Settings would show)
##   &"system"    the wall screen's system view
##   &"orbit"     the wall screen at the orbit lock (camera held still)
##   &"planet"    the wall screen's planet close-up
##   &""          description only (the frame stays, marked NO PREVIEW, so the panel never jumps)

## Size of the preview frame (px). _ready() fits its width to the panel's inside, so the bezel
## round the image is the panel's margin on every side; height is 3:4 of that. The wall screen
## renders at 400x300 and is cropped to this, never scaled, so its pixels stay true size.
@export var frame_size := Vector2i(288, 216)
@export_group("Lighting bench")
@export var bench_planet_px := 22
@export var bench_cell_px := 44
## Sun angles (degrees) for the columns; an eclipse column follows.
@export var bench_phases: PackedFloat32Array = PackedFloat32Array([0, 90, 150, 180])
@export var bench_looks: Array[PlanetInfo.Look] = [PlanetInfo.Look.ISLANDS, PlanetInfo.Look.GAS_GIANT]

const MAP_SIZE := Vector2(400, 300)
const CAPTIONS := {
	&"lighting": "PLANET LIGHTING",
	&"stars": "STAR SKY",
	&"system": "SYSTEM VIEW",
	&"orbit": "ORBIT LOCK",
	&"planet": "PLANET CLOSE-UP",
	&"": "NO PREVIEW",
}
const LABEL_COLOR := Color(0.55, 0.9, 1.0)

var _kind := &"-"
var _content: Node
var _rebuild_in := -1.0
var _yaw := 0.0

@onready var _title: Label = %PreviewTitle
@onready var _text: Label = %PreviewText
@onready var _frame: Control = %PreviewFrame


func _ready() -> void:
	var box := get_theme_stylebox(&"panel")
	var inner := int(size.x - box.get_margin(SIDE_LEFT) - box.get_margin(SIDE_RIGHT))
	frame_size = Vector2i(inner, roundi(inner * 0.75))
	var settings := get_node_or_null(^"/root/Settings")
	if settings:
		settings.changed.connect(func(key: StringName) -> void:
			if key == &"visual_tuning" and _kind == &"lighting":
				_rebuild_in = 0.15)   # wait for the drag to settle a moment
	show_info("SETTINGS", "Hover a setting to see what it does. Look settings show a live preview here.", &"")


func _process(delta: float) -> void:
	if _rebuild_in >= 0.0:
		_rebuild_in -= delta
		if _rebuild_in < 0.0:
			_build(_kind)
	if _kind == &"stars" and _content:
		_yaw += delta * deg_to_rad(5.0)
		var b := Basis.from_euler(Vector3(deg_to_rad(-12.0), _yaw, 0.0))
		(_content.get_node(^"Sky") as Starfield).set_camera(Basis(b.x, b.y, -b.z))


## Shows a setting: its name, what it does, and a preview of [param kind] (see the list above).
func show_info(title: String, text: String, kind: StringName) -> void:
	_title.text = title.to_upper()
	_text.text = text
	if kind != _kind:
		_build(kind)


# --- previews -----------------------------------------------------------------------------------

func _build(kind: StringName) -> void:
	_kind = kind
	_rebuild_in = -1.0
	for child in _frame.get_children():
		child.queue_free()
	_content = null
	var holder := Control.new()
	holder.name = "Preview"
	holder.clip_contents = true
	holder.custom_minimum_size = Vector2(frame_size)
	holder.size = Vector2(frame_size)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(holder)
	_content = holder
	match kind:
		&"":
			var empty := ColorRect.new()
			empty.color = Color(0.02, 0.02, 0.05)
			empty.size = Vector2(frame_size)
			empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(empty)
		&"lighting":
			_build_lighting(holder)
		&"stars":
			var sky := Starfield.new()
			sky.name = "Sky"
			sky.size = Vector2(frame_size)
			sky.screen_center = Vector2(frame_size) * 0.5
			holder.add_child(sky)
			sky.set_sky_seed(1405)
		_:
			_build_wall_screen(holder, kind)
	_caption(holder, CAPTIONS.get(kind, ""), Vector2(4, 3))


## The real wall screen in its own 400x300 viewport, cropped to the frame's middle.
func _build_wall_screen(holder: Control, kind: StringName) -> void:
	var container := SubViewportContainer.new()
	container.name = "Screen"
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.position = ((Vector2(frame_size) - MAP_SIZE) * 0.5).round()
	container.size = MAP_SIZE
	holder.add_child(container)
	var vp := SubViewport.new()
	vp.size = Vector2i(MAP_SIZE)
	vp.transparent_bg = false
	container.add_child(vp)
	var map: MapScreen = load("res://ui/incident_report/map_screen.tscn").instantiate()
	vp.add_child(map)
	# straight to the stage: the camera holds still (no fly-in)
	if kind == &"orbit":
		map._show_stage.call_deferred(MapScreen.Stage.ORBIT)
	elif kind == &"planet":
		map._show_stage.call_deferred(MapScreen.Stage.PLANET)


## A small version of the lighting bench (lighting/lighting_preview.gd) with labels.
func _build_lighting(holder: Control) -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.05)
	bg.size = Vector2(frame_size)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(bg)
	var bench: Node2D = load("res://world/solar_system/lighting/lighting_preview.tscn").instantiate()
	bench.planet_px = bench_planet_px
	bench.cell_px = bench_cell_px
	bench.phases = bench_phases
	bench.looks = bench_looks
	bench.star_px = 18
	bench.get_node(^"Background").visible = false
	var left := 52.0
	bench.position = Vector2(left, 22)
	holder.add_child(bench)
	# column labels (sun angle) and row labels (planet look)
	for c in bench_phases.size() + 1:
		var text := "ECLIPSE" if c == bench_phases.size() else "%d°" % int(bench_phases[c])
		_caption(holder, text, Vector2(left + bench_cell_px * c, 18), bench_cell_px)
	var rows := ["TERRA"]
	for look in bench_looks:
		rows.append(PlanetInfo.Look.keys()[look].replace("_", " "))
	for r in rows.size():
		_caption(holder, rows[r], Vector2(4, 22 + 12 + bench_cell_px * (r + 0.5) - 4))
	_caption(holder, "SUN ANGLE: 0 = BEHIND YOU, 180 = BEHIND PLANET", Vector2(4, frame_size.y - 12))


func _caption(holder: Control, text: String, pos: Vector2, centre_width := 0) -> void:
	if text == "":
		return
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", LABEL_COLOR)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = pos
	if centre_width > 0:
		label.size = Vector2(centre_width, 10)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	holder.add_child(label)
