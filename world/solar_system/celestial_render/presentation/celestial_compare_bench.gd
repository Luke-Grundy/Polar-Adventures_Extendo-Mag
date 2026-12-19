class_name CelestialCompareBench
extends Control
## Compare bench (Planets team, #165): the classic wall screen (MapScreen, SYSTEM stage) and the
## new 3D celestial renderer (CelestialSystemView) on the same 400x300 screen, flipped with Tab
## or the RENDERER switch. Both draw the SAME Body tree (MapScreen.system_body): the 3D view
## never generates its own system. The console changes the 3D view's RenderContext live.
## Debug launcher: "3D SKY (NEW)". F9 relaunch, F10 back to the launcher.
##
## Tree (celestial_compare_bench.tscn, rebuilt by tools/bake_celestial_render_scenes.gd):
##   Backdrop, Title, ClassicBox (SubViewportContainer) > ClassicViewport > MapScreen (instanced),
##   NewView (CelestialSystemView, instanced), Console (switches), StatusText, Hint

const SCREEN_RECT := Rect2(12, 28, 400, 300)
const LIGHT := Color(0.75, 0.95, 1.0)
const AMBER := Color("f2d16b")
const RENDERERS := ["Classic 2D (OrbitView)", "New 3D (CelestialRenderer)"]
const LAYOUTS := ["Inclined (real tilts)", "Flat", "Tilted plane (hologram table)"]
const SCALES := ["Apparent size (as classic)", "Compressed", "Custom"]
const BILLBOARDS := ["Camera facing", "Orbit plane aligned", "Fixed"]
const ORBITS := ["Dotted", "Solid", "Dashed", "Hidden"]
const ORBIT_VALUES := [RenderContext.OrbitStyle.DOTTED, RenderContext.OrbitStyle.SOLID,
		RenderContext.OrbitStyle.DASHED, RenderContext.OrbitStyle.HIDDEN]
const TIMES := ["Running", "Static"]

@export_group("Start")
## Which renderer shows first: 0 = classic, 1 = new 3D.
@export_range(0, 1) var start_renderer := 1
## Turn of the "Tilted plane" layout (degrees round x, y, z).
@export var tilted_plane_deg := Vector3(-35.0, 0.0, 0.0)

var context: RenderContext
var _showing := 1

@onready var _classic_box: SubViewportContainer = %ClassicBox
@onready var _classic_vp: SubViewport = %ClassicViewport
@onready var _map: MapScreen = %MapScreen
@onready var _view: CelestialSystemView = %NewView
@onready var _status: Label = %StatusText


func _ready() -> void:
	context = (load("res://world/solar_system/celestial_render/data/system_display.tres") as RenderContext).duplicate()
	_fill(%Renderer, RENDERERS)
	_fill(%Layout, LAYOUTS)
	_fill(%Scale, SCALES)
	_fill(%Billboard, BILLBOARDS)
	_fill(%Orbits, ORBITS)
	_fill(%Time, TIMES)
	%Scale.set_item_disabled(2, context.custom_profile == null)
	%Layout.select(context.layout)
	%Scale.select(context.scale_mode)
	%Billboard.select(context.billboard)
	%Orbits.select(maxi(0, ORBIT_VALUES.find(context.orbit_style)))
	%Time.select(1 if context.simulation == RenderContext.Simulation.STATIC_PRESENTATION else 0)
	for option in [%Layout, %Scale, %Billboard, %Orbits, %Time]:
		option.item_selected.connect(func(_i): _read_context())
	%Renderer.item_selected.connect(_show)
	%NewWorld.pressed.connect(WorldSeed.reroll)
	%ResetCamera.pressed.connect(func(): _view.camera.reset_pose())
	WorldSeed.seed_changed.connect(func(_s): _feed.call_deferred())
	_feed()
	_show(start_renderer)


## Hands the classic screen's Body tree to the 3D view (same seed, same Bodies, no new system).
func _feed() -> void:
	_view.show_system(_map.system_body, _map.system_seed, context)
	_update_status()


func _read_context() -> void:
	var layout: int = %Layout.selected
	context.layout = RenderContext.Layout.FLAT if layout == 1 else RenderContext.Layout.INCLINED
	context.plane_turn_deg = tilted_plane_deg if layout == 2 else Vector3.ZERO
	context.scale_mode = %Scale.selected as RenderContext.ScaleMode
	context.billboard = %Billboard.selected as RenderContext.Billboard
	context.orbit_style = ORBIT_VALUES[%Orbits.selected]
	context.simulation = RenderContext.Simulation.STATIC_PRESENTATION if %Time.selected == 1 \
			else RenderContext.Simulation.INTERACTIVE_SIMULATION
	if context.simulation == RenderContext.Simulation.STATIC_PRESENTATION:
		context.presentation_time = _view.renderer.time   # freeze where it is now
	_view.renderer.apply_context()
	_update_status()


