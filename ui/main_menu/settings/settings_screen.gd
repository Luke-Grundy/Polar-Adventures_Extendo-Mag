class_name SettingsScreen
extends Control
## Settings screen: a view over the Settings autoload (core/settings.gd). Every control writes
## straight to Settings, which saves to user://settings.cfg and applies the change at once.
## Opened from the main menu and from the pause menus; emits `back_requested` to close
## (BACK button or Esc).

signal back_requested

const HOLO := Color(0.55, 0.9, 1.0)

@export_group("Layout")
## The settings panel's rectangle on the 640x480 screen.
@export var panel_rect := Rect2(150, 40, 340, 400)

var _settings: Node
## VisualTuning tuner id -> its HSlider on the Visuals tab.
var _sliders := {}
## True while the controls are being filled from Settings (so they don't write back).
var _filling := false


func _ready() -> void:
	if not has_node("Panel"):
		build_default_nodes()
	_settings = get_node_or_null("/root/Settings")
	if _settings == null:
		push_warning("SettingsScreen: no Settings autoload")
		return
	_fill_options()
	_build_tuner_rows()
	_refresh()
	%WindowMode.item_selected.connect(func(i): _write(&"window_mode", i))
	%WindowScale.item_selected.connect(func(i): _write(&"window_scale", _settings.WINDOW_SCALES[i]))
	%VSync.toggled.connect(func(on): _write(&"vsync", on))
	%MaxFps.item_selected.connect(func(i): _write(&"max_fps", _settings.FPS_CAPS[i]))
	%SunFlareMode.item_selected.connect(func(i): _write(&"sun_flare_mode", i))
	%SunFlareShape.item_selected.connect(func(i): _write(&"sun_flare_shape", i))
	%SunSpots.toggled.connect(func(on): _write(&"sun_sunspots", on))
	%SunBlobs.toggled.connect(func(on): _write(&"sun_blobs", on))
	%SunStorms.toggled.connect(func(on): _write(&"sun_storms", on))
	%StarfieldMode.item_selected.connect(func(i): _write(&"starfield_mode", i))
	%StarfieldStyle.item_selected.connect(func(i): _write(&"starfield_style", i))
	%PlanetLightMode.item_selected.connect(func(i): _write(&"planet_light_mode", i))
	%PlanetRimLight.toggled.connect(func(on): _write(&"planet_rim_light", on))
	%TravelCamera.item_selected.connect(func(i): _write(&"travel_camera", i))
	%MicroZoom.item_selected.connect(func(i): _write(&"micro_zoom", i + 1))
	%TextSpeed.item_selected.connect(func(i): _write(&"text_speed", _settings.TEXT_SPEEDS.values()[i]))
	%LockSeed.toggled.connect(func(on): _write(&"seed_mode", 1 if on else 0))
	%LockedSeed.text_changed.connect(func(text): _write(&"locked_seed", text.strip_edges()))
	%UseLastSeed.pressed.connect(_lock_last_seed)
	%DebugOverlay.toggled.connect(func(on): _write(&"debug_overlay", on))
	%ResetButton.pressed.connect(func(): _settings.reset_to_defaults(); _refresh())
	%ResetVisuals.pressed.connect(func(): _settings.set_value(&"visual_tuning", {}); _refresh())
	%BackButton.pressed.connect(func(): back_requested.emit())
	%BackButton.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_requested.emit()


func _write(key: StringName, value: Variant) -> void:
	if _filling:
		return
	_settings.set_value(key, value)
	if key == &"window_mode":
		%WindowScale.disabled = value != 0
	if key == &"sun_flare_mode":
		%SunFlareShape.disabled = value != 1   # the shape list only matters when picking
	if key == &"starfield_mode":
		%StarfieldStyle.disabled = value != 1
	if key == &"planet_light_mode":
		%PlanetRimLight.disabled = value != 0   # the rim only exists with real sun light
	if key == &"seed_mode" or key == &"locked_seed":
		_refresh_seed_hint()


