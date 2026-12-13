extends Control
## Title screen and expedition setup: the assignment's stage A, as one screen.

const SEASONS := ["spring", "summer", "fall", "winter"]

var _region: RegionInfo
var _role_picker := OptionButton.new()
var _role_text := Label.new()
var _season_picker := OptionButton.new()
var _site_picker := OptionButton.new()
var _site_text := Label.new()
var _name_edits: Array[LineEdit] = []
var _sites: Array[Landmark] = []


func _ready() -> void:
	_region = GameState.current_region()
	_sites = _region.trail_map.landing_sites()
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)

	var title := Label.new()
	title.text = "POLAR ADVENTURES"
	title.add_theme_font_size_override("font_size", 32)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Your ship is stranded. Drive the rover to the North Pole Fuel Depot."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(subtitle)

	for role in DataRegistry.crew_roles:
		_role_picker.add_item(role.display_name)
	_role_picker.item_selected.connect(_on_role_selected)
	column.add_child(_row("Lead as", _role_picker))
	_role_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_role_text.add_theme_font_size_override("font_size", 10)
	column.add_child(_role_text)

	for season in SEASONS:
		_season_picker.add_item(season.capitalize())
	column.add_child(_row("Leave in", _season_picker))

	for site in _sites:
		_site_picker.add_item(site.display_name)
	_site_picker.item_selected.connect(_on_site_selected)
	column.add_child(_row("Land at", _site_picker))
	_site_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_site_text.add_theme_font_size_override("font_size", 10)
	column.add_child(_site_text)

	var names := GridContainer.new()
	names.columns = 5
	for i in GameState.DEFAULT_CREW.size():
		var edit := LineEdit.new()
		edit.text = GameState.DEFAULT_CREW[i]
		edit.placeholder_text = "Leader" if i == 0 else "Crew %d" % (i + 1)
		edit.custom_minimum_size.x = 100
		names.add_child(edit)
		_name_edits.append(edit)
	column.add_child(_row("Crew", names))

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	var start := Button.new()
	start.text = "Set off"
	start.pressed.connect(_on_start)
	buttons.add_child(start)
	if SaveSystem.has_save():
		var resume := Button.new()
		resume.text = "Continue saved run"
		resume.pressed.connect(_on_continue)
		buttons.add_child(resume)
	column.add_child(buttons)

	_on_role_selected(0)
	_on_site_selected(0)
	start.grab_focus()


func _row(caption: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.x = 64
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row


func _on_role_selected(index: int) -> void:
	var role := DataRegistry.crew_roles[index]
	var kit := PackedStringArray()
	for supply_id in role.starting_supplies:
		kit.append("%s %d" % [supply_id, role.starting_supplies[supply_id]])
	_role_text.text = role.description + "\nStarting kit: " + ", ".join(kit)


func _on_site_selected(index: int) -> void:
	_site_text.text = _sites[index].landing_blurb


func crew_names() -> PackedStringArray:
	var names := PackedStringArray()
	for i in _name_edits.size():
		var clean := _name_edits[i].text.strip_edges()
		if clean != "":
			clean = clean.left(1).to_upper() + clean.substr(1)
		names.append(clean if clean != "" else GameState.DEFAULT_CREW[i])
	return names


func _on_start() -> void:
	GameState.new_run(
		DataRegistry.crew_roles[_role_picker.selected],
		crew_names(),
		StringName(SEASONS[_season_picker.selected]),
		_sites[_site_picker.selected].id)
	get_tree().change_scene_to_file(_region.scene_path)


func _on_continue() -> void:
	if SaveSystem.load_game():
		get_tree().change_scene_to_file(GameState.current_region().scene_path)
