class_name SailingModel
extends RefCounted
## Lightweight real-time sailing model for one cruising sloop (~11 m).
## Pure logic (no nodes) so it is testable headless.
##
## Reused from WorldSailorSim (Between Horizons sailing knowledge): the polar
## shape (angle-efficiency curve, wind factor 1 - exp(-tws/scale), light-air
## smoothstep), the 35 deg no-go zone, point-of-sail thresholds, signed wind
## angle convention (+ = wind from starboard) and the trim speed-factor idea.
## Added here (WorldSailorSim has none of it): apparent wind, sheet-limited
## boom with angle of attack and luffing, momentum, turning, tack / jibe
## manoeuvres, motor-sailing, anchoring, heel force and leeway.
##
## Conventions: heading and wind are compass degrees (0 = north = world -Z,
## 90 = east = world +X). Speed in m/s internally, knots for display.

const KN := 0.514444

# --- Polar (WorldSailorSim's 33 ft sloop shape; upwind raised for a real-time
# 36 ft cruiser: ~4 kn at 45 deg TWA in 12 kn. Gameplay tuning, not measured).
const MAX_SAIL_KN := 7.6
const WIND_SCALE_KN := 9.0
const LIGHT_AIR_MIN_KN := 0.8
const LIGHT_AIR_FULL_KN := 3.0
const NO_GO_DEG := 35.0
const EFFICIENCY := [
	Vector2(0, 0.0), Vector2(35, 0.0), Vector2(40, 0.5), Vector2(45, 0.66), Vector2(55, 0.79),
	Vector2(65, 0.87), Vector2(80, 0.94), Vector2(95, 0.98), Vector2(110, 1.0), Vector2(125, 0.97),
	Vector2(140, 0.9), Vector2(155, 0.8), Vector2(170, 0.7), Vector2(180, 0.66),
]
const ENGINE_KN := 5.6
const HULL_SPEED_KN := 8.2

# --- Dynamics.
const TAU_ACCEL := 7.0        ## s, heavy displacement hull picks up speed slowly
const TAU_DECEL := 14.0       ## s, and carries her way
const TAU_ANCHOR := 2.2       ## s, anchor bites
const MAX_YAW_RATE := 10.0    ## deg/s at full steerage way
const TAU_YAW := 0.7          ## s
const HOIST_RATE := 0.28      ## sail hoist/furl per second
const SHEET_RATE := 0.32      ## sheet travel per second of input

enum Manoeuvre { NONE, TACK, JIBE }

# --- State.
var wind := Wind.new()
var heading := 20.0
var speed := 0.0               ## m/s through the water, along the heading
var yaw_rate := 0.0            ## deg/s
var sheet := 0.35              ## 0 = sheeted hard in, 1 = eased right out
var helm := 0.0                ## -1 port .. +1 starboard (player input)
var engine_on := false
var anchored := false
var sails_wanted := true
var hoist := 1.0               ## 0 furled .. 1 fully set (animated)
var manoeuvre := Manoeuvre.NONE
var _turn_left := 0.0          ## deg still to turn in the manoeuvre
var _turn_dir := 0.0
var _anchor_t := 0.0

# --- Derived each step (read by visuals, HUD, motion).
var twa := 0.0                 ## signed true wind angle, + = from starboard
var awa := 0.0                 ## signed apparent wind angle
var aws_kn := 0.0
var boom_limit := 0.0          ## deg the sheet lets the boom out
var boom_opt := 0.0            ## deg, best boom angle for this apparent wind
var attack := 0.0              ## deg, mainsail angle of attack
var luff := 0.0                ## 0..1 how much the sails are luffing
var trim_factor := 1.0
var sail_drive := 0.0          ## 0..1 useful drive (for heel, sounds)
var target_kn := 0.0
var rudder := 0.0              ## -1..1 actual rudder (player or autopilot)
var leeway_deg := 0.0


static func wrap180(a: float) -> float:
	return fposmod(a + 180.0, 360.0) - 180.0


