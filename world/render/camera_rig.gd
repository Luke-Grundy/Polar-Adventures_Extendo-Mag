@tool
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
@export var macro_orbit_radius := 28.0
## Height of the camera above the rover.
@export var macro_orbit_height := 12.0
## Where the rover sits in the Macro picture: 0 = centre, 1 = bottom edge. The rest of the
## frame above it is landscape and sky toward the objectives.
@export_range(0.0, 0.95, 0.01) var macro_rover_screen_y := 0.6
## Vertical field of view of the wide lens (degrees).
@export_range(20.0, 90.0, 1.0) var macro_fov := 50.0
## How far past the rover the camera can see (raise this as the terrain gets bigger).
@export var macro_view_distance := 12000.0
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

	# --- the Macro shot: camera on the orbit circle, turned toward the objectives -------------
	var macro_from := _macro_position(subject)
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
	view.show_perspective(from, focus, fov, macro_view_distance, near)


## Camera position for the Macro shot: on the orbit circle around [param subject], on the far
## side from the objectives (or behind the rover when there are none), raised above the ground.
func _macro_position(subject: Vector3) -> Vector3:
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
	var from := subject - direction * macro_orbit_radius + Vector3.UP * macro_orbit_height
	if ground_height.is_valid():
		from.y = maxf(from.y, ground_height.call(from) + macro_ground_clearance)
	return from
