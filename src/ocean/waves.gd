class_name Waves
extends RefCounted
## Gerstner wave train shared by the CPU (yacht motion) and the GPU (ocean
## surface, side walls, wake). The CPU owns the phases: every frame it advances
## each wave's phase by the boat's travel and time, wraps it to 0..2pi and
## hands the same numbers to the shaders, so floating-point precision never
## degrades however far the yacht sails and both sides always agree.
##
## Sea state follows the wind: waves run downwind, amplitude grows with wind.

const COUNT := 5
## Relative direction (deg from downwind), wavelength (m), amplitude at 12 kn (m), steepness.
const SPEC := [
	[0.0, 13.0, 0.12, 0.5],
	[27.0, 8.7, 0.075, 0.55],
	[-33.0, 5.9, 0.045, 0.6],
	[61.0, 3.7, 0.026, 0.55],
	[-72.0, 2.5, 0.015, 0.5],
]
const G := 9.81

var dirs := PackedVector2Array()
var ks := PackedFloat32Array()
var amps := PackedFloat32Array()
var steep := PackedFloat32Array()
var omegas := PackedFloat32Array()
var phases := PackedFloat32Array()
var sea := 1.0                       ## amplitude scale (smoothed)
var _wave_dir_deg := 0.0             ## compass bearing the waves travel toward


func _init() -> void:
	for s in SPEC:
		var k := TAU / float(s[1])
		ks.append(k)
		omegas.append(sqrt(G * k))
		amps.append(float(s[2]))
		steep.append(float(s[3]))
		dirs.append(Vector2.ZERO)
		phases.append(0.0)


## Advance: the water moves past the centred yacht by `travel` (metres of
## boat travel this frame, world x/z), the waves age by dt. Sea state eases
## toward the wind.
func step(dt: float, travel: Vector2, wind_from_deg: float, wind_kn: float) -> void:
	var toward := fposmod(wind_from_deg + 180.0, 360.0)
	_wave_dir_deg = fposmod(_wave_dir_deg + SailingModel.wrap180(toward - _wave_dir_deg) * (1.0 - exp(-dt * 0.05)), 360.0)
	var sea_target := clampf(pow(wind_kn / 12.0, 1.4), 0.25, 2.3)
	sea += (sea_target - sea) * (1.0 - exp(-dt * 0.15))
	for i in COUNT:
		var d := SailingModel.heading_vector(_wave_dir_deg + float(SPEC[i][0]))
		dirs[i] = d
		# theta = k * dot(D, P + offset) - w t  ->  phase += k dot(D, travel) - w dt
		phases[i] = fposmod(phases[i] + ks[i] * d.dot(travel) - omegas[i] * dt, TAU)


func set_direction_now(wind_from_deg: float) -> void:
	_wave_dir_deg = fposmod(wind_from_deg + 180.0, 360.0)
	for i in COUNT:
		dirs[i] = SailingModel.heading_vector(_wave_dir_deg + float(SPEC[i][0]))


func amplitude(i: int) -> float:
	return amps[i] * sea


## Surface height at world point p (x, z), vertical part only.
func height(p: Vector2) -> float:
	var h := 0.0
	for i in COUNT:
		h += amps[i] * sea * sin(ks[i] * dirs[i].dot(p) + phases[i])
	return h


## Packed uniforms for the shaders: vec4(dir.x, dir.y, k, phase) and
## vec4(amplitude, steepness Q, 0, 0) per wave.
func uniforms_a() -> Array:
	var out := []
	for i in COUNT:
		out.append(Vector4(dirs[i].x, dirs[i].y, ks[i], phases[i]))
	return out


func uniforms_b() -> Array:
	var out := []
	for i in COUNT:
		var a := amps[i] * sea
		var q := steep[i] / maxf(ks[i] * a * COUNT, 0.0001)
		out.append(Vector4(a, clampf(q, 0.0, 1.0), 0.0, 0.0))
	return out