static func bearing_of(v: Vector2) -> float:
	return fposmod(rad_to_deg(atan2(v.x, -v.y)), 360.0)


static func heading_vector(h_deg: float) -> Vector2:
	var r := deg_to_rad(h_deg)
	return Vector2(sin(r), -cos(r))


static func angle_efficiency(true_wind_angle: float) -> float:
	var a := absf(true_wind_angle)
	for i in range(1, EFFICIENCY.size()):
		var p: Vector2 = EFFICIENCY[i]
		if a <= p.x:
			var q: Vector2 = EFFICIENCY[i - 1]
			return lerpf(q.y, p.y, (a - q.x) / (p.x - q.x))
	return EFFICIENCY[-1].y


## Polar speed with perfect trim, knots.
static func polar_kn(tws_kn: float, true_wind_angle: float) -> float:
	var wf := 1.0 - exp(-maxf(tws_kn, 0.0) / WIND_SCALE_KN)
	wf *= smoothstep(LIGHT_AIR_MIN_KN, LIGHT_AIR_FULL_KN, tws_kn)
	return MAX_SAIL_KN * wf * angle_efficiency(true_wind_angle)


static func point_of_sail(true_wind_angle: float) -> String:
	var a := absf(true_wind_angle)
	if a < NO_GO_DEG:
		return "In irons"
	if a < 60.0:
		return "Close-hauled"
	if a < 80.0:
		return "Close reach"
	if a < 105.0:
		return "Beam reach"
	if a < 150.0:
		return "Broad reach"
	return "Running"


## Best boom angle off the centreline for an apparent wind angle.
static func optimal_boom(apparent_angle: float) -> float:
	return clampf(absf(apparent_angle) * 0.6 - 9.0, 4.0, 82.0)


static func sheet_to_boom(s: float) -> float:
	return lerpf(3.0, 85.0, clampf(s, 0.0, 1.0))


static func boom_to_sheet(b: float) -> float:
	return clampf((b - 3.0) / 82.0, 0.0, 1.0)


func velocity() -> Vector2:
	var fwd := heading_vector(heading)
	var side := heading_vector(heading + 90.0)
	return fwd * speed + side * speed * tan(deg_to_rad(leeway_deg))


func speed_kn() -> float:
	return speed / KN


func trim_status() -> String:
	if hoist < 0.5:
		return "Sails furled"
	if absf(twa) < NO_GO_DEG:
		return "In the no-go zone"
	var err := boom_limit - boom_opt
	if luff > 0.45:
		return "Luffing - trim in"
	if err > 7.0:
		return "A little loose"
	if err < -8.0:
		return "Over-trimmed - ease"
	return "Well trimmed"


func tack() -> bool:
	if anchored or absf(twa) > 100.0:
		return false
	manoeuvre = Manoeuvre.TACK
	_turn_dir = signf(twa) if twa != 0.0 else 1.0
	# Through the wind and on to a close-hauled course (>= 45 deg) on the new tack.
	_turn_left = absf(twa) + maxf(absf(twa), 45.0)
	return true


func jibe() -> bool:
	if anchored or absf(twa) < 80.0:
		return false
	manoeuvre = Manoeuvre.JIBE
	_turn_dir = -signf(twa) if twa != 0.0 else 1.0
	_turn_left = 360.0 - 2.0 * absf(twa)
	return true


func set_anchor(down: bool) -> void:
	if down == anchored:
		return
	anchored = down
	manoeuvre = Manoeuvre.NONE
	if down:
		engine_on = false
		sails_wanted = false
		_anchor_t = 0.0
	else:
		sails_wanted = true


