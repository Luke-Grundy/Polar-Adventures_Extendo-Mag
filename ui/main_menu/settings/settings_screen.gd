class_name SettingsScreen
extends Control
## Settings screen: a view over the Settings autoload (core/settings.gd). Every control writes
## straight to Settings, which saves to user://settings.cfg and applies the change at once.
## Opened from the main menu and from the pause menus; emits `back_requested` to close
## (BACK button or Esc).
##
## Docked (Luke, Dec 17): the incident report also holds this same scene as its form panel's
## SETTINGS tab, with `docked` on. Then there is no shade, no preview panel and no BACK: the
## live wall screen beside it is the preview, and hover text goes out through `info_shown`.

signal back_requested
## A setting was hovered or focused: its name and description (the docked tab shows them in
## the incident report's console line; the full screen uses its preview panel).
signal info_shown(title: String, text: String)

const HOLO := Color(0.55, 0.9, 1.0)
## First item of every "seed driven or pick one" list.
const SEED_ITEM := "Seed driven"

@export_group("Layout")
## The settings panel's rectangle on the 640x480 screen (left half).
@export var panel_rect := Rect2(8, 8, 312, 464)
## The hover preview panel's rectangle (right half; SettingsPreview).
@export var preview_rect := Rect2(328, 8, 304, 464)

@export_group("Docked (incident report tab)")
## On: fill the parent instead of the screen (no shade, preview panel, title or BACK), open on
## the Visuals tab, and don't take Esc. The incident report's SETTINGS tab turns this on.
@export var docked := false
## Width of the row captions while docked (the tab is narrower than the full screen).
@export var docked_label_width := 60

## What hovering each option control shows in the preview panel: [title, description, preview
## kind] (kinds in settings_preview.gd). Sliders take theirs from VisualTuning.TUNERS.
const OPTION_INFO := {
	"WindowMode": ["Window", "Play in a window or fill the screen (fullscreen keeps whole pixels with black bars).", &""],
	"WindowScale": ["Window size", "Whole-number scale of the 640x480 game, so every pixel stays square.", &""],
	"VSync": ["VSync", "Wait for the monitor's refresh: no tearing, slightly more input delay.", &""],
	"MaxFps": ["Frame cap", "Highest frame rate the game will draw. Lower saves power.", &""],
	"SunFlare": ["Sun flare", "Seed driven: every solar system rolls its own lens flare shape. Pick a shape to always use it.", &"orbit"],
	"SunSpots": ["Sun spots", "Dark spots drifting across the sun's surface (original Pixel Planets effect).", &"system"],
	"SunBlobs": ["Sun glow", "Soft glowing blobs round the sun (original Pixel Planets effect).", &"system"],
	"SunStorms": ["Sun storms", "Storm flares curling off the sun's rim (original Pixel Planets effect).", &"system"],
	"StarSky": ["Stars", "Seed driven: every solar system rolls its own star sky. Pick a style to always use it.", &"stars"],
	"PlanetLightMode": ["Planet light", "Real sun: planets are lit from where the sun really is, with phases and night sides.", &"lighting"],
	"PlanetRimLight": ["Eclipse rim", "A glowing edge when the sun is behind a planet, and the sun's corona round it in an eclipse.", &"lighting"],
	"TravelCamera": ["Driving camera", "Camera while the rover drives: Micro is close, Macro is wide.", &""],
	"MicroZoom": ["Driving zoom", "How far the Micro camera zooms out while driving. Stops always show at zoom 1.", &""],
	"TextSpeed": ["Text speed", "How fast panel text types out.", &""],
	"LockSeed": ["Lock seed", "Off: a new world every Play. On: replay the locked seed below.", &""],
	"LockedSeed": ["Locked seed", "The world every Play uses while Lock seed is on: a number or any word.", &""],
	"UseLastSeed": ["Lock last world", "Lock the world you played last (or the one on screen now) to replay it.", &""],
	"DebugOverlay": ["Debug overlay", "FPS, location and supplies in the corner. F3 toggles it in game.", &""],
	"ResetVisuals": ["Reset sliders", "Put every Visuals slider back to the game's own value.", &""],
}
## Visuals sub-tabs, in button order, and the slider groups each one holds.
const VISUAL_PAGES := {
	"Sun": ["Sun & flare"],
	"Stars": ["Stars"],
	"Light": ["Lighting cheats", "Rim light & eclipse"],
	"Orbits": ["Orbits & trail", "Asteroid belt"],
	"Camera": ["Camera"],
	"Planet": ["Planet view"],
}
## Preview for each slider group (VisualTuning tuner "group"); a tuner's own "preview" wins.
const GROUP_PREVIEW := {
	"Lighting cheats": &"lighting", "Rim light & eclipse": &"lighting", "Sun & flare": &"orbit",
	"Stars": &"stars", "Orbits & trail": &"system", "Asteroid belt": &"system", "Camera": &"orbit",
	"Planet view": &"planet",
}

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
	if docked:
		_dock()
	_refresh()
	_hook_option_hovers()
	_hook_visual_pages()
	%WindowMode.item_selected.connect(func(i): _write(&"window_mode", i))
	%WindowScale.item_selected.connect(func(i): _write(&"window_scale", _settings.WINDOW_SCALES[i]))
	%VSync.toggled.connect(func(on): _write(&"vsync", on))
	%MaxFps.item_selected.connect(func(i): _write(&"max_fps", _settings.FPS_CAPS[i]))
	%SunFlare.item_selected.connect(func(i): _write_seed_or_pick(i, &"sun_flare_mode", &"sun_flare_shape"))
	%SunSpots.toggled.connect(func(on): _write(&"sun_sunspots", on))
	%SunBlobs.toggled.connect(func(on): _write(&"sun_blobs", on))
	%SunStorms.toggled.connect(func(on): _write(&"sun_storms", on))
	%StarSky.item_selected.connect(func(i): _write_seed_or_pick(i, &"starfield_mode", &"starfield_style"))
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
	if docked:
		# docked: pick up changes made elsewhere (the pause menu's Settings) when shown again
		visibility_changed.connect(func() -> void: if is_visible_in_tree(): _refresh())
	else:
		%BackButton.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if docked:
		return   # Esc belongs to the incident report (unfocus screen / pause menu)
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_requested.emit()


