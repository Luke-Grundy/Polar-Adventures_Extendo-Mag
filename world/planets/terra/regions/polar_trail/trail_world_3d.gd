@tool
extends Control
## Polar trail in 3D: the region's terrain as a 3D world seen through an isometric orthographic
## camera, rendered as pixel art (PixelWorldView). Same game loop as the 2D map version
## (polar_trail.gd): drive trails, pick routes at forks, events, landmark text, menu.
## The HUD stays 2D on top; place names are projected from 3D so they stay crisp.

const PLANET_TERRAIN_SCRIPT := "res://world/solar_system/world/planet_terrain_3d.gd"
const LIGHT := Color(0.75, 0.95, 1.0)
const AMBER := Color("f2d16b")
const ROUTE_KNOWN := Color(0.45, 0.85, 1.0)
const ROUTE_DRIVEN := Color(1.0, 0.95, 0.7)

const PREVIEW_REGION := "res://world/planets/terra/regions/polar_trail/region.tres"
const PREVIEW_PLANET := "res://world/planets/terra/planet.tres"

# --- editor preview -----------------------------------------------------------------------------

@export_group("Editor preview")
## Build the terrain, landmarks, rover, crew and routes in the editor so the scene can be
## inspected in the 3D viewport. Preview nodes are rebuilt when the game runs.
@export var preview_in_editor := true
## World seed for the preview (same meaning as the WORLD SEED on the incident report).
@export var preview_seed := 1405
## Rebuild the preview with the current seed and settings.
@export_tool_button("Regenerate preview", "Reload") var regenerate_preview := _editor_preview
@export_group("")

# --- tuning (edit in the Inspector on the TrailWorld3D node) ---------------------------------------

@export_group("Travel")
## Rover speed in trail kilometres per real second.
@export var km_per_second := 30.0
## Integer zoom step while driving (1 m = 48 / drive_zoom px); stops show at zoom 1.
@export_range(1, 8) var drive_zoom := 2

@export_group("Camera")
## Camera while driving: Macro (wide shot of the land ahead) or Micro (close iso).
@export var travel_camera := CameraRig.Mode.MACRO
## Take the driving camera and zoom from the player's Settings (main menu). Off when a tool
## sets travel_camera / drive_zoom itself (the debug launcher), so its choice isn't overwritten.
@export var use_player_settings := true
## Open the wide Macro shot automatically when the crew must pick the next route.
@export var macro_at_route_choice := true
## Camera at stops: CABIN (inside the rover, Luke's choice), MICRO (close iso) or MACRO.
@export var stop_camera := CameraRig.Mode.CABIN

@export_group("Arrival")
## Seconds the crew get to walk out before the landmark panel opens.
@export var arrival_panel_delay := 2.5
## Crew walking speed (m/s), matched to the walk clip's stride.
@export var crew_walk_speed := 1.4
## How far (m) from the rover's centre line the crew stand at a stop.
@export var crew_stand_off_m := 5.5
## Steepest the rover may tilt to follow the slope (degrees).
@export_range(0.0, 45.0) var max_rover_tilt_deg := 12.0

@export_group("Landmark props")
## Direction (map metres) a landmark's prop sits from its stop: up-screen in the iso view.
@export var prop_direction := Vector2(-0.7071, -0.7071)
## Gap (m) between the parked rover and the prop's footprint.
@export var prop_gap_m := 4.5

@export_group("Keep clear of scatter")
## Radii (m) kept free of scattered trees and rocks around stops, landmark props and trails.
@export var clear_stop_m := 6.0
@export var clear_prop_m := 7.0
@export var clear_trail_m := 3.0

# --- state --------------------------------------------------------------------------------------

var region: RegionInfo
var trail_map: TrailMap

# --- nodes (saved in trail_world_3d.tscn) ------------------------------------------------------

var travel  # RoverTravel node (untyped: its script uses autoloads, see CLAUDE.md)
var view: PixelWorldView
## Micro (close iso) and Macro (wide, route choice) cameras: View/SubViewport/World/CameraRig.
var camera_rig: CameraRig
## PlanetTerrain3D (Terrain3D plugin) when the extension is loaded, else the RegionTerrain3D
## stand-in. Both offer build(), height_at(map_pos) and map_to_world(map_pos).
var terrain: Node3D
var rover: Node3D
var crew: Node3D
var _landmarks: Node3D
var _terrain_root: Node3D
var _prop_offset := {}  # landmark id -> Vector2 metres
var _prop_clear := {}   # landmark id -> metres of scatter-free ground around the prop
var _routes: MeshInstance3D
var _labels: Control
var _driven: Array[TrailEdge] = []
## Stops where the field quiz has already paid out (landmark id -> true).
var _quiz_paid_at: Dictionary = {}
var _overlay: CrtOverlay

