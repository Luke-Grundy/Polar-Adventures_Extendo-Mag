@tool
class_name CameraRig
extends Node3D
## The outdoor camera. Drives the PixelWorldView's Camera3D with two shots and blends between them:
##
##   MICRO  close isometric view of the rover (orthographic, texel-snapped). Used while driving
##          and at stops.
##   MACRO  wide travel shot. The camera pulls back from the rover, stays on a circle around it
##          (radially locked) on the far side from the objectives, and looks out over the landscape
##          toward them (perspective lens). Used while driving (objective = where the rover is
##          heading) and at forks (objectives = the route choices).
##
##   CABIN  close third-person view inside the rover's cabin, used at stops. The camera stands at
##          the rover model's "Cam_Interior" node (high in the back corner behind the copilot seat)
##          and looks at "Cam_Interior_Target" (the front console): drag those in the rover scene
##          to move the shot. It flies in by dropping through the open roof: the cab roof,
##          "Exterior_CabShell", hides first, then the camera comes down between the ceiling ribs.
##          Turn use_rover_markers off to use this rig's cabin_eye / cabin_look instead. Rovers
##          without a cabin get a spot guessed from their size.
##
## Switch with set_mode(Mode.MACRO / MICRO / CABIN), toggle(), or the "camera_view" key.
##
## How the blend works: an orthographic camera can't be tweened into a perspective one directly,
## so the switch happens through a very long lens. A perspective camera with a tiny field of view
## parked far away looks almost the same as orthographic. The blend starts at that lens and, while
## it opens up to the Macro field of view, the camera flies in, keeping the subject the same size
## (a dolly zoom), and turns toward the objectives. Everything is driven by [member macro_amount]:
## 0 = Micro, 1 = Macro.
##
## Tunables are grouped in the Inspector. Distances are metres.

enum Mode { MICRO, MACRO, CABIN }

## Emitted when a transition finishes.
signal mode_changed(mode: Mode)

## The PixelWorldView whose camera this rig moves.
@export var view: PixelWorldView
## What the camera follows (the rover).
@export var follow: Node3D

@export_group("Micro (close iso)")
## Integer zoom: 1 = 1 m is 48 px, 2 = 24 px... Whole steps keep texels square and the same size.
@export_range(1, 8) var micro_zoom := 1
## Camera tilt down from level (degrees). Locked at 30 until the next playtest.
@export_range(10.0, 80.0, 0.5) var micro_pitch := 30.0
## Camera turn around the vertical axis (degrees). 45 = classic isometric diamond.
@export_range(-180.0, 180.0, 1.0) var micro_yaw := 45.0
## Shifts the framing ahead of the rover (metres, in world space). 0 keeps it centred.
@export var micro_offset := Vector3.ZERO

@export_group("Macro (wide shot)")
## Distance of the camera from the rover, measured along the ground (the orbit radius).
@export var macro_orbit_radius := 34.0
## Height of the camera above the rover.
@export var macro_orbit_height := 13.0
## Where the rover sits in the Macro picture: 0 = centre, 1 = bottom edge. The rest of the
## frame above it is landscape and sky toward the objectives.
@export_range(0.0, 0.95, 0.01) var macro_rover_screen_y := 0.72
## Vertical field of view of the wide lens (degrees).
@export_range(20.0, 90.0, 1.0) var macro_fov := 50.0
## How far past the rover the camera can see (raise this as the terrain gets bigger).
@export var macro_view_distance := 12000.0
## Keeps the camera at least this high above the ground under it.
@export var macro_ground_clearance := 3.0
## Keeps the line from the camera to the rover this far above any hill in between, so the
## rover never disappears behind a rise.
@export var macro_sightline_clearance := 1.5
## Seconds the camera takes to swing round when the heading changes (trail bends, forks).
@export var macro_turn_seconds := 1.2
## Seconds the camera takes to settle to a new height over bumpy ground.
@export var macro_height_seconds := 0.6