func step(dt: float) -> void:
	wind.step(dt)
	var tws := wind.speed_kn
	twa = wrap180(wind.from_deg - heading)

	# Apparent wind = true wind - boat velocity.
	var aw := wind.velocity() - velocity()
	aws_kn = aw.length() / KN
	awa = wrap180(bearing_of(-aw) - heading) if aw.length() > 0.01 else twa

	# Sails: hoist / furl.
	hoist = move_toward(hoist, 1.0 if sails_wanted else 0.0, HOIST_RATE * dt)

	# Mainsail: the boom goes out to the sheet limit unless the wind holds it
	# closer (then the sail lies head to wind and luffs).
	boom_limit = sheet_to_boom(sheet)
	boom_opt = optimal_boom(awa)
	var boom := minf(minf(absf(awa), boom_limit), 85.0)
	attack = absf(awa) - boom
	var luff_main := 1.0 - smoothstep(3.0, 11.0, attack)
	luff = luff_main
	var err := boom_limit - boom_opt
	if err >= 0.0:
		trim_factor = 1.0 - 0.75 * pow(clampf(err / 26.0, 0.0, 1.0), 1.4)
	else:
		trim_factor = 1.0 - 0.45 * pow(clampf(-err / 30.0, 0.0, 1.0), 1.4)
	trim_factor *= 1.0 - 0.8 * luff_main
	var sail_kn := polar_kn(tws, twa) * trim_factor * hoist
	sail_drive = clampf(trim_factor * hoist * (1.0 - luff_main), 0.0, 1.0)

	# Target speed: sail, engine or both (motor-sailing), or anchored.
	if engine_on:
		target_kn = minf(sqrt(ENGINE_KN * ENGINE_KN + sail_kn * sail_kn), HULL_SPEED_KN)
	else:
		target_kn = sail_kn
	var target := target_kn * KN
	var tau := TAU_ACCEL if target > speed else TAU_DECEL
	if anchored:
		target = 0.0
		tau = TAU_ANCHOR
	speed += (target - speed) * (1.0 - exp(-dt / tau))
	# Rudder drag.
	speed *= 1.0 - 0.03 * absf(rudder) * dt

	# Steering: player helm, tack / jibe autopilot, or swinging at anchor.
	rudder = helm
	if absf(helm) > 0.05:
		manoeuvre = Manoeuvre.NONE
	elif manoeuvre != Manoeuvre.NONE:
		rudder = _turn_dir * clampf(_turn_left / 20.0, 0.5, 1.0)
	var steer := clampf(0.45 + speed / 1.6, 0.45, 1.0)
	var yaw_target := rudder * MAX_YAW_RATE * steer
	if anchored:
		_anchor_t += dt
		# Lies head to wind, sheering gently on her rode.
		var want := wind.from_deg + 14.0 * sin(_anchor_t * 0.09)
		yaw_target = clampf(wrap180(want - heading) * 0.12, -3.0, 3.0)
		rudder = 0.0
	yaw_rate += (yaw_target - yaw_rate) * (1.0 - exp(-dt / TAU_YAW))
	var dh := yaw_rate * dt
	heading = fposmod(heading + dh, 360.0)
	if manoeuvre != Manoeuvre.NONE:
		_turn_left -= dh * _turn_dir
		if _turn_left <= 0.5:
			manoeuvre = Manoeuvre.NONE

	# Leeway: the keel slips a little when pressed and slow.
	var side_force := heel_force()
	leeway_deg = -signf(awa) * 4.5 * side_force * clampf(1.2 - speed / (6.0 * KN), 0.2, 1.0)


## 0..1 heeling pressure on the rig (apparent wind squared, side-force share
## of the point of sail, sail drive). Sign is not included: heel is to leeward.
func heel_force() -> float:
	var a := absf(awa)
	var side := clampf(1.0 - (a - 35.0) / 140.0, 0.12, 1.0) if a >= 35.0 else a / 35.0
	var q := aws_kn * aws_kn / 400.0  # 1.0 at 20 kn apparent
	var drive := hoist * (0.25 + 0.75 * (1.0 - luff)) * (0.55 + 0.45 * trim_factor)
	return clampf(q * side * drive, 0.0, 1.6)
