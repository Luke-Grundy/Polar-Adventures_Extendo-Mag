@tool
class_name RoverDiagnostics
extends Control
## Rover diagnostics screen: the rover's inventory and capabilities as a see-through hologram.
##
## Left: RoverBlueprint, a top-down x-ray of the 8-wheel truck. On the CARGO tab its cabin bays are
## CargoBaySlot nodes showing supply type and amount; the other tabs light up the parts they cover.
## Right: one page per tab (CARGO, DRIVE, LIFE SUPPORT, POWER) with the numbers.
##
## Data: GameState.inventory (a RoverCargo), GameState.rover_spec() and GameState.rover_condition()
## (wear rolled from the run seed). Run the scene on its own (F6) or open it in the editor and it
## shows a preview rover loaded with preview_role's starting supplies and rolled from preview_seed.
##
## Node tree (rover_diagnostics.tscn, rebuilt by tools/bake_scenes.gd from build_default_nodes()):
##   Backdrop, Hologram (CanvasGroup with the hologram shader) > Frame, Title, Subtitle, Tabs,
##   Blueprint > Bays > <one slot per bay>, Highlights; Pages > Cargo, Drive, Life, Power; Footer
## Values are written into %UniqueName labels, so you can move and restyle them freely.

signal closed

const PAGES := [&"Cargo", &"Drive", &"Life", &"Power"]
const TAB_TEXT := ["CARGO", "DRIVE", "LIFE SUPPORT", "POWER"]

## Default slot placement over the cabin, in metres from the rover's centre (x0, z0, x1, z1),
## keyed by CargoBay.id. Only used when building the default scene: after that, move the slot
## nodes in the editor. Bays in the rover data without an entry get no slot.
const DEFAULT_BAY_RECTS := {
	&"galley": [-0.92, 1.18, -0.04, 0.42],
	&"water_tank": [0.04, 1.18, 0.92, 0.42],
	&"oxygen_rack": [-0.92, 0.36, -0.04, -0.34],
	&"fuel_left": [-0.92, -0.42, -0.04, -1.14],
	&"fuel_right": [0.04, -0.42, 0.92, -1.14],
	&"equipment_bay": [-0.92, -1.22, 0.92, -2.27],
	&"roof_rack": [1.62, -0.3, 2.6, -1.6],
}

# --- tuning (Inspector) -----------------------------------------------------------------------

@export_group("Preview")
## Rover shown in the editor and when the scene runs without a game in progress.
@export var preview_rover: RoverSpec = preload("res://data/rovers/expedition_8x8.tres")
## Crew role whose starting supplies fill the preview rover.
@export var preview_role: CrewRole = preload("res://data/crew_roles/01_scientist.tres")
## Seed the preview rover's wear is rolled from (in game: the run seed).
@export var preview_seed := 1405:
	set(v):
		preview_seed = v
		if is_inside_tree() and has_node("Hologram"):
			_load_data()

@export_group("Behaviour")
## Tab shown when the screen opens (0 CARGO, 1 DRIVE, 2 LIFE SUPPORT, 3 POWER).
@export_range(0, 3) var start_tab := 0
## Free this node when closed (the HUD opens a fresh copy each time).
@export var free_on_close := true

@export_group("Look")
## Dim behind the hologram so the 3D world doesn't fight the lines.
@export var backdrop_color := Color(0.01, 0.02, 0.05, 0.92)
@export var title_font_size := 14
@export var body_font_size := 10
@export var small_font_size := 8

# --- state --------------------------------------------------------------------------------------

var spec: RoverSpec
var cargo: Inventory
var condition: RoverCondition
var crew_count := 5
var tab := 0
var selected_bay: StringName = &"galley"
## supply id -> SupplyType
var _types: Dictionary = {}
var _supply_list: Array = []
var _run_seed := 0

var blueprint: RoverBlueprint


func _ready() -> void:
	if not has_node("Hologram"):
		build_default_nodes()
	blueprint = $Hologram/Blueprint
	for i in PAGES.size():
		var button: Button = get_node("Hologram/Tabs/%sTab" % PAGES[i])
		if not button.pressed.is_connected(show_tab):
			button.pressed.connect(show_tab.bind(i))
	for slot in _slots():
		if not slot.pressed.is_connected(select_bay):
			slot.pressed.connect(select_bay)
	_load_data()
	show_tab(start_tab)
	if not Engine.is_editor_hint():
		$Hologram/Tabs.get_child(start_tab).grab_focus.call_deferred()


