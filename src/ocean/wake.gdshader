// Sailing Diorama: the trailing wake. A ribbon laid along the stern's track
// through the sea (rebuilt only when a new point is dropped); it widens with
// age like a Kelvin wake, keeps a turbulent centre wash and two foam edges,
// rides the same waves as the surface and is clipped at the diorama's edges.
// UV.x = side (-1..1), UV.y = birth time, UV2 = (strength, spread m/s),
// NORMAL.xz = sideways unit vector.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled;

#include "res://src/ocean/waves.gdshaderinc"

uniform float now = 0.0;
uniform vec2 shift = vec2(0.0);      // sea offset since the ribbon was built
uniform vec2 anchor_mod = vec2(0.0);  // ribbon anchor mod 9 m
uniform float half_size = 24.0;
uniform sampler2D foam_noise : repeat_enable, filter_linear_mipmap;
uniform float light = 1.0;

varying float v_age;
varying float v_strength;
varying vec2 v_sea;
varying vec2 v_world;
varying float v_width;

void vertex() {
	float age = max(now - UV.y, 0.0);
	vec2 side = normalize(NORMAL.xz);
	float width = 0.7 + age * UV2.y;
	vec2 c = VERTEX.xz;
	vec2 p = c - shift + side * UV.x * width;
	float h = surface_height(p);
	VERTEX = vec3(p.x, h + 0.05, p.y);
	v_age = age;
	v_strength = UV2.x;
	v_sea = c + side * UV.x * width;
	v_world = p;
	v_width = width;
}

void fragment() {
	if (max(abs(v_world.x), abs(v_world.y)) > half_size - 0.05) {
		discard;
	}
	float x = abs(UV.x);
	float m = x * v_width;                       // metres from the track
	float n = texture(foam_noise, (v_sea + anchor_mod) / 4.5).r;
	float n2 = texture(foam_noise, (v_sea + anchor_mod) / 1.5).r;
	// Turbulent stern wash: about a beam wide, spreading and fading quickly.
	float ww = 0.8 + 0.07 * v_age;
	float wash = exp(-(m * m) / (ww * ww)) * exp(-v_age / 3.5);
	// Kelvin arms: thin broken lines at the ribbon edges.
	float arm = exp(-pow((v_width - m) / (0.25 + 0.02 * v_age), 2.0)) * exp(-v_age / 11.0) * smoothstep(1.0, 3.0, v_age);
	float f = (wash * 0.42 + arm * 0.55) * v_strength;
	f *= smoothstep(0.2, 0.85, n * 0.55 + n2 * 0.6);
	f *= smoothstep(0.0, 0.6, v_age);
	ALBEDO = vec3(0.93, 0.96, 0.97) * light;
	ALPHA = clamp(f, 0.0, 0.8);
}
