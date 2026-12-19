extends Control
## Opening scene: the player sits in the control room filling out an incident report for the
## stranded ship. The wall screen (MapScreen) narrows down the landing site; the report on the
## right collects the crew details. Submitting zooms into the screen and starts the trail.
## The right panel has two tabs (Luke, Dec 17): REPORT (the form) and SETTINGS (the settings
## screen docked in the panel, so visual changes show live on the wall screen beside it).
##
## Nodes are saved in incident_report.tscn; the ones this script uses are %UniqueNames, so they
## can be moved around in the editor. Text that comes from game data (narrative copy, crew
## roles) is filled in at runtime.

const SEASONS := ["spring", "summer", "fall", "winter"]
const LOCATION_FIELDS := ["System", "Planet", "Region", "Crash site", "Grid ref"]
const SCREEN_RECT := Rect2(12, 12, 400, 300)
const FORM_RECT := Rect2(424, 12, 204, 456)
## Where the DEBUG overlay (F3) sits in this scene: the empty strip under the console, so it
## never covers the wall-screen header.
const DEBUG_OVERLAY_AT := Vector2(14, 384)
## Colours used when building the default nodes (to restyle, edit the saved nodes or the theme).
const AMBER := Color("f2d16b")
const HOLO := Color(0.55, 0.9, 1.0)
## Pixel text (Luke, Dec 13): Silkscreen 8 for body text is the theme default; Press Start 2P 8
## for headings and important text via the theme type variations "Heading" (Labels) and
## "HeadingButton" (Buttons). Both fonts at their native 8 px, so text pixels match the screens:
## don't add font size overrides, pick a variation in the Inspector (Theme > Type Variation).
const PIXEL_TEXT_THEME := preload("res://ui/theme/pixel_text_theme.tres")

# --- tuning (edit in the Inspector on the IncidentReport node) ----------------------------------

@export_group("Submit transition")
## Seconds the wall screen takes to zoom in before the trail loads.
@export var zoom_in_seconds := 0.7
## How far the wall screen scales up during the zoom.
@export var zoom_in_scale := 1.6

@export_group("Hologram")
## Stages shown as a plain picture (no blue hologram filter). Others get the hologram look.
## plain_on_system covers the system map and the orbit lock.
@export var plain_on_system := true
@export var plain_on_planet := true
## Seconds the filter takes to fade in or out between stages.
@export var hologram_fade_seconds := 0.4

@export_group("Screen focus")
## F (or mouse wheel up over a screen) zooms that screen to fill the view; F again, Esc or
## wheel down goes back. The screen keeps working while focused.
@export var focus_key := KEY_F
@export var focus_seconds := 0.35
## Colour laid over the room behind a focused screen (the hologram is see-through).
@export var focus_shade := Color(0.02, 0.03, 0.06, 0.92)

# --- state --------------------------------------------------------------------------------------

var _site: Landmark
## The screen currently zoomed to fill the view (null = normal room view), and where it came from.
var _focused: Control
var _focus_home := {}   # Control -> [position, scale, z_index], kept until it is back home
## The one focus / unfocus zoom running. A new zoom kills it first, so spamming the wheel or F
## never leaves two zooms fighting or saves a half-zoomed spot as the screen's home.
var _focus_tween: Tween
var _holo_tween: Tween
var _focus_shade: ColorRect   # dims the room behind a focused screen

# --- nodes (saved in incident_report.tscn; built in code only without the scene) ---------------

var _screen_box: SubViewportContainer
var _viewport: SubViewport
var _map: MapScreen
var _prompt: Label
var _back: Button
var _refine: Button
var _rescan: Button
var _leader: LineEdit
var _role: OptionButton
var _season: OptionButton
var _submit: Button
var _seed_field: LineEdit
var _crew: Array[LineEdit] = []
var _loc := {}  # field name -> Label
var _form_tabs: TabContainer
var _settings_tab: Control
## The newest console line from the map or form (see _say).
var _stage_prompt := ""


# --- lifecycle ----------------------------------------------------------------------------------