@onready var hud: TrailHud = $TrailHud


func _ready() -> void:
	if not has_node("View"):
		build_default_nodes()
	_bind_nodes()
	if Engine.is_editor_hint():
		if preview_in_editor:
			_editor_preview.call_deferred()
		return

	_apply_settings()
	_apply_season()
	region = GameState.current_region()
	trail_map = GameState.trail_map if GameState.trail_map else region.trail_map
	var planet := DataRegistry.get_planet(GameState.planet_id)

	# building the landscape takes a few seconds: show the curtain first, then build
	set_process(false)
	var curtain: Control = $LoadingCurtain
	curtain.visible = true
	# no menu or camera keys while the world is still being built
	hud.set_process_unhandled_input(false)
	camera_rig.set_process_unhandled_input(false)
	await get_tree().process_frame
	await get_tree().process_frame

	await _build_world(planet, GameState.current_landmark_id, false)
	camera_rig.view = view
	camera_rig.follow = rover
	camera_rig.ground_height = func(p: Vector3) -> float:
		return _ground_y(p)
	_labels.draw.connect(_draw_labels)

	travel.trail_map = trail_map
	travel.event_deck = region.event_deck
	travel.km_per_second = km_per_second
	travel.progressed.connect(_on_progressed)
	travel.event_happened.connect(func(text: String, _e): hud.flash_event(text); EventBus.travel_event.emit(text))
	travel.arrived.connect(_on_arrived)
	travel.repaired.connect(func(text: String, _wheel): hud.flash_event(text); EventBus.travel_event.emit(text))

	hud.route_chosen.connect(_on_route_chosen)
	hud.landmark_closed.connect(_next_leg)
	hud.pause_toggled.connect(func(open: bool): travel.paused = open)
	hud.end_requested.connect(_end_journey.bind(false))
	hud.quiz_finished.connect(_on_quiz_finished)
	hud.question_bank = region.question_bank
	hud.show_supplies(GameState.inventory)
	GameState.inventory.changed.connect(func(_id, _n): hud.show_supplies(GameState.inventory))
	_overlay.set_grid(10000.0, Vector2.ZERO, 0.0)
	_overlay.flash(0.5)
	EventBus.region_entered.emit(region.id)
	hud.set_location(trail_map.get_landmark(GameState.current_landmark_id).display_name)
	_rebuild_routes()
	set_process(true)
	hud.set_process_unhandled_input(true)
	camera_rig.set_process_unhandled_input(true)
	create_tween().tween_property(curtain, "modulate:a", 0.0, 0.4).finished.connect(curtain.hide)
	_next_leg()


## Player settings (main menu > Settings) override the camera tunables above for this run.
func _apply_settings() -> void:
	var settings := get_node_or_null("/root/Settings")
	if settings == null or not use_player_settings:
		return
	travel_camera = settings.get_value(&"travel_camera")
	drive_zoom = settings.get_value(&"micro_zoom")
	# changed mid-run (pause menu > Settings): the next leg of the drive uses the new values
	if not settings.changed.is_connected(_on_setting_changed):
		settings.changed.connect(_on_setting_changed)


func _on_setting_changed(key: StringName) -> void:
	if key == &"travel_camera" or key == &"micro_zoom":
		_apply_settings()


## Lights the world for the run's season (data/seasons/<id>.tres): polar night in winter,
## midnight sun in summer. Without season data the scene's saved light stays.
func _apply_season() -> void:
	var season: SeasonInfo = DataRegistry.get_season(GameState.season)
	if season:
		season.apply_to(view.sun, view.environment)


func _bind_nodes() -> void:
	view = $View
	_terrain_root = $View/SubViewport/World/Terrain
	_landmarks = $View/SubViewport/World/Landmarks
	rover = $View/SubViewport/World/Rover
	camera_rig = $View/SubViewport/World/CameraRig
	crew = $View/SubViewport/World/Crew
	_routes = $View/SubViewport/World/Routes
	_labels = $Labels
	_overlay = $CrtOverlay
	travel = $RoverTravel


