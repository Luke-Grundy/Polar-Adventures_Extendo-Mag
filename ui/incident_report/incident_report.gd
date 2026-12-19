extends Control
## Opening scene: the player sits in the control room filling out an incident report for the
## stranded ship. The wall screen (MapScreen) narrows down the landing site; the report on the
## right collects the crew details. Submitting zooms into the screen and starts the trail.
## The right panel has two tabs (Luke, Dec 17): REPORT (the form) and SETTINGS (the settings
## screen docked in the panel, so visual changes show live on the wall screen beside it).
##
## Layout (Luke, Dec 19): the wall screen fills the window (rendered at 640x480, never scaled).
## The report panel (right edge) and the console (bottom edge) are pop-out tabs, each with its
## own handle. F pops both out together and shrinks the screen back into the control room
## (the report view); F again returns to the full screen.
##
## Nodes are saved in incident_report.tscn; the ones this script uses are %UniqueNames, so they
## can be moved around in the editor. Text that comes from game data (narrative copy, crew
## roles) is filled in at runtime.

const SEASONS := ["spring", "summer", "fall", "winter"]
const LOCATION_FIELDS := ["System", "Planet", "Region", "Crash site", "Grid ref"]
## The wall screen in the report view (inside the control room). Full screen = the whole window.
const SCREEN_RECT := Rect2(12, 12, 400, 300)
const FULL_RECT := Rect2(0, 0, 640, 480)
## The report panel (vertical tab) and the console (horizontal tab) when popped out.
const FORM_RECT := Rect2(424, 12, 204, 456)
const CONSOLE_RECT := Rect2(12, 320, 400, 64)
## Handle size of the tabs: the side handle stands up, the console handle lies flat. Thin, so
## in the report view they sit in the gaps between the screen and the tabs.
const SIDE_HANDLE := Vector2(10, 72)
const CONSOLE_HANDLE := Vector2(72, 10)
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

@export_group("Layout")
## Pops the report panel and the console out together and shrinks the screen into the room
## (the report view); press again for the full screen.
@export var layout_key := KEY_F
## Start in the report view (both tabs out) instead of the full screen.
@export var start_in_report_view := false
## Seconds a tab takes to slide in or out.
@export var slide_seconds := 0.25
## Solid colour behind each tab, so a tab popped out over the full screen stays readable.
@export var tab_backing := Color(0.03, 0.05, 0.09, 0.94)

# --- state --------------------------------------------------------------------------------------

var _site: Landmark
var _holo_tween: Tween
## Layout state: report view (screen in the room, both tabs out) or full screen, and each tab.
var _report_view := false
var _side_out := false
var _console_out := false
var _slide_tween: Tween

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
	%SideHandle.pressed.connect(func() -> void: set_tabs(not _side_out, _console_out))
	%ConsoleHandle.pressed.connect(func() -> void: set_tabs(_side_out, not _console_out))
	set_report_view(start_in_report_view, false)
	if _prompt.text == "":
		_say("> " + NarrativeFill.copy().scan_system)   # the map said it before we listened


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
	# full screen, tabs tucked away, then zoom into the middle and hand over to the trail
	set_report_view(false)
	_screen_box.pivot_offset = FULL_RECT.size / 2.0
	var tween := create_tween()
	tween.tween_interval(slide_seconds)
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

# --- layout: full screen, pop-out tabs, report view ---------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == layout_key and not _typing():
		get_viewport().set_input_as_handled()
		set_report_view(not _report_view)
	elif event.keycode == KEY_ESCAPE and not _typing():
		# Esc: pause menu (resume, settings, main menu, quit)
		get_viewport().set_input_as_handled()
		PauseMenu.open(self)


## Report view on: the screen goes back into the control room and both tabs pop out.
## Off: the screen fills the window and both tabs tuck away.
func set_report_view(on: bool, animate := true) -> void:
	_report_view = on
	_set_screen_rect(SCREEN_RECT if on else FULL_RECT)
	_slide(on, on, animate)


## Pops each tab out or tucks it away (the handles). Tucking a tab in the report view goes to
## the full screen, so the room never shows an empty hole where the tab was.
func set_tabs(side_out: bool, console_out: bool) -> void:
	if _report_view and not (side_out and console_out):
		_report_view = false
		_set_screen_rect(FULL_RECT)
	_slide(side_out, console_out, true)