func _ready() -> void:
	if not has_node("%ScreenBox"):
		build_default_nodes()
		_own_all(self)
	_screen_box = %ScreenBox
	_viewport = %ScreenViewport
	_map = %MapScreen
	_map.screen_material = _screen_box.material as ShaderMaterial   # grid + static live in the screen material
	_prompt = %Prompt
	var debug := get_node_or_null("/root/Debug")
	if debug:
		debug.place_at(DEBUG_OVERLAY_AT)
		tree_exiting.connect(debug.reset_position)
	_back = %Back
	_refine = %Refine
	_rescan = %Rescan
	_leader = %Leader
	_role = %Role
	_season = %Season
	_submit = %Submit
	_seed_field = %SeedField
	for i in range(1, GameState.DEFAULT_CREW.size()):
		_crew.append(get_node("%%Crew%d" % i))
	for key in LOCATION_FIELDS:
		_loc[key] = get_node("%Loc" + key.replace(" ", ""))
	_fill_from_data()
	_refine.pressed.connect(_map.refine)
	_back.pressed.connect(_map.back)
	# RESCAN = a new world seed; typing a seed and pressing Enter = that world. Either way the
	# survey is rebuilt from WorldSeed (see core/world_seed.gd).
	_rescan.pressed.connect(WorldSeed.reroll)
	_seed_field.text_submitted.connect(func(text: String): WorldSeed.set_seed_text(text); _seed_field.release_focus())
	WorldSeed.seed_changed.connect(_on_seed_changed)
	_seed_field.text = WorldSeed.label()
	_role.item_selected.connect(_on_role_selected)
	_submit.pressed.connect(_on_submit)
	_map.stage_changed.connect(_on_stage_changed)
	_map.status.connect(func(text: String): _say("> " + text))
	_map.site_selected.connect(_on_site_selected)
	_map.region_selected.connect(func(_r: RegionInfo):
		_loc["Region"].text = _region_text()
		_set_site(null))
	_on_stage_changed(_map.stage)
	_hook_settings_tab()


## The SETTINGS tab: hovering a setting writes its description on the console line (the wall
## screen is the live preview), and leaving the tab puts the stage prompt back.
func _hook_settings_tab() -> void:
	_form_tabs = get_node_or_null("%FormTabs") as TabContainer
	_settings_tab = get_node_or_null("%SettingsTab") as Control
	if _form_tabs == null or _settings_tab == null:
		return
	_stage_prompt = _prompt.text
	_settings_tab.info_shown.connect(func(title: String, text: String) -> void:
		_prompt.text = "> %s: %s" % [title, text])
	_settings_tab.back_requested.connect(func() -> void: _form_tabs.current_tab = 0)
	_form_tabs.tab_changed.connect(func(tab: int) -> void:
		if _form_tabs.get_tab_control(tab) == _settings_tab:
			_prompt.text = "> Settings apply live. Hover one to read about it."
		else:
			_prompt.text = _stage_prompt)   # the latest map/form line, even if it came in meanwhile


## Writes a map or form line on the console and remembers it, so leaving the SETTINGS tab
## puts back the newest one (the wall screen keeps talking while the tab is open).
func _say(text: String) -> void:
	_stage_prompt = text
	_prompt.text = text


## Text and options that come from game data (narrative copy, crew roles).
func _fill_from_data() -> void:
	var copy := NarrativeFill.copy()
	%FormTitle.text = copy.form_title
	_show_form_number()
	%IncidentLine.text = copy.incident_line
	_submit.text = copy.submit_label
	_role.clear()
	for role in DataRegistry.crew_roles:
		_role.add_item(role.display_name)
	var holo: ShaderMaterial = _screen_box.material
	if holo:
		holo.set_shader_parameter("size_px", SCREEN_RECT.size)

## The form number comes from the world seed, so a seed always has the same report number.
func _show_form_number() -> void:
	%FormCode.text = NarrativeFill.fill(NarrativeFill.copy().form_code,
		{"number": "%04d" % WorldSeed.rng("report").randi_range(0, 9999)})

# --- public API ---------------------------------------------------------------------------------

func crew_names() -> PackedStringArray:
	var names := PackedStringArray()
	var edits: Array[LineEdit] = [_leader]
	edits.append_array(_crew)
	for i in edits.size():
		var clean := edits[i].text.strip_edges()
		if clean == "":
			clean = GameState.DEFAULT_CREW[i]
		names.append(clean.left(1).to_upper() + clean.substr(1))
	return names