@export_group("Cabin (inside the rover)")
## Vertical field of view inside the cabin (degrees). Wide, so the cramped cabin fits the frame.
@export_range(30.0, 100.0, 1.0) var cabin_fov := 76.0
## Camera spot in the rover's own space when use_rover_markers is off or the rover has no
## Cam_Interior (metres; x across, y up from the ground, +z = front). Default: back corner of Modelling's haul-truck cabin, beside the ceiling pipes, in the gap
## between the first two ceiling ribs, so the drop through the roof touches nothing.
@export var cabin_eye := Vector3(1.9, 5.0, 2.6)
## Point the cabin camera looks at, in the rover's own space, when not using the markers (default: the left of the front
## console, so the seats, nav table, CRTs and windscreen are all in frame).
@export var cabin_look := Vector3(-0.9, 3.8, 5.6)
## Place the camera from the rover model's marker nodes (below), so moving Cam_Interior /
## Cam_Interior_Target in the rover scene moves the shot. Off: use cabin_eye / cabin_look.
@export var use_rover_markers := true
## Node in the rover model that places the cabin camera (when use_rover_markers is on).
@export var cabin_marker_name := &"Cam_Interior"
## Node in the rover model the cabin camera looks at (when use_rover_markers is on).
@export var cabin_target_name := &"Cam_Interior_Target"
## Rover part hidden while the camera is inside (the cab roof and upper walls). Its presence
## also tells the rig the rover has a walk-in cabin (otherwise the fallback spot is used).
@export var cabin_hide_name := &"Exterior_CabShell"
## Hide that part once the fly-in is this far along (0..1). Must happen before the camera
## reaches the roof on its way down.
@export_range(0.0, 1.0, 0.01) var cabin_hide_at := 0.35
## How far above cabin_eye the camera lines up before dropping in through the open roof (metres,
## straight up in the rover's space). The roof is about 1 m above the default eye.
@export var cabin_drop_height := 6.0
## Used when the rover has no marker: spot inside the rover as a fraction of its size
## (x across, y up from the bottom, z along, +z = front), looking forward.
@export var cabin_fallback_spot := Vector3(0.0, 0.8, 0.1)
## Seconds the fly-in from outside into the cabin takes (and back out).
@export var cabin_transition_seconds := 2.0

@export_group("Transition")
## Seconds a full Micro <-> Macro move takes.
@export var transition_seconds := 1.6
## Field of view the blend starts from: narrow enough to look orthographic (degrees).
@export_range(0.5, 10.0, 0.1) var long_lens_fov := 2.0

## Where the camera is between the two outdoor shots (0 = Micro, 1 = Macro). Tweened by set_mode().
@export_range(0.0, 1.0, 0.001) var macro_amount := 0.0
## How far the camera has flown into the cabin (0 = outdoors, 1 = inside). Tweened by set_mode().
@export_range(0.0, 1.0, 0.001) var cabin_amount := 0.0

## World positions the Macro shot looks toward (next landmark choices). Set by the scene.
var objectives: Array[Vector3] = []
## Optional ground height lookup, func(world_pos: Vector3) -> float, so the Macro camera never
## goes under a hill. The trail scene passes its terrain height here.
var ground_height: Callable

var mode := Mode.MICRO
var _tween: Tween
## Smoothed Macro heading (flat unit vector) and camera height; Vector3.ZERO / NAN = not set yet.
var _macro_dir := Vector3.ZERO
var _macro_y := NAN


func _ready() -> void:
	# Run after everything else each frame, so the camera sees where the rover is *this* frame.
	# (The rover moves fast at landscape scale; a one-frame lag can leave it off screen.)
	process_priority = 100
	if view:
		view.rig_controlled = true


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if InputMap.has_action(&"camera_view") and event.is_action_pressed(&"camera_view"):
		toggle()
		get_viewport().set_input_as_handled()


## Moves to [param new_mode] over the transition time (or at once with [param instant]).
## Going to CABIN keeps the outdoor shot where it is and flies in from it; leaving CABIN flies
## back out to the outdoor shot asked for.
func set_mode(new_mode: Mode, instant := false) -> void:
	mode = new_mode
	var cabin_goal := 1.0 if new_mode == Mode.CABIN else 0.0
	var macro_goal := macro_amount
	if new_mode != Mode.CABIN:
		macro_goal = 1.0 if new_mode == Mode.MACRO else 0.0
	if _tween:
		_tween.kill()
	if instant:
		macro_amount = macro_goal
		cabin_amount = cabin_goal
		mode_changed.emit(mode)
		return
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# a half-finished move only takes the time that is left
	_tween.tween_property(self, "macro_amount", macro_goal, transition_seconds * absf(macro_goal - macro_amount))
	_tween.tween_property(self, "cabin_amount", cabin_goal, cabin_transition_seconds * absf(cabin_goal - cabin_amount))
	_tween.chain().tween_callback(func(): mode_changed.emit(mode))


## C key: Micro <-> Macro outdoors; from the cabin it steps out to Macro.
func toggle() -> void:
	set_mode(Mode.MICRO if mode == Mode.MACRO else Mode.MACRO)


