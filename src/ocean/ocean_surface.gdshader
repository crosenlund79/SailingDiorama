// Sailing Diorama: the square ocean's surface. Gerstner waves (phases from the
// CPU), per-pixel wave normals + two scrolling detail normal maps, depth-based
// colour and transparency (the hull and keel fade into the water), crest
// foam, contact foam where the hull meets the water and a speed-dependent
// bow wave. The yacht stays at the origin; the sea moves past it.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx;

#include "res://src/ocean/waves.gdshaderinc"

uniform vec4 bounds = vec4(-24.0, -24.0, 24.0, 24.0);   // x0, z0, x1, z1
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D detail_a : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D foam_noise : repeat_enable, filter_linear_mipmap;
uniform vec2 detail_off_a = vec2(0.0);
uniform vec2 detail_off_b = vec2(0.0);
uniform vec2 foam_sea = vec2(0.0);   // sea offset mod 9 m
uniform vec3 deep_color : source_color = vec3(0.03, 0.16, 0.22);
uniform vec3 mid_color : source_color = vec3(0.04, 0.31, 0.37);
uniform vec3 shallow_color : source_color = vec3(0.2, 0.53, 0.53);
uniform vec3 foam_color : source_color = vec3(0.95, 0.96, 0.94);
uniform float sea = 1.0;          // sea state 0.25..2.3
uniform float crest_tint = 0.14;  // turquoise light through wave crests
uniform float boat_speed = 0.0;   // m/s
uniform vec2 boat_fwd = vec2(0.0, -1.0);

varying vec2 v_p;
varying float v_h;

void vertex() {
	vec2 p = VERTEX.xz;
	float edge = clamp(min(min(p.x - bounds.x, bounds.z - p.x), min(p.y - bounds.y, bounds.w - p.y)) / 1.5, 0.0, 1.0);
	vec3 o = wave_offset(p, edge);
	VERTEX += o;
	v_p = p;
	v_h = o.y;
}

float bow_wave(vec2 p) {
	vec2 f = boat_fwd;
	vec2 r = vec2(-f.y, f.x);
	float along = dot(p, f);
	float across = abs(dot(p, r));
	float aft = 5.35 - along;               // metres aft of the stem
	if (aft < -0.3 || aft > 9.0) {
		return 0.0;
	}
	float hull = min(max(aft, 0.0) * 0.62, 1.75);
	float arm = hull + max(aft, 0.0) * 0.32;
	float w = 0.3 + aft * 0.12;
	float line = exp(-pow((across - arm) / w, 2.0));
	float s = smoothstep(0.6, 3.0, boat_speed);
	return line * s * smoothstep(-0.3, 0.6, aft) * (1.0 - smoothstep(0.5, 5.5, aft));
}

void fragment() {
	vec4 wn = wave_normal(v_p);
	vec3 da = texture(detail_a, v_p / 17.0 + detail_off_a).xyz * 2.0 - 1.0;
	vec3 db = texture(detail_a, v_p / 6.5 + detail_off_b).xyz * 2.0 - 1.0;
	vec3 n = normalize(wn.xyz + vec3(da.x + db.x * 0.6, 0.0, da.y + db.y * 0.6) * (0.11 + 0.04 * sea));

	// Thickness of water along the view ray (scene depth behind the surface).
	float raw = texture(depth_tex, SCREEN_UV).r;
	vec4 vpos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	vpos.xyz /= vpos.w;
	float thick = max(length(vpos.xyz) - length(VERTEX), 0.0);

	float a = 1.0 - exp(-thick * 0.5);
	vec3 col = mix(shallow_color, mid_color, smoothstep(0.0, 0.5, a));
	col = mix(col, deep_color, smoothstep(0.35, 1.0, a));
	// Light through the wave crests.
	col = mix(col, shallow_color * 1.05, smoothstep(0.08, 0.3, v_h / max(sea, 0.3)) * crest_tint);

	// Foam: crests, hull contact, bow wave; broken up by noise fixed to the sea.
	float fn = texture(foam_noise, (v_p + foam_sea) / 9.0).r;
	float fn2 = texture(foam_noise, (v_p + foam_sea) / 3.0).r;
	float crest = smoothstep(0.85, 1.1, wn.w * 1.6 + fn * 0.6) * smoothstep(0.6, 1.5, sea);
	float spd = smoothstep(0.3, 3.5, boat_speed);
	float contact = (1.0 - smoothstep(0.0, 0.25 + 0.45 * spd, thick)) * (0.45 + 0.55 * spd);
	float bow = bow_wave(v_p);
	float foam = max(crest * 0.7, max(contact, bow * 0.85));
	foam *= smoothstep(0.3, 0.8, fn2 * 0.6 + fn * 0.55);
	foam = clamp(foam, 0.0, 1.0);

	ALBEDO = mix(col, foam_color, foam);
	ALPHA = mix(clamp(0.6 + 0.4 * (1.0 - exp(-thick * 1.6)), 0.0, 1.0), 1.0, foam);
	ROUGHNESS = mix(0.035, 0.75, foam);
	SPECULAR = 0.5;
	METALLIC = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