# --- signal handlers ----------------------------------------------------------------------------

func _on_stage_changed(stage: MapScreen.Stage) -> void:
	_fade_hologram(stage)
	_back.disabled = stage == MapScreen.Stage.SYSTEM
	_refine.disabled = not _map.can_refine()
	_rescan.visible = stage == MapScreen.Stage.SITE
	_loc["System"].text = "Home system" if stage >= MapScreen.Stage.SYSTEM else "-"
	_loc["Planet"].text = _map.planet.display_name if stage >= MapScreen.Stage.ORBIT else "-"
	_loc["Region"].text = _region_text() if stage >= MapScreen.Stage.REGION else "-"
	if stage < MapScreen.Stage.SITE:
		_set_site(null)
	elif _map.selected_site:
		_set_site(_map.selected_site)


func _region_text() -> String:
	var r := _map.region
	return (r.short_name if r.short_name != "" else String(r.id).capitalize()) if r else "-"


func _on_seed_changed(_new_seed: int) -> void:
	_seed_field.text = WorldSeed.label()
	_show_form_number()
	_map.reroll()
	_set_site(null)


func _on_role_selected(index: int) -> void:
	var role: CrewRole = DataRegistry.crew_roles[index]
	_say("> " + NarrativeFill.fill(NarrativeFill.copy().role_prompt,
		{"role": role.display_name, "description": role.description}))


func _on_site_selected(site: Landmark) -> void:
	_set_site(site)


func _set_site(site: Landmark) -> void:
	_site = site
	_loc["Crash site"].text = "Located" if site else "-"
	_loc["Grid ref"].text = GridRef.label(site.map_position) if site else "-"
	_submit.disabled = site == null


func _on_submit() -> void:
	if _site == null:
		return
	GameState.planet_id = _map.planet.id
	GameState.region_id = _map.region.id
	GameState.new_run(DataRegistry.crew_roles[_role.selected], crew_names(),
		StringName(SEASONS[_season.selected]), _site.id, _map.trail_map, WorldSeed.world_seed)
	_submit.disabled = true
	# zoom into the wall screen until it fills the view, then hand over to the trail
	_screen_box.pivot_offset = Vector2.ZERO
	var tween := create_tween().set_parallel()
	tween.tween_property(_screen_box, "position", Vector2.ZERO, zoom_in_seconds).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(_screen_box, "scale", Vector2.ONE * zoom_in_scale, zoom_in_seconds).set_trans(Tween.TRANS_CUBIC)
	tween.chain().tween_callback(func(): get_tree().change_scene_to_file(_map.region.scene_path))

# --- hologram filter per stage -----------------------------------------------------------------

## Space views (solar system, planet) show the plain picture; the maps keep the hologram look.
func _fade_hologram(stage: MapScreen.Stage) -> void:
	var holo: ShaderMaterial = _screen_box.material
	if holo == null:
		return
	var plain := (stage in [MapScreen.Stage.SYSTEM, MapScreen.Stage.ORBIT] and plain_on_system) \
			or (stage == MapScreen.Stage.PLANET and plain_on_planet)
	var from = holo.get_shader_parameter("holo_amount")
	if from == null:
		from = 1.0   # unset uniform = the shader's default (full hologram)
	if _holo_tween:
		_holo_tween.kill()
	_holo_tween = create_tween()
	_holo_tween.tween_method(func(v: float): holo.set_shader_parameter("holo_amount", v),
		float(from), 0.0 if plain else 1.0, hologram_fade_seconds)

# --- screen focus ---------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == focus_key and not _typing():
			if _focused:
				unfocus_screen()
			else:
				focus_screen(_screen_box)
		elif event.keycode == KEY_ESCAPE and _focused:
			unfocus_screen()
		elif event.keycode == KEY_ESCAPE and not _typing():
			# Esc with the screen unfocused: pause menu (resume, settings, main menu, quit)
			get_viewport().set_input_as_handled()
			PauseMenu.open(self)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and not _focused \
				and _screen_box.get_global_rect().has_point(event.position):
			focus_screen(_screen_box)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and _focused:
			unfocus_screen()