func _write(key: StringName, value: Variant) -> void:
	if _filling:
		return
	_settings.set_value(key, value)
	if key == &"window_mode":
		%WindowScale.disabled = value != 0
	if key == &"planet_light_mode":
		%PlanetRimLight.disabled = value != 0   # the rim only exists with real sun light
	if key == &"seed_mode" or key == &"locked_seed":
		_refresh_seed_hint()


## One list for "seed driven or pick" settings (Luke, Dec 17): item 0 is Seed driven, the
## rest are the presets. Still saved as two keys: [param mode_key] (0 seed, 1 pick) and
## [param pick_key] (the preset), so old settings files load unchanged.
func _write_seed_or_pick(index: int, mode_key: StringName, pick_key: StringName) -> void:
	if index > 0:
		_write(pick_key, index - 1)
	_write(mode_key, 0 if index == 0 else 1)


## The list index showing a "seed driven or pick" setting (see _write_seed_or_pick).
func _seed_or_pick_index(mode_key: StringName, pick_key: StringName) -> int:
	return 0 if _settings.get_value(mode_key) == 0 else int(_settings.get_value(pick_key)) + 1


func _fill_options() -> void:
	_items(%WindowMode, ["Windowed", "Fullscreen"])
	_items(%WindowScale, _settings.WINDOW_SCALES.map(func(s): return "%dx  (%d x %d)" % [s, 640 * s, 480 * s]))
	_items(%MaxFps, _settings.FPS_CAPS.map(func(f): return "No cap" if f == 0 else str(f)))
	_items(%SunFlare, [SEED_ITEM] + OrbitView.FlareShape.keys().map(func(k: String) -> String: return k.capitalize()))
	_items(%StarSky, [SEED_ITEM] + Array(Starfield.style_names()))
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
	%SunFlare.selected = _seed_or_pick_index(&"sun_flare_mode", &"sun_flare_shape")
	%SunSpots.button_pressed = _settings.get_value(&"sun_sunspots")
	%SunBlobs.button_pressed = _settings.get_value(&"sun_blobs")
	%SunStorms.button_pressed = _settings.get_value(&"sun_storms")
	%StarSky.selected = _seed_or_pick_index(&"starfield_mode", &"starfield_style")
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
	_build_preview_panel()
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
	var visuals := _tab(tabs, "Visuals")
	# Visuals sub-tabs (Luke, Dec 15): a row of selector buttons; each page holds that
	# element's options and its sliders (built from VisualTuning.TUNERS at runtime)
	# a flow row, so the buttons wrap onto two lines in the narrow docked tab
	var selector := HFlowContainer.new()
	selector.name = "SubTabs"
	selector.add_theme_constant_override("separation", 2)
	visuals.add_child(selector)
	var scroller := ScrollContainer.new()
	scroller.name = "PageScroll"
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL
	visuals.add_child(scroller)
	var pages := VBoxContainer.new()
	pages.name = "Pages"
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroller.add_child(pages)
	var page_of := {}
	for sub in VISUAL_PAGES:
		var button: Button = _unique(Button.new(), "SubTab" + sub)
		button.text = sub.to_upper()
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		selector.add_child(button)
		var page := VBoxContainer.new()
		page.name = sub
		page.add_theme_constant_override("separation", 4)
		pages.add_child(page)
		page_of[sub] = page
		var tuner_box: VBoxContainer = _unique(VBoxContainer.new(), sub + "Tuners")
		tuner_box.add_theme_constant_override("separation", 4)
		page.add_child(tuner_box)

	var display := _section(general, "Display", "DISPLAY")
	_row(display, "Window", _unique(OptionButton.new(), "WindowMode"))
	_row(display, "Window size", _unique(OptionButton.new(), "WindowScale"))
	_row(display, "VSync", _unique(CheckBox.new(), "VSync"))
	_row(display, "Frame cap", _unique(OptionButton.new(), "MaxFps"))

	var sun := _section(page_of["Sun"], "SunOptions", "SHAPE & EFFECTS")
	# one list: Seed driven, then every shape (Luke, Dec 17: seed is one of the options)
	var flare: OptionButton = _unique(OptionButton.new(), "SunFlare")
	flare.tooltip_text = "Seed driven: each solar system rolls its own shape. Or pick one."
	_row(sun, "Sun flare", flare)
	# the original Pixel Planets sun effects: three tick boxes on one row
	# a flow row: the three tick boxes wrap in the narrow docked tab
	var effects := HFlowContainer.new()
	effects.name = "SunEffects"
	effects.add_theme_constant_override("separation", 2)
	for tick in [["SunSpots", "Spots", "Sunspots drifting across the surface"],
			["SunBlobs", "Glow", "Soft glow blobs round the sun"],
			["SunStorms", "Storms", "Storm flares curling off the rim"]]:
		var tick_box: CheckBox = _unique(CheckBox.new(), tick[0])
		tick_box.text = tick[1]
		tick_box.tooltip_text = tick[2]
		effects.add_child(tick_box)
	_row(sun, "Sun effects", effects)

	var stars := _section(page_of["Stars"], "StarOptions", "SKY STYLE")
	var sky: OptionButton = _unique(OptionButton.new(), "StarSky")
	sky.tooltip_text = "Seed driven: each solar system rolls its own star sky. Or pick one."
	_row(stars, "Stars", sky)

	var planets := _section(page_of["Light"], "LightOptions", "LIGHT MODE")
	var light_mode: OptionButton = _unique(OptionButton.new(), "PlanetLightMode")
	light_mode.tooltip_text = "Real sun: lit from where the sun really is (phases, night sides)"
	_row(planets, "Planet light", light_mode)
	var rim: CheckBox = _unique(CheckBox.new(), "PlanetRimLight")
	rim.tooltip_text = "Glowing edge when the sun is behind a planet, corona in an eclipse"
	_row(planets, "Eclipse rim", rim)
	# options sit above their page's sliders
	for sub in VISUAL_PAGES:
		var page: VBoxContainer = page_of[sub]
		page.move_child(page.get_node(sub + "Tuners"), page.get_child_count() - 1)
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


