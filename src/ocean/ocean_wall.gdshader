// Sailing Diorama: the four cut-away sides of the water block. The top edge
// follows the same Gerstner surface; below it the colour deepens with depth,
// with soft light shafts and a shimmering band under the surface, so the
// sides read as a slab of real sea lifted out of the ocean.
shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

#include "res://src/ocean/waves.gdshaderinc"

uniform float depth = 4.2;
uniform sampler2D foam_noise : repeat_enable, filter_linear_mipmap;
uniform vec2 foam_sea = vec2(0.0);
uniform vec3 top_color : source_color = vec3(0.13, 0.42, 0.46);
uniform vec3 deep_color : source_color = vec3(0.015, 0.07, 0.12);

varying float v_surf;
varying vec3 v_world;

void vertex() {
	vec2 p = VERTEX.xz;
	float h = wave_height(p);
	if (UV.y < 0.5) {
		VERTEX.y = h;
	} else {
		VERTEX.y = -depth;
	}
	v_surf = h;
	v_world = VERTEX;
}

void fragment() {
	float d = max(v_surf - v_world.y, 0.0);
	float along = v_world.x + v_world.z;
	vec3 col = mix(top_color, deep_color, 1.0 - exp(-d * 0.55));
	float n = texture(foam_noise, vec2(along / 11.0 + (foam_sea.x + foam_sea.y) / 99.0, d / 9.0)).r;
	float n2 = texture(foam_noise, vec2(along / 4.0 + TIME * 0.01, d / 2.5)).r;
	col *= 1.0 + 0.18 * (n - 0.5) * exp(-d * 0.25);
	col += top_color * 0.22 * smoothstep(0.55, 0.85, n2) * exp(-d * 0.9);
	float meniscus = 1.0 - smoothstep(0.0, 0.07, d);
	col = mix(col, vec3(0.75, 0.88, 0.9), meniscus * 0.6);
	ALBEDO = col * 0.75;
	EMISSION = col * 0.28;
	ROUGHNESS = 0.08;
	SPECULAR = 0.55;
}