func _process(delta: float) -> void:
	if not (view and view.camera and follow):
		return
	var subject := follow.global_position
	var micro_focus := subject + micro_offset
	var micro_height := PixelWorldView.RENDER_SIZE.y / PixelWorldView.PX_PER_M * micro_zoom
	view.zoom = micro_zoom  # keeps the view's own numbers in step (labels, defaults)

	if macro_amount <= 0.0:
		_macro_dir = Vector3.ZERO  # next Macro shot starts straight on its heading
		_macro_y = NAN
		if cabin_amount <= 0.0:
			view.show_ortho(micro_focus, micro_height, -micro_pitch, micro_yaw)
			return

	# --- the Macro shot: camera on the orbit circle, turned toward the objectives -------------
	var macro_from := _macro_position(subject, delta)
	var to_subject := subject - macro_from
	var macro_yaw := rad_to_deg(atan2(-to_subject.x, -to_subject.z))
	# tilt so the rover sits macro_rover_screen_y down the frame; landscape fills the rest
	var down_to_subject := rad_to_deg(atan2(to_subject.y, Vector2(to_subject.x, to_subject.z).length()))
	var macro_pitch := down_to_subject + macro_fov * 0.5 * macro_rover_screen_y
	var macro_forward := -Basis.from_euler(Vector3(deg_to_rad(macro_pitch), deg_to_rad(macro_yaw), 0)).z
	# the blend frames around a point level with the rover, so the rover stays in shot throughout
	var macro_dist := to_subject.length()
	var macro_focus := macro_from + macro_forward * macro_dist
	# how tall the picture is at that point; used to match framing during the blend
	var macro_height := 2.0 * macro_dist * tan(deg_to_rad(macro_fov) * 0.5)

	# --- blend: every number slides from the Micro value to the Macro value --------------------
	var t := macro_amount
	var yaw := lerp_angle(deg_to_rad(micro_yaw), deg_to_rad(macro_yaw), t)
	var pitch := lerpf(-micro_pitch, macro_pitch, t)
	var focus := micro_focus.lerp(macro_focus, t)
	# sizes and lens angles change by ratios, so blend them on a log scale for an even feel
	var height := exp(lerpf(log(micro_height), log(macro_height), t))
	var fov := exp(lerpf(log(long_lens_fov), log(macro_fov), t))

	# the camera sits wherever this lens has to be to frame `height` metres at the focus
	var dist := height * 0.5 / tan(deg_to_rad(fov) * 0.5)
	var forward := -Basis.from_euler(Vector3(deg_to_rad(pitch), yaw, 0)).z
	var from := focus - forward * dist
	# near plane: start where the Micro clip-in-front had it (ridges stay cut away), then let it
	# ease back to normal over the move
	var near := 0.0
	if view.clip_in_front:
		var micro_keep := micro_height * 0.5 / tan(deg_to_rad(micro_pitch)) + view.clip_margin_m
		var clip_near := maxf(0.5, dist - micro_keep)
		near = lerpf(clip_near, clampf(dist * 0.02, 0.05, 50.0), t)

	# the cab roof comes off once the camera is most of the way in
	var shell := follow.find_child(String(cabin_hide_name), true, false) as Node3D
	if shell:
		shell.visible = cabin_amount < cabin_hide_at

	# --- fly into the cabin: slide position, aim and lens from the outdoor shot to the cabin ---
	if cabin_amount > 0.0:
		var cabin := _cabin_shot()
		var c := cabin_amount
		var cabin_from: Vector3 = cabin[0]
		var look_at: Vector3 = cabin[1]
		var above: Vector3 = cabin[2]
		# position closes in fast then settles (the gap shrinks like (1 - c)^2.5), so the rover
		# grows steadily on screen instead of staying tiny until the last moment
		var k := 1.0 - pow(1.0 - c, 2.5)
		# curved path (cubic Bezier, both middle handles on the spot above the open roof) from the
		# outdoor shot down to the eye: it lines up over the roof, and the last stretch is a
		# straight drop, clear of ribs, pipes and walls
		# how tall the outdoor picture is at the rover; the lens keeps that size while the camera
		# closes in (dolly zoom), so the rover never shrinks away at the start of the move
		var frame_height := 2.0 * from.distance_to(subject) * tan(deg_to_rad(fov) * 0.5)
		from = from.bezier_interpolate(above, above, cabin_from, k)
		focus = focus.lerp(look_at, k)
		var match_fov := rad_to_deg(2.0 * atan(frame_height * 0.5 / maxf(from.distance_to(subject), 0.01)))
		# the lens can't open wider than the cabin lens; over the last stretch it settles on it
		fov = lerpf(minf(match_fov, cabin_fov), cabin_fov, smoothstep(0.7, 1.0, c))
		near = lerpf(near if near > 0.0 else clampf(dist * 0.02, 0.05, 50.0), 0.05, c)
		# never let the near plane reach the rover while flying in
		near = maxf(0.05, minf(near, from.distance_to(subject) * 0.25))
		# dropping in through the roof the cabin furniture is within a metre or two: open the near
		# plane right up so seat backs and the nav table aren't sliced
		near = maxf(0.05, minf(near, 0.05 + from.distance_to(cabin_from) * 0.1))
	view.show_perspective(from, focus, fov, macro_view_distance, near)


