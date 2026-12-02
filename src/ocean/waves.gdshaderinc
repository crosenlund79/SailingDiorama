// Gerstner waves shared by the ocean surface, side walls and wake.
// Same maths as Waves.gd (CPU); the CPU advances and wraps the phases.
// wave_a[i] = (dir.x, dir.y, k, phase), wave_b[i] = (amplitude, Q, 0, 0).
uniform vec4 wave_a[5];
uniform vec4 wave_b[5];

// Displacement of the undisplaced world point p (x, z). `flat` (0..1) scales
// horizontal motion (0 at the diorama edges so walls and surface meet).
vec3 wave_offset(vec2 p, float horiz) {
	vec3 o = vec3(0.0);
	for (int i = 0; i < 5; i++) {
		vec4 a = wave_a[i];
		vec4 b = wave_b[i];
		float th = a.z * dot(a.xy, p) + a.w;
		float c = cos(th);
		o.x += b.y * b.x * a.x * c * horiz;
		o.z += b.y * b.x * a.y * c * horiz;
		o.y += b.x * sin(th);
	}
	return o;
}

float wave_height(vec2 p) {
	float h = 0.0;
	for (int i = 0; i < 5; i++) {
		h += wave_b[i].x * sin(wave_a[i].z * dot(wave_a[i].xy, p) + wave_a[i].w);
	}
	return h;
}

// Gerstner normal at the undisplaced point p; .w = crest pinch (foam cue).
vec4 wave_normal(vec2 p) {
	vec3 n = vec3(0.0, 1.0, 0.0);
	float pinch = 0.0;
	for (int i = 0; i < 5; i++) {
		vec4 a = wave_a[i];
		vec4 b = wave_b[i];
		float th = a.z * dot(a.xy, p) + a.w;
		float wa = a.z * b.x;
		float c = cos(th);
		float s = sin(th);
		n.x -= a.x * wa * c;
		n.z -= a.y * wa * c;
		n.y -= b.y * wa * s;
		pinch += b.y * wa * s;
	}
	return vec4(normalize(n), pinch);
}

// Height of the displaced surface above world point p: invert the horizontal
// Gerstner shift with two fixed-point steps, then take the height there.
float surface_height(vec2 p) {
	vec2 q = p;
	for (int it = 0; it < 2; it++) {
		q = p - wave_offset(q, 1.0).xz;
	}
	return wave_offset(q, 1.0).y;
}
