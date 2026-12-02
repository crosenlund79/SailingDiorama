// Small cloth (ensign): flutters along its length; mesh is a (u, v) grid,
// u = 0 at the staff .. 1 fly, v = 0 bottom .. 1 top.
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform vec2 size = vec2(0.62, 0.4);
uniform float power = 0.5;
uniform vec3 color_a : source_color = vec3(0.08, 0.14, 0.3);
uniform vec3 color_b : source_color = vec3(0.92, 0.9, 0.84);

vec3 flag_point(vec2 uv, float t) {
	float w = 8.0 + 10.0 * power;
	float a = (0.05 + 0.06 * power) * uv.x;
	float x = a * sin(uv.x * 7.0 - t * w + uv.y * 1.5) + a * 0.4 * sin(uv.x * 13.0 - t * w * 1.7);
	float droop = (1.0 - min(power, 1.0)) * 0.18 * uv.x * uv.x;
	return vec3(x, uv.y * size.y - droop, uv.x * size.x * (1.0 - 0.12 * (1.0 - min(power, 1.0))));
}

void vertex() {
	vec3 p = flag_point(UV, TIME);
	vec3 pu = flag_point(UV + vec2(0.03, 0.0), TIME) - p;
	vec3 pv = flag_point(UV + vec2(0.0, 0.03), TIME) - p;
	VERTEX = p;
	NORMAL = normalize(cross(pu, pv));
}

void fragment() {
	vec3 c = mix(color_a, color_b, step(0.42, UV.y) * step(UV.y, 0.58));
	ALBEDO = c;
	ROUGHNESS = 0.85;
	BACKLIGHT = c * 0.45;
}
