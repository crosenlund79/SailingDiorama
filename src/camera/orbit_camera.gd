class_name OrbitCamera
extends Camera3D
## Rotatable "isometric" camera: a restrained-perspective (narrow FOV) orbit
## around the yacht. Far away it frames the whole diorama like a miniature;
## close in and low it looks up at the sails from near deck level. Smoothly
## eased; never goes under the water or inside the hull.

const DEFAULT_YAW := 38.0
const DEFAULT_PITCH := 31.0
const DEFAULT_DIST := 92.0
const MIN_DIST := 11.0
const MAX_DIST := 130.0
const MIN_PITCH := 1.5
const MAX_PITCH := 82.0

var yaw := DEFAULT_YAW
var pitch := DEFAULT_PITCH
var dist := DEFAULT_DIST
var _yaw_t := DEFAULT_YAW
var _pitch_t := DEFAULT_PITCH
var _dist_t := DEFAULT_DIST
var _dragging := false
var water_height := Callable()   ## optional: (Vector2) -> float


func _ready() -> void:
	fov = 30.0
	near = 0.1
	far = 600.0
	_apply()


func reset_view() -> void:
	_yaw_t = DEFAULT_YAW
	_pitch_t = DEFAULT_PITCH
	_dist_t = DEFAULT_DIST


## 0 far (whole diorama) .. 1 close (admiring the sails).
func closeness() -> float:
	return 1.0 - smoothstep(16.0, 70.0, dist)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist_t = clampf(_dist_t * 0.88, MIN_DIST, MAX_DIST)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist_t = clampf(_dist_t / 0.88, MIN_DIST, MAX_DIST)
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_yaw_t -= mm.relative.x * 0.25
		_pitch_t = clampf(_pitch_t + mm.relative.y * 0.2, MIN_PITCH, MAX_PITCH)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_C or event.keycode == KEY_HOME:
			reset_view()


func _process(dt: float) -> void:
	var orbit := Input.get_axis("cam_left", "cam_right")
	var elev := Input.get_axis("cam_down", "cam_up")
	var zoom := Input.get_axis("cam_in", "cam_out")
	_yaw_t += orbit * 70.0 * dt
	_pitch_t = clampf(_pitch_t + elev * 35.0 * dt, MIN_PITCH, MAX_PITCH)
	_dist_t = clampf(_dist_t * (1.0 + zoom * 1.2 * dt), MIN_DIST, MAX_DIST)
	var k := 1.0 - exp(-dt * 6.0)
	yaw = lerpf(yaw, _yaw_t, k)
	pitch = lerpf(pitch, _pitch_t, k)
	dist = lerpf(dist, _dist_t, 1.0 - exp(-dt * 5.0))
	_apply()


func _apply() -> void:
	var c := closeness()
	fov = lerpf(30.0, 52.0, c)
	# Look at the hull from afar; at the middle of the sail plan when close.
	var target := Vector3(0.0, lerpf(0.6, 6.5, c), 0.0)
	var p := deg_to_rad(pitch)
	var y := deg_to_rad(yaw)
	var offs := Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p)) * dist
	var pos := target + offs
	# Stay above the water (deck-level views skim just over the waves).
	var floor_y := 1.1
	if water_height.is_valid():
		floor_y = maxf(floor_y, float(water_height.call(Vector2(pos.x, pos.z))) + 1.0)
	pos.y = maxf(pos.y, floor_y)
	look_at_from_position(pos, target, Vector3.UP)