## Builds everything generated from game data: terrain, landmark props, rover and crew at the
## start, and the route lines. Shared by the game and the editor preview.
func _build_world(planet: PlanetInfo, start_id: StringName, preview: bool) -> void:
	_clear_generated()
	if ClassDB.class_exists(&"Terrain3D"):
		# loaded by path so this script still parses when the extension is missing
		# the trail map shapes the ground: level pads at stops, graded roads in valleys
		var script: Script = load(PLANET_TERRAIN_SCRIPT)
		if preview:
			terrain = script.create_for(planet, region, _terrain_root, view.camera, trail_map)
		else:   # in game the heavy data work runs on a worker thread, so the curtain animates
			terrain = await script.create_for_async(planet, region, _terrain_root, view.camera, trail_map)
	else:
		terrain = RegionTerrain3D.new()
		_terrain_root.add_child(terrain)
		terrain.build(PolarTerrain.region_sampler(planet, region))
	terrain.name = "GeneratedTerrain"
	_show_in_scene_tree(terrain, preview)
	_prop_offset.clear()
	_prop_clear.clear()
	for landmark in trail_map.landmarks:
		var prop := PropFactory.make(landmark.icon, hash(landmark.id))
		prop.name = String(landmark.id).to_pascal_case()
		prop.rotation.y = float(hash(landmark.id) % 628) / 100.0
		_landmarks.add_child(prop)
		_show_in_scene_tree(prop, preview)
		# set the prop back from the stop, by its own size, so the rover parks beside it.
		# Props with a Rover_Stop marker (the depot megastructure) turn their gate to face the
		# stop and sit so the rover parks on the marker.
		var footprint := _footprint_radius(prop)
		var reach := footprint + prop_gap_m
		var gate := prop.get_node_or_null("Rover_Stop") as Node3D
		if gate:
			var to_stop := -prop_direction.normalized()
			prop.rotation.y = atan2(to_stop.x, to_stop.y)   # local +Z (the gate) toward the stop
			reach = Vector2(gate.position.x, gate.position.z).length()
		_prop_offset[landmark.id] = prop_direction.normalized() * reach
		_prop_clear[landmark.id] = maxf(clear_prop_m, footprint)
		prop.position = terrain.map_to_world(landmark.map_position + _prop_offset[landmark.id] * terrain.px_per_m)
	_clear_scatter()
	rover.position = terrain.map_to_world(trail_map.get_landmark(start_id).map_position)
	_tilt_to_ground(rover)
	_build_crew()
	_place_crew(preview)
	_routes.mesh = ImmediateMesh.new()
	_rebuild_routes(preview)


## Removes generated content (also any preview content saved with the scene).
func _clear_generated() -> void:
	for holder in [_terrain_root, _landmarks]:
		for child in holder.get_children():
			holder.remove_child(child)
			child.queue_free()


## In the editor, generated top-level nodes get the scene as owner so they appear in the Scene
## dock. Their insides stay unowned, so saving the scene stores only light placeholders that the
## game clears and rebuilds.
func _show_in_scene_tree(node: Node, preview: bool) -> void:
	if preview and Engine.is_editor_hint() and is_inside_tree():
		node.owner = get_tree().edited_scene_root if get_tree().edited_scene_root else self


## Editor only: build the world for preview_seed and point the camera at the rover.
func _editor_preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	_bind_nodes()
	region = load(PREVIEW_REGION)
	var planet: PlanetInfo = load(PREVIEW_PLANET)
	trail_map = region.make_trail_map(planet, Seeds.derive(preview_seed, "trail_map"))
	var sites := trail_map.landing_sites()
	_build_world(planet, sites[0].id if sites.size() > 0 else trail_map.landmarks[0].id, true)
	# the CameraRig runs in the editor too: Micro framing on the rover; drag its Macro Amount
	# slider in the Inspector to preview the wide shot
	camera_rig.view = view
	camera_rig.follow = rover
	camera_rig.ground_height = func(p: Vector3) -> float:
		return _ground_y(p)
	view.rig_controlled = true


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_labels.queue_redraw()


# --- game loop (same as the 2D map) -------------------------------------------------------------

