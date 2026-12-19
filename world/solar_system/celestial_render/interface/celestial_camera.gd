class_name CelestialCamera
extends Camera3D
## The 3D celestial renderer's own camera (Planets team, #165). Separate from the trail's
## CameraRig and from OrbitView's maths camera: it orbits a target point.
##   Left drag = turn round the target, wheel = zoom (moves closer, lens unchanged),
##   right or middle drag = pan, R = back to the start pose.
## The start pose matches the wall screen's SYSTEM overview (OrbitView: 2500 units away,
## tilted asin(orbit_squash) = 24.8 deg, focal 2500 * 0.9 px on a 300 px tall screen), so in
## APPARENT_SIZE scale every planet comes out the same number of pixels as the classic view.
## Smooth flights between targets and faster-sideways-than-zoom moves are Stage 5.

@export_group("Start pose")
## Point the camera turns round (view units, the system's centre = 0).
@export var target := Vector3.ZERO
## Turn round the target (degrees, 0 = looking from +z like the wall screen).
@export_range(-180.0, 180.0) var yaw_deg := 0.0
## Height angle above the orbit plane (degrees).
@export_range(-89.0, 89.0) var pitch_deg := 24.83
## Distance from the target (view units).
@export var distance := 2500.0
## Lens focal length in px for a 300 px tall screen (bigger = narrower lens). Sets fov.
@export var focal_px := 2250.0

@export_group("Controls")
## Degrees turned per pixel dragged.
@export var turn_speed := 0.4
## Distance change per wheel step (0.1 = 10% closer).
@export_range(0.01, 0.5) var zoom_step := 0.12
@export var min_distance := 40.0
@export var max_distance := 12000.0
## Pan speed: share of the distance moved per pixel dragged.
@export var pan_speed := 0.0004
## Let this camera read the mouse (off when another screen drives it).
@export var interactive := true

var _yaw := 0.0
var _pitch := 0.0
var _distance := 0.0
var _target := Vector3.ZERO
var _turning := false
var _panning := false


func _ready() -> void:
	reset_pose()


## Back to the start pose (the exports).
func reset_pose() -> void:
	_yaw = yaw_deg
	_pitch = pitch_deg
	_distance = distance
	_target = target
	_apply()


func set_view(p_yaw: float, p_pitch: float, p_distance: float, p_target := Vector3.ZERO) -> void:
	_yaw = p_yaw
	_pitch = clampf(p_pitch, -89.0, 89.0)
	_distance = clampf(p_distance, min_distance, max_distance)
	_target = p_target
	_apply()


## Orientation for the Starfield: x = right, y = up, z = forward (like OrbitView.camera_basis()).
func sky_basis() -> Basis:
	var b := global_transform.basis
	return Basis(b.x, b.y, -b.z)


func _apply() -> void:
	# focal_px is for a 300 px tall screen; fov is vertical, so it holds on any screen height
	fov = rad_to_deg(2.0 * atan(150.0 / focal_px))
	var yaw := deg_to_rad(_yaw)
	var pitch := deg_to_rad(_pitch)
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	far = maxf(4000.0, _distance * 4.0)
	near = maxf(0.05, _distance * 0.002)
	look_at_from_position(_target + dir * _distance, _target, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if not interactive:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				_turning = mb.pressed
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				_panning = mb.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					_distance = clampf(_distance * (1.0 - zoom_step), min_distance, max_distance)
					_apply()
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					_distance = clampf(_distance / (1.0 - zoom_step), min_distance, max_distance)
					_apply()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _turning:
			_yaw -= mm.relative.x * turn_speed
			_pitch = clampf(_pitch + mm.relative.y * turn_speed, -89.0, 89.0)
			_apply()
		elif _panning:
			var b := global_transform.basis
			_target += (-b.x * mm.relative.x + b.y * mm.relative.y) * _distance * pan_speed
			_apply()
	elif event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_R:
		reset_pose()