# _input, not _unhandled_input: Tab is also focus navigation, which would swallow it first.
func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not is_visible_in_tree():
		return
	if event.is_action_pressed("rover_diagnostics") or event.is_action_pressed("pause_menu") \
			or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		show_tab((tab + 1) % PAGES.size())
	elif event.is_action_pressed("ui_left"):
		get_viewport().set_input_as_handled()
		show_tab((tab + PAGES.size() - 1) % PAGES.size())


func close() -> void:
	closed.emit()
	if free_on_close and get_tree().current_scene != self:
		queue_free()


func show_tab(index: int) -> void:
	tab = index
	for i in PAGES.size():
		get_node("Hologram/Pages/" + PAGES[i]).visible = i == index
		get_node("Hologram/Tabs/%sTab" % PAGES[i]).set_pressed_no_signal(i == index)
	blueprint.focus = index as RoverBlueprint.Focus
	for slot in _slots():
		slot.modulate.a = 1.0 if index == 0 else 0.3
		slot.mouse_filter = Control.MOUSE_FILTER_STOP if index == 0 else Control.MOUSE_FILTER_IGNORE


func select_bay(bay_id: StringName) -> void:
	selected_bay = bay_id
	if tab != 0:
		show_tab(0)
	refresh()


# --- data ---------------------------------------------------------------------------------------

## Uses the game in progress if there is one, otherwise the preview rover.
func _load_data() -> void:
	var state = null if Engine.is_editor_hint() else get_node_or_null("/root/GameState")
	var registry = null if Engine.is_editor_hint() else get_node_or_null("/root/DataRegistry")
	_supply_list = registry.supplies if registry else _load_supplies()
	_types.clear()
	for t in _supply_list:
		_types[t.id] = t
	if state and state.crew_role and state.inventory is RoverCargo:
		cargo = state.inventory
		spec = state.rover_spec()
		_run_seed = state.world_seed
		condition = state.rover_condition()
		crew_count = state.crew_names.size()
	else:
		spec = preview_rover
		_run_seed = preview_seed
		var preview := RoverCargo.new(spec, _supply_list)
		if preview_role:
			preview.apply_effects(preview_role.starting_supplies)
		cargo = preview
		condition = RoverCondition.roll(spec, preview_seed) if spec else null
		crew_count = spec.crew_seats if spec else 5
	if cargo is RoverCargo and not cargo.bay_changed.is_connected(_on_bay_changed):
		cargo.bay_changed.connect(_on_bay_changed)
	refresh()


func _on_bay_changed(_bay_id: StringName) -> void:
	refresh.call_deferred()


func _load_supplies() -> Array:
	var list := []
	var files := Array(ResourceLoader.list_directory("res://data/supplies"))
	files.sort()
	for f in files:
		if f.ends_with(".tres"):
			list.append(load("res://data/supplies/" + f))
	return list


## Rewrites every slot and page from the current data.
func refresh() -> void:
	if spec == null or cargo == null or not is_inside_tree():
		return
	_ui("Subtitle").text = "%s   %s   SEED %d" % [spec.display_name.to_upper(),
		condition.call_sign if condition else "", _run_seed]
	blueprint.wheel_conditions = condition.wheels if condition else PackedFloat32Array()
	blueprint.crew_aboard = crew_count
	for slot in _slots():
		var bay := spec.get_bay(slot.bay_id)
		if bay:
			slot.show_bay(bay, cargo.bay_contents(bay.id), _types)
			slot.selected = slot.bay_id == selected_bay
	_refresh_cargo_page()
	_refresh_drive_page()
	_refresh_life_page()
	_refresh_power_page()


