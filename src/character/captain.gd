class_name Captain
extends Node3D
## The player character: follows a path of points (in its parent's space),
## turning smoothly toward where it walks, with a procedural, grounded walk
## (hip/knee swing matched to speed, small 2 cm bob, counter-swinging arms),
## a quiet idle (breathing, weight shift, glancing about) and a seated pose.
## Emits `arrived` when the path is finished.

signal arrived

const WALK_SPEED := 1.35        ## m/s
const ACCEL := 3.0              ## m/s^2
const TURN_RATE := 300.0        ## deg/s
const STRIDE := 1.45            ## m per full walk cycle

enum State { IDLE, WALK, SIT }

var state := State.IDLE
var facing := 0.0               ## yaw in degrees; 0 = facing -Z
var speed := 0.0
var _path := PackedVector3Array()
var _idx := 0
var _phase := 0.0
var _walk_w := 0.0              ## blend idle <-> walk
var _sit_w := 0.0
var _t := 0.0
var _look := 0.0
var _look_target := 0.0
var _look_timer := 3.0
var _turn_only := false
var _final_facing := NAN

var _body: Node3D
var _head: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _hip_l: Node3D
var _hip_r: Node3D
var _knee_l: Node3D
var _knee_r: Node3D
var _meshes := {}
var mode := -1


func build(mat: Material) -> void:
	_body = _node(self, Vector3(0, CaptainBuilder.HIP_Y, 0), "torso")
	_head = _node(_body, Vector3(0, CaptainBuilder.NECK_Y - CaptainBuilder.HIP_Y, 0), "head")
	_arm_l = _node(_body, Vector3(-CaptainBuilder.SHOULDER_X, CaptainBuilder.SHOULDER_Y - CaptainBuilder.HIP_Y, 0), "arm_l")
	_arm_r = _node(_body, Vector3(CaptainBuilder.SHOULDER_X, CaptainBuilder.SHOULDER_Y - CaptainBuilder.HIP_Y, 0), "arm_r")
	_hip_l = _node(_body, Vector3(-CaptainBuilder.HIP_X, -0.02, 0), "thigh_l")
	_hip_r = _node(_body, Vector3(CaptainBuilder.HIP_X, -0.02, 0), "thigh_r")
	_knee_l = _node(_hip_l, Vector3(0, -CaptainBuilder.KNEE_DROP, 0), "shin_l")
	_knee_r = _node(_hip_r, Vector3(0, -CaptainBuilder.KNEE_DROP, 0), "shin_r")
	apply_mode(ArtStyle.mode)


## Voxel figure in Voxel and Hybrid modes, modelled figure in Traditional.
func apply_mode(m: int) -> void:
	if m == mode:
		return
	mode = m
	var parts := CaptainBuilder.build_poly(WorldLook.poly_material()) if m == ArtStyle.Mode.TRADITIONAL else CaptainBuilder.build(WorldLook.voxel_material())
	for key in _meshes:
		(_meshes[key] as MeshInstance3D).mesh = parts[key]


func _node(parent: Node3D, pos: Vector3, part: String) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	var mi := MeshInstance3D.new()
	n.add_child(mi)
	_meshes[part] = mi
	return n


## Walk along `points` (parent space). `end_facing` (deg) is faced on arrival.
func walk(points: PackedVector3Array, end_facing: float = NAN) -> void:
	_path = points
	_idx = 0
	_final_facing = end_facing
	if state == State.SIT:
		_sit_w = minf(_sit_w, 1.0)
	state = State.WALK if not points.is_empty() else State.IDLE
	if points.is_empty():
		_finish()


func stop() -> void:
	_path = PackedVector3Array()
	state = State.IDLE


func sit(seat: Vector3, face: float) -> void:
	_path = PackedVector3Array()
	position = seat
	facing = face
	state = State.SIT


func is_busy() -> bool:
	return state == State.WALK


static func yaw_to(d: Vector3) -> float:
	return rad_to_deg(atan2(-d.x, -d.z))


func _finish() -> void:
	state = State.IDLE
	_path = PackedVector3Array()
	arrived.emit()


