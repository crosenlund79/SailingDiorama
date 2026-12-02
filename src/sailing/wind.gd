class_name Wind
extends RefCounted
## True wind over the little ocean: a set direction and strength with slow,
## gentle gusts and shifts (deterministic sums of sines, no randomness).
## Direction is meteorological: the compass bearing the wind blows FROM.

var base_from_deg := 40.0
var base_kn := 12.0
## Current (gusting) values, updated by step().
var from_deg := 40.0
var speed_kn := 12.0
var _t := 0.0


func step(dt: float) -> void:
	_t += dt
	var g := 0.07 * sin(_t * 0.23) + 0.05 * sin(_t * 0.61 + 1.3) + 0.03 * sin(_t * 1.7 + 0.4)
	speed_kn = maxf(base_kn * (1.0 + g), 0.0)
	from_deg = fposmod(base_from_deg + 4.0 * sin(_t * 0.071 + 2.0) + 2.0 * sin(_t * 0.19), 360.0)


## Horizontal world vector the air moves TOWARD, in m/s (x = east, y = south,
## i.e. world X and world Z; north is -Z).
func velocity() -> Vector2:
	var r := deg_to_rad(from_deg)
	return Vector2(-sin(r), cos(r)) * speed_kn * SailingModel.KN
