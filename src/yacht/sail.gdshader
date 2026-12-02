// Sailing Diorama: wind-filled sail. The mesh is a plain (u, v) grid; every
// vertex position is computed here from a few uniforms, so animating a sail
// costs no CPU and no mesh uploads:
//   u = 0 luff .. 1 leech, v = 0 foot .. 1 head.
// Shape = lofted chord between luff and leech + cambered belly (max depth at
// `draft`) + twist that opens the head to leeward + luffing/flogging waves +
// a small leech flutter. Normals come from finite differences of the same
// function. Hoisting: the main drops onto the boom, the jib rolls on its luff.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;

uniform vec3 tack_pt;
uniform vec3 head_pt;
uniform vec3 clew_pt;
uniform vec3 head_leech;
uniform float roach = 0.0;
uniform float fill = -1.0;        // signed belly side (-1 port .. +1 starboard)
uniform float depth = 0.1;        // camber depth / chord
uniform float draft = 0.42;
uniform float twist = 0.0;        // radians at the head, signed
uniform float luff = 0.0;         // 0..1 luffing / flogging
uniform float power = 0.5;        // wind pressure 0..1.4
uniform float hoist = 1.0;
uniform float furl_mode = 0.0;    // 0 main (drops), 1 jib (rolls)
uniform float foot_shelf = 1.0;   // main: belly reduced along the boom
uniform float phase = 0.0;
uniform vec3 cloth_color : source_color = vec3(0.95, 0.93, 0.87);
uniform vec3 tape_color : source_color = vec3(0.78, 0.76, 0.7);
uniform float panels = 10.0;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

vec3 sail_point(vec2 uv, float t) {
	float u = uv.x;
	float v = uv.y;
	if (furl_mode < 0.5) {
		v *= mix(0.03, 1.0, hoist);
	} else {
		u *= mix(0.015, 1.0, hoist);
	}
	vec3 axis = normalize(head_pt - tack_pt);
	vec3 lp = mix(tack_pt, head_pt, v);
	vec3 ep = mix(clew_pt, head_leech, v);
	vec3 chord = ep - lp;
	float len = length(chord);
	vec3 cd = chord / max(len, 0.0001);
	vec3 nrm = normalize(cross(axis, cd));
	// Roach: the main's leech curves aft between the battens.
	len += roach * sin(3.14159 * v) * (1.0 - 0.3 * v);
	// Twist about the luff, opening the upper sail to leeward.
	float tw = twist * v;
	vec3 cd2 = cd * cos(tw) + nrm * sin(tw);
	vec3 n2 = nrm * cos(tw) - cd * sin(tw);
	// Camber profile with maximum depth at `draft`.
	float kpow = log(0.5) / log(draft);
	float prof = sin(3.14159 * pow(clamp(u, 0.0, 1.0), kpow));
	float breathe = 1.0 + 0.05 * sin(t * 0.9 + v * 2.3) + 0.03 * sin(t * 2.1 + u * 3.0);
	float shelf = mix(1.0, 0.35 + 0.65 * smoothstep(0.0, 0.18, v), foot_shelf);
	float camber = fill * depth * len * prof * breathe * shelf;
	// Luffing: a bubble behind the luff that ripples aft; flogging when it is large.
	float w = 7.0 + 11.0 * power;
	float amp = (0.05 + 0.2 * power) * luff * min(len, 4.5) * 0.25;
	float env = sin(3.14159 * min(u * 1.6, 1.0)) * (0.4 + 0.6 * u);
	float flog = amp * env * (0.65 * sin(u * 8.0 - t * w + v * 4.0) + 0.35 * sin(u * 15.0 - t * w * 1.6 + v * 9.0 + 1.3));
	// Leech flutter, always a little, more with pressure.
	float lf = 0.014 * power * smoothstep(0.78, 1.0, u) * sin(v * 38.0 - t * 26.0) * min(len, 3.0);
	return lp + cd2 * (u * len) + n2 * (camber + flog + lf);
}

varying vec2 v_uv;

void vertex() {
	float t = TIME + phase;
	vec2 uv = UV;
	float e = 0.02;
	vec3 p = sail_point(uv, t);
	vec3 pu = sail_point(uv + vec2(e, 0.0), t) - p;
	vec3 pv = sail_point(uv + vec2(0.0, e), t) - p;
	if (uv.x > 1.0 - e) {
		pu = p - sail_point(uv - vec2(e, 0.0), t);
	}
	if (uv.y > 1.0 - e) {
		pv = p - sail_point(uv - vec2(0.0, e), t);
	}
	VERTEX = p;
	NORMAL = normalize(cross(pu, pv));
	v_uv = uv;
}

void fragment() {
	vec3 c = to_linear(cloth_color);
	float u = v_uv.x;
	float v = v_uv.y;
	// Cross-cut panel seams, batten pockets, tapes and telltales.
	float seam = smoothstep(0.012, 0.0, abs(fract(v * panels) - 0.5) - 0.488);
	c *= 1.0 - 0.07 * seam;
	float batten = 0.0;
	for (int i = 1; i <= 4; i++) {
		float bv = float(i) * 0.2;
		batten += smoothstep(0.006, 0.0, abs(v - bv)) * step(0.72, u) * step(furl_mode, 0.5);
	}
	c = mix(c, to_linear(tape_color), clamp(batten, 0.0, 1.0) * 0.7);
	float tape = max(step(u, 0.018), max(step(0.985, u), step(v, 0.012)));
	c = mix(c, to_linear(tape_color), tape * 0.8);
	float tt = 0.0;
	for (int i = 1; i <= 3; i++) {
		tt += step(abs(v - float(i) * 0.22), 0.004) * step(abs(u - 0.14), 0.025);
	}
	c = mix(c, vec3(0.5, 0.05, 0.03), clamp(tt, 0.0, 1.0));
	ALBEDO = c;
	// Soft self-shading toward the foot and a faint sheen: Dacron, not paper.
	c *= 0.9 + 0.1 * smoothstep(0.0, 0.35, v);
	ALBEDO = c;
	ROUGHNESS = 0.72;
	SPECULAR = 0.35;
	BACKLIGHT = c * 0.62;
}
