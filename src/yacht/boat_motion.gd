class_name BoatMotion
extends RefCounted
## Heel, pitch, roll and heave of the hull: damped springs toward targets
## from the rig's heeling force and from the waves sampled under bow, stern
## and both sides, so the boat settles back naturally after each sea. Sails
## damp rolling; at anchor she rolls more and pitches to the swell.
## Angles in degrees. roll > 0 = heeled to port (rotation about +Z).

var heel := 0.0
var _heel_v := 0.0
var roll := 0.0
var _roll_v := 0.0
var pitch := 0.0
var _pitch_v := 0.0
var heave := 0.0
var _heave_v := 0.0

const SAMPLE_L := 4.2   ## m fore/aft of the centre
const SAMPLE_B := 1.5   ## m to each side


static func _spring(x: float, v: float, target: float, w: float, zeta: float, dt: float) -> Vector2:
	var a := w * w * (target - x) - 2.0 * zeta * w * v
	v += a * dt
	x += v * dt
	return Vector2(x, v)


func step(m: SailingModel, waves: Waves, dt: float) -> void:
	# Rig heel to leeward, softly saturating.
	var hf := m.heel_force()
	var heel_target := signf(m.awa) * 27.0 * tanh(hf * 1.15)
	var r := _spring(heel, _heel_v, heel_target, 1.1, 0.75, dt)
	heel = r.x
	_heel_v = r.y

	# Waves under the hull (world x/z: the yacht sits at the origin).
	var fwd := SailingModel.heading_vector(m.heading)
	var stb := SailingModel.heading_vector(m.heading + 90.0)
	var hb := waves.height(fwd * SAMPLE_L)
	var hs := waves.height(-fwd * SAMPLE_L)
	var hp := waves.height(-stb * SAMPLE_B)
	var hsb := waves.height(stb * SAMPLE_B)
	var hc := waves.height(Vector2.ZERO)
	var pitch_t := rad_to_deg(atan2(hb - hs, SAMPLE_L * 2.0)) * 0.85
	# Port higher than starboard tilts her toward starboard (negative roll).
	var roll_gain := 0.55 if m.hoist > 0.5 else 0.9
	var roll_t := rad_to_deg(atan2(hsb - hp, SAMPLE_B * 2.0)) * roll_gain
	# Motoring squats the stern a touch; speed lifts the bow a little.
	pitch_t += 0.9 * clampf(m.speed / 4.0, 0.0, 1.0) * (1.4 if m.engine_on else 1.0)
	r = _spring(pitch, _pitch_v, pitch_t, 2.0, 0.32, dt)
	pitch = r.x
	_pitch_v = r.y
	r = _spring(roll, _roll_v, roll_t, 1.7, 0.22 if m.hoist < 0.5 else 0.45, dt)
	roll = r.x
	_roll_v = r.y
	var heave_t := (hb + hs + hp + hsb + hc * 2.0) / 6.0
	r = _spring(heave, _heave_v, heave_t, 2.4, 0.5, dt)
	heave = r.x
	_heave_v = r.y
