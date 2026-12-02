// Sailing Diorama: one material for every voxel model (hull, mast, boom,
// rudder, fittings, rigging, diorama base). Adapted from VoxelRacing's
// voxel_model shader: sRGB vertex colour, baked AO in COLOR.a, and a bevel on
// every voxel face (UV2 = face corner) that fades out when voxels are small on
// screen, so the model reads as a crafted miniature rather than flat blocks.
// UV.x = kind (0 matte, 1 gloss paint/varnish, 2 glass, 3 metal, 4 glow), UV.y = random.
// clip_half > 0 discards fragments outside the square |x|,|z| < clip_half
// (a landmark sliding into the sailing diorama is cut at its edges).
shader_type spatial;
render_mode depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform float bevel = 0.17;
uniform float clip_half = 0.0;

varying vec3 v_world;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (clip_half > 0.0 && max(abs(v_world.x), abs(v_world.z)) > clip_half) {
		discard;
	}
	vec3 c = to_linear(COLOR.rgb);
	float kind = UV.x;
	vec2 e2 = min(UV2, 1.0 - UV2);
	float edge = min(e2.x, e2.y);
	float px = length(fwidth(UV2));
	float show = 1.0 - smoothstep(0.35, 0.8, px);
	float metal_k = step(2.5, kind);
	c *= 1.0 - bevel * (1.0 - 0.6 * metal_k) * show * (1.0 - smoothstep(0.0, 0.14, edge));
	c *= 1.0 + 0.06 * show * smoothstep(0.1, 0.16, edge) * (1.0 - smoothstep(0.2, 0.3, edge));
	ALBEDO = c;
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.6;
	float gloss = step(0.5, kind) * (1.0 - step(2.5, kind));
	float glass = step(1.5, kind) * (1.0 - step(2.5, kind));
	float metal = step(2.5, kind) * (1.0 - step(3.5, kind));
	float glow = step(3.5, kind);
	ROUGHNESS = 0.78 - 0.48 * gloss - 0.25 * glass - 0.42 * metal + UV.y * 0.06;
	SPECULAR = 0.4 + 0.3 * gloss;
	METALLIC = metal * 0.4;
	EMISSION = c * glow * 2.2;
}