## The right-hand preview panel: title, description and a preview frame (SettingsPreview).
func _build_preview_panel() -> void:
	var preview := PanelContainer.new()
	preview.name = "PreviewPanel"
	preview.set_script(load("res://ui/main_menu/settings/settings_preview.gd"))
	preview.position = preview_rect.position
	preview.size = Vector2(preview_rect.size.x, 0)   # height wraps its content (equal bezels)
	add_child(preview)
	var col := VBoxContainer.new()
	col.name = "Column"
	col.add_theme_constant_override("separation", 6)
	preview.add_child(col)
	var title: Label = _unique(Label.new(), "PreviewTitle")
	title.theme_type_variation = &"Heading"
	title.add_theme_color_override("font_color", HOLO)
	col.add_child(title)
	var text: Label = _unique(Label.new(), "PreviewText")
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(0, 52)
	col.add_child(text)
	var frame: CenterContainer = _unique(CenterContainer.new(), "PreviewFrame")
	col.add_child(frame)


## Hovering (or focusing) [param control] shows its info in the preview panel.
func _on_hover(control: Control, title: String, text: String, kind: StringName) -> void:
	if control is Label:
		control.mouse_filter = Control.MOUSE_FILTER_PASS
	var show := func() -> void:
		var preview := get_node_or_null(^"PreviewPanel") as SettingsPreview
		if preview and preview.visible:
			preview.show_info(title, text, kind)
		info_shown.emit(title, text)
	control.mouse_entered.connect(show)
	control.focus_entered.connect(show)


