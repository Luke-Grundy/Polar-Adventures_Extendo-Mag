class_name CameraRig
extends Node3D
## The outdoor camera. Drives the PixelWorldView's Camera3D with two shots and blends between them:
##
##   MICRO  close isometric view of the rover (orthographic, texel-snapped). Used while driving
##          and at stops.
##   MACRO  wide shot for choosing where to go next. The camera pulls back from the rover, stays on
##          a circle around it (radially locked) on the far side from the objectives, and pans up to
##          look out over the landscape toward them (perspective lens).
##
## Switch with set_mode(Mode.MACRO) / set_mode(Mode.MICRO), toggle(), or the "camera_view" key.
##
## How the blend works: an orthographic camera can't be tweened into a perspective one directly,
## so the switch happens through a very long lens. A perspective camera with a tiny field of view
## parked far away looks almost the same as orthographic. The blend starts at that lens and, while
## it opens up to the Macro field of view, the camera flies in, keeping the subject the same size
## (a dolly zoom), and turns toward the objectives. Everything is driven by [member macro_amount]:
## 0 = Micro, 1 = Macro.
##
## Tunables are grouped in the Inspector. Distances are metres.

enum Mode { MICRO, MACRO }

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
@export var macro_orbit_radius := 18.0
## Height of the camera above the rover.
@export var macro_orbit_height := 7.0
## How far past the rover the camera aims if the objectives are closer than this.
@export var macro_min_look_distance := 60.0
## Never aims further than this (keeps the horizon in frame when objectives are far away).
@export var macro_max_look_distance := 600.0
## Raises the aim point so the shot shows more sky and horizon ("pan up").
@export var macro_aim_lift := 6.0
## Vertical field of view of the wide lens (degrees).
@export_range(20.0, 90.0, 1.0) var macro_fov := 50.0
## How far past the aim point the camera can see (raise this as the terrain gets bigger).
@export var macro_view_distance := 4000.0
## Keeps the camera at least this high above the ground under it.
@export var macro_ground_clearance := 3.0

@export_group("Transition")
## Seconds a full Micro <-> Macro move takes.
@export var transition_seconds := 1.6
## Field of view the blend starts from: narrow enough to look orthographic (degrees).
@export_range(0.5, 10.0, 0.1) var long_lens_fov := 2.0

## Where the camera is between the two shots (0 = Micro, 1 = Macro). Tweened by set_mode().
@export_range(0.0, 1.0, 0.001) var macro_amount := 0.0

## World positions the Macro shot looks toward (next landmark choices). Set by the scene.
var objectives: Array[Vector3] = []
## Optional ground height lookup, func(world_pos: Vector3) -> float, so the Macro camera never
## goes under a hill. The trail scene passes its terrain height here.
var ground_height: Callable

var mode := Mode.MICRO
var _tween: Tween


func _ready() -> void:
	if view:
		view.rig_controlled = true


func _unhandled_input(event: InputEvent) -> void:
	if InputMap.has_action(&"camera_view") and event.is_action_pressed(&"camera_view"):
		toggle()
		get_viewport().set_input_as_handled()


## Moves to [param new_mode] over [member transition_seconds] (or at once with [param instant]).
func set_mode(new_mode: Mode, instant := false) -> void:
	mode = new_mode
	var goal := 1.0 if new_mode == Mode.MACRO else 0.0
	if _tween:
		_tween.kill()
	if instant or transition_seconds <= 0.0:
		macro_amount = goal
		mode_changed.emit(mode)
		return
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# a half-finished move only takes the time that is left
	var seconds := transition_seconds * absf(goal - macro_amount)
	_tween.tween_property(self, "macro_amount", goal, seconds)
	_tween.tween_callback(func(): mode_changed.emit(mode))


func toggle() -> void:
	set_mode(Mode.MICRO if mode == Mode.MACRO else Mode.MACRO)


func _process(_delta: float) -> void:
	if not (view and view.camera and follow):
		return
	var subject := follow.global_position
	var micro_focus := subject + micro_offset
	var micro_height := PixelWorldView.RENDER_SIZE.y / PixelWorldView.PX_PER_M * micro_zoom
	view.zoom = micro_zoom  # keeps the view's own numbers in step (labels, defaults)

	if macro_amount <= 0.0:
		view.show_ortho(micro_focus, micro_height, -micro_pitch, micro_yaw)
		return

	# --- the Macro shot: camera on the orbit circle, aiming out at the objectives -------------
	var macro := _macro_shot(subject)
	var macro_from: Vector3 = macro[0]
	var macro_aim: Vector3 = macro[1]
	var to_aim := macro_aim - macro_from
	var macro_yaw := rad_to_deg(atan2(-to_aim.x, -to_aim.z))
	var macro_pitch := rad_to_deg(asin(clampf(to_aim.normalized().y, -1.0, 1.0)))
	var macro_dist := to_aim.length()
	# how tall the picture is at the aim point; used to match framing during the blend
	var macro_height := 2.0 * macro_dist * tan(deg_to_rad(macro_fov) * 0.5)

	# --- blend: every number slides from the Micro value to the Macro value --------------------
	var t := macro_amount
	var yaw := lerp_angle(deg_to_rad(micro_yaw), deg_to_rad(macro_yaw), t)
	var pitch := lerpf(-micro_pitch, macro_pitch, t)
	var focus := micro_focus.lerp(macro_aim, t)
	# sizes and lens angles change by ratios, so blend them on a log scale for an even feel
	var height := exp(lerpf(log(micro_height), log(macro_height), t))
	var fov := exp(lerpf(log(long_lens_fov), log(macro_fov), t))

	# the camera sits wherever this lens has to be to frame `height` metres at the focus
	var dist := height * 0.5 / tan(deg_to_rad(fov) * 0.5)
	var forward := -Basis.from_euler(Vector3(deg_to_rad(pitch), yaw, 0)).z
	var from := focus - forward * dist
	view.show_perspective(from, focus, fov, macro_view_distance)


## Returns [camera position, aim point] for the Macro shot around [param subject].
func _macro_shot(subject: Vector3) -> Array:
	# which way to look: toward the middle of the objectives (or the way the rover faces)
	var middle := subject - follow.global_transform.basis.z * macro_min_look_distance
	if not objectives.is_empty():
		middle = Vector3.ZERO
		for p in objectives:
			middle += p
		middle /= objectives.size()
	var flat := Vector3(middle.x - subject.x, 0.0, middle.z - subject.z)
	var direction := flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
	var look_distance := clampf(flat.length(), macro_min_look_distance, macro_max_look_distance)

	# camera: behind the rover on the orbit circle, raised
	var from := subject - direction * macro_orbit_radius + Vector3.UP * macro_orbit_height
	# aim: out over the land toward the objectives, lifted to show the horizon
	var aim := subject + direction * look_distance
	aim.y = middle.y if not objectives.is_empty() else subject.y
	if ground_height.is_valid():
		from.y = maxf(from.y, ground_height.call(from) + macro_ground_clearance)
		aim.y = maxf(aim.y, ground_height.call(aim))
	aim.y += macro_aim_lift
	return [from, aim]
