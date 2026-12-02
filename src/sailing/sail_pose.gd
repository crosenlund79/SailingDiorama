class_name SailPose
extends RefCounted
## Visual pose of the rig derived from the SailingModel: boom and jib angles
## with momentum (a jibing boom swings across and bounces on the sheet), the
## side each sail bellies to (pops across during a tack, flat while flogging),
## camber depth, twist and luffing. Pure logic, stepped once per frame.
##
## Angles in degrees; + = to starboard. A sail bellies to the side its sheet
## leads, i.e. leeward: wind from starboard (awa > 0) -> sails to port (-).

var boom := 0.0
var boom_vel := 0.0
var jib := 0.0
var jib_vel := 0.0
var main_fill := -1.0      ## signed camber multiplier (-1 port .. +1 starboard)
var jib_fill := -1.0
var main_luff := 0.0       ## 0..1 flutter amount
var jib_luff := 0.0
var main_depth := 0.1      ## camber depth / chord
var jib_depth := 0.1
var twist := 8.0           ## deg extra twist at the head
var power := 0.0           ## 0..1 (wind pressure for flutter speed / heel)


func step(m: SailingModel, dt: float) -> void:
	var a := absf(m.awa)
	var lee := -signf(m.awa) if absf(m.awa) > 0.5 else (signf(boom) if boom != 0.0 else -1.0)
	var pressure := clampf(m.aws_kn / 18.0, 0.0, 1.4)
	power = pressure

	# Boom: pushed to leeward until the sheet stops it. Swinging across is
	# fast when the wind is from aft (jibe) and lazy head to wind (tack).
	var boom_target := lee * minf(minf(a, m.boom_limit), 85.0)
	var k := lerpf(3.0, 9.0, smoothstep(90.0, 160.0, a)) * (0.5 + 0.5 * pressure)
	var c := 2.0 * sqrt(k) * 0.55
	boom_vel += (k * (boom_target - boom) - c * boom_vel) * dt
	boom += boom_vel * dt
	if absf(boom) > m.boom_limit + 0.5 and signf(boom) == signf(boom_vel):
		boom_vel = -boom_vel * 0.3  # the sheet snubs it
		boom = signf(boom) * (m.boom_limit + 0.5)

	# Jib: sheeted a little closer than the main, blanketed by the main when
	# running (collapses and refills), flogs through a tack.
	var jib_limit := lerpf(7.0, 52.0, m.sheet)
	var jib_target := lee * minf(maxf(a - 2.0, 0.0), jib_limit)
	var kj := 6.0 * (0.5 + 0.5 * pressure)
	jib_vel += (kj * (jib_target - jib) - 2.0 * sqrt(kj) * 0.6 * jib_vel) * dt
	jib += jib_vel * dt

	# Fill side: pops across once the wind is on the new side.
	var hoist := m.hoist
	var fill_rate := 2.8 if a > 25.0 else 1.2
	main_fill = move_toward(main_fill, lee, fill_rate * dt)
	jib_fill = move_toward(jib_fill, lee, (fill_rate * 0.8) * dt)

	var attack := a - absf(boom)
	var luff_m := 1.0 - smoothstep(3.0, 11.0, attack)
	var jib_attack := a - absf(jib)
	var luff_j := 1.0 - smoothstep(3.0, 9.0, jib_attack)
	luff_j = maxf(luff_j, smoothstep(140.0, 170.0, a) * 0.8)  # blanketed
	if m.engine_on and m.speed > 1.0:
		luff_m = maxf(luff_m, 0.0)
	main_luff = lerpf(main_luff, luff_m, 1.0 - exp(-dt * 3.0))
	jib_luff = lerpf(jib_luff, luff_j, 1.0 - exp(-dt * 3.0))

	# Fuller in light-moderate air, flatter when it blows; luffing collapses
	# the belly. Twist opens with eased sheets.
	var depth := lerpf(0.13, 0.085, smoothstep(10.0, 24.0, m.aws_kn))
	main_depth = depth * (1.0 - 0.75 * main_luff) * smoothstep(0.5, 3.0, m.aws_kn) * hoist
	jib_depth = depth * 1.08 * (1.0 - 0.8 * jib_luff) * smoothstep(0.5, 3.0, m.aws_kn) * hoist
	twist = lerpf(5.0, 20.0, m.sheet) * (1.0 - 0.5 * main_luff)
