shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Sculptures made of formulas, lit like a photo. Only used to make the pictures in art/, never while playing.
// Metres; x right, y up, z towards the viewer. The model faces z before it is turned by yaw.

uniform int kind = 0;            // 0 person, 1 fernback, 2 duskrunner, 3 rock, 4 campfire
uniform int layer = 0;           // 0 colour, 1 normals and cloth mask, 2 shadow on the ground
uniform int tool = 0;            // 1 axe, 2 spear, 3 torch
uniform bool only_tool = false;
uniform float yaw = 0.0;
uniform float cell = 2.9;        // width of the picture in metres
uniform float foot = 0.76;       // where the ground point is, from the top
uniform float fat = 0.0;
uniform float muscle = 0.0;
uniform float seed = 0.0;
uniform float lie = 0.0;
uniform vec3 j[14];

const float ELEV = 0.87;
const vec3 SUN = vec3(-0.50, 0.98, 0.34);

float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x) {
	vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float fbm(vec3 p) { return noise(p) * 0.5 + noise(p * 2.1) * 0.27 + noise(p * 4.3) * 0.14 + noise(p * 8.7) * 0.08; }
float smin(float a, float b, float k) { float h = max(k - abs(a - b), 0.0) / k; return min(a, b) - h * h * k * 0.25; }
float ball(vec3 p, vec3 c, float r) { return length(p - c) - r; }
float egg(vec3 p, vec3 c, vec3 r) { p -= c; float k0 = length(p / r), k1 = length(p / (r * r)); return k0 * (k0 - 1.0) / max(k1, 1e-4); }
float bone(vec3 p, vec3 a, vec3 b, float ra, float rb) { vec3 q = p - a, d = b - a; float h = clamp(dot(q, d) / dot(d, d), 0.0, 1.0); return length(q - d * h) - mix(ra, rb, h); }
float slab(vec3 p, vec3 b, float r) { vec3 q = abs(p) - b; return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r; }
mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(vec2(c, s), vec2(-s, c)); }
vec2 pick(vec2 a, vec2 b) { return a.x < b.x ? a : b; }