func _fill_options() -> void:
	_items(%WindowMode, ["Windowed", "Fullscreen"])
	_items(%WindowScale, _settings.WINDOW_SCALES.map(func(s): return "%dx  (%d x %d)" % [s, 640 * s, 480 * s]))
	_items(%MaxFps, _settings.FPS_CAPS.map(func(f): return "No cap" if f == 0 else str(f)))
	_items(%SunFlareMode, ["Seed driven", "Pick shape"])
	_items(%SunFlareShape, OrbitView.FlareShape.keys().map(func(k: String) -> String: return k.capitalize()))
	_items(%StarfieldMode, ["Seed driven", "Pick style"])
	_items(%StarfieldStyle, Array(Starfield.style_names()))
	_items(%PlanetLightMode, ["Real sun", "Classic"])
	_items(%TravelCamera, ["Micro (close)", "Macro (wide)"])
	_items(%MicroZoom, ["1  (48 px/m)", "2  (24 px/m)", "3  (16 px/m)", "4  (12 px/m)"])
	_items(%TextSpeed, _settings.TEXT_SPEEDS.keys())


## Puts the current settings into the controls.
func _refresh() -> void:
	_filling = true
	%WindowMode.selected = _settings.get_value(&"window_mode")
	%WindowScale.selected = maxi(0, _settings.WINDOW_SCALES.find(_settings.get_value(&"window_scale")))
	%WindowScale.disabled = _settings.get_value(&"window_mode") != 0
	%VSync.button_pressed = _settings.get_value(&"vsync")
	%MaxFps.selected = maxi(0, _settings.FPS_CAPS.find(_settings.get_value(&"max_fps")))
	%SunFlareMode.selected = _settings.get_value(&"sun_flare_mode")
	%SunFlareShape.selected = _settings.get_value(&"sun_flare_shape")
	%SunFlareShape.disabled = _settings.get_value(&"sun_flare_mode") != 1
	%SunSpots.button_pressed = _settings.get_value(&"sun_sunspots")
	%SunBlobs.button_pressed = _settings.get_value(&"sun_blobs")
	%SunStorms.button_pressed = _settings.get_value(&"sun_storms")
	%StarfieldMode.selected = _settings.get_value(&"starfield_mode")
	%StarfieldStyle.selected = _settings.get_value(&"starfield_style")
	%StarfieldStyle.disabled = _settings.get_value(&"starfield_mode") != 1
	%PlanetLightMode.selected = _settings.get_value(&"planet_light_mode")
	%PlanetRimLight.button_pressed = _settings.get_value(&"planet_rim_light")
	%PlanetRimLight.disabled = _settings.get_value(&"planet_light_mode") != 0
	%TravelCamera.selected = _settings.get_value(&"travel_camera")
	%MicroZoom.selected = clampi(_settings.get_value(&"micro_zoom") - 1, 0, 3)
	%TextSpeed.selected = maxi(0, _settings.TEXT_SPEEDS.values().find(_settings.get_value(&"text_speed")))
	%LockSeed.button_pressed = _settings.get_value(&"seed_mode") == 1
	%LockedSeed.text = _settings.get_value(&"locked_seed")
	%DebugOverlay.button_pressed = _settings.get_value(&"debug_overlay")
	_refresh_tuners()
	_filling = false
	_refresh_seed_hint()


## Locks the seed of the world played last (or the one showing now), to replay it.
func _lock_last_seed() -> void:
	var last := WorldSeed.label()
	%LockedSeed.text = last
	_settings.set_value(&"locked_seed", last)
	_settings.set_value(&"seed_mode", 1)
	_refresh()


func _refresh_seed_hint() -> void:
	var locked: String = _settings.get_value(&"locked_seed")
	if _settings.get_value(&"seed_mode") == 1 and locked != "":
		%SeedHint.text = "Every PLAY builds world %s" % locked
	elif _settings.get_value(&"seed_mode") == 1:
		%SeedHint.text = "Type a seed (number or word) to lock"
	else:
		%SeedHint.text = "New world each PLAY  (last: %s)" % WorldSeed.label()


func _items(button: OptionButton, labels: Array) -> void:
	button.clear()
	for label in labels:
		button.add_item(str(label))


# --- default node tree (tools/bake_scenes.gd saves it as settings_screen.tscn) ------------------