func _process(dt: float) -> void:
	_t += dt
	var moving := false
	if state == State.WALK and _idx < _path.size():
		var target := _path[_idx]
		var to := target - position
		var flat := Vector3(to.x, 0.0, to.z)
		var d := flat.length()
		if d < 0.04:
			position = target
			_idx += 1
			if _idx >= _path.size():
				speed = 0.0
				_finish()
		else:
			var want := yaw_to(flat)
			var diff := wrapf(want - facing, -180.0, 180.0)
			facing += clampf(diff, -TURN_RATE * dt, TURN_RATE * dt)
			# Slow down for sharp turns and on the final approach.
			var turn_k := clampf(1.0 - (absf(diff) - 25.0) / 80.0, 0.0, 1.0)
			var remaining := d
			for i in range(_idx + 1, _path.size()):
				remaining += _path[i].distance_to(_path[i - 1])
			var target_speed := minf(WALK_SPEED * turn_k, sqrt(2.0 * ACCEL * remaining) * 0.9 + 0.15)
			speed = move_toward(speed, target_speed, ACCEL * dt)
			var step := minf(speed * dt, d)
			var dir := flat / d
			position += dir * step
			# Follow the path's height (ramps, gangway).
			var seg_from := _path[_idx - 1] if _idx > 0 else position
			var seg_len := Vector2(target.x - seg_from.x, target.z - seg_from.z).length()
			if seg_len > 0.001:
				var k := 1.0 - (d - step) / seg_len
				position.y = lerpf(seg_from.y, target.y, clampf(k, 0.0, 1.0))
			moving = speed > 0.05
	elif state != State.WALK and not is_nan(_final_facing):
		var diff2 := wrapf(_final_facing - facing, -180.0, 180.0)
		facing += clampf(diff2, -TURN_RATE * 0.6 * dt, TURN_RATE * 0.6 * dt)
		if absf(diff2) < 0.5:
			_final_facing = NAN
	rotation = Vector3(0.0, deg_to_rad(facing), 0.0)
	_animate(dt, moving)


func _animate(dt: float, moving: bool) -> void:
	_walk_w = move_toward(_walk_w, 1.0 if moving else 0.0, dt * 4.0)
	_sit_w = move_toward(_sit_w, 1.0 if state == State.SIT else 0.0, dt * 2.5)
	_phase = fmod(_phase + speed * dt / STRIDE * TAU, TAU)
	var s := sin(_phase)
	var c := cos(_phase)
	var w := _walk_w * clampf(speed / WALK_SPEED, 0.35, 1.0)

	# Idle: breathing, weight shift, glancing about now and then.
	_look_timer -= dt
	if _look_timer <= 0.0:
		_look_timer = 2.5 + fmod(_t * 7.3, 4.0)
		_look_target = 0.0 if absf(_look_target) > 1.0 else (fmod(_t * 13.7, 50.0) - 25.0)
	_look = lerpf(_look, _look_target * (1.0 - _walk_w) * (1.0 - _sit_w * 0.5), 1.0 - exp(-dt * 2.0))
	var breathe := sin(_t * 1.6) * 0.008
	var shift := sin(_t * 0.37) * 0.012 * (1.0 - _walk_w)

	# Walk: hips swing +-24 deg, knees bend in the swing phase, 2 cm bob.
	var hip := 24.0 * w
	var hl := hip * s
	var hr := -hip * s
	var kl := -maxf(0.0, -c) * 38.0 * w - 4.0 * w
	var kr := -maxf(0.0, c) * 38.0 * w - 4.0 * w
	var bob := (absf(c) - 0.6) * 0.035 * w
	var arm := 18.0 * w

	# Seated: thighs forward, shins down, hips lowered onto the seat.
	hl = lerpf(hl, 88.0, _sit_w)
	hr = lerpf(hr, 84.0, _sit_w)
	kl = lerpf(kl, -86.0, _sit_w)
	kr = lerpf(kr, -80.0, _sit_w)
	var body_y := CaptainBuilder.HIP_Y + bob + breathe * 0.3
	body_y = lerpf(body_y, 0.47, _sit_w)
	_body.position = Vector3(shift, body_y, 0.0)
	_body.rotation = Vector3(deg_to_rad(-3.0 * w + breathe * 40.0 - 4.0 * _sit_w), deg_to_rad(4.0 * s * w), 0.0)
	_hip_l.rotation = Vector3(deg_to_rad(hl), 0.0, 0.0)
	_hip_r.rotation = Vector3(deg_to_rad(hr), 0.0, 0.0)
	_knee_l.rotation = Vector3(deg_to_rad(kl), 0.0, 0.0)
	_knee_r.rotation = Vector3(deg_to_rad(kr), 0.0, 0.0)
	var arm_rest := lerpf(0.0, 35.0, _sit_w)
	_arm_l.rotation = Vector3(deg_to_rad(-arm * s + arm_rest), 0.0, deg_to_rad(-4.0))
	_arm_r.rotation = Vector3(deg_to_rad(arm * s + arm_rest), 0.0, deg_to_rad(4.0))
	_head.rotation = Vector3(deg_to_rad(2.0 * w), deg_to_rad(_look), 0.0)