// j: 0 pelvis 1 chest 2 head 3,4 left elbow, hand 5,6 right elbow, hand 7,8 left knee, foot 9,10 right knee, foot 11 tool direction 12 look
vec2 person(vec3 p) {
	vec3 pel = j[0], ch = j[1], hd = j[2];
	float w = 0.175 + muscle * 0.055 + fat * 0.02;
	vec3 sl = ch + vec3(-w, 0.05, 0.0), sr = ch + vec3(w, 0.05, 0.0);
	float arm = 0.047 + muscle * 0.024 + fat * 0.012, leg = 0.072 + muscle * 0.022 + fat * 0.022;
	float s = bone(p, ch, hd, 0.062 + muscle * 0.02, 0.055);
	s = smin(s, egg(p, hd + vec3(0, 0.015, 0), vec3(0.088, 0.122, 0.104)), 0.03);
	s = smin(s, egg(p, hd + vec3(0, -0.06, 0.03), vec3(0.058, 0.055, 0.062)), 0.04);        // jaw
	s = smin(s, egg(p, hd + vec3(0, -0.005, 0.108), vec3(0.014, 0.026, 0.022)), 0.02);      // nose
	s = min(s, egg(p, hd + vec3(0.088, 0.0, 0.0), vec3(0.014, 0.03, 0.02)));
	s = min(s, egg(p, hd + vec3(-0.088, 0.0, 0.0), vec3(0.014, 0.03, 0.02)));
	float a = min(smin(bone(p, sl, j[3], arm * 1.35, arm), bone(p, j[3], j[4], arm, arm * 0.68), 0.03), smin(bone(p, sr, j[5], arm * 1.35, arm), bone(p, j[5], j[6], arm, arm * 0.68), 0.03));
	a = min(a, min(egg(p, j[4], vec3(0.04, 0.05, 0.04)), egg(p, j[6], vec3(0.04, 0.05, 0.04))));
	s = smin(s, a, 0.02);
	vec3 hl = pel + vec3(-0.09, -0.02, 0), hr = pel + vec3(0.09, -0.02, 0);
	float l = min(smin(bone(p, hl, j[7], leg * 1.25, leg * 0.85), bone(p, j[7], j[8], leg * 0.85, leg * 0.5), 0.03), smin(bone(p, hr, j[9], leg * 1.25, leg * 0.85), bone(p, j[9], j[10], leg * 0.85, leg * 0.5), 0.03));
	s = min(s, l);
	vec2 r = vec2(s, 1.0);
	// boots
	float b = min(bone(p, mix(j[7], j[8], 0.45), j[8], leg * 0.9, leg * 0.72), bone(p, mix(j[9], j[10], 0.45), j[10], leg * 0.9, leg * 0.72));
	b = min(b, min(egg(p, j[8] + vec3(0, -0.015, 0.05), vec3(0.052, 0.045, 0.115)), egg(p, j[10] + vec3(0, -0.015, 0.05), vec3(0.052, 0.045, 0.115))));
	r = pick(r, vec2(b - 0.004 * sin(p.y * 95.0 + p.x * 30.0), 4.0));
	// tunic: chest, belly, skirt
	float belly = 0.12 + fat * 0.115;
	float t = egg(p, ch + vec3(0, -0.02, 0), vec3(w + 0.03, 0.20, 0.118 + muscle * 0.025 + fat * 0.055));
	t = smin(t, egg(p, mix(pel, ch, 0.36) + vec3(0, 0, fat * 0.05), vec3(belly + 0.045, 0.24, belly)), 0.16);
	t = smin(t, min(bone(p, sl, mix(sl, j[3], 0.42), arm + 0.030, arm + 0.028), bone(p, sr, mix(sr, j[5], 0.42), arm + 0.030, arm + 0.028)), 0.05);
	vec3 q = p - pel; float ang = atan(q.x, q.z);
	float sk = length(q.xz * vec2(1.0, 1.12)) - (0.190 + fat * 0.085 + clamp(-q.y, 0.0, 0.3) * 0.32 + 0.010 * sin(ang * 9.0 + 1.0) * smoothstep(0.02, -0.25, q.y));
	sk = max(sk * 0.85, max(q.y - 0.09, -q.y - 0.27 + 0.02 * sin(ang * 13.0)));
	t = smin(t, sk, 0.05) - 0.0035 * noise(p * 60.0);
	r = pick(r, vec2(t, 2.0));
	float bl = max(abs(q.y - 0.055 - 0.01 * sin(ang * 2.0)) - 0.024, length(q.xz * vec2(1.0, 1.12)) - (0.178 + fat * 0.115));
	r = pick(r, vec2(bl, 5.0));
	// hair, tied at the back
	float h = egg(p, hd + vec3(0, 0.045, -0.02), vec3(0.104, 0.112, 0.112));
	h = max(h, -egg(p, hd + vec3(0, -0.035, 0.105), vec3(0.078, 0.105, 0.075)));
	h = smin(h, bone(p, hd + vec3(0, 0.03, -0.10), hd + vec3(0, -0.16, -0.13), 0.042, 0.02), 0.04);
	r = pick(r, vec2(h - 0.007 * noise(p * vec3(75, 18, 75)), 3.0));
	float ey = min(ball(p, hd + vec3(0.034, 0.02, 0.092), 0.0125), ball(p, hd + vec3(-0.034, 0.02, 0.092), 0.0125));
	r = pick(r, vec2(ey, 6.0));
	if (tool > 0) {
		vec3 o = j[6], d = normalize(j[11]), sd = normalize(cross(d, vec3(0.31, 0.2, 0.93)));
		float g = 1e3;
		if (tool == 1) {
			g = bone(p, o - d * 0.16, o + d * 0.42, 0.017, 0.015);
			vec3 c = p - (o + d * 0.36); vec3 f = normalize(cross(sd, d));
			vec3 lp = vec3(dot(c, f), dot(c, d), dot(c, sd));
			float hd2 = max(slab(lp - vec3(0.07, 0, 0), vec3(0.09, 0.045 + max(lp.x, 0.0) * 0.32, 0.032 - clamp(lp.x, 0.0, 0.16) * 0.18), 0.004), -1.0) * 0.7;
			r = pick(r, vec2(hd2 - 0.006 * noise(p * 32.0), 11.0));
			r = pick(r, vec2(bone(p, o + d * 0.30, o + d * 0.41, 0.027, 0.027) - 0.004 * sin(dot(p, d) * 190.0), 12.0));
		} else if (tool == 2) {
			g = bone(p, o - d * 0.62, o + d * 0.86, 0.015, 0.012);
			vec3 c = p - (o + d * 0.94); vec3 f = normalize(cross(sd, d));
			float t2 = dot(c, d);
			float hd2 = (abs(dot(c, f)) * 0.95 + abs(dot(c, sd)) * 2.3 + max(-t2 * 0.7, t2 * 0.42) - 0.062) * 0.42;
			r = pick(r, vec2(hd2, 11.0));
			r = pick(r, vec2(bone(p, o + d * 0.80, o + d * 0.90, 0.022, 0.022) - 0.004 * sin(dot(p, d) * 190.0), 12.0));
		} else {
			g = bone(p, o - d * 0.12, o + d * 0.34, 0.016, 0.02);
			r = pick(r, vec2(bone(p, o + d * 0.31, o + d * 0.43, 0.036, 0.042) - 0.014 * noise(p * 40.0), 13.0));
		}
		r = pick(r, vec2(g - 0.003 * noise(p * vec3(50)), 10.0));
	}
	return r;
}

