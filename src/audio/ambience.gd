class_name Ambience
extends AudioStreamPlayer
## Restrained procedural soundscape (no audio files): wind in the rigging
## rising with apparent wind, water washing along the hull with speed and sea,
## sail flutter when luffing and a soft diesel when motoring. One generator
## stream, filled each frame at 22.05 kHz.

const RATE := 22050.0

var wind_level := 0.0
var water_level := 0.0
var luff_level := 0.0
var engine_level := 0.0
var _pb: AudioStreamGeneratorPlayback
var _w1 := 0.0
var _w2 := 0.0
var _wr := 0.0
var _b1 := 0.0
var _b2 := 0.0
var _ph := 0.0
var _lfo := 0.0
var _eng := 0.0
var _flap := 0.0
var _rng := RandomNumberGenerator.new()
var _g := [0.0, 0.0, 0.0, 0.0]


func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.3
	stream = gen
	volume_db = -6.0
	play()
	_pb = get_stream_playback() as AudioStreamGeneratorPlayback


func set_levels(m: SailingModel, pose: SailPose, sea: float) -> void:
	_g[0] = clampf(pow(m.aws_kn / 22.0, 1.6), 0.0, 1.2) * 0.22
	_g[1] = (0.05 + 0.04 * sea + clampf(m.speed / 4.0, 0.0, 1.0) * 0.12)
	_g[2] = clampf(maxf(pose.main_luff, pose.jib_luff) * m.hoist * clampf(m.aws_kn / 14.0, 0.0, 1.3), 0.0, 1.0) * 0.12
	_g[3] = 0.09 if m.engine_on else 0.0


func _process(dt: float) -> void:
	if _pb == null:
		return
	var n := _pb.get_frames_available()
	var k := clampf(dt * 2.0, 0.0, 1.0)
	wind_level = lerpf(wind_level, _g[0], k)
	water_level = lerpf(water_level, _g[1], k)
	luff_level = lerpf(luff_level, _g[2], k)
	engine_level = lerpf(engine_level, _g[3], k * 0.5)
	var buf := PackedVector2Array()
	buf.resize(n)
	for i in n:
		var r := _rng.randf() * 2.0 - 1.0
		var r2 := _rng.randf() * 2.0 - 1.0
		_lfo += 1.0 / RATE
		# Wind: band-limited hiss with slow gusting swells.
		_w1 += (r - _w1) * 0.09
		_w2 += (_w1 - _w2) * 0.2
		_wr += (r2 - _wr) * 0.07
		var gust := 0.7 + 0.3 * sin(_lfo * 0.9) * sin(_lfo * 0.37 + 1.0)
		var wind := (_w1 - _w2) * 3.0 * wind_level * gust
		# Water: low brown rumble with lapping swells.
		_b1 += (r * 0.4 - _b1) * 0.02
		_b2 += (_b1 - _b2) * 0.05
		var lap := 0.55 + 0.45 * sin(_lfo * 2.1) * sin(_lfo * 0.71)
		var water := (_b1 * 6.0 + (_w1 - _b1) * 0.6) * water_level * lap
		# Luffing: flutter bursts at ~7 Hz.
		_flap = absf(sin(_lfo * TAU * 6.5)) * r
		var flap := _flap * luff_level * (0.6 + 0.4 * sin(_lfo * 3.0))
		# Diesel: soft low thump.
		_eng += 36.0 / RATE
		var e := (sin(_eng * TAU) * 0.6 + sin(_eng * TAU * 2.0) * 0.3 + r * 0.08) * engine_level
		e *= 0.7 + 0.3 * absf(sin(_eng * PI * 0.5))
		var l := wind + water + flap + e
		var rr := wind * 0.6 + (_wr - _w2) * 2.0 * wind_level * gust + water + flap * 0.8 + e
		buf[i] = Vector2(clampf(l, -1.0, 1.0), clampf(rr, -1.0, 1.0))
	if n > 0:
		_pb.push_buffer(buf)