## Zooms [param screen] so it fills the view (centred, aspect kept), on top of everything.
func focus_screen(screen: Control) -> void:
	if _focused:
		unfocus_screen()
	_focused = screen
	# only remember home when the screen is really there: if it is still flying back from
	# the last zoom, its home is already saved (and where it is now is not home)
	if not _focus_home.has(screen):
		_focus_home[screen] = [screen.position, screen.scale, screen.z_index]
	_kill_focus_tween()
	var view := get_viewport_rect().size
	var fit := minf(view.x / screen.size.x, view.y / screen.size.y)
	screen.pivot_offset = Vector2.ZERO
	screen.z_index = 10
	_shade().z_index = 9
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_focus_tween = tween
	tween.tween_property(_focus_shade, "color:a", focus_shade.a, focus_seconds)
	tween.tween_property(screen, "scale", Vector2.ONE * fit, focus_seconds)
	tween.tween_property(screen, "position", (view - screen.size * fit) * 0.5, focus_seconds)


## Puts the focused screen back in its place in the room.
func unfocus_screen() -> void:
	if _focused == null:
		return
	var screen := _focused
	var home: Array = _focus_home[screen]
	_focused = null
	_kill_focus_tween()
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_focus_tween = tween
	tween.tween_property(screen, "position", home[0], focus_seconds)
	tween.tween_property(screen, "scale", home[1], focus_seconds)
	tween.tween_property(_shade(), "color:a", 0.0, focus_seconds)
	tween.chain().tween_callback(func():
		screen.z_index = home[2]
		_focus_home.erase(screen))   # back home: the next focus saves it afresh


func _kill_focus_tween() -> void:
	if _focus_tween and _focus_tween.is_valid():
		_focus_tween.kill()
	_focus_tween = null


## The full-view shade behind a focused screen (made on first use, ignores the mouse).
func _shade() -> ColorRect:
	if _focus_shade == null:
		_focus_shade = ColorRect.new()
		_focus_shade.name = "FocusShade"
		_focus_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		_focus_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_focus_shade.color = Color(focus_shade, 0.0)
		add_child(_focus_shade)
	return _focus_shade


## True while a text field has the keyboard, so typing "f" in a name doesn't zoom.
func _typing() -> bool:
	return get_viewport().gui_get_focus_owner() is LineEdit

# --- default node tree (tools/bake_scenes.gd saves it as incident_report.tscn) ------------------

## Builds the default node tree (tools/bake_scenes.gd saves it as incident_report.tscn).
## Key nodes are unique names (%Name), so they can be moved around in the editor.
func build_default_nodes() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = PIXEL_TEXT_THEME
	var backdrop: Control = preload("res://ui/incident_report/control_room_backdrop.gd").new()
	backdrop.name = "ControlRoom"
	add_child(backdrop)
	_build_screen()
	_build_console()
	_build_form()


func _build_screen() -> void:
	var box: SubViewportContainer = _unique(SubViewportContainer.new(), "ScreenBox")
	box.position = SCREEN_RECT.position
	box.size = SCREEN_RECT.size
	box.stretch = true
	var holo := ShaderMaterial.new()
	holo.shader = preload("res://ui/screen/hologram_texture.gdshader")
	holo.set_shader_parameter("size_px", SCREEN_RECT.size)
	box.material = holo
	var vp: SubViewport = _unique(SubViewport.new(), "ScreenViewport")
	vp.size = Vector2i(SCREEN_RECT.size)
	vp.transparent_bg = true
	vp.handle_input_locally = false
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	box.add_child(vp)
	var map: Node = (load("res://ui/incident_report/map_screen.tscn") as PackedScene).instantiate()
	vp.add_child(_unique(map, "MapScreen"))
	add_child(box)


func _build_console() -> void:
	var prompt: Label = _unique(Label.new(), "Prompt")
	prompt.position = Vector2(12, 318)
	prompt.size = Vector2(300, 58)
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt.add_theme_color_override("font_color", HOLO)
	add_child(prompt)
	var buttons := VBoxContainer.new()
	buttons.name = "ConsoleButtons"
	buttons.position = Vector2(322, 320)
	buttons.custom_minimum_size = Vector2(90, 0)
	var refine: Button = _unique(Button.new(), "Refine")
	refine.theme_type_variation = &"HeadingButton"
	refine.text = "REFINE"
	var back: Button = _unique(Button.new(), "Back")
	back.theme_type_variation = &"HeadingButton"
	back.text = "BACK"
	var rescan: Button = _unique(Button.new(), "Rescan")
	rescan.theme_type_variation = &"HeadingButton"
	rescan.text = "RESCAN"
	rescan.tooltip_text = "Generate a new survey of crash sites and points of interest"
	buttons.add_child(refine)
	buttons.add_child(back)
	buttons.add_child(rescan)
	add_child(buttons)