float leg4(vec3 p, vec3 hip, vec3 knee, vec3 ft, float r) {
	float d = smin(bone(p, hip, knee, r * 1.5, r), bone(p, knee, ft, r, r * 0.8), 0.06);
	return smin(d, egg(p, ft + vec3(0, 0.015, 0.03), vec3(r * 1.15, 0.05, r * 1.4)), 0.03);
}
// j: 0 body 1 head 2 tail tip 3..6 feet (front left, front right, back left, back right) 7 tail middle
vec2 fernback(vec3 p) {
	vec3 b = j[0], hd = j[1];
	float d = egg(p, b, vec3(0.36, 0.36, 0.70));
	d = smin(d, egg(p, b + vec3(0, -0.02, -0.35), vec3(0.33, 0.34, 0.42)), 0.15);
	d = smin(d, bone(p, b + vec3(0, 0.0, 0.5), hd + vec3(0, 0, -0.12), 0.21, 0.13), 0.14);
	d = smin(d, egg(p, hd, vec3(0.125, 0.115, 0.2)), 0.06);
	d = smin(d, egg(p, hd + vec3(0, -0.035, 0.17), vec3(0.085, 0.07, 0.10)), 0.05);
	d = smin(d, bone(p, b + vec3(0, 0.0, -0.6), j[7], 0.22, 0.12), 0.14);
	d = smin(d, bone(p, j[7], j[2], 0.12, 0.028), 0.06);
	d = smin(d, leg4(p, b + vec3(-0.25, -0.08, 0.40), mix(b + vec3(-0.3, -0.1, 0.42), j[3], 0.5) + vec3(-0.04, 0, -0.05), j[3], 0.085), 0.08);
	d = smin(d, leg4(p, b + vec3(0.25, -0.08, 0.40), mix(b + vec3(0.3, -0.1, 0.42), j[4], 0.5) + vec3(0.04, 0, -0.05), j[4], 0.085), 0.08);
	d = smin(d, leg4(p, b + vec3(-0.25, -0.05, -0.42), mix(b + vec3(-0.3, -0.05, -0.42), j[5], 0.5) + vec3(-0.04, 0, 0.09), j[5], 0.10), 0.08);
	d = smin(d, leg4(p, b + vec3(0.25, -0.05, -0.42), mix(b + vec3(0.3, -0.05, -0.42), j[6], 0.5) + vec3(0.04, 0, 0.09), j[6], 0.10), 0.08);
	vec3 c = fract(p * 17.0) - 0.5;
	d -= 0.010 * fbm(p * 7.0) + 0.004 * smoothstep(0.5, 0.15, length(c)) + 0.003 * noise(p * 48.0);
	vec2 r = vec2(d, 20.0);
	for (int i = 0; i < 9; i++) {          // two rows of leaf-like plates
		float t = float(i) / 8.0, z = mix(0.62, -1.0, t);
		float top = b.y + 0.33 * sqrt(max(0.05, 1.0 - z * z * 0.75)) - max(0.0, -z - 0.62) * 0.35;
		float h = 0.10 + 0.17 * sin(3.14 * clamp(t * 0.95 + 0.07, 0.0, 1.0));
		float sd = (i % 2 == 0) ? 1.0 : -1.0;
		vec3 q = p - vec3(b.x + sd * 0.06, top + h * 0.55, b.z + z);
		q.xy = rot(sd * 0.28) * q.xy; q.yz = rot(0.35) * q.yz;
		float w = h * 0.52 * (1.0 - 0.55 * clamp(q.y / h, -0.2, 1.0));
		float pl = egg(q, vec3(0), vec3(0.022, h, w)) - 0.006 * abs(sin(q.y * 55.0 + abs(q.z) * 60.0));
		pl = max(pl * 0.7, length(q) - h * 1.06);
		r = pick(r, vec2(pl, 21.0));
	}
	r = pick(r, vec2(min(ball(p, hd + vec3(0.105, 0.04, 0.06), 0.022), ball(p, hd + vec3(-0.105, 0.04, 0.06), 0.022)), 6.0));
	return r;
}
// j: 0 body 1 neck 2 head 3 tail middle 4 tail tip 5,6,7 left knee, ankle, foot 8,9,10 right 11 mouth open (x)
vec2 duskrunner(vec3 p) {
	vec3 b = j[0], n = j[1], hd = j[2];
	float d = egg(p, b, vec3(0.20, 0.235, 0.46));
	d = smin(d, egg(p, b + vec3(0, -0.03, 0.24), vec3(0.17, 0.21, 0.26)), 0.1);
	d = smin(d, bone(p, b + vec3(0, 0.05, 0.34), n, 0.15, 0.095), 0.1);
	d = smin(d, bone(p, n, hd + vec3(0, 0.0, -0.08), 0.095, 0.085), 0.06);
	d = smin(d, egg(p, hd, vec3(0.088, 0.098, 0.15)), 0.05);
	float up = egg(p, hd + vec3(0, 0.005, 0.20), vec3(0.056, 0.052, 0.18));
	vec3 q = p - (hd + vec3(0, -0.05, 0.03)); q.yz = rot(j[11].x) * q.yz;
	float jaw = egg(q, vec3(0, -0.012, 0.16), vec3(0.046, 0.026, 0.16));
	d = smin(d, up, 0.045); d = smin(d, jaw, 0.016);
	d = smin(d, bone(p, b + vec3(0, 0.03, -0.32), j[3], 0.15, 0.075), 0.1);
	d = smin(d, bone(p, j[3], j[4], 0.075, 0.016), 0.05);
	for (int s = 0; s < 2; s++) {
		float sg = s == 0 ? -1.0 : 1.0; int k = 5 + s * 3;
		vec3 hip = b + vec3(sg * 0.13, -0.02, -0.12);
		d = smin(d, bone(p, hip, j[k], 0.135, 0.07), 0.07);
		d = smin(d, bone(p, j[k], j[k + 1], 0.066, 0.036), 0.04);
		d = smin(d, bone(p, j[k + 1], j[k + 2], 0.034, 0.03), 0.02);
		for (int t = -1; t < 2; t++) d = smin(d, bone(p, j[k + 2], j[k + 2] + vec3(float(t) * 0.055, -0.012, 0.14 - abs(float(t)) * 0.02), 0.026, 0.012), 0.015);
		vec3 sh = b + vec3(sg * 0.15, -0.10, 0.36), el = sh + vec3(sg * 0.05, -0.15, -0.06);
		d = smin(d, bone(p, sh, el, 0.045, 0.032), 0.05);
		d = smin(d, bone(p, el, el + vec3(-sg * 0.02, -0.04, 0.17), 0.030, 0.018), 0.02);
	}
	d -= 0.008 * fbm(p * 9.0) + 0.0035 * noise(vec3(p.x * 70.0, p.y * 70.0, p.z * 26.0));
	vec2 r = vec2(d, 30.0);
	float cr = 1e3;                         // quills on neck and back
	for (int i = 0; i < 8; i++) {
		float t = float(i) / 7.0; vec3 c = t < 0.45 ? mix(hd + vec3(0, 0.075, -0.08), n + vec3(0, 0.09, -0.02), t / 0.45) : mix(n + vec3(0, 0.09, -0.02), b + vec3(0, 0.215, -0.05), (t - 0.45) / 0.55);
		cr = min(cr, bone(p, c, c + vec3(0.012 * sin(float(i) * 4.0), 0.10 - 0.05 * t, -0.12), 0.016, 0.003));
	}
	r = pick(r, vec2(cr, 31.0));
	float te = max(abs(length((p - hd - vec3(0, 0, 0.2)).xz * vec2(1.0, 0.33)) - 0.047) - 0.006, abs(p.y - hd.y + 0.050 - 0.012 * abs(sin(p.z * 85.0))) - 0.013);
	if (p.z > hd.z + 0.08) r = pick(r, vec2(te * 0.6, 32.0));
	r = pick(r, vec2(min(ball(p, hd + vec3(0.070, 0.040, 0.068), 0.021), ball(p, hd + vec3(-0.070, 0.040, 0.068), 0.021)), 33.0));
	return r;
}
vec2 rock(vec3 p) {
	vec3 q = p; q.xz = rot(seed * 2.1) * q.xz;
	float s = fract(seed * 0.37);
	float d = egg(q, vec3(0, 0.16, 0), vec3(0.62, 0.50 + s * 0.12, 0.47));
	d = smin(d, egg(q, vec3(0.38, 0.06, 0.22), vec3(0.33, 0.28, 0.28)), 0.05);
	for (int i = 0; i < 9; i++) {          // broken faces
		float a = float(i) * 2.4 + seed * 5.0; vec3 n = normalize(vec3(cos(a), 0.25 + 0.6 * fract(sin(a * 7.0) * 9.0), sin(a)));
		d = max(d, dot(q - vec3(0.05, 0.1, 0.03), n) - 0.40 - 0.13 * fract(sin(a * 3.3) * 7.0));
	}
	d += 0.055 * (fbm(q * 4.0 + seed) - 0.5) + 0.018 * (noise(q * 19.0) - 0.5);
	vec2 r = vec2(d * 0.75, 40.0);
	for (int i = 0; i < 5; i++) { float a = float(i) * 1.9 + seed * 3.0; vec3 c = vec3(cos(a) * 0.72, 0.02, sin(a) * 0.6); r = pick(r, vec2(egg(p, c, vec3(0.09, 0.06, 0.075) * (0.6 + 0.7 * fract(a * 3.7))) + 0.012 * noise(p * 20.0), 40.0)); }
	return r;
}
vec2 campfire(vec3 p) {
	vec2 r = vec2(1e3, 0.0);
	for (int i = 0; i < 10; i++) { float a = float(i) * 0.628, k = fract(sin(float(i) * 5.1) * 9.0); vec3 c = vec3(cos(a) * 0.52, 0.06, sin(a) * 0.52); r = pick(r, vec2(egg(p, c, vec3(0.135 + 0.03 * k, 0.11 + 0.03 * k, 0.12)) + 0.03 * (fbm(p * 9.0 + k) - 0.5), 41.0)); }
	for (int i = 0; i < 6; i++) { float a = float(i) * 1.047 + 0.3; r = pick(r, vec2(bone(p, vec3(cos(a) * 0.40, 0.06, sin(a) * 0.40), vec3(cos(a) * -0.06, 0.27, sin(a) * -0.06), 0.052, 0.042) - 0.012 * noise(p * vec3(26, 9, 26)), 42.0)); }
	return pick(r, vec2(egg(p, vec3(0), vec3(0.45, 0.055, 0.45)) - 0.02 * noise(p * 24.0), 43.0));
}
vec2 map(vec3 p) {
	p.y -= 0.0;
	if (lie > 0.0) { p.xz = rot(-yaw) * p.xz; p.y -= lie; p.xy = rot(-1.45) * p.xy; p.y += kind == 0 ? 0.95 : 0.55; }
	else p.xz = rot(-yaw) * p.xz;
	if (kind == 0) return person(p);
	if (kind == 1) return fernback(p);
	if (kind == 2) return duskrunner(p);
	if (kind == 3) return rock(p);
	return campfire(p);
}
vec3 local(vec3 p) { p.xz = rot(-yaw) * p.xz; if (lie > 0.0) { p.y -= lie; p.xy = rot(-1.45) * p.xy; p.y += kind == 0 ? 0.95 : 0.55; } return p; }
vec3 paint(float m, vec3 p, vec3 n, out float gloss) {
	gloss = 0.10; vec3 q = local(p); float f = fbm(q * 9.0);
	if (m < 1.5) { vec3 c = mix(vec3(0.50, 0.29, 0.19), vec3(0.58, 0.36, 0.25), f); vec3 h = q - j[2]; c = mix(c, vec3(0.52, 0.19, 0.15), smoothstep(0.03, 0.0, length((h - vec3(0, -0.052, 0.09)) * vec3(0.7, 2.2, 1.0)))); gloss = 0.22; return c; }
	if (m < 2.5) { float w = sin(q.x * 330.0) * sin(q.y * 330.0) * 0.06; return vec3(0.34) * (0.70 + 0.6 * f + w) * (1.0 - 0.35 * smoothstep(0.72, 0.62, q.y)); }
	if (m < 3.5) { gloss = 0.3; return mix(vec3(0.045, 0.027, 0.018), vec3(0.13, 0.075, 0.045), noise(q * vec3(90, 22, 90))); }
	if (m < 4.5) return vec3(0.13, 0.082, 0.05) * (0.7 + 0.7 * f);
	if (m < 5.5) return vec3(0.07, 0.042, 0.027) * (0.8 + 0.6 * f);
	if (m < 6.5) { gloss = 1.0; return vec3(0.015); }
	if (m < 10.5) return mix(vec3(0.17, 0.10, 0.055), vec3(0.30, 0.19, 0.11), noise(q * vec3(70, 14, 70)));
	if (m < 11.5) { gloss = 0.5; return mix(vec3(0.16, 0.165, 0.18), vec3(0.33, 0.34, 0.36), fbm(q * 26.0)); }
	if (m < 12.5) return vec3(0.33, 0.26, 0.15);
	if (m < 13.5) return vec3(0.06, 0.04, 0.03);
	if (m < 20.5) { float back = smoothstep(-0.12, 0.28, q.y - j[0].y + 0.10 * f); vec3 c = mix(vec3(0.40, 0.33, 0.20), vec3(0.17, 0.155, 0.075), back); c *= 0.72 + 0.6 * fbm(q * 13.0); c = mix(c, vec3(0.10, 0.12, 0.05), smoothstep(0.52, 0.66, fbm(q * 4.0 + 3.0)) * back); return c; }
	if (m < 21.5) { float h = clamp((q.y - j[0].y - 0.30) * 3.0, 0.0, 1.0); return mix(vec3(0.075, 0.135, 0.035), vec3(0.24, 0.27, 0.07), h) * (0.75 + 0.5 * noise(q * vec3(30, 70, 60))); }
	if (m < 30.5) {
		float back = smoothstep(-0.13, 0.10, q.y - j[0].y + 0.08 * f - max(q.z - 0.4, 0.0) * 0.55);
		vec3 c = mix(vec3(0.33, 0.25, 0.18), vec3(0.075, 0.062, 0.070), back);
		float st = smoothstep(0.35, 0.75, sin(q.z * 21.0 + 2.2 * noise(q * 5.0)) * 0.5 + 0.5);
		c = mix(c, vec3(0.27, 0.115, 0.045), st * back * 0.75); gloss = 0.24;
		return c * (0.65 + 0.7 * noise(vec3(q.x * 60.0, q.y * 60.0, q.z * 20.0)));
	}
	if (m < 31.5) return vec3(0.33, 0.12, 0.035);
	if (m < 32.5) { gloss = 0.7; return vec3(0.62, 0.55, 0.42); }
	if (m < 33.5) { gloss = 1.0; return vec3(0.75, 0.42, 0.03); }
	if (m < 41.5) {
		vec3 c = mix(vec3(0.15, 0.145, 0.135), vec3(0.36, 0.34, 0.31), fbm(q * 5.0 + seed)); c *= 0.8 + 0.4 * noise(q * 42.0);
		c = mix(c, vec3(0.42, 0.42, 0.33), smoothstep(0.52, 0.75, fbm(q * 13.0 + 5.0)) * 0.35);          // lichen
		if (m < 40.5) c = mix(c, vec3(0.09, 0.13, 0.035), smoothstep(0.50, 0.75, n.y * 0.55 + fbm(q * 6.0 + 9.0) * 0.7) * smoothstep(0.52, 0.12, q.y + 0.25 * f));    // moss
		else c *= mix(0.32, 1.0, smoothstep(0.42, 0.62, length(q.xz)));
		return c;
	}
	if (m < 42.5) return mix(vec3(0.02), vec3(0.16, 0.10, 0.06), smoothstep(0.22, 0.42, length(q.xz) + 0.1 * f));
	return vec3(0.055, 0.05, 0.047) * (0.6 + 1.1 * noise(q * 45.0));
}
float shade(vec3 p, vec3 d, float far) { float r = 1.0, t = 0.03; for (int i = 0; i < 90; i++) { float h = map(p + d * t).x; r = min(r, 9.0 * h / t); t += clamp(h, 0.012, 0.25); if (r < 0.005 || t > far) break; } return clamp(r, 0.0, 1.0); }

