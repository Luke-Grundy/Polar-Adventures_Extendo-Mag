class_name DebugSession
extends CanvasLayer
## Starts one part of the game on its own from a DebugLaunchConfig, and stays on top while it
## runs (a child of the root, so it survives scene changes):
##   F7  next camera: Micro, Macro, Cabin (trail parts)
##   F8  hold / release the rover (trail parts)
##   F9  relaunch the same part with the same settings (fresh stub run)
##   F10 back to the debug launcher
## The tag in the top-right corner says what is running. Closing it (F10) resets time scale.
##
## Node tree (debug_session.tscn): Tag (PanelContainer) > TagText (Label).
## The stubbed run (seed, crew, season, cargo, start stop) is built by stub_run(), which the
## benches also use when you run their scene on its own with F6.

const SCENE := "res://ui/main_menu/debug/debug_session.tscn"
const LAUNCHER_SCENE := "res://ui/main_menu/debug/debug_launcher.tscn"
const SAVE_PATH := "user://debug_launch.tres"
const NODE_NAME := "DebugSession"

## Scenes each target starts (Target enum order). FULL_GAME is the normal opening scene.
const TARGET_SCENES := {
	DebugLaunchConfig.Target.FULL_GAME: "res://ui/incident_report/incident_report.tscn",
	DebugLaunchConfig.Target.WALL_SCREEN: "res://ui/main_menu/debug/wall_screen_bench.tscn",
	DebugLaunchConfig.Target.TRAIL: "res://world/planets/terra/regions/polar_trail/trail_world_3d.tscn",
	DebugLaunchConfig.Target.ROVER_CABIN: "res://world/planets/terra/regions/polar_trail/trail_world_3d.tscn",
	DebugLaunchConfig.Target.CAMERA_TEST: "res://world/planets/terra/regions/polar_trail/trail_world_3d.tscn",
	DebugLaunchConfig.Target.DIAGNOSTICS: "res://ui/rover_diagnostics/rover_diagnostics.tscn",
	DebugLaunchConfig.Target.HUD_BENCH: "res://ui/main_menu/debug/hud_bench.tscn",
	DebugLaunchConfig.Target.CELESTIAL_3D: "res://world/solar_system/celestial_render/presentation/celestial_compare_bench.tscn",
}
const TRAIL_TARGETS := [DebugLaunchConfig.Target.TRAIL, DebugLaunchConfig.Target.ROVER_CABIN,
	DebugLaunchConfig.Target.CAMERA_TEST]

# --- tuning (Inspector, on the DebugSession node in debug_session.tscn) -------------------------

@export_group("Keys")
@export var camera_key := KEY_F7
@export var hold_key := KEY_F8
@export var relaunch_key := KEY_F9
@export var menu_key := KEY_F10

# --- state --------------------------------------------------------------------------------------

var config: DebugLaunchConfig
## The trail world when a trail part is running (untyped: its script uses autoloads).
var _trail
var _held := false

@onready var _tag_text: Label = %TagText


## Starts [param cfg]'s part: saves the settings, sets the seed and toggles, builds the stub
## run, swaps the current scene for the part and shows the tag.
static func launch(tree: SceneTree, cfg: DebugLaunchConfig) -> void:
	ResourceSaver.save(cfg, SAVE_PATH)
	var session: DebugSession = tree.root.get_node_or_null(NODE_NAME)
	if session == null:
		session = (load(SCENE) as PackedScene).instantiate()
		session.name = NODE_NAME
		tree.root.add_child(session)
	session.config = cfg
	session._start()