func _next_leg() -> void:
	var here := GameState.current_landmark_id
	if trail_map.is_goal(here):
		_end_journey(true)
		return
	var options := trail_map.edges_from(here)
	if options.size() == 1:
		_drive(options[0])
	else:
		var labels := PackedStringArray()
		for edge in options:
			labels.append("%s (%d km)" % [trail_map.get_landmark(edge.to_id).display_name, edge.distance_km])
		travel.paused = true
		# wide shot over the choices while the crew decide
		var choices: Array[Vector3] = []
		for edge in options:
			choices.append(terrain.map_to_world(trail_map.get_landmark(edge.to_id).map_position))
		camera_rig.objectives = choices
		if macro_at_route_choice:
			camera_rig.set_mode(CameraRig.Mode.MACRO)
		hud.ask_route(trail_map.get_landmark(here).display_name, labels)


func _on_route_chosen(index: int) -> void:
	travel.paused = false
	_drive(trail_map.edges_from(GameState.current_landmark_id)[index])


func _drive(edge: TrailEdge) -> void:
	_driven.append(edge)
	camera_rig.micro_zoom = drive_zoom
	camera_rig.set_mode(travel_camera)
	crew.visible = false
	travel.start_edge(edge)
	var target := trail_map.get_landmark(edge.to_id)
	# Macro looks out toward where the rover is heading
	camera_rig.objectives = [terrain.map_to_world(target.map_position)]
	hud.set_heading(target.display_name, edge.distance_km)
	_rebuild_routes()


func _on_progressed(edge: TrailEdge, km_done: float) -> void:
	# follow the planned road; face a point a few metres further along it
	var path := trail_map.path_of(edge)
	var fraction := km_done / edge.distance_km
	rover.position = terrain.map_to_world(RoutePlanner.point_along(path, fraction))
	var look_px := 3.0 / RoutePlanner.path_length(path)   # 3 map px = 12 m ahead
	var ahead: Vector3 = terrain.map_to_world(RoutePlanner.point_along(path, minf(fraction + look_px, 1.0)))
	if ahead.distance_to(rover.position) > 0.01:
		rover.look_at(Vector3(ahead.x, rover.position.y, ahead.z), Vector3.UP, true)
		_tilt_to_ground(rover)
	hud.set_heading(trail_map.get_landmark(edge.to_id).display_name, travel.km_remaining())


func _on_arrived(landmark_id: StringName) -> void:
	GameState.current_landmark_id = landmark_id
	camera_rig.micro_zoom = 1
	_tilt_to_ground(rover)   # settle on the stop's level pad (the last drive step can't tilt)
	camera_rig.set_mode(stop_camera)
	_place_crew()
	GameState.visited.append(landmark_id)
	EventBus.landmark_reached.emit(landmark_id)
	_rebuild_routes()
	var landmark := trail_map.get_landmark(landmark_id)
	hud.set_location(landmark.display_name)
	# let the crew climb out and walk before the panel covers the view
	await get_tree().create_timer(arrival_panel_delay).timeout
	while hud.mode != &"":  # the player opened the menu or quiz during the walk-out: wait
		await get_tree().process_frame
	hud.show_landmark("%s (grid %s)" % [landmark.display_name, GridRef.label(landmark.map_position)],
		NarrativeFill.arrival_text(landmark, trail_map, GameState.crew_names, GameState.crew_role,
			GameState.narrative_rng, GameState.journal),
		landmark.kind == Landmark.Kind.GOAL)


func _on_quiz_finished(correct: int, asked: int) -> void:
	var reward := region.question_bank.reward_for(correct, asked)
	# one paid quiz per stop: retaking it at the same place can't farm supplies
	if _quiz_paid_at.has(GameState.current_landmark_id):
		reward = {}
	elif not reward.is_empty():
		_quiz_paid_at[GameState.current_landmark_id] = true
	GameState.inventory.apply_effects(reward)
	hud.show_quiz_result(correct, asked, reward)


func _end_journey(reached_goal: bool) -> void:
	travel.paused = true
	EventBus.journey_finished.emit(reached_goal)
	hud.show_finish(reached_goal)


# --- drawing ------------------------------------------------------------------------------------

## Known routes as lines draped over the terrain (routes out of places the crew has reached).
## Draws known routes (all routes when show_all, e.g. in the editor preview).
func _rebuild_routes(show_all := false) -> void:
	var mesh: ImmediateMesh = _routes.mesh
	mesh.clear_surfaces()
	var shown := trail_map.edges.filter(func(edge): return show_all or GameState.is_trail_known(edge) or edge in _driven)
	if shown.is_empty():
		return
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for edge in shown:
		var color := ROUTE_DRIVEN if edge in _driven else ROUTE_KNOWN
		# the planned road in 6 px dashes (solid once driven)
		var dashes := RoutePlanner.resample(trail_map.path_of(edge), 6.0)
		for i in dashes.size() - 1:
			if i % 2 == 1 and not edge in _driven:
				continue  # dashed while untravelled
			var p0: Vector3 = terrain.map_to_world(dashes[i]) + Vector3.UP * 0.25
			var p1: Vector3 = terrain.map_to_world(dashes[i + 1]) + Vector3.UP * 0.25
			mesh.surface_set_color(color)
			mesh.surface_add_vertex(p0)
			mesh.surface_set_color(color)
			mesh.surface_add_vertex(p1)
	mesh.surface_end()