func _refresh_cargo_page() -> void:
	var bay := spec.get_bay(selected_bay)
	if bay == null and not spec.bays.is_empty():
		bay = spec.bays[0]
		selected_bay = bay.id
	if bay == null:
		return
	var used: float = cargo.bay_used(bay.id)
	_ui("BayTitle").text = bay.display_name.to_upper()
	_ui("BayText").text = bay.description
	var gauge: ProgressBar = _ui("BayGauge")
	gauge.max_value = bay.capacity
	gauge.value = used
	var accepts := "anything" if bay.accepts.is_empty() else ", ".join(bay.accepts.map(
		func(id): return _types[id].display_name if _types.has(id) else String(id)))
	var lines := PackedStringArray(["Space %s / %s    Takes %s" % [_num(used), _num(bay.capacity), accepts]])
	var contents: Dictionary = cargo.bay_contents(bay.id)
	if contents.is_empty():
		lines.append("Empty.")
	for supply_id in contents:
		var t = _types.get(supply_id)
		lines.append("%s  x%d   (%s space)" % [t.display_name if t else String(supply_id),
			contents[supply_id], _num(contents[supply_id] * cargo.bulk_of(supply_id))])
	_ui("BayContents").text = "\n".join(lines)
	_fill_manifest()


## One row per supply type: crate swatch, name, amount aboard, units that still fit.
func _fill_manifest() -> void:
	var grid: GridContainer = _ui("Manifest")
	for child in grid.get_children():
		if not child.name.begins_with("Header"):
			grid.remove_child(child)
			child.queue_free()
	var total_used := 0.0
	var total_cap := 0.0
	for bay in spec.bays:
		total_used += cargo.bay_used(bay.id)
		total_cap += bay.capacity
	for t in _supply_list:
		var swatch := ColorRect.new()
		swatch.color = t.color
		swatch.custom_minimum_size = Vector2(8, 8)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(swatch)
		grid.add_child(_cell(t.display_name))
		grid.add_child(_cell(str(cargo.get_amount(t.id)), HORIZONTAL_ALIGNMENT_RIGHT))
		grid.add_child(_cell(str(cargo.space_for(t.id)), HORIZONTAL_ALIGNMENT_RIGHT))
	_ui("ManifestNote").text = "Cargo space %s / %s used.  Value %d cr at list price." % [
		_num(total_used), _num(total_cap), roundi(cargo.value_of())]


func _refresh_drive_page() -> void:
	var fuel: int = cargo.get_amount(&"fuel")
	_ui("TopSpeed").text = "%d km/h" % roundi(spec.top_speed_kmh)
	_ui("Drivetrain").text = spec.drivetrain
	_ui("FuelUse").text = "%s per km" % _num(spec.fuel_per_km)
	_ui("Range").text = "%d km on %d fuel" % [floori(fuel / maxf(spec.fuel_per_km, 0.0001)), fuel]
	if condition:
		var worst := condition.worst_wheel_index()
		_ui("Wheels").text = "%d, average %d%%" % [spec.wheel_count, roundi(condition.average_wheel() * 100.0)]
		_ui("WorstWheel").text = "Axle %d %s, %d%%" % [worst / 2 + 1, "left" if worst % 2 == 0 else "right",
			roundi(condition.wheels[worst] * 100.0)]


func _refresh_life_page() -> void:
	_ui("Crew").text = "%d of %d seats" % [crew_count, spec.crew_seats]
	_ui("FoodDays").text = _days(&"food", spec.food_per_crew_day)
	_ui("WaterDays").text = _days(&"water", spec.water_per_crew_day)
	_ui("OxygenDays").text = _days(&"oxygen", spec.oxygen_per_crew_day)
	_ui("Heater").text = "%s kW cabin heater" % _num(spec.heater_kw)
	_ui("HullSeal").text = "%d%%" % roundi((condition.hull if condition else 1.0) * 100.0)


func _refresh_power_page() -> void:
	var health := condition.battery if condition else 1.0
	var usable := spec.battery_kwh * health
	_ui("Battery").text = "%s kWh pack" % _num(spec.battery_kwh)
	_ui("BatteryHealth").text = "%d%%, %s kWh usable" % [roundi(health * 100.0), _num(usable)]
	_ui("HeaterTime").text = "%d h of heat on battery" % floori(usable / maxf(spec.heater_kw, 0.001))
	_ui("Radio").text = "%d km" % roundi(spec.radio_range_km)
	_ui("Hull").text = "%d%%" % roundi((condition.hull if condition else 1.0) * 100.0)


func _days(supply_id: StringName, per_crew_day: float) -> String:
	var amount: int = cargo.get_amount(supply_id)
	var per_day := per_crew_day * maxi(crew_count, 1)
	return "%d aboard, %d days" % [amount, floori(amount / maxf(per_day, 0.0001))]