## Builds the default node tree (tools/bake_scenes.gd saves it as settings_screen.tscn).
func build_default_nodes() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = load("res://ui/theme/pixel_text_theme.tres")

	# dims whatever is behind (menu, control room, trail) and eats clicks
	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.color = Color(0.02, 0.03, 0.08, 0.85)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.position = panel_rect.position
	panel.size = panel_rect.size
	add_child(panel)
	var box := VBoxContainer.new()
	box.name = "Rows"
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)

	var title := Label.new()
	title.name = "Title"
	title.text = "SETTINGS"
	title.theme_type_variation = &"Heading"
	title.add_theme_color_override("font_color", HOLO)
	box.add_child(title)
	var gap := Control.new()
	gap.name = "TitleGap"
	gap.custom_minimum_size = Vector2(0, 4)
	box.add_child(gap)

	# two tabs (Luke, Dec 15): General, and Visuals for the look-only space options
	var tabs := TabContainer.new()
	tabs.name = "Tabs"
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(tabs)
	var general := _tab(tabs, "General")
	var visuals := _tab(tabs, "Visuals", true)

	var display := _section(general, "Display", "DISPLAY")
	_row(display, "Window", _unique(OptionButton.new(), "WindowMode"))
	_row(display, "Window size", _unique(OptionButton.new(), "WindowScale"))
	_row(display, "VSync", _unique(CheckBox.new(), "VSync"))
	_row(display, "Frame cap", _unique(OptionButton.new(), "MaxFps"))

	var sun := _section(visuals, "Sun", "SUN")
	var flare_mode: OptionButton = _unique(OptionButton.new(), "SunFlareMode")
	flare_mode.tooltip_text = "Seed driven: each solar system rolls its own sun flare shape"
	_row(sun, "Sun flare", flare_mode)
	_row(sun, "Flare shape", _unique(OptionButton.new(), "SunFlareShape"))
	# the original Pixel Planets sun effects: three tick boxes on one row
	var effects := HBoxContainer.new()
	effects.name = "SunEffects"
	effects.add_theme_constant_override("separation", 6)
	for tick in [["SunSpots", "Spots", "Sunspots drifting across the surface"],
			["SunBlobs", "Glow", "Soft glow blobs round the sun"],
			["SunStorms", "Storms", "Storm flares curling off the rim"]]:
		var tick_box: CheckBox = _unique(CheckBox.new(), tick[0])
		tick_box.text = tick[1]
		tick_box.tooltip_text = tick[2]
		effects.add_child(tick_box)
	_row(sun, "Sun effects", effects)

	var stars := _section(visuals, "Stars", "STARS")
	var stars_mode: OptionButton = _unique(OptionButton.new(), "StarfieldMode")
	stars_mode.tooltip_text = "Seed driven: each solar system rolls its own star sky"
	_row(stars, "Stars", stars_mode)
	_row(stars, "Star style", _unique(OptionButton.new(), "StarfieldStyle"))

	var planets := _section(visuals, "Planets", "PLANETS")
	var light_mode: OptionButton = _unique(OptionButton.new(), "PlanetLightMode")
	light_mode.tooltip_text = "Real sun: lit from where the sun really is (phases, night sides)"
	_row(planets, "Planet light", light_mode)
	var rim: CheckBox = _unique(CheckBox.new(), "PlanetRimLight")
	rim.tooltip_text = "Glowing edge when the sun is behind a planet, corona in an eclipse"
	_row(planets, "Eclipse rim", rim)
	# every tuner slider (VisualTuning.TUNERS) is built into Tuners when the screen opens,
	# one subcategory heading per group, so a new tuner needs no scene edit
	var tuners := VBoxContainer.new()
	tuners.name = "Tuners"
	tuners.unique_name_in_owner = true
	tuners.add_theme_constant_override("separation", 4)
	visuals.add_child(tuners)
	var reset_visuals: Button = _unique(Button.new(), "ResetVisuals")
	reset_visuals.text = "Reset sliders"
	reset_visuals.tooltip_text = "Put every slider above back to the game's own values"
	reset_visuals.size_flags_horizontal = Control.SIZE_SHRINK_END
	visuals.add_child(reset_visuals)

	var gameplay := _section(general, "Gameplay", "GAMEPLAY")
	_row(gameplay, "Driving camera", _unique(OptionButton.new(), "TravelCamera"))
	_row(gameplay, "Driving zoom", _unique(OptionButton.new(), "MicroZoom"))
	_row(gameplay, "Text speed", _unique(OptionButton.new(), "TextSpeed"))

	var seed_grid := _section(general, "Seed", "WORLD SEED")
	_row(seed_grid, "Lock seed", _unique(CheckBox.new(), "LockSeed"))
	var locked: LineEdit = _unique(LineEdit.new(), "LockedSeed")
	locked.placeholder_text = "number or word"
	_row(seed_grid, "Locked seed", locked)
	var use_last: Button = _unique(Button.new(), "UseLastSeed")
	use_last.text = "Lock last world"
	use_last.tooltip_text = "Replay the world you played last (or the one on screen now)"
	_row(seed_grid, "", use_last)
	var hint: Label = _unique(Label.new(), "SeedHint")
	hint.modulate = Color(1, 1, 1, 0.7)
	general.add_child(hint)

	var debug := _section(general, "Debug", "DEBUG")
	var overlay: CheckBox = _unique(CheckBox.new(), "DebugOverlay")
	overlay.tooltip_text = "FPS, location and supplies in the corner (F3 toggles it in game)"
	_row(debug, "Debug overlay", overlay)

	var buttons := HBoxContainer.new()
	buttons.name = "Buttons"
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 6)
	var reset: Button = _unique(Button.new(), "ResetButton")
	reset.text = "Reset defaults"
	buttons.add_child(reset)
	var back: Button = _unique(Button.new(), "BackButton")
	back.text = "BACK"
	back.theme_type_variation = &"HeadingButton"
	buttons.add_child(back)
	box.add_child(buttons)