func _draw_labels() -> void:
	var font := ThemeDB.fallback_font
	for landmark in trail_map.landmarks:
		var visited := landmark.id in GameState.visited
		if not visited and landmark.kind == Landmark.Kind.LANDMARK:
			continue
		var world_pos: Vector3 = terrain.map_to_world(landmark.map_position) + Vector3.UP * 4.5
		if not view.is_visible_point(world_pos):
			continue
		var p := view.project(world_pos)
		var color := AMBER if landmark.kind == Landmark.Kind.GOAL else LIGHT
		_labels.draw_string_outline(font, p + Vector2(-70, 0), landmark.display_name, HORIZONTAL_ALIGNMENT_CENTER, 140, 10, 4, Color(0, 0, 0, 0.85))
		_labels.draw_string(font, p + Vector2(-70, 0), landmark.display_name, HORIZONTAL_ALIGNMENT_CENTER, 140, 10, color)


# --- crew ---------------------------------------------------------------------------------------

## One model per role (the player's role first), standing beside the rover at each stop.
## The saved Crew node holds one model per role; the player's role goes first, and each model
## gets the shared toon materials and looping clips.
func _build_crew() -> void:
	var by_role := {}
	for member in crew.get_children():
		by_role[StringName(member.name.to_snake_case())] = member
		CrewModel.stylize(member)
	if Engine.is_editor_hint():
		return
	if GameState.crew_role and by_role.has(GameState.crew_role.id):
		crew.move_child(by_role[GameState.crew_role.id], 0)
	for role in DataRegistry.crew_roles:  # roles added as data but missing from the scene
		if not by_role.has(role.id):
			crew.add_child(CrewModel.spawn(String(role.id)))


func _place_crew(instant := false) -> void:
	crew.visible = true
	# flatten the rover's axes so a tilted rover doesn't push the crew into the ground or wheels
	var side := Vector3(rover.global_transform.basis.x.x, 0.0, rover.global_transform.basis.x.z).normalized()
	var back := Vector3(rover.global_transform.basis.z.x, 0.0, rover.global_transform.basis.z.z).normalized()
	for i in crew.get_child_count():
		var member: Node3D = crew.get_child(i)
		var spot := rover.position - side * crew_stand_off_m + back * (1.2 * i - 1.2) - side * (0.6 * (i % 2))
		spot.y = _ground_y(spot)
		# climb out next to the rover, then walk to the spot (walk clip has no root motion)
		var start := rover.position - side * (crew_stand_off_m - 1.4)
		start.y = _ground_y(start)
		member.position = start
		member.look_at(Vector3(spot.x, start.y, spot.z), Vector3.UP, true)
		if instant:
			member.position = spot
			CrewModel.play(member, "idle")
			continue
		CrewModel.play(member, "walk")
		var t := create_tween()
		t.tween_property(member, "position", spot, start.distance_to(spot) / crew_walk_speed)
		t.tween_callback(func(): CrewModel.play(member, "idle"))


func _ground_y(p: Vector3) -> float:
	return terrain.height_at(Vector2(p.x, p.z) * terrain.px_per_m)


# --- keep stops and trails clear of scattered terrain props -------------------------------------

## Hides scattered trees/rocks (MultiMesh "Props_*" under the terrain) that stand on a stop,
## a landmark prop or a trail, so the rover and crew are never inside a tree.
func _clear_scatter() -> void:
	for landmark in trail_map.landmarks:
		var stop: Vector3 = terrain.map_to_world(landmark.map_position)
		terrain.keep_clear(Vector2(stop.x, stop.z), clear_stop_m)
		var off: Vector2 = _prop_offset.get(landmark.id, Vector2.ZERO)
		var at: Vector3 = terrain.map_to_world(landmark.map_position + off * terrain.px_per_m)
		terrain.keep_clear(Vector2(at.x, at.z), _prop_clear.get(landmark.id, clear_prop_m))
	for edge in trail_map.edges:
		var path := trail_map.path_of(edge)
		for i in path.size() - 1:
			var a: Vector3 = terrain.map_to_world(path[i])
			var b: Vector3 = terrain.map_to_world(path[i + 1])
			terrain.keep_clear_line(Vector2(a.x, a.z), Vector2(b.x, b.z), clear_trail_m)