func _show(which: int) -> void:
	_showing = which
	%Renderer.select(which)
	_classic_box.visible = which == 0
	_view.visible = which == 1
	# the hidden screen keeps its clock running (so flipping compares the same moment) but stops drawing
	_classic_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if which == 0 else SubViewport.UPDATE_DISABLED
	_view.world.render_target_update_mode = SubViewport.UPDATE_ALWAYS if which == 1 else SubViewport.UPDATE_DISABLED
	_view.camera.interactive = which == 1
	_update_status()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_TAB:
		_show(1 - _showing)
		get_viewport().set_input_as_handled()


func _update_status() -> void:
	if _status == null or _map.system_body == null:
		return
	var bodies := _map.system_body.count()
	_status.text = "Seed %s: %d bodies in one tree, shared by both screens. Showing %s." % [
			WorldSeed.label(), bodies, RENDERERS[_showing]]


static func _fill(option: OptionButton, items: Array) -> void:
	option.clear()
	for item in items:
		option.add_item(item)


# --- default node tree ----------------------------------------------------------------------------

## Builds the default node tree (tools/bake_celestial_render_scenes.gd saves it).
func build_default_nodes() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = preload("res://ui/theme/pixel_text_theme.tres")
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.02, 0.04, 0.08)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	var title := Label.new()
	title.name = "Title"
	title.text = "3D SKY BENCH"
	title.theme_type_variation = &"Heading"
	title.add_theme_color_override("font_color", LIGHT)
	title.position = Vector2(12, 10)
	add_child(title)

	var box := SubViewportContainer.new()
	box.name = "ClassicBox"
	box.unique_name_in_owner = true
	box.position = SCREEN_RECT.position
	box.size = SCREEN_RECT.size
	box.stretch = true
	add_child(box)
	var vp := SubViewport.new()
	vp.name = "ClassicViewport"
	vp.unique_name_in_owner = true
	vp.size = Vector2i(SCREEN_RECT.size)
	vp.transparent_bg = true
	vp.handle_input_locally = false
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	box.add_child(vp)
	var map: Node = (load("res://ui/incident_report/map_screen.tscn") as PackedScene).instantiate()
	map.name = "MapScreen"
	map.unique_name_in_owner = true
	vp.add_child(map)

	var view: Node = (load("res://world/solar_system/celestial_render/presentation/celestial_system_view.tscn") as PackedScene).instantiate()
	view.name = "NewView"
	view.unique_name_in_owner = true
	view.position = SCREEN_RECT.position
	add_child(view)

	var console := VBoxContainer.new()
	console.name = "Console"
	console.position = Vector2(424, 28)
	console.size = Vector2(204, 300)
	console.add_theme_constant_override("separation", 2)
	add_child(console)
	for spec in [["Renderer", "RENDERER (Tab)"], ["Layout", "LAYOUT"], ["Scale", "SCALE"],
			["Billboard", "BILLBOARDS"], ["Orbits", "ORBITS"], ["Time", "TIME"]]:
		var label := Label.new()
		label.name = spec[0] + "Label"
		label.text = spec[1]
		label.add_theme_color_override("font_color", AMBER)
		console.add_child(label)
		var option := OptionButton.new()
		option.name = spec[0]
		option.unique_name_in_owner = true
		option.focus_mode = Control.FOCUS_NONE
		console.add_child(option)
	for spec in [["NewWorld", "NEW WORLD"], ["ResetCamera", "RESET CAMERA"]]:
		var button := Button.new()
		button.name = spec[0]
		button.unique_name_in_owner = true
		button.text = spec[1]
		button.focus_mode = Control.FOCUS_NONE
		button.theme_type_variation = &"HeadingButton"
		console.add_child(button)

	var status := Label.new()
	status.name = "StatusText"
	status.unique_name_in_owner = true
	status.position = Vector2(12, 336)
	status.size = Vector2(616, 40)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_color_override("font_color", LIGHT)
	add_child(status)
	var hint := Label.new()
	hint.name = "Hint"
	hint.text = "3D view: drag to turn, wheel to zoom, right-drag to pan, R resets. Tab flips. F10 back."
	hint.position = Vector2(12, 456)
	hint.size = Vector2(616, 16)
	hint.modulate.a = 0.75
	add_child(hint)