func _slots() -> Array:
	return $Hologram/Blueprint/Bays.get_children().filter(func(c): return c is CargoBaySlot)


func _ui(unique_name: String) -> Control:
	return get_node("%" + unique_name)


func _cell(text: String, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", body_font_size)
	return l


static func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else str(snappedf(v, 0.01))


# --- default node tree (tools/bake_scenes.gd saves it as rover_diagnostics.tscn) -----------------

func build_default_nodes() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = backdrop_color
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var holo := CanvasGroup.new()
	holo.name = "Hologram"
	var mat := ShaderMaterial.new()
	mat.shader = load("res://ui/screen/hologram_group.gdshader")
	mat.set_shader_parameter("min_alpha", 0.55)
	# less cyan than the wall screen so crate colours and worn-part warnings still read
	mat.set_shader_parameter("tint_mix", 0.3)
	holo.material = mat
	add_child(holo)

	var frame := PanelContainer.new()
	frame.name = "Frame"
	frame.position = Vector2(8, 8)
	frame.size = Vector2(624, 464)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holo.add_child(frame)

	var title := _label("Title", "ROVER DIAGNOSTICS", Vector2(18, 14), title_font_size)
	holo.add_child(title)
	var subtitle := _label("Subtitle", "", Vector2(250, 17), small_font_size)
	subtitle.size = Vector2(372, 12)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	subtitle.unique_name_in_owner = true
	holo.add_child(subtitle)

	var tabs := HBoxContainer.new()
	tabs.name = "Tabs"
	tabs.position = Vector2(18, 36)
	tabs.add_theme_constant_override("separation", 4)
	holo.add_child(tabs)
	var group := ButtonGroup.new()
	for i in PAGES.size():
		var b := Button.new()
		b.name = "%sTab" % PAGES[i]
		b.text = TAB_TEXT[i]
		b.toggle_mode = true
		b.button_group = group
		b.add_theme_font_size_override("font_size", body_font_size)
		tabs.add_child(b)

	var bp := RoverBlueprint.new()
	bp.name = "Blueprint"
	bp.position = Vector2(16, 62)
	bp.size = Vector2(296, 384)
	bp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holo.add_child(bp)
	var bays := Control.new()
	bays.name = "Bays"
	bays.set_anchors_preset(Control.PRESET_FULL_RECT)
	bays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bp.add_child(bays)
	for bay_id in DEFAULT_BAY_RECTS:
		var m: Array = DEFAULT_BAY_RECTS[bay_id]
		var slot := CargoBaySlot.new()
		slot.name = String(bay_id).to_pascal_case()
		slot.bay_id = bay_id
		var r := bp.m_rect(m[0], m[1], m[2], m[3])
		slot.position = r.position
		slot.size = r.size
		bays.add_child(slot)
	var highlights := Control.new()
	highlights.name = "Highlights"
	highlights.set_anchors_preset(Control.PRESET_FULL_RECT)
	highlights.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bp.add_child(highlights)

	var pages := Control.new()
	pages.name = "Pages"
	pages.position = Vector2(322, 62)
	pages.size = Vector2(300, 384)
	pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holo.add_child(pages)

	# CARGO: the selected bay, then the manifest of every supply
	var cargo_page := _page(pages, "Cargo")
	cargo_page.add_child(_unique_label("BayTitle", "", body_font_size + 2))
	var bay_text := _unique_label("BayText", "", small_font_size)
	bay_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bay_text.custom_minimum_size.x = 296
	cargo_page.add_child(bay_text)
	var gauge := ProgressBar.new()
	gauge.name = "BayGauge"
	gauge.unique_name_in_owner = true
	gauge.show_percentage = false
	gauge.custom_minimum_size = Vector2(296, 6)
	gauge.add_theme_stylebox_override("background", _flat(Color(0.05, 0.2, 0.35, 0.35), Color(0.45, 0.85, 1, 0.6)))
	gauge.add_theme_stylebox_override("fill", _flat(Color(0.45, 0.85, 1, 0.75), Color(0, 0, 0, 0)))
	cargo_page.add_child(gauge)
	var contents := _unique_label("BayContents", "", body_font_size)
	contents.custom_minimum_size.y = 48
	cargo_page.add_child(contents)
	cargo_page.add_child(HSeparator.new())
	cargo_page.add_child(_label("ManifestTitle", "MANIFEST", Vector2.ZERO, body_font_size + 2))
	var grid := GridContainer.new()
	grid.name = "Manifest"
	grid.unique_name_in_owner = true
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.custom_minimum_size.x = 296
	cargo_page.add_child(grid)
	for h in ["", "SUPPLY", "ABOARD", "ROOM FOR"]:
		var cell := _label("Header" + (h.to_pascal_case() if h != "" else "Swatch"), h, Vector2.ZERO, small_font_size)
		if h != "":
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if h in ["ABOARD", "ROOM FOR"]:
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(cell)
	var note := _unique_label("ManifestNote", "", small_font_size)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 296
	cargo_page.add_child(note)

	var drive := _page(pages, "Drive")
	drive.add_child(_label("Heading", "DRIVE SYSTEMS", Vector2.ZERO, body_font_size + 2))
	var dg := _stats(drive)
	_stat(dg, "TopSpeed", "Top speed")
	_stat(dg, "Drivetrain", "Drivetrain")
	_stat(dg, "FuelUse", "Fuel use")
	_stat(dg, "Range", "Range")
	_stat(dg, "Wheels", "Wheels")
	_stat(dg, "WorstWheel", "Most worn")
	drive.add_child(_note("Wheel wear is rolled from the run seed. Orange wheels are under 80%."))

	var life := _page(pages, "Life")
	life.add_child(_label("Heading", "LIFE SUPPORT", Vector2.ZERO, body_font_size + 2))
	var lg := _stats(life)
	_stat(lg, "Crew", "Crew aboard")
	_stat(lg, "FoodDays", "Food")
	_stat(lg, "WaterDays", "Water")
	_stat(lg, "OxygenDays", "Oxygen")
	_stat(lg, "Heater", "Heating")
	_stat(lg, "HullSeal", "Cabin seal")
	life.add_child(_note("Days at the rover's daily ration per crew member (RoverSpec, Life support)."))

	var power := _page(pages, "Power")
	power.add_child(_label("Heading", "POWER AND COMMS", Vector2.ZERO, body_font_size + 2))
	var pg := _stats(power)
	_stat(pg, "Battery", "Battery")
	_stat(pg, "BatteryHealth", "Health")
	_stat(pg, "HeaterTime", "Reserve")
	_stat(pg, "Radio", "Radio range")
	_stat(pg, "Hull", "Hull integrity")
	power.add_child(_note("Reserve: hours the battery alone keeps the cabin heater running."))

	var footer := _label("Footer", "Tab / Esc: close    Left / Right: switch screen    Click a bay for details",
		Vector2(18, 452), small_font_size)
	footer.modulate.a = 0.7
	holo.add_child(footer)


func _page(parent: Control, page_name: String) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.name = page_name
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("separation", 5)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(page)
	return page


func _stats(page: VBoxContainer) -> GridContainer:
	var grid := GridContainer.new()
	grid.name = "Stats"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 6)
	page.add_child(grid)
	return grid


## A caption label and a value label (%<value_name>) in a stats grid.
func _stat(grid: GridContainer, value_name: String, caption: String) -> void:
	var c := _label(value_name + "Caption", caption.to_upper(), Vector2.ZERO, small_font_size)
	c.custom_minimum_size.x = 86
	c.modulate.a = 0.75
	grid.add_child(c)
	var v := _unique_label(value_name, "-", body_font_size)
	v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.custom_minimum_size.x = 200
	grid.add_child(v)


func _note(text: String) -> Label:
	var l := _label("Note", text, Vector2.ZERO, small_font_size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 296
	l.modulate.a = 0.7
	return l


func _label(label_name: String, text: String, at: Vector2, font_size: int) -> Label:
	var l := Label.new()
	l.name = label_name
	l.text = text
	l.position = at
	l.add_theme_font_size_override("font_size", font_size)
	return l


func _unique_label(label_name: String, text: String, font_size: int) -> Label:
	var l := _label(label_name, text, Vector2.ZERO, font_size)
	l.unique_name_in_owner = true
	return l


func _flat(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1 if border.a > 0.0 else 0)
	return s