func is_report_view() -> bool:
	return _report_view


## Puts the wall screen in [param rect] and renders it at that size (no scaling: the map
## screen re-centres its camera and maps).
func _set_screen_rect(rect: Rect2) -> void:
	_screen_box.position = rect.position
	_screen_box.size = rect.size
	_viewport.size = Vector2i(rect.size)
	_map.screen_size = rect.size


func _slide(side_out: bool, console_out: bool, animate: bool) -> void:
	_side_out = side_out
	_console_out = console_out
	var side: Control = %SidePanel
	var console: Control = %ConsolePanel
	var side_at := FORM_RECT.position if side_out else Vector2(FULL_RECT.size.x, FORM_RECT.position.y)
	var console_at := CONSOLE_RECT.position if console_out else Vector2(CONSOLE_RECT.position.x, FULL_RECT.size.y)
	%SideHandle.text = ">" if side_out else "<"
	%ConsoleHandle.text = "v" if console_out else "^"
	if _slide_tween:
		_slide_tween.kill()
	if not animate:
		side.position = side_at
		console.position = console_at
		return
	_slide_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide_tween.tween_property(side, "position", side_at, slide_seconds)
	_slide_tween.tween_property(console, "position", console_at, slide_seconds)


## True while a text field has the keyboard, so typing "f" in a name doesn't switch layout.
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
	# the console is a pop-out tab along the bottom: a panel plus a handle above its left end
	var holder: Control = _unique(Control.new(), "ConsolePanel")
	holder.position = CONSOLE_RECT.position
	holder.size = CONSOLE_RECT.size
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE   # only the panel and handle take clicks
	add_child(holder)
	var handle: Button = _unique(Button.new(), "ConsoleHandle")
	handle.position = Vector2(0, -CONSOLE_HANDLE.y)
	handle.size = CONSOLE_HANDLE
	handle.text = "^"
	handle.tooltip_text = "Pop the console out or tuck it away (F: both tabs + report view)"
	holder.add_child(handle)
	holder.add_child(_backing(CONSOLE_RECT.size))
	var panel := PanelContainer.new()
	panel.name = "Console"
	panel.size = CONSOLE_RECT.size
	holder.add_child(panel)
	var row := HBoxContainer.new()
	row.name = "Row"
	row.add_theme_constant_override("separation", 6)
	panel.add_child(row)
	var prompt: Label = _unique(Label.new(), "Prompt")
	prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prompt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt.clip_text = true
	prompt.add_theme_color_override("font_color", HOLO)
	row.add_child(prompt)
	var buttons := VBoxContainer.new()
	buttons.name = "ConsoleButtons"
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
	row.add_child(buttons)


func _build_form() -> void:
	# the report panel is a pop-out tab on the right edge: the tabs plus a handle on their left
	var holder: Control = _unique(Control.new(), "SidePanel")
	holder.position = FORM_RECT.position
	holder.size = FORM_RECT.size
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE   # only the panel and handle take clicks
	add_child(holder)
	var handle: Button = _unique(Button.new(), "SideHandle")
	handle.position = Vector2(-SIDE_HANDLE.x, roundf((FORM_RECT.size.y - SIDE_HANDLE.y) / 2.0))
	handle.size = SIDE_HANDLE
	handle.text = "<"
	handle.tooltip_text = "Pop the report panel out or tuck it away (F: both tabs + report view)"
	holder.add_child(handle)
	# two tabs in the right panel: REPORT (this form) and SETTINGS (settings screen, docked)
	holder.add_child(_backing(FORM_RECT.size))
	var panel: TabContainer = _unique(TabContainer.new(), "FormTabs")
	panel.size = FORM_RECT.size
	holder.add_child(panel)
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

## Solid backing behind a tab (colour: the tab_backing export; edit the saved node to restyle).
func _backing(size: Vector2) -> ColorRect:
	var rect := ColorRect.new()
	rect.name = "Backing"
	rect.size = size
	rect.color = tab_backing
	rect.mouse_filter = Control.MOUSE_FILTER_STOP   # clicks on a tab never reach the screen
	return rect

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
