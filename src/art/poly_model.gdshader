// Sailing Diorama: material for conventionally modelled (Hybrid and
// Traditional 3D) geometry. Same palette logic as the voxel shader (sRGB
// vertex colour, material kind in UV.x) plus a few restrained procedural
// surface patterns in place of texture files, scaled like the voxel
// details so neither mode gets "more" detail:
// UV.y = pattern (0 none, 1 roof tiles, 2 planks, 3 stone blocks, 4 cobbles,
// 5 weatherboard, 6 hull paint, 7 teak deck, 8 canvas); UV2 = metres.
shader_type spatial;
render_mode depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform float clip_half = 0.0;
varying vec3 v_world;
varying vec3 v_local;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float line(float x, float period, float width) {
	float f = fract(x / period);
	return smoothstep(width, 0.0, min(f, 1.0 - f) * period);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_local = VERTEX;
}

void fragment() {
	if (clip_half > 0.0 && max(abs(v_world.x), abs(v_world.z)) > clip_half) {
		discard;
	}
	vec3 c = to_linear(COLOR.rgb);
	float kind = UV.x;
	int pat = int(UV.y + 0.5);
	vec2 q = UV2;
	float rough_add = 0.0;
	if (pat == 1) {            // roof tiles: courses down the slope, staggered joints
		float row = floor(q.y / 0.25);
		float lx = q.x + row * 0.11;
		c *= 1.0 - 0.18 * line(q.y, 0.25, 0.025) - 0.08 * line(lx, 0.22, 0.012);
		c *= 0.94 + 0.08 * hash(vec2(floor(lx / 0.22), row));
	} else if (pat == 2) {     // planks
		float row = floor(q.y / 0.125);
		c *= 1.0 - 0.22 * line(q.y, 0.125, 0.008) - 0.15 * line(q.x + row * 0.7, 1.6, 0.01);
		c *= 0.9 + 0.14 * hash(vec2(row, floor((q.x + row * 0.7) / 1.6)));
	} else if (pat == 3) {     // dressed stone blocks
		float row = floor(q.y / 0.5);
		float lx = q.x + mod(row, 2.0) * 0.5;
		c *= 1.0 - 0.25 * line(q.y, 0.5, 0.02) - 0.25 * line(lx, 1.0, 0.02);
		c *= 0.85 + 0.2 * hash(vec2(floor(lx), row));
	} else if (pat == 4) {     // cobbles
		vec2 cell = floor(q / 0.25);
		vec2 f = fract(q / 0.25) - 0.5;
		float d = max(abs(f.x), abs(f.y));
		c *= (0.8 + 0.26 * hash(cell)) * (1.0 - 0.3 * smoothstep(0.38, 0.5, d));
	} else if (pat == 5) {     // weatherboard
		c *= 1.0 - 0.2 * line(q.y, 0.2, 0.015);
	} else if (pat == 6) {     // hull paint, by height in yacht space: crisp lines like a painted model
		float y = v_local.y;
		float below_sheer = q.y;
		vec3 topside = vec3(0.8, 0.765, 0.64);    // warm cream topsides
		vec3 navy = vec3(0.0088, 0.019, 0.06);
		vec3 bottom = vec3(0.133, 0.0168, 0.0116);
		c = topside;
		if (below_sheer > 0.07 && below_sheer < 0.16) c = navy;
		if (below_sheer > 0.205 && below_sheer < 0.222) c = vec3(0.62, 0.42, 0.12);   // gilt cove line
		if (y < 0.13) c = navy;
		if (y < 0.0) { c = bottom; rough_add = 0.35; }
		// Three long portlights with rounded ends on each side.
		if (abs(v_local.x) > 0.6) {
			for (int i = 0; i < 3; i++) {
				float wz = -2.55 + float(i);
				vec2 d = vec2(abs(v_local.z - wz) - 0.31, abs(y - 0.69) - 0.0);
				float sdf = length(max(d, 0.0)) - 0.065;
				if (sdf < 0.0) { c = vec3(0.006, 0.008, 0.01); rough_add = -0.3; }
			}
		}
	} else if (pat == 7) {     // teak deck with black caulking
		c *= 1.0 - 0.32 * line(q.x, 0.1, 0.005);
		c *= 0.92 + 0.1 * hash(vec2(floor(q.x / 0.1), floor(q.y / 2.3 + floor(q.x / 0.1) * 0.37)));
	} else if (pat == 8) {     // canvas weave
		c *= 0.96 + 0.04 * sin(q.x * 300.0) * sin(q.y * 300.0);
		rough_add = 0.1;
	}
	ALBEDO = c;
	float gloss = step(0.5, kind) * (1.0 - step(2.5, kind));
	float glass = step(1.5, kind) * (1.0 - step(2.5, kind));
	float metal = step(2.5, kind) * (1.0 - step(3.5, kind));
	float glow = step(3.5, kind);
	ROUGHNESS = clamp(0.78 - 0.45 * gloss - 0.25 * glass - 0.42 * metal + rough_add, 0.05, 1.0);
	SPECULAR = 0.4 + 0.3 * gloss;
	METALLIC = metal * 0.4;
	EMISSION = c * glow * 2.2;
	// Painted and varnished surfaces get a thin clear coat: the soft second
	// highlight that makes a scale model look cared for.
	CLEARCOAT = gloss * (1.0 - glass) * 0.55 + (pat == 6 ? 0.35 : 0.0);
	CLEARCOAT_ROUGHNESS = 0.18;
}