func _build_form() -> void:
	# two tabs in the right panel: REPORT (this form) and SETTINGS (settings screen, docked)
	var panel: TabContainer = _unique(TabContainer.new(), "FormTabs")
	panel.position = FORM_RECT.position
	panel.size = FORM_RECT.size
	add_child(panel)
	var box := VBoxContainer.new()
	box.name = "Report"
	box.add_theme_constant_override("separation", 3)
	panel.add_child(box)
	var settings: Control = (load("res://ui/main_menu/settings/settings_screen.tscn") as PackedScene).instantiate()
	settings.set("docked", true)
	panel.add_child(_unique(settings, "SettingsTab"))
	panel.set_tab_title(0, "REPORT")
	panel.set_tab_title(1, "SETTINGS")

	var title: Label = _unique(Label.new(), "FormTitle")
	title.text = "INCIDENT REPORT"
	title.theme_type_variation = &"Heading"
	title.add_theme_color_override("font_color", HOLO)
	box.add_child(title)
	box.add_child(_unique(_small("Form PA-6"), "FormCode"))
	box.add_child(_unique(_small("Incident:"), "IncidentLine"))
	var seed_field: LineEdit = _unique(LineEdit.new(), "SeedField")
	seed_field.placeholder_text = "number or word"
	seed_field.tooltip_text = "World seed: the same seed always builds the same world. Type one and press Enter, or RESCAN for a new one."
	box.add_child(_field("World seed", seed_field))

	box.add_child(_section("REPORTING OFFICER"))
	var leader: LineEdit = _unique(LineEdit.new(), "Leader")
	leader.text = GameState.DEFAULT_CREW[0]
	leader.placeholder_text = "Your name"
	box.add_child(_field("Name", leader))
	box.add_child(_field("Role", _unique(OptionButton.new(), "Role")))
	var season: OptionButton = _unique(OptionButton.new(), "Season")
	for s in SEASONS:
		season.add_item(s.capitalize())
	box.add_child(_field("Season", season))

	box.add_child(_section("CREW"))
	var grid := GridContainer.new()
	grid.name = "CrewGrid"
	grid.columns = 2
	for i in range(1, GameState.DEFAULT_CREW.size()):
		var edit: LineEdit = _unique(LineEdit.new(), "Crew%d" % i)
		edit.text = GameState.DEFAULT_CREW[i]
		edit.custom_minimum_size = Vector2(92, 0)
		grid.add_child(edit)
	box.add_child(grid)

	box.add_child(_section("LOCATION"))
	for key in LOCATION_FIELDS:
		var value: Label = _unique(Label.new(), "Loc" + key.replace(" ", ""))
		value.text = "-"
		value.clip_text = true
		value.custom_minimum_size.x = 120
		box.add_child(_field(key, value))

	var spacer := Control.new()
	spacer.name = "Spacer"
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	var submit: Button = _unique(Button.new(), "Submit")
	submit.theme_type_variation = &"HeadingButton"
	submit.text = "SUBMIT REPORT"
	submit.disabled = true
	box.add_child(submit)

# --- helpers ------------------------------------------------------------------------------------

func _unique(node: Node, node_name: String) -> Node:
	node.name = node_name
	node.unique_name_in_owner = true
	return node


func _small(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate.a = 0.75
	return label


func _section(text: String) -> Label:
	var label := Label.new()
	label.name = text.capitalize().replace(" ", "") + "Header"
	label.text = text
	label.theme_type_variation = &"Heading"
	label.add_theme_color_override("font_color", AMBER)
	return label


func _field(caption: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = caption.replace(" ", "") + "Row"
	var label := Label.new()
	label.name = "Caption"
	label.text = caption
	label.custom_minimum_size.x = 70
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row


func _own_all(node: Node) -> void:
	for child in node.get_children():
		if child.owner == null:
			child.owner = self
		_own_all(child)
