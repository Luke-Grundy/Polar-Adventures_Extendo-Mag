extends Control
## Opening scene: the player sits in the control room filling out an incident report for the
## stranded ship. The wall screen (MapScreen) narrows down the landing site; the report on the
## right collects the crew details. Submitting zooms into the screen and starts the trail.

const SEASONS := ["spring", "summer", "fall", "winter"]
const SCREEN_RECT := Rect2(12, 12, 400, 300)
const FORM_RECT := Rect2(424, 12, 204, 456)
const AMBER := Color("f2d16b")
const HOLO := Color(0.55, 0.9, 1.0)

var _screen_box := SubViewportContainer.new()
var _viewport := SubViewport.new()
var _map := MapScreen.new()
var _prompt := Label.new()
var _back := Button.new()
var _refine := Button.new()
var _rescan := Button.new()

var _leader := LineEdit.new()
var _role := OptionButton.new()
var _season := OptionButton.new()
var _crew: Array[LineEdit] = []
var _loc := {}  # field name -> Label
var _submit := Button.new()
var _site: Landmark


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var backdrop := preload("res://ui/incident_report/control_room_backdrop.gd").new()
	add_child(backdrop)
	_build_screen()
	_build_console()
	_build_form()
	_map.stage_changed.connect(_on_stage_changed)
	_map.status.connect(func(text: String): _prompt.text = "> " + text)
	_map.site_selected.connect(_on_site_selected)
	_on_stage_changed(_map.stage)


func _build_screen() -> void:
	_screen_box.position = SCREEN_RECT.position
	_screen_box.size = SCREEN_RECT.size
	_screen_box.stretch = true
	_viewport.size = Vector2i(SCREEN_RECT.size)
	_viewport.transparent_bg = true
	var holo := ShaderMaterial.new()
	holo.shader = preload("res://ui/screen/hologram_texture.gdshader")
	holo.set_shader_parameter("size_px", SCREEN_RECT.size)
	_screen_box.material = holo
	_viewport.handle_input_locally = false
	_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_screen_box.add_child(_viewport)
	_viewport.add_child(_map)
	add_child(_screen_box)


func _build_console() -> void:
	_prompt.position = Vector2(12, 318)
	_prompt.size = Vector2(300, 58)
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt.add_theme_font_size_override("font_size", 9)
	_prompt.add_theme_color_override("font_color", HOLO)
	add_child(_prompt)
	var buttons := VBoxContainer.new()
	buttons.position = Vector2(322, 320)
	buttons.custom_minimum_size = Vector2(90, 0)
	_refine.text = "REFINE"
	_refine.pressed.connect(_map.refine)
	_back.text = "BACK"
	_back.pressed.connect(_map.back)
	_rescan.text = "RESCAN"
	_rescan.tooltip_text = "Generate a new survey of crash sites and points of interest"
	_rescan.pressed.connect(func(): _map.reroll(); _set_site(null))
	buttons.add_child(_refine)
	buttons.add_child(_back)
	buttons.add_child(_rescan)
	add_child(buttons)


func _build_form() -> void:
	var panel := PanelContainer.new()
	panel.position = FORM_RECT.position
	panel.size = FORM_RECT.size
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	panel.add_child(box)

	var title := Label.new()
	var copy := NarrativeFill.copy()
	title.text = copy.form_title
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", HOLO)
	box.add_child(title)
	box.add_child(_small(NarrativeFill.fill(copy.form_code, {"number": "%04d" % (randi() % 10000)})))
	box.add_child(_small(copy.incident_line))

	box.add_child(_section("REPORTING OFFICER"))
	_leader.text = GameState.DEFAULT_CREW[0]
	_leader.placeholder_text = "Your name"
	box.add_child(_field("Name", _leader))
	for role in DataRegistry.crew_roles:
		_role.add_item(role.display_name)
	_role.item_selected.connect(_on_role_selected)
	box.add_child(_field("Role", _role))
	for season in SEASONS:
		_season.add_item(season.capitalize())
	box.add_child(_field("Season", _season))

	box.add_child(_section("CREW"))
	var grid := GridContainer.new()
	grid.columns = 2
	for i in range(1, GameState.DEFAULT_CREW.size()):
		var edit := LineEdit.new()
		edit.text = GameState.DEFAULT_CREW[i]
		edit.custom_minimum_size = Vector2(92, 0)
		edit.add_theme_font_size_override("font_size", 10)
		grid.add_child(edit)
		_crew.append(edit)
	box.add_child(grid)

	box.add_child(_section("LOCATION"))
	for key in ["System", "Planet", "Region", "Crash site", "Grid ref"]:
		var value := Label.new()
		value.text = "-"
		value.add_theme_font_size_override("font_size", 10)
		value.clip_text = true
		value.custom_minimum_size.x = 120
		_loc[key] = value
		box.add_child(_field(key, value))

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	_submit.text = copy.submit_label
	_submit.disabled = true
	_submit.pressed.connect(_on_submit)
	box.add_child(_submit)


func _small(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 8)
	label.modulate.a = 0.75
	return label


func _section(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 9)
	label.add_theme_color_override("font_color", AMBER)
	return label


func _field(caption: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.x = 70
	label.add_theme_font_size_override("font_size", 10)
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row


func _on_stage_changed(stage: MapScreen.Stage) -> void:
	_back.disabled = stage == MapScreen.Stage.SYSTEM
	_refine.disabled = not _map.can_refine()
	_rescan.visible = stage == MapScreen.Stage.SITE
	_loc["System"].text = "Home system" if stage >= MapScreen.Stage.SYSTEM else "-"
	_loc["Planet"].text = _map.planet.display_name if stage >= MapScreen.Stage.PLANET else "-"
	_loc["Region"].text = "North pole" if stage >= MapScreen.Stage.REGION else "-"
	if stage < MapScreen.Stage.SITE:
		_set_site(null)
	elif _map.selected_site:
		_set_site(_map.selected_site)


func _on_role_selected(index: int) -> void:
	var role: CrewRole = DataRegistry.crew_roles[index]
	_prompt.text = "> " + NarrativeFill.fill(NarrativeFill.copy().role_prompt,
		{"role": role.display_name, "description": role.description})


func _on_site_selected(site: Landmark) -> void:
	_set_site(site)


func _set_site(site: Landmark) -> void:
	_site = site
	_loc["Crash site"].text = "Located" if site else "-"
	_loc["Grid ref"].text = GridRef.label(site.map_position) if site else "-"
	_submit.disabled = site == null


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


func _on_submit() -> void:
	if _site == null:
		return
	GameState.planet_id = _map.planet.id
	GameState.region_id = _map.region.id
	GameState.new_run(DataRegistry.crew_roles[_role.selected], crew_names(),
		StringName(SEASONS[_season.selected]), _site.id, _map.trail_map, _map.map_seed)
	_submit.disabled = true
	# zoom into the wall screen until it fills the view, then hand over to the trail
	_screen_box.pivot_offset = Vector2.ZERO
	var tween := create_tween().set_parallel()
	tween.tween_property(_screen_box, "position", Vector2.ZERO, 0.7).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(_screen_box, "scale", Vector2(1.6, 1.6), 0.7).set_trans(Tween.TRANS_CUBIC)
	tween.chain().tween_callback(func(): get_tree().change_scene_to_file(_map.region.scene_path))