## One settings tab (its node name is the tab's title); returns the column to fill.
## [param scroll]: the tab scrolls (a ScrollContainer named after the tab holding "Rows").
func _tab(tabs: TabContainer, title: String, scroll := false) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 4)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not scroll:
		page.name = title
		tabs.add_child(page)
		return page
	var scroller := ScrollContainer.new()
	scroller.name = title
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroller)
	page.name = "Rows"
	scroller.add_child(page)
	return page


# --- Visuals sliders (VisualTuning.TUNERS) ------------------------------------------------------

## Builds one slider row per tuner under a heading per group, in list order.
func _build_tuner_rows() -> void:
	var holder: VBoxContainer = %Tuners
	for child in holder.get_children():
		child.queue_free()
	_sliders.clear()
	var grids := {}
	for t: Dictionary in VisualTuning.TUNERS:
		if not grids.has(t.group):
			var label := Label.new()
			label.text = String(t.group).to_upper()
			label.theme_type_variation = &"Heading"
			holder.add_child(label)
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 8)
			grid.add_theme_constant_override("v_separation", 2)
			holder.add_child(grid)
			grids[t.group] = grid
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var slider := HSlider.new()
		slider.min_value = t.min
		slider.max_value = t.max
		slider.step = t.step
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.tooltip_text = t.tip
		var value_label := Label.new()
		value_label.custom_minimum_size = Vector2(34, 0)
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(slider)
		row.add_child(value_label)
		_row(grids[t.group], t.label, row)
		slider.value_changed.connect(func(v: float) -> void:
			value_label.text = _tuner_text(t, v)
			if not _filling:
				_settings.set_tuning(t.id, v))
		_sliders[t.id] = slider


func _refresh_tuners() -> void:
	for t: Dictionary in VisualTuning.TUNERS:
		var slider: HSlider = _sliders.get(t.id)
		if slider:
			slider.value = VisualTuning.current_value(t)
			slider.value_changed.emit(slider.value)   # label text (writes nothing while filling)


func _tuner_text(t: Dictionary, v: float) -> String:
	if float(t.step) >= 1.0:
		return str(roundi(v))
	return ("%.2f" % v) if float(t.step) < 0.1 else ("%.1f" % v)


## A heading label and a two-column grid (label, control) under it; returns the grid.
func _section(box: VBoxContainer, node_name: String, heading: String) -> GridContainer:
	var label := Label.new()
	label.name = node_name + "Heading"
	label.text = heading
	label.theme_type_variation = &"Heading"
	box.add_child(label)
	var grid := GridContainer.new()
	grid.name = node_name
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 2)
	box.add_child(grid)
	return grid


func _row(grid: GridContainer, text: String, control: Control) -> void:
	var label := Label.new()
	label.name = (control.name as String) + "Label"
	label.text = text
	label.custom_minimum_size = Vector2(110, 0)
	grid.add_child(label)
	# tick boxes stay small; lists and text fields fill the column
	control.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if control is CheckBox else Control.SIZE_EXPAND_FILL
	grid.add_child(control)


func _unique(node: Node, node_name: String) -> Node:
	node.name = node_name
	node.unique_name_in_owner = true
	return node