func _hook_option_hovers() -> void:
	for id: String in OPTION_INFO:
		var control := get_node_or_null("%" + id) as Control
		if control == null:
			continue
		var info: Array = OPTION_INFO[id]
		_on_hover(control, info[0], info[1], info[2])
		var label := control.get_parent().get_node_or_null(id + "Label") as Control
		if label:
			_on_hover(label, info[0], info[1], info[2])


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


# --- docked (the incident report's SETTINGS tab) ------------------------------------------------

## Turns the full screen into a tab body: fills the parent, drops the shade, preview, title and
## BACK, narrows the captions and lets long lists clip, and opens on Visuals.
func _dock() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for node_name in ["Shade", "PreviewPanel", "Panel/Rows/Title", "Panel/Rows/TitleGap"]:
		var node := get_node_or_null(node_name) as CanvasItem
		if node:
			node.visible = false
	%BackButton.visible = false
	var panel: PanelContainer = $Panel
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())   # the tab already has a frame
	%SeedHint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fit_narrow(panel)
	($Panel/Rows/Tabs as TabContainer).current_tab = 1   # Visuals


func _fit_narrow(node: Node) -> void:
	for child in node.get_children():
		if child is OptionButton:
			child.fit_to_longest_item = false
			child.clip_text = true
		elif child is Label and child.get_parent() is GridContainer and child.custom_minimum_size.x > 0:
			child.custom_minimum_size.x = docked_label_width
		_fit_narrow(child)


# --- Visuals sliders (VisualTuning.TUNERS) ------------------------------------------------------

## The Visuals sub-tab a slider group lives on (a group not listed goes on the last page).
func _page_for(group: String) -> String:
	for sub in VISUAL_PAGES:
		if group in VISUAL_PAGES[sub]:
			return sub
	return VISUAL_PAGES.keys()[-1]


## Shows one Visuals sub-tab page and presses its button.
func _show_visual_page(sub: String) -> void:
	for key in VISUAL_PAGES:
		get_node("%SubTab" + key).set_pressed_no_signal(key == sub)
		var page: Control = get_node("%SubTab" + key).get_parent().get_parent().get_node("PageScroll/Pages/" + key)
		page.visible = key == sub


## Hooks the sub-tab buttons and the debug overlay (hidden while settings are open: it sat
## over the panel's top-left corner).
func _hook_visual_pages() -> void:
	for key in VISUAL_PAGES:
		var sub: String = key
		get_node("%SubTab" + sub).pressed.connect(func() -> void: _show_visual_page(sub))
	_show_visual_page(VISUAL_PAGES.keys()[0])
	var debug := get_node_or_null(^"/root/Debug") as CanvasLayer
	if debug and debug.visible and not docked:
		debug.visible = false
		tree_exiting.connect(func() -> void: debug.visible = true)

## Builds one slider row per tuner under a heading per group, in list order.
func _build_tuner_rows() -> void:
	for sub in VISUAL_PAGES:
		for child in get_node("%" + sub + "Tuners").get_children():
			child.queue_free()
	_sliders.clear()
	var grids := {}
	for t: Dictionary in VisualTuning.TUNERS:
		var holder: VBoxContainer = get_node("%" + _page_for(t.group) + "Tuners")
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
		var row_label := _row(grids[t.group], t.label, row)
		var kind: StringName = t.get("preview", GROUP_PREVIEW.get(t.group, &""))
		var info: String = "%s\nRange %s to %s." % [t.tip, _tuner_text(t, t.min), _tuner_text(t, t.max)]
		for c: Control in [row_label, slider]:
			_on_hover(c, t.label, info, kind)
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


func _row(grid: GridContainer, text: String, control: Control) -> Label:
	var label := Label.new()
	label.name = (control.name as String) + "Label"
	label.text = text
	label.custom_minimum_size = Vector2(92, 0)
	grid.add_child(label)
	# tick boxes stay small; lists and text fields fill the column
	control.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if control is CheckBox else Control.SIZE_EXPAND_FILL
	grid.add_child(control)
	return label


func _unique(node: Node, node_name: String) -> Node:
	node.name = node_name
	node.unique_name_in_owner = true
	return node