## Half the widest horizontal extent of a node's meshes (metres).
func _footprint_radius(node: Node3D) -> float:
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var b := mesh.global_transform * mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		return 3.0
	return maxf(box.size.x, box.size.z) * 0.5


## Builds the default node tree (tools/bake_scenes.gd saves it as trail_world_3d.tscn).
func build_default_nodes() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := PixelWorldView.create()
	v.name = "View"
	add_child(v)
	var w: Node3D = v.get_node("SubViewport/World")
	for holder in ["Terrain", "Landmarks"]:
		var n := Node3D.new()
		n.name = holder
		w.add_child(n)
	var rig := CameraRig.new()
	rig.name = "CameraRig"
	rig.view = v
	w.add_child(rig)
	var r := PropFactory.rover()
	r.name = "Rover"
	w.add_child(r)
	rig.follow = r
	var c := Node3D.new()
	c.name = "Crew"
	w.add_child(c)
	for role_id in CrewModel.ROLES:
		var member: Node3D = (load("res://assets/models/crew/%s.glb" % role_id) as PackedScene).instantiate()
		member.name = String(role_id).to_pascal_case()
		c.add_child(member)
	var routes := MeshInstance3D.new()
	routes.name = "Routes"
	var route_mat := StandardMaterial3D.new()
	route_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	route_mat.vertex_color_use_as_albedo = true
	routes.material_override = route_mat
	w.add_child(routes)
	var labels := Control.new()
	labels.name = "Labels"
	labels.set_anchors_preset(Control.PRESET_FULL_RECT)
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(labels)
	var rt: Node = load("res://systems/travel/rover_travel.gd").new()
	rt.name = "RoverTravel"
	add_child(rt)
	var overlay := CrtOverlay.new()
	overlay.name = "CrtOverlay"
	add_child(overlay)
	var curtain := ColorRect.new()
	curtain.name = "LoadingCurtain"
	curtain.color = Color(0.02, 0.04, 0.08)
	curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	curtain.visible = false
	add_child(curtain)
	var loading := Label.new()
	loading.name = "Label"
	loading.text = "PLOTTING ROUTE..."
	loading.set_anchors_preset(Control.PRESET_CENTER)
	loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading.add_theme_color_override("font_color", LIGHT)
	curtain.add_child(loading)
	var h: Node = (load("res://ui/hud/trail_hud.tscn") as PackedScene).instantiate()
	h.name = "TrailHud"
	add_child(h)


## Pitches and rolls a vehicle so it sits on the slope under it instead of cutting into it.
func _tilt_to_ground(node: Node3D, half_length := 3.0) -> void:
	var p := node.position
	# heading only: flatten the current axes, or an old tilt would carry over onto flat ground
	var fwd := Vector3(node.global_transform.basis.z.x, 0.0, node.global_transform.basis.z.z).normalized()
	var side := Vector3.UP.cross(fwd).normalized()
	if node.global_transform.basis.x.dot(side) < 0.0:
		side = -side   # keep the model's own handedness
	var front := _ground_y(p + fwd * half_length)
	var back := _ground_y(p - fwd * half_length)
	var right := _ground_y(p + side * half_length * 0.5)
	var left := _ground_y(p - side * half_length * 0.5)
	var forward := (fwd * half_length * 2.0 + Vector3.UP * (front - back)).normalized()
	var across := (side * half_length + Vector3.UP * (right - left)).normalized()
	var up := forward.cross(across).normalized()
	if up.y < 0.0:
		up = -up
	# limit the tilt: a single steep terrain cell shouldn't tip the rover over
	var max_tilt := deg_to_rad(max_rover_tilt_deg)
	var tilt := up.angle_to(Vector3.UP)
	if tilt > max_tilt:
		up = Vector3.UP.slerp(up, max_tilt / tilt)
		forward = (fwd - up * fwd.dot(up)).normalized()
		across = up.cross(forward).normalized()
	node.global_transform.basis = Basis(across, up, forward).orthonormalized()
	node.position.y = (front + back + right + left) * 0.25