void fragment() {
	vec3 V = normalize(vec3(0, -sin(ELEV), -cos(ELEV))), U = vec3(0, cos(ELEV), -sin(ELEV)), S = normalize(SUN);
	vec2 px = vec2(abs(dFdx(UV.x)), abs(dFdy(UV.y)));
	vec4 sum = vec4(0); float hits = 0.0; float cloth = 0.0;
	const int AA = 4;
	for (int k = 0; k < AA * AA; k++) {
		vec2 o = (vec2(float(k % AA), float(k / AA)) + 0.5) / float(AA) - 0.5;
		vec2 uv = UV + o * px;
		vec2 s = vec2(uv.x - 0.5, foot - uv.y) * cell;
		vec3 ro = vec3(s.x, 0, 0) + U * s.y;
		if (layer == 2) {          // the ground point under this pixel, and whether the sun reaches it
			vec3 g = ro + V * (ro.y / sin(ELEV));
			sum.a += (1.0 - shade(g + vec3(0, 0.01, 0), S, 5.0)); 
			continue;
		}
		ro -= V * 4.0; float t = 0.0; vec2 h = vec2(1.0, 0.0); bool hit = false;
		for (int i = 0; i < 130; i++) { vec3 p = ro + V * t; h = map(p); if (h.x < 0.0012) { hit = true; break; } t += h.x * 0.8; if (t > 8.0) break; }
		vec3 p = ro + V * t;
		if (!hit || p.y < -0.02) continue;
		if (only_tool && (h.y < 9.5 || h.y > 13.5)) continue;
		vec2 e = vec2(0.0022, 0.0);
		vec3 n = normalize(vec3(map(p + e.xyy).x - map(p - e.xyy).x, map(p + e.yxy).x - map(p - e.yxy).x, map(p + e.yyx).x - map(p - e.yyx).x));
		hits += 1.0;
		if (layer == 1) { sum.rgb += vec3(n.x, dot(n, U), 0.0) * 0.5 + 0.5; cloth += h.y > 1.5 && h.y < 2.5 ? 1.0 : 0.0; continue; }
		float gl; vec3 c = paint(h.y, p, n, gl);
		float ao = 0.0, w = 1.0; for (int i = 1; i < 6; i++) { float r = 0.028 * float(i) * float(i) * 0.6 + 0.01; ao += (r - map(p + n * r).x) * w; w *= 0.72; }
		ao = clamp(1.0 - 2.6 * ao, 0.12, 1.0) * mix(0.55, 1.0, smoothstep(-0.02, 0.35, p.y));
		float sh = shade(p + n * 0.012, S, 2.5), dif = clamp(dot(n, S), 0.0, 1.0);
		vec3 lit = vec3(2.25, 1.98, 1.60) * dif * sh + vec3(0.40, 0.48, 0.62) * ao * (0.55 + 0.45 * n.y) + vec3(0.28, 0.30, 0.16) * ao * clamp(-n.y * 0.6 + 0.4, 0.0, 1.0);
		vec3 H = normalize(S - V);
		c = c * lit + gl * (pow(clamp(dot(n, H), 0.0, 1.0), 26.0) * dif * sh * 0.9 + 0.06 * ao * pow(1.0 - clamp(dot(n, -V), 0.0, 1.0), 3.0));
		sum.rgb += c;
	}
	float N = float(AA * AA);
	if (layer == 2) COLOR = vec4(0, 0, 0, sum.a / N);
	else if (hits < 0.5) COLOR = vec4(0);
	else if (layer == 1) COLOR = vec4(sum.rg / hits, cloth / hits, 1.0);
	else { vec3 c = sum.rgb / hits; c = c * (1.0 + c * 0.12) / (1.0 + c * 0.62); COLOR = vec4(pow(c, vec3(1.0 / 2.2)), hits / N); }
}