## The launcher's last settings (user://debug_launch.tres), or defaults the first time.
static func load_config() -> DebugLaunchConfig:
	if ResourceLoader.exists(SAVE_PATH):
		var saved := ResourceLoader.load(SAVE_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as DebugLaunchConfig
		if saved:
			return saved
	return DebugLaunchConfig.new()


## Seed from the typed text (empty = keep the current one).
static func apply_seed(text: String) -> void:
	if text.strip_edges() != "":
		WorldSeed.set_seed_text(text)


## The planet you can land on (Terra).
static func home_planet() -> PlanetInfo:
	for p in DataRegistry.planets:
		if p.is_landable():
			return p
	return null


## The region [param wanted] on the home planet, or its first region (the polar trail).
static func pick_region(wanted: StringName = &"") -> RegionInfo:
	var planet := home_planet()
	if planet == null or planet.regions.is_empty():
		return null
	var region := planet.get_region(wanted)
	return region if region else planet.regions[0]


## This seed's trail map in [param region_id], built the same way the wall screen builds it.
static func trail_map_for_seed(region_id: StringName = &"") -> TrailMap:
	var region := pick_region(region_id)
	return region.make_trail_map(home_planet(), WorldSeed.sub_seed("trail_map")) if region else null


## [param wanted] if it is on [param map], else the first landing site.
static func pick_start(map: TrailMap, wanted: StringName) -> StringName:
	if map == null:
		return wanted
	if wanted != &"" and map.get_landmark(wanted):
		return wanted
	var sites := map.landing_sites()
	return sites[0].id if sites.size() > 0 else map.landmarks[0].id


## Fills GameState as if the incident report had just been submitted: current seed, crew role,
## season, start stop and cargo from [param cfg]. [param map] saves rebuilding the trail map.
static func stub_run(cfg: DebugLaunchConfig, map: TrailMap = null) -> void:
	var planet := home_planet()
	if planet:
		GameState.planet_id = planet.id
		GameState.region_id = pick_region(cfg.region_id).id
	if map == null:
		map = trail_map_for_seed(cfg.region_id)
	var role: CrewRole = DataRegistry.get_crew_role(cfg.crew_role_id)
	if role == null and not DataRegistry.crew_roles.is_empty():
		role = DataRegistry.crew_roles[0]
	GameState.new_run(role, PackedStringArray(GameState.DEFAULT_CREW), StringName(cfg.season),
		pick_start(map, cfg.start_landmark_id), map, WorldSeed.world_seed)
	apply_cargo(GameState.inventory, cfg.cargo)


static func apply_cargo(inventory: Inventory, mode: DebugLaunchConfig.Cargo) -> void:
	if mode == DebugLaunchConfig.Cargo.ROLE_START:
		return
	var supplies: Array = DataRegistry.supplies
	for supply in supplies:
		inventory.set_amount(supply.id, 1 if mode == DebugLaunchConfig.Cargo.LOW else 0)
	if mode != DebugLaunchConfig.Cargo.FULL:
		return
	# share the free space evenly: each supply takes its part of what is left
	for i in supplies.size():
		var id: StringName = supplies[i].id
		var room: int = inventory.space_for(id) if inventory is RoverCargo else 100
		inventory.add(id, room / (supplies.size() - i))
	# then top up whatever room is left (bays that only take one supply)
	if inventory is RoverCargo:
		for supply in supplies:
			inventory.add(supply.id, inventory.space_for(supply.id))


## Turns the F3 overlay on or off (the Debug autoload keeps its label in _label).
static func set_debug_overlay(on: bool) -> void:
	Debug.enabled = on
	var label: Label = Debug.get("_label")
	if label:
		label.visible = on


# --- running a part -----------------------------------------------------------------------------

func _start() -> void:
	_trail = null
	_held = false
	Engine.time_scale = config.time_scale
	apply_seed(config.seed_text)
	set_debug_overlay(config.debug_overlay)
	if config.target == DebugLaunchConfig.Target.FULL_GAME:
		get_tree().change_scene_to_file(TARGET_SCENES[config.target])
		_show_tag()
		return
	stub_run(config)
	var part: Node = (load(TARGET_SCENES[config.target]) as PackedScene).instantiate()
	if config.target in TRAIL_TARGETS:
		_set_up_trail(part)
	elif config.target == DebugLaunchConfig.Target.DIAGNOSTICS:
		part.free_on_close = false   # this session swaps scenes itself
		part.closed.connect(back_to_launcher)
	_swap_scene(part)
	_show_tag()


## Trail tunables are set before the scene enters the tree, so its _ready uses them.
func _set_up_trail(trail: Node) -> void:
	_trail = trail
	var mode := config.camera
	if config.target == DebugLaunchConfig.Target.ROVER_CABIN:
		mode = CameraRig.Mode.CABIN
	trail.use_player_settings = false   # the launcher's camera wins over Settings
	trail.travel_camera = mode
	trail.stop_camera = mode
	trail.km_per_second = config.km_per_second
	if config.skip_walk_out:
		trail.arrival_panel_delay = 0.2
	# region_entered fires once the world is built, just before the first leg starts
	EventBus.region_entered.connect(_on_trail_ready, CONNECT_ONE_SHOT)


func _on_trail_ready(_region_id: StringName) -> void:
	if _trail == null or not is_instance_valid(_trail):
		return
	match config.events:
		DebugLaunchConfig.Events.OFF:
			_trail.travel.event_deck = null
		DebugLaunchConfig.Events.FREQUENT:
			# a copy, so the region's deck resource keeps its designed chance
			var deck: EventDeck = _trail.travel.event_deck.duplicate()
			deck.chance_per_km = config.frequent_events_per_km
			deck.debug_chance_per_km = config.frequent_events_per_km
			_trail.travel.event_deck = deck
	var hold := config.hold_at_start or config.target != DebugLaunchConfig.Target.TRAIL
	if hold:
		_set_held.call_deferred(true)   # after the first leg has started


func _set_held(on: bool) -> void:
	if _trail == null or not is_instance_valid(_trail):
		return
	_held = on
	_trail.travel.paused = on
	if on and config.target == DebugLaunchConfig.Target.ROVER_CABIN:
		_trail.camera_rig.set_mode(CameraRig.Mode.CABIN)
	_show_tag()


## Makes [param part] the current scene and frees the old one (the launcher, or the main menu
## holding it).
func _swap_scene(part: Node) -> void:
	var tree := get_tree()
	var old := tree.current_scene
	tree.root.add_child(part)
	tree.current_scene = part
	if old and old != part:
		old.queue_free()


func back_to_launcher() -> void:
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(LAUNCHER_SCENE)
	queue_free()


func _show_tag() -> void:
	# the name comes from the launcher's own button list (DebugLauncher.TARGETS), so a new target
	# can't crash here by missing from a second list (it did for 3D SKY, Dec 19); enum key fallback
	var shown := String(DebugLaunchConfig.Target.keys()[config.target]).capitalize()
	for row in DebugLauncher.TARGETS:
		if row[0] == config.target:
			shown = row[1]
	var parts := PackedStringArray(["DEBUG  %s" % shown, "seed %s" % WorldSeed.label()])
	if config.target in TRAIL_TARGETS:
		parts.append("F7 camera  F8 %s" % ("drive" if _held else "hold"))
	parts.append("F9 relaunch  F10 menu")
	_tag_text.text = "   ".join(parts)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == menu_key:
		get_viewport().set_input_as_handled()
		back_to_launcher()
	elif key.keycode == relaunch_key:
		get_viewport().set_input_as_handled()
		_start()
	elif key.keycode == hold_key and _trail and is_instance_valid(_trail):
		get_viewport().set_input_as_handled()
		_set_held(not _held)
	elif key.keycode == camera_key and _trail and is_instance_valid(_trail) and _trail.camera_rig:
		get_viewport().set_input_as_handled()
		var rig: CameraRig = _trail.camera_rig
		rig.set_mode(((rig.mode + 1) % 3) as CameraRig.Mode)


## Builds the default node tree (bake_debug_scenes.gd saves it as debug_session.tscn).
func build_default_nodes() -> void:
	layer = 90   # under the Debug overlay (100), over the game and its HUD
	var tag := PanelContainer.new()
	tag.name = "Tag"
	tag.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tag.offset_left = -4
	tag.offset_right = -4
	tag.offset_top = 4
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.theme = preload("res://ui/theme/pixel_text_theme.tres")
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.6)
	style.content_margin_left = 3
	style.content_margin_right = 3
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	tag.add_theme_stylebox_override("panel", style)
	add_child(tag)
	var text := Label.new()
	text.name = "TagText"
	text.unique_name_in_owner = true
	text.add_theme_color_override("font_color", Color("f2d16b"))
	tag.add_child(text)