## Returns [camera position, look point, drop-in point above the roof] for the cabin view, in
## world space: from cabin_eye / cabin_look (or the rover's markers), or, for a rover without a
## cabin, from cabin_fallback_spot and the rover's size.
func _cabin_shot() -> Array:
	var rover := follow.global_transform
	var up := rover.basis.y.normalized()
	if use_rover_markers:
		var marker := follow.find_child(String(cabin_marker_name), true, false) as Node3D
		if marker:
			var t := marker.global_transform
			var target := follow.find_child(String(cabin_target_name), true, false) as Node3D
			var look := target.global_position if target else t.origin - t.basis.z * 10.0
			return [t.origin, look, t.origin + up * cabin_drop_height]
	if follow.find_child(String(cabin_hide_name), true, false):
		var eye := rover * cabin_eye
		return [eye, rover * cabin_look, eye + up * cabin_drop_height]
	var box := _local_bounds(follow)
	var spot := box.position + box.size * Vector3(0.5 + cabin_fallback_spot.x * 0.5, cabin_fallback_spot.y, 0.5 + cabin_fallback_spot.z * 0.5)
	var at := rover * spot
	var forward := rover.basis.z.normalized()  # rover models face +Z
	return [at, at + forward * 10.0, at + up * cabin_drop_height]


## Bounding box of every mesh under [param node], in that node's own space.
static func _local_bounds(node: Node3D) -> AABB:
	var inv := node.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var b := inv * mesh.global_transform * mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box if not first else AABB(Vector3(-1, 0, -2), Vector3(2, 2, 4))


## Camera position for the Macro shot: on the orbit circle around [param subject], on the far
## side from the objectives (or behind the rover when there are none), raised above the ground
## and above any hill between it and the rover. Heading and height ease in over [param delta].
func _macro_position(subject: Vector3, delta: float) -> Vector3:
	var direction := follow.global_transform.basis.z  # rover models face +Z
	if not objectives.is_empty():
		var middle := Vector3.ZERO
		for p in objectives:
			middle += p
		middle /= objectives.size()
		var flat := Vector3(middle.x - subject.x, 0.0, middle.z - subject.z)
		if flat.length() > 0.01:
			direction = flat
	direction = Vector3(direction.x, 0.0, direction.z).normalized()
	if direction == Vector3.ZERO:
		direction = Vector3.FORWARD

	# swing round smoothly instead of snapping at every bend
	if _macro_dir == Vector3.ZERO:
		_macro_dir = direction
	else:
		_macro_dir = _macro_dir.slerp(direction, _ease(delta, macro_turn_seconds)).normalized()

	var from := subject - _macro_dir * macro_orbit_radius + Vector3.UP * macro_orbit_height
	if ground_height.is_valid():
		from.y = maxf(from.y, ground_height.call(from) + macro_ground_clearance)
		# lift until the sightline to the rover clears every rise in between
		for i in range(1, 6):
			var f := i / 6.0
			var p := from.lerp(subject, f)
			var ground: float = ground_height.call(p) + macro_sightline_clearance
			if p.y < ground:
				# raise the camera end so this point of the line moves up to the ground
				from.y += (ground - p.y) / (1.0 - f)
	# settle to new heights smoothly over bumpy ground (never below the ground, though)
	var wanted_y := from.y
	_macro_y = wanted_y if is_nan(_macro_y) else lerpf(_macro_y, wanted_y, _ease(delta, macro_height_seconds))
	from.y = maxf(_macro_y, wanted_y - macro_orbit_height * 0.5)
	return from


## Fraction to move this frame for an exponential ease that settles in about [param seconds].
static func _ease(delta: float, seconds: float) -> float:
	return 1.0 if seconds <= 0.0 else 1.0 - exp(-delta * 3.0 / seconds)
