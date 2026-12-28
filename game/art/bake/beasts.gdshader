shader_type canvas_item;
render_mode unshaded, blend_disabled;
// The animals, made of formulas like sculpt.gdshader. Only used by beasts.gd to make the pictures in art/.
// One animal is about 3.5 units long whatever its size in the game. x right, y up, it faces z.
#define KIND 1

uniform int layer = 0;           // 0 colour, 1 normals, 2 shadow on the ground
uniform float yaw = 0.0;
uniform float cell = 3.9;        // width of the picture
uniform float foot = 0.62;       // where the ground point is, from the top
uniform float lie = 0.0;         // lying dead: how high the middle is then
uniform float mid = 0.55;        // and how high it is while standing
uniform float open = 0.0;        // mouth
uniform float show = 0.0;        // threat display: crest, frill, quills up
uniform vec3 j[14];

const float ELEV = 0.87;
const vec3 SUN = vec3(-0.50, 0.98, 0.34);
const float SKIN = 1.0, DECO = 2.0, HORN = 3.0, TOOTH = 4.0, EYE = 5.0, SOFT = 6.0;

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
mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(vec2(c, s), vec2(-s, c)); }
vec2 pick(vec2 a, vec2 b) { return a.x < b.x ? a : b; }
vec3 side(vec3 p, float x) { return vec3(abs(p.x - x), p.y, p.z); }      // both sides at once
// a thin sheet between three points
float web(vec3 p, vec3 a, vec3 b, vec3 c, float r) {
	vec3 ba = b - a, pa = p - a, cb = c - b, pb = p - b, ac = a - c, pc = p - c, n = cross(ba, ac);
	float s = sign(dot(cross(ba, n), pa)) + sign(dot(cross(cb, n), pb)) + sign(dot(cross(ac, n), pc));
	float d = s < 2.0 ? min(min(dot(ba * clamp(dot(ba, pa) / dot(ba, ba), 0.0, 1.0) - pa, ba * clamp(dot(ba, pa) / dot(ba, ba), 0.0, 1.0) - pa),
		dot(cb * clamp(dot(cb, pb) / dot(cb, cb), 0.0, 1.0) - pb, cb * clamp(dot(cb, pb) / dot(cb, cb), 0.0, 1.0) - pb)),
		dot(ac * clamp(dot(ac, pc) / dot(ac, ac), 0.0, 1.0) - pc, ac * clamp(dot(ac, pc) / dot(ac, ac), 0.0, 1.0) - pc))
		: dot(n, pa) * dot(n, pa) / dot(n, n);
	return sqrt(d) - r;
}
// legs of four-footed animals. j: 0 body 1 head 2 tail tip 3..6 feet (front left, front right, back left, back right) 7 tail middle 8 neck
float leg4(vec3 p, vec3 hip, vec3 ft, float bend, float r) {
	vec3 k = mix(hip, ft, 0.48) + vec3(sign(ft.x) * 0.03, 0.0, bend);
	float d = smin(bone(p, hip, k, r * 1.55, r), bone(p, k, ft, r, r * 0.82), 0.06);
	return smin(d, egg(p, ft + vec3(0, 0.0, 0.03), vec3(r * 1.2, 0.055, r * 1.4)), 0.04);
}
float legs(vec3 p, vec3 f, vec3 k, float rf, float rb) {      // f, k: right hip in front and behind, from the body
	vec3 b = j[0];
	float d = min(leg4(p, b + f * vec3(-1, 1, 1), j[3], -0.05, rf), leg4(p, b + f, j[4], -0.05, rf));
	return min(d, min(leg4(p, b + k * vec3(-1, 1, 1), j[5], 0.09, rb), leg4(p, b + k, j[6], 0.09, rb)));
}
float claws(vec3 p, float r, float l) {
	float d = 1e3;
	for (int i = 3; i < 7; i++) for (int t = -1; t < 2; t++) d = min(d, bone(p, j[i] + vec3(float(t) * r * 0.8, -0.005, r), j[i] + vec3(float(t) * r * 1.0, -0.03, r + l), 0.022, 0.006));
	return d;
}
// legs of two-footed animals. j: 0 body 1 neck 2 head 3 tail middle 4 tail tip 5,6,7 left knee, ankle, foot 8,9,10 right
float legs2(vec3 p, vec3 hp, float thigh, float shin) {
	float d = 1e3;
	for (int s = 0; s < 2; s++) {
		int k = 5 + s * 3; vec3 hip = j[0] + hp * vec3(s == 0 ? -1.0 : 1.0, 1, 1);
		float l = smin(bone(p, hip, j[k], thigh, thigh * 0.55), bone(p, j[k], j[k + 1], thigh * 0.53, shin), 0.05);
		l = smin(l, bone(p, j[k + 1], j[k + 2], shin, shin * 0.9), 0.02);
		for (int t = -1; t < 2; t++) l = smin(l, bone(p, j[k + 2], j[k + 2] + vec3(float(t) * shin * 1.8, -0.01, shin * 4.2 - abs(float(t)) * 0.02), shin * 0.8, shin * 0.36), 0.02);
		d = min(d, l);
	}
	return d;
}
vec3 hinge(vec3 p, vec3 at, float a) { vec3 q = p - at; q.yz = rot(-a) * q.yz; return q; }      // a: how far down

#if KIND == 1      // thornwall: a wide dome of plates, spikes along the sides, a club on the tail
vec2 beast(vec3 p) {
	vec3 b = j[0], hd = j[1], q = side(p, b.x);
	float d = egg(p, b, vec3(0.56, 0.36, 0.84));
	d = smin(d, egg(p, b + vec3(0, -0.02, 0.62), vec3(0.34, 0.27, 0.35)), 0.16);
	d = smin(d, bone(p, b + vec3(0, -0.04, 0.75), hd, 0.22, 0.15), 0.1);
	d = smin(d, egg(p, hd + vec3(0, 0.0, 0.08), vec3(0.175, 0.13, 0.20)), 0.05);
	d = smin(d, egg(p, hd + vec3(0, -0.05, 0.25), vec3(0.11, 0.075, 0.09)), 0.04);
	d = smin(d, bone(p, b + vec3(0, 0.0, -0.7), j[7], 0.26, 0.12), 0.14);
	d = smin(d, bone(p, j[7], j[2], 0.12, 0.065), 0.06);
	d = smin(d, legs(p, vec3(0.36, -0.10, 0.48), vec3(0.36, -0.08, -0.48), 0.105, 0.12), 0.06);
	d -= 0.012 * fbm(p * 8.0) + 0.004 * noise(p * 50.0);
	vec2 r = vec2(d, SKIN);
	// plates: a bump in every square of the shell
	vec3 e = (p - b) / vec3(0.58, 0.385, 0.87);
	float u = atan(e.x, max(e.y, 0.001) + 0.25), dome = egg(p, b + vec3(0, 0.015, 0), vec3(0.575, 0.375, 0.86));
	vec2 g = vec2(u * 3.6, e.z * 5.2); float row = floor(g.y + 0.5); g.x += mod(row, 2.0) * 0.5;
	vec2 gc = abs(fract(g) - 0.5 * vec2(1.0, 0.0)); gc.y = abs(fract(g.y + 0.5) - 0.5); gc.x = abs(fract(g.x) - 0.5);
	float bump = smoothstep(0.50, 0.08, max(gc.x * 1.05, gc.y * 1.0)) * 0.065;
	float shell = max(dome - bump + 0.012, -(p.y - b.y + 0.05));
	r = pick(r, vec2(shell * 0.62, DECO));
	float t = clamp(dot(p - b - vec3(0, 0, -0.75), normalize(j[7] - b - vec3(0, 0, -0.75))) , 0.0, 1.6);
	for (int i = 0; i < 6; i++) {          // spikes along both sides
		float z = mix(0.66, -0.78, float(i) / 5.0), w = 0.55 * sqrt(max(0.1, 1.0 - z * z * 1.0)), l = 0.30 - 0.05 * abs(float(i) - 1.5);
		vec3 a = vec3(w - 0.05, b.y - 0.02, b.z + z);
		r = pick(r, vec2(bone(q, a, a + vec3(l, 0.07 + show * 0.08, -0.10), 0.062, 0.006), HORN));
	}
	vec3 h = side(p - hd, 0.0);
	r = pick(r, vec2(bone(h, vec3(0.13, 0.07, -0.02), vec3(0.26, 0.13, -0.14), 0.05, 0.008), HORN));
	r = pick(r, vec2(bone(h, vec3(0.13, -0.03, 0.02), vec3(0.24, -0.05, -0.07), 0.04, 0.008), HORN));
	r = pick(r, vec2(egg(p, hd + vec3(0, 0.075, 0.06), vec3(0.14, 0.06, 0.17)) - 0.012 * noise(p * 26.0), DECO));
	vec3 c = side(p - j[2], 0.0);          // club
	float cl = smin(egg(c, vec3(0.095, 0.0, -0.03), vec3(0.12, 0.10, 0.15)), egg(c, vec3(0, 0.02, -0.14), vec3(0.10, 0.09, 0.10)), 0.04);
	r = pick(r, vec2(cl - 0.012 * noise(p * 24.0), HORN));
	r = pick(r, vec2(bone(c, vec3(0.16, 0.0, -0.03), vec3(0.30, 0.04, -0.08), 0.045, 0.006), HORN));
	r = pick(r, vec2(min(bone(p, mix(j[7], j[2], 0.2) + vec3(0, 0.09, 0), mix(j[7], j[2], 0.2) + vec3(0, 0.21, -0.07), 0.05, 0.008), bone(p, mix(j[7], j[2], 0.55) + vec3(0, 0.07, 0), mix(j[7], j[2], 0.55) + vec3(0, 0.17, -0.06), 0.04, 0.008)), HORN));
	r = pick(r, vec2(ball(h, vec3(0.145, 0.015, 0.14), 0.025), EYE));
	return r;
}
#elif KIND == 2      // longshade: a hill with an endless neck and tail
vec2 beast(vec3 p) {
	vec3 b = j[0], hd = j[1], n = j[8];
	float d = egg(p, b, vec3(0.265, 0.27, 0.46));
	d = smin(d, egg(p, b + vec3(0, 0.03, 0.26), vec3(0.21, 0.22, 0.24)), 0.12);
	vec3 s = b + vec3(0, 0.08, 0.38), m = mix(s, n, 0.5) + vec3(0, -0.05, 0.08);
	d = smin(d, bone(p, s, m, 0.17, 0.105), 0.14);
	d = smin(d, bone(p, m, n, 0.105, 0.072), 0.05);
	d = smin(d, bone(p, n, hd + vec3(0, 0, -0.03), 0.072, 0.052), 0.05);
	d = smin(d, egg(p, hd + vec3(0, 0.0, 0.035), vec3(0.070, 0.066, 0.12)), 0.025);
	d = smin(d, egg(p, hd + vec3(0, -0.012, 0.14), vec3(0.052, 0.038, 0.06)), 0.02);
	d = smin(d, bone(p, b + vec3(0, 0.03, -0.36), j[7], 0.17, 0.075), 0.14);
	d = smin(d, bone(p, j[7], j[2], 0.075, 0.012), 0.06);
	d = smin(d, legs(p, vec3(0.16, -0.06, 0.27), vec3(0.165, -0.04, -0.25), 0.075, 0.082), 0.05);
	d -= 0.009 * fbm(p * 11.0) + 0.0035 * noise(p * 60.0);
	vec2 r = vec2(d, SKIN);
	for (int i = 0; i < 16; i++) {          // small fins from the head to the tail
		float t = float(i) / 15.0; vec3 c;
		if (t < 0.2) c = mix(hd + vec3(0, 0.045, -0.03), n + vec3(0, 0.04, -0.06), t / 0.2);
		else if (t < 0.45) c = mix(n + vec3(0, 0.04, -0.06), s + vec3(0, 0.15, -0.05), (t - 0.2) / 0.25);
		else if (t < 0.72) c = mix(s + vec3(0, 0.15, -0.05), b + vec3(0, 0.17, -0.42), (t - 0.45) / 0.27) + vec3(0, 0.05 * sin((t - 0.45) / 0.27 * 3.14), 0);
		else c = mix(b + vec3(0, 0.17, -0.42), j[7] + vec3(0, 0.06, -0.1), (t - 0.72) / 0.28);
		r = pick(r, vec2(egg(p, c, vec3(0.012, 0.045 + 0.03 * sin(t * 3.14), 0.035)) * 0.8, DECO));
	}
	vec3 h = side(p - hd, 0.0);
	r = pick(r, vec2(ball(h, vec3(0.058, 0.028, 0.055), 0.016), EYE));
	return r;
}
#elif KIND == 3      // tidejaw: low and flat, long jaws full of teeth, a sail and an oar of a tail
vec2 beast(vec3 p) {
	vec3 b = j[0], hd = j[1], q = side(p, b.x);
	float d = egg(p, b, vec3(0.31, 0.19, 0.66));
	d = smin(d, bone(p, b + vec3(0, 0.0, 0.42), hd, 0.20, 0.125), 0.12);
	vec3 h = p - hd;
	d = smin(d, egg(h, vec3(0, 0.02, 0.05), vec3(0.155, 0.092, 0.19)), 0.05);
	vec3 u = hinge(p, hd + vec3(0, 0.02, 0.12), -open * 0.45), l = hinge(p, hd + vec3(0, -0.02, 0.12), open * 0.5);
	float up = smin(egg(u, vec3(0, 0.0, 0.26), vec3(0.082, 0.042, 0.33)), egg(u, vec3(0, 0.005, 0.54), vec3(0.082, 0.042, 0.075)), 0.05);
	float jaw = egg(l, vec3(0, -0.035, 0.26), vec3(0.075, 0.032, 0.33));
	d = smin(d, up, 0.04); d = smin(d, jaw, 0.012);
	d = smin(d, bone(p, b + vec3(0, 0.0, -0.45), j[7], 0.19, 0.105), 0.14);
	d = smin(d, bone(p, j[7], j[2], 0.095, 0.02), 0.06);
	d = smin(d, legs(p, vec3(0.20, -0.04, 0.34), vec3(0.20, -0.04, -0.36), 0.068, 0.078), 0.05);
	vec3 c = fract(p * vec3(15.0, 15.0, 13.0)) - 0.5;
	d -= 0.010 * smoothstep(0.55, 0.1, length(c)) * smoothstep(-0.05, 0.12, p.y - b.y + 0.03) + 0.008 * fbm(p * 9.0);
	vec2 r = vec2(d * 0.9, SKIN);
	// sail over the back
	float z = p.z - b.z, high = b.y + 0.12 + (0.25 + show * 0.08) * max(0.0, 1.0 - pow((z + 0.05) / 0.56, 2.0)) + 0.02 * sin(z * 34.0);
	float sail = max(max(abs(p.x - b.x) - 0.016 - 0.012 * abs(sin(z * 17.0)), p.y - high), max(b.y - p.y, abs(z + 0.05) - 0.56)) * 0.55;
	r = pick(r, vec2(sail, DECO));
	// the oar: a tall blade along the tail
	vec3 ta = j[7] - vec3(0, 0, -0.1), td = j[2] - ta; float tt = clamp(dot(p - ta, td) / dot(td, td), 0.0, 1.0); vec3 tc = p - (ta + td * tt);
	float blade = max(length(tc.xz) - 0.018, abs(tc.y - 0.02) - 0.20 * sin(3.14 * pow(tt, 0.75)) - 0.015 * sin(tt * 60.0)) * 0.6;
	r = pick(r, vec2(blade, DECO));
	for (int i = 0; i < 9; i++) {
		float zz = 0.08 + float(i) * 0.062, w = i > 6 ? 0.075 : 0.068;
		vec3 us = side(u, 0.0), ls = side(l, 0.0);
		r = pick(r, vec2(bone(us, vec3(w, -0.015, zz), vec3(w + 0.012, -0.072 - 0.02 * float(i % 3 == 0), zz + 0.01), 0.013, 0.003), TOOTH));
		r = pick(r, vec2(bone(ls, vec3(w - 0.006, -0.02, zz + 0.03), vec3(w + 0.006, 0.035, zz + 0.035), 0.011, 0.003), TOOTH));
	}
	vec3 e = side(h, 0.0);
	r.x = smin(r.x, egg(e, vec3(0.075, 0.095, 0.10), vec3(0.042, 0.042, 0.055)), 0.02);
	r = pick(r, vec2(ball(e, vec3(0.098, 0.115, 0.115), 0.026), EYE));
	return r;
}
#elif KIND == 4      // palecrest: thick white feathers, a tall blue crest, a fan for a tail
float plume(vec3 p, vec3 a, vec3 b, float w) { vec3 q = p - a, d = b - a; float h = clamp(dot(q, d) / dot(d, d), 0.0, 1.0); vec3 o = q - d * h; return (length(o * vec3(1.0, 1.0, 1.0)) - w * sin(3.14 * clamp(h * 0.82 + 0.14, 0.0, 1.0))) * 0.8; }
vec2 beast(vec3 p) {
	vec3 b = j[0], n = j[1], hd = j[2], q = side(p, b.x);
	float d = egg(p, b, vec3(0.255, 0.285, 0.46));
	d = smin(d, egg(p, b + vec3(0, 0.0, 0.26), vec3(0.235, 0.26, 0.26)), 0.1);
	d = smin(d, bone(p, b + vec3(0, 0.08, 0.32), n, 0.20, 0.135), 0.12);
	d = smin(d, bone(p, n, hd, 0.135, 0.10), 0.06);
	d = smin(d, egg(p, hd, vec3(0.095, 0.10, 0.14)), 0.05);
	d = smin(d, bone(p, b + vec3(0, 0.03, -0.32), j[3], 0.19, 0.09), 0.12);
	d = smin(d, bone(p, j[3], j[4], 0.085, 0.03), 0.05);
	float fur = 0.05 * fbm(vec3(p.x * 13.0, p.y * 13.0, p.z * 5.0 + p.y * 5.0)) + 0.012 * noise(vec3(p.x * 60.0, p.y * 60.0, p.z * 14.0));
	d -= fur;
	vec2 r = vec2(d * 0.85, SKIN);
	float lg = legs2(p, vec3(0.13, -0.02, -0.10), 0.165, 0.032);
	r = pick(vec2(smin(r.x, lg, 0.05), r.y), vec2(lg + 0.004, p.y < 0.36 ? HORN : SKIN));
	vec3 u = hinge(p, hd + vec3(0, 0.0, 0.10), -open * 0.2), l = hinge(p, hd + vec3(0, -0.035, 0.08), open * 0.7);
	r = pick(r, vec2(smin(egg(u, vec3(0, 0.0, 0.10), vec3(0.052, 0.050, 0.15)), egg(l, vec3(0, -0.012, 0.10), vec3(0.042, 0.022, 0.12)), 0.008), SOFT));
	vec3 h = side(p - hd, 0.0);
	for (int i = 0; i < 6; i++) {          // crest
		float t = float(i) / 5.0, up = mix(0.5, 1.0, show);
		vec3 a = hd + vec3(0, 0.07, 0.07 - 0.17 * t), e = a + normalize(vec3(0, 0.55 + 0.35 * up - t * 0.75, -0.45 - t * 0.55)) * (0.40 - 0.08 * abs(t - 0.4));
		float f = plume(p, a, e, 0.042);
		r = pick(r, vec2(f, DECO));
	}
	for (int i = -3; i < 4; i++) {          // tail fan
		float t = float(i); vec3 a = mix(j[3], j[4], 0.35 + 0.10 * (3.0 - abs(t)) / 3.0);
		vec3 e = j[4] + vec3(t * 0.115, -0.03 * abs(t) + 0.04 * show * 3.0, -0.26 + 0.045 * abs(t));
		vec3 s = p; r = pick(r, vec2(plume(s, a, e, 0.052), abs(t) > 1.5 ? DECO : SKIN));
	}
	for (int i = 0; i < 5; i++) {          // wings folded at the sides, spread in a threat
		float t = float(i) / 4.0; vec3 a = vec3(0.20, b.y + 0.02 + 0.08 * show, b.z + 0.30 - 0.08 * t);
		vec3 e = mix(vec3(0.34 - 0.03 * t, b.y - 0.14 + 0.03 * t, b.z - 0.12 - 0.22 * t), vec3(0.78 - 0.16 * t, b.y + 0.22 - 0.16 * t, b.z + 0.22 - 0.42 * t), show);
		r = pick(r, vec2(plume(q, a, e, 0.060), i > 2 ? DECO : SKIN));
	}
	r = pick(r, vec2(ball(h, vec3(0.078, 0.030, 0.070), 0.022), EYE));
	return r;
}
#elif KIND == 5      // gloomfang: no eyes, great ears, long arms, fangs; its skin is thin and pale
vec2 beast(vec3 p) {
	vec3 b = j[0], hd = j[1], q = side(p, b.x);
	float d = egg(p, b + vec3(0, 0.10, 0.28), vec3(0.27, 0.27, 0.33));          // big shoulders
	d = smin(d, egg(p, b + vec3(0, 0.0, -0.20), vec3(0.18, 0.19, 0.40)), 0.16);
	d = smin(d, egg(p, b + vec3(0, -0.02, -0.46), vec3(0.17, 0.18, 0.18)), 0.10);
	d = smin(d, bone(p, b + vec3(0, 0.14, 0.45), hd, 0.17, 0.11), 0.10);
	vec3 h = p - hd, hs = side(h, 0.0);
	d = smin(d, egg(h, vec3(0, 0.01, 0.03), vec3(0.135, 0.12, 0.16)), 0.05);
	vec3 u = hinge(p, hd + vec3(0, 0.0, 0.10), -open * 0.35), l = hinge(p, hd + vec3(0, -0.05, 0.04), open * 0.8 + 0.12);
	d = smin(d, egg(u, vec3(0, 0.0, 0.10), vec3(0.095, 0.060, 0.14)), 0.05);
	d = smin(d, egg(l, vec3(0, -0.02, 0.10), vec3(0.080, 0.028, 0.14)), 0.012);
	d = smin(d, bone(p, b + vec3(0, 0.0, -0.55), j[7], 0.10, 0.045), 0.08);
	d = smin(d, bone(p, j[7], j[2], 0.045, 0.012), 0.04);
	// long front limbs with the elbow high, short back ones
	for (int s = 0; s < 2; s++) {
		float g = s == 0 ? -1.0 : 1.0; vec3 sh = b + vec3(g * 0.22, 0.10, 0.34), ft = j[3 + s];
		vec3 el = mix(sh, ft, 0.45) + vec3(g * 0.24, 0.17, -0.16);
		d = smin(d, bone(p, sh, el, 0.092, 0.052), 0.06);
		d = smin(d, bone(p, el, ft, 0.050, 0.036), 0.03);
		for (int t = -1; t < 2; t++) d = smin(d, bone(p, ft, ft + vec3(float(t) * 0.075, 0.0, 0.13), 0.026, 0.012), 0.015);
		vec3 hp = b + vec3(g * 0.13, -0.02, -0.42), f2 = j[5 + s];
		d = smin(d, leg4(p, hp, f2, 0.12, 0.062), 0.05);
	}
	float rib = 0.012 * smoothstep(0.2, 0.9, sin(p.z * 46.0)) * smoothstep(0.22, 0.10, abs(p.z - b.z + 0.10)) * smoothstep(0.02, 0.12, abs(p.x - b.x));
	d -= 0.010 * fbm(p * 9.0) + rib;
	vec2 r = vec2(d * 0.92, SKIN);
	for (int i = 0; i < 9; i++) {          // spine knobs
		float t = float(i) / 8.0; vec3 c = mix(b + vec3(0, 0.36, 0.36), b + vec3(0, 0.16, -0.58), t);
		r = pick(r, vec2(bone(p, c + vec3(0, -0.04, 0), c + vec3(0, 0.09 * (1.0 - 0.5 * t), -0.07), 0.030, 0.006), HORN));
	}
	// ears: two wide dishes
	vec3 e = hs - vec3(0.10, 0.08, -0.03); e.xy = rot(-0.85 + 0.25 * show) * e.xy; e.xz = rot(-0.15) * e.xz; e.yz = rot(0.55) * e.yz;
	float ear = egg(e, vec3(0.0, 0.22, 0.0), vec3(0.165, 0.29, 0.040)); ear = max(ear, -egg(e, vec3(0.0, 0.22, 0.040), vec3(0.130, 0.245, 0.040)));
	r = pick(r, vec2((ear - 0.004 * abs(sin(e.y * 70.0))) * 0.7, DECO));
	r = pick(r, vec2(bone(hs, vec3(0.055, -0.03, 0.21) , vec3(0.062, -0.20, 0.23) + vec3(0, open * 0.06, open * 0.06), 0.020, 0.004), TOOTH));
	for (int i = 0; i < 4; i++) { float z = 0.05 + 0.04 * float(i); r = pick(r, vec2(bone(side(l, 0.0), vec3(0.062, 0.0, z), vec3(0.064, 0.065, z + 0.01), 0.012, 0.003), TOOTH)); }
	r = pick(r, vec2(claws(p, 0.05, 0.09), HORN));
	r = pick(r, vec2(egg(hs, vec3(0.035, 0.030, 0.235), vec3(0.022, 0.016, 0.02)), SOFT));
	return r;
}
#elif KIND == 6      // skyrake: all wing, a long beak and a crest behind the head. j[3] j[4] wing tips, j[5] j[6] wrists, j[8] neck
vec2 beast(vec3 p) {
	vec3 b = j[0], hd = j[1], n = j[8];
	float d = egg(p, b, vec3(0.115, 0.115, 0.27));
	d = smin(d, bone(p, b + vec3(0, 0.03, 0.18), n, 0.075, 0.052), 0.06);
	d = smin(d, bone(p, n, hd, 0.052, 0.050), 0.04);
	d = smin(d, egg(p, hd + vec3(0, 0.0, 0.03), vec3(0.058, 0.062, 0.11)), 0.03);
	d = smin(d, bone(p, b + vec3(0, 0.0, -0.2), j[2], 0.05, 0.012), 0.05);
	for (int s = 0; s < 2; s++) {
		float g = s == 0 ? -1.0 : 1.0; vec3 h = b + vec3(g * 0.06, -0.04, -0.20), f = j[9 + s];
		d = smin(d, smin(bone(p, h, mix(h, f, 0.5) + vec3(g * 0.03, 0, 0.05), 0.045, 0.026), bone(p, mix(h, f, 0.5) + vec3(g * 0.03, 0, 0.05), f, 0.026, 0.018), 0.02), 0.04);
		d = min(d, bone(p, f, f + vec3(0, -0.01, 0.08), 0.02, 0.01));
	}
	d -= 0.014 * fbm(vec3(p.xy * 18.0, p.z * 7.0));
	vec2 r = vec2(d, SKIN);
	for (int s = 0; s < 2; s++) {
		float g = s == 0 ? -1.0 : 1.0; vec3 tip = j[3 + s], wr = j[5 + s], sh = b + vec3(g * 0.09, 0.05, 0.15), hp = b + vec3(g * 0.08, 0.0, -0.24);
		float arm = smin(bone(p, sh, wr, 0.048, 0.028), bone(p, wr, tip, 0.026, 0.006), 0.02);
		r = pick(r, vec2(arm - 0.004 * noise(p * 30.0), SKIN));
		vec3 tr = mix(wr, hp, 0.45) + vec3(g * 0.10, -0.02, -0.10);
		float m = min(web(p, sh, wr, hp, 0.006), min(web(p, wr, tr, hp, 0.006), web(p, wr, tip, tr, 0.006)));
		m -= 0.004 * abs(sin(length((p - wr).xz) * 40.0));
		r = pick(r, vec2(m * 0.8, SOFT));
		for (int t = -1; t < 2; t++) r = pick(r, vec2(bone(p, wr, wr + vec3(g * float(t) * 0.02, -0.02, 0.07), 0.012, 0.004), HORN));
	}
	vec3 u = hinge(p, hd + vec3(0, 0.0, 0.09), -open * 0.25), l = hinge(p, hd + vec3(0, -0.02, 0.09), open * 0.55);
	r = pick(r, vec2(min(bone(u, vec3(0), vec3(0, -0.015, 0.44), 0.042, 0.006), bone(l, vec3(0, -0.012, 0), vec3(0, -0.03, 0.38), 0.030, 0.005)), HORN));
	vec3 c = p - hd - vec3(0, 0.085, -0.13); c.yz = rot(-0.5) * c.yz;
	r = pick(r, vec2(max(egg(c, vec3(0), vec3(0.016, 0.085, 0.24)), -egg(c, vec3(0, -0.10, -0.10), vec3(0.1, 0.09, 0.2))) * 0.8, DECO));
	r = pick(r, vec2(ball(side(p - hd, 0.0), vec3(0.050, 0.020, 0.055), 0.016), EYE));
	return r;
}
#elif KIND == 7      // nestrobber: a small feathered thief with a round crest and a beak
float plume(vec3 p, vec3 a, vec3 b, float w) { vec3 q = p - a, d = b - a; float h = clamp(dot(q, d) / dot(d, d), 0.0, 1.0); return (length(q - d * h) - w * sin(3.14 * clamp(h * 0.82 + 0.14, 0.0, 1.0))) * 0.8; }
vec2 beast(vec3 p) {
	vec3 b = j[0], n = j[1], hd = j[2], q = side(p, b.x);
	float d = egg(p, b, vec3(0.25, 0.29, 0.42));
	d = smin(d, bone(p, b + vec3(0, 0.10, 0.28), n, 0.17, 0.095), 0.12);
	d = smin(d, bone(p, n, hd, 0.095, 0.085), 0.05);
	d = smin(d, egg(p, hd + vec3(0, 0.01, 0.02), vec3(0.125, 0.135, 0.165)), 0.05);
	d = smin(d, bone(p, b + vec3(0, 0.05, -0.28), j[3], 0.16, 0.07), 0.12);
	d = smin(d, bone(p, j[3], j[4], 0.065, 0.03), 0.05);
	d -= 0.04 * fbm(vec3(p.x * 14.0, p.y * 14.0, p.z * 6.0 + p.y * 5.0)) + 0.010 * noise(vec3(p.x * 60.0, p.y * 60.0, p.z * 16.0));
	vec2 r = vec2(d * 0.85, SKIN);
	float lg = legs2(p, vec3(0.13, -0.05, -0.05), 0.145, 0.034);
	r = vec2(smin(r.x, lg, 0.04), lg < r.x + 0.01 && p.y < b.y - 0.28 ? HORN : SKIN);
	vec3 u = hinge(p, hd + vec3(0, 0.0, 0.14), -open * 0.2), l = hinge(p, hd + vec3(0, -0.05, 0.10), open * 0.6);
	float bk = smin(egg(u, vec3(0, -0.005, 0.05), vec3(0.070, 0.085, 0.13)), egg(u, vec3(0, -0.055, 0.15), vec3(0.028, 0.06, 0.035)), 0.05);
	r = pick(r, vec2(min(bk, egg(l, vec3(0, -0.02, 0.06), vec3(0.055, 0.035, 0.10))), HORN));
	vec3 c = p - hd - vec3(0, 0.15, 0.03);          // crest: half a disc
	r = pick(r, vec2(egg(c, vec3(0), vec3(0.028, 0.15, 0.17)) * 0.9 - 0.004 * abs(sin(atan(c.y, c.z) * 14.0)), DECO));
	for (int i = -2; i < 3; i++) {
		float t = float(i); vec3 e = j[4] + vec3(t * 0.16, 0.05 - 0.03 * abs(t) + 0.08 * show, -0.26 + 0.05 * abs(t));
		r = pick(r, vec2(plume(p, mix(j[3], j[4], 0.4), e, 0.065), i % 2 == 0 ? DECO : SOFT));
	}
	for (int i = 0; i < 5; i++) {
		float t = float(i) / 4.0; vec3 a = vec3(0.20, b.y + 0.05, b.z + 0.24 - 0.06 * t);
		vec3 e = mix(vec3(0.33 - 0.03 * t, b.y - 0.16 + 0.05 * t, b.z - 0.08 - 0.20 * t), vec3(0.72 - 0.14 * t, b.y + 0.20 - 0.14 * t, b.z + 0.22 - 0.36 * t), show);
		r = pick(r, vec2(plume(q, a, e, 0.062), i > 2 ? DECO : SOFT));
	}
	r = pick(r, vec2(ball(side(p - hd, 0.0), vec3(0.108, 0.045, 0.075), 0.034), EYE));
	return r;
}
#elif KIND == 8      // mirehorn: a wall of a head: frill, two long brow horns, a short one on the nose; moss on its back
vec2 beast(vec3 p) {
	vec3 b = j[0], hd = j[1];
	float d = egg(p, b, vec3(0.42, 0.40, 0.70));
	d = smin(d, egg(p, b + vec3(0, 0.05, 0.40), vec3(0.37, 0.36, 0.38)), 0.12);
	d = smin(d, egg(p, b + vec3(0, 0.02, -0.42), vec3(0.36, 0.36, 0.36)), 0.12);
	d = smin(d, bone(p, b + vec3(0, 0.05, 0.55), hd + vec3(0, 0, -0.05), 0.26, 0.17), 0.10);
	vec3 h = hinge(p, hd, 0.42), hs = side(h, 0.0);
	d = smin(d, egg(h, vec3(0, 0.0, 0.10), vec3(0.185, 0.175, 0.26)), 0.05);
	d = smin(d, egg(h, vec3(0, -0.05, 0.32), vec3(0.12, 0.12, 0.15)), 0.06);
	d = smin(d, bone(p, b + vec3(0, 0.0, -0.62), j[7], 0.22, 0.10), 0.14);
	d = smin(d, bone(p, j[7], j[2], 0.10, 0.03), 0.06);
	d = smin(d, legs(p, vec3(0.28, -0.10, 0.42), vec3(0.28, -0.08, -0.46), 0.118, 0.128), 0.06);
	vec3 c = fract(p * 13.0) - 0.5;
	d -= 0.014 * fbm(p * 7.0) + 0.006 * smoothstep(0.5, 0.15, length(c)) + 0.004 * noise(p * 46.0);
	vec2 r = vec2(d, SKIN);
	r = pick(r, vec2(egg(h, vec3(0, -0.09, 0.45), vec3(0.055, 0.10, 0.08)), HORN));          // beak
	vec3 f = h - vec3(0, 0.12, -0.10); f.yz = rot(1.05 - 0.40 * show) * f.yz;          // frill
	float a = atan(f.x, f.y), edge = 0.50 + 0.028 * cos(a * 11.0);
	float fr = max(length(vec2(f.x, f.y - 0.05)) - edge, abs(f.z + 0.10 * dot(f.xy, f.xy) * 3.0) - 0.030);
	fr = max(fr, -f.y - 0.14);
	r = pick(r, vec2(fr * 0.62 - 0.004 * noise(p * 30.0), DECO));
	for (int i = 0; i < 5; i++) { float g = 0.05 + float(i) * 0.40; vec3 o = vec3(sin(g) * 0.50, cos(g) * 0.50 + 0.05, -0.07); r = pick(r, vec2(bone(side(f, 0.0), o, o * vec3(1.18, 1.18, 1.6), 0.042, 0.012) * 0.95, HORN)); }
	vec3 ba = vec3(0.115, 0.15, 0.10);
	r = pick(r, vec2(min(bone(hs, ba, ba + vec3(0.10, 0.20, 0.20), 0.070, 0.050), bone(hs, ba + vec3(0.10, 0.20, 0.20), ba + vec3(0.07, 0.40, 0.46), 0.050, 0.006)), HORN));
	r = pick(r, vec2(bone(h, vec3(0, 0.05, 0.33), vec3(0, 0.23, 0.42), 0.055, 0.008), HORN));
	r = pick(r, vec2(ball(hs, vec3(0.160, 0.055, 0.17), 0.026), EYE));
	float moss = egg(p, b + vec3(0, 0.07, -0.05), vec3(0.385, 0.375, 0.68)) - 0.12 * (fbm(p * 6.0 + 4.0) - 0.42);
	r = pick(r, vec2((moss - 0.02 * noise(p * 40.0)) * 0.7, SOFT));
	return r;
}
#elif KIND == 9      // bellower: a long hollow crest sweeping back, a bright throat bag that swells
vec2 beast(vec3 p) {
	vec3 b = j[0], hd = j[1], n = j[8];
	float d = egg(p, b, vec3(0.30, 0.35, 0.56));
	d = smin(d, egg(p, b + vec3(0, 0.03, -0.28), vec3(0.29, 0.34, 0.34)), 0.12);
	d = smin(d, bone(p, b + vec3(0, 0.05, 0.42), n, 0.21, 0.13), 0.14);
	d = smin(d, bone(p, n, hd + vec3(0, 0, -0.04), 0.13, 0.095), 0.06);
	vec3 h = p - hd, hs = side(h, 0.0);
	d = smin(d, egg(h, vec3(0, 0.0, 0.05), vec3(0.12, 0.12, 0.19)), 0.05);
	d = smin(d, egg(h, vec3(0, -0.04, 0.25), vec3(0.115, 0.050, 0.12)), 0.05);          // wide bill
	d = smin(d, bone(p, b + vec3(0, 0.04, -0.48), j[7], 0.22, 0.11), 0.14);
	d = smin(d, bone(p, j[7], j[2], 0.11, 0.025), 0.06);
	d = smin(d, min(leg4(p, b + vec3(-0.20, -0.12, 0.38), j[3], -0.04, 0.060), leg4(p, b + vec3(0.20, -0.12, 0.38), j[4], -0.04, 0.060)), 0.06);
	d = smin(d, min(leg4(p, b + vec3(-0.21, -0.04, -0.30), j[5], 0.12, 0.112), leg4(p, b + vec3(0.21, -0.04, -0.30), j[6], 0.12, 0.112)), 0.08);
	d -= 0.010 * fbm(p * 8.0) + 0.004 * noise(p * 52.0);
	vec2 r = vec2(d, SKIN);
	vec3 a = hd + vec3(0, 0.07, 0.10), m = hd + vec3(0, 0.33, -0.18), e = hd + vec3(0, 0.44, -0.66);          // crest
	r = pick(r, vec2(smin(bone(p, a, m, 0.072, 0.074), bone(p, m, e, 0.074, 0.046), 0.05) - 0.004 * noise(p * 26.0), DECO));
	vec3 w = p - mix(m, n, 0.40); r = pick(r, vec2(web(p, a + vec3(0, 0, -0.1), e + vec3(0, -0.02, 0.05), n + vec3(0, 0.10, -0.02), 0.010) * 0.8, SOFT));
	r = pick(r, vec2(egg(p, mix(hd, n, 0.45) + vec3(0, -0.10 - 0.05 * show, 0.03), vec3(0.075, 0.075, 0.12) * (1.0 + 1.0 * show)), SOFT));
	for (int i = 0; i < 14; i++) {          // low frill along the back
		float t = float(i) / 13.0; vec3 c = t < 0.25 ? mix(n + vec3(0, 0.11, -0.03), b + vec3(0, 0.27, 0.36), t / 0.25) : mix(b + vec3(0, 0.33, 0.30), b + vec3(0, 0.26, -0.72), (t - 0.25) / 0.75) + vec3(0, 0.05 * sin((t - 0.25) / 0.75 * 3.14), 0);
		r = pick(r, vec2(egg(p, c, vec3(0.018, 0.055, 0.045)) * 0.85, DECO));
	}
	r = pick(r, vec2(ball(hs, vec3(0.100, 0.035, 0.08), 0.026), EYE));
	return r;
}
#elif KIND == 10      // rotback: a hunched scavenger; matted bristles, a bare red neck, heavy jaws, sores
vec2 beast(vec3 p) {
	vec3 b = j[0], hd = j[1], n = j[8];
	float d = egg(p, b + vec3(0, 0.13, 0.22), vec3(0.29, 0.33, 0.36));          // hump
	d = smin(d, egg(p, b + vec3(0, -0.03, -0.25), vec3(0.23, 0.25, 0.40)), 0.16);
	d = smin(d, bone(p, b + vec3(0, -0.02, -0.52), j[7], 0.13, 0.055), 0.10);
	d = smin(d, bone(p, j[7], j[2], 0.055, 0.015), 0.04);
	d = smin(d, legs(p, vec3(0.20, 0.0, 0.32), vec3(0.18, -0.06, -0.42), 0.078, 0.080), 0.06);
	d -= 0.014 * fbm(p * 8.0);
	vec2 r = vec2(d, SKIN);
	float k = bone(p, b + vec3(0, 0.14, 0.45), n, 0.16, 0.105);          // bare neck and head
	k = smin(k, bone(p, n, hd, 0.105, 0.10), 0.05);
	vec3 h = p - hd, hs = side(h, 0.0);
	k = smin(k, egg(h, vec3(0, 0.01, 0.02), vec3(0.165, 0.145, 0.18)), 0.05);
	vec3 u = hinge(p, hd + vec3(0, 0.0, 0.12), -open * 0.3), l = hinge(p, hd + vec3(0, -0.05, 0.05), open * 0.7 + 0.05);
	k = smin(k, egg(u, vec3(0, 0.0, 0.11), vec3(0.105, 0.085, 0.17)), 0.05);
	k = smin(k, egg(l, vec3(0, -0.02, 0.13), vec3(0.085, 0.040, 0.18)), 0.012);
	k -= 0.010 * abs(sin((p.z - p.y) * 38.0)) * smoothstep(hd.z, b.z + 0.4, p.z) + 0.010 * fbm(p * 14.0);
	r = pick(r, vec2(k * 0.9, SOFT));
	for (int i = 0; i < 20; i++) {          // bristles standing on hump and back
		float t = float(i) / 19.0, s = (float(i % 3) - 1.0) * 0.11, z = 0.46 - t * 1.02;
		vec3 c = b + vec3(s, 0.40 - 0.23 * smoothstep(0.1, -0.35, z) - 0.10 * smoothstep(0.25, 0.5, z) - abs(s) * 0.45, z);
		r = pick(r, vec2(bone(p, c - vec3(0, 0.05, 0), c + vec3(s * 0.7, 0.13 + 0.10 * show, -0.13), 0.036, 0.004), DECO));
	}
	for (int i = 0; i < 5; i++) { float z = 0.07 + 0.05 * float(i);
		r = pick(r, vec2(bone(side(u, 0.0), vec3(0.070 - 0.004 * float(i), -0.05, z), vec3(0.072, -0.112 - 0.02 * float(i % 2), z + 0.012), 0.017, 0.003), TOOTH));
		r = pick(r, vec2(bone(side(l, 0.0), vec3(0.066, 0.0, z + 0.03), vec3(0.068, 0.05, z + 0.035), 0.014, 0.003), TOOTH)); }
	r = pick(r, vec2(claws(p, 0.06, 0.08), HORN));
	r = pick(r, vec2(ball(hs, vec3(0.140, 0.055, 0.095), 0.026), EYE));
	return r;
}
#elif KIND == 11      // ashstrider: stilts, a long neck, black feathers with fire in the cracks
float plume(vec3 p, vec3 a, vec3 b, float w) { vec3 q = p - a, d = b - a; float h = clamp(dot(q, d) / dot(d, d), 0.0, 1.0); return (length(q - d * h) - w * sin(3.14 * clamp(h * 0.82 + 0.14, 0.0, 1.0))) * 0.8; }
vec2 beast(vec3 p) {
	vec3 b = j[0], n = j[1], hd = j[2], q = side(p, b.x);
	float d = egg(p, b, vec3(0.23, 0.24, 0.38));
	d -= 0.05 * fbm(vec3(p.x * 12.0, p.y * 12.0, p.z * 5.0 + p.y * 4.0)) + 0.012 * noise(vec3(p.x * 50.0, p.y * 50.0, p.z * 13.0));
	vec2 r = vec2(d * 0.85, SKIN);
	float s = smin(bone(p, b + vec3(0, 0.05, 0.28), n, 0.11, 0.055), bone(p, n, hd, 0.052, 0.045), 0.05);
	s = smin(s, egg(p, hd + vec3(0, 0.0, 0.03), vec3(0.066, 0.070, 0.11)), 0.03);
	s = smin(s, legs2(p, vec3(0.12, -0.06, 0.0), 0.105, 0.030), 0.03);
	r = pick(vec2(smin(r.x, s, 0.05), r.y), vec2(s + 0.002 * sin(p.y * 90.0), SOFT));
	vec3 u = hinge(p, hd + vec3(0, 0.0, 0.10), -open * 0.2), l = hinge(p, hd + vec3(0, -0.02, 0.10), open * 0.6);
	r = pick(r, vec2(min(egg(u, vec3(0, -0.01, 0.08), vec3(0.042, 0.032, 0.13)), egg(l, vec3(0, -0.02, 0.07), vec3(0.036, 0.018, 0.11))), HORN));
	for (int i = 0; i < 4; i++) { float t = float(i) / 3.0; vec3 a = hd + vec3(0, 0.05, 0.04 - 0.08 * t); r = pick(r, vec2(plume(p, a, a + vec3(0, 0.17 - 0.05 * t + 0.08 * show, -0.12 - 0.07 * t), 0.020), DECO)); }
	for (int i = -3; i < 4; i++) {
		float t = float(i); vec3 e = b + vec3(t * 0.12, 0.10 - 0.03 * abs(t) + 0.20 * show, -0.95 + 0.07 * abs(t));
		r = pick(r, vec2(plume(p, b + vec3(t * 0.03, 0.06, -0.28), e, 0.072), i % 2 == 0 ? DECO : SKIN));
	}
	for (int i = 0; i < 6; i++) {
		float t = float(i) / 5.0; vec3 a = vec3(0.18, b.y + 0.08, b.z + 0.22 - 0.06 * t);
		vec3 e = mix(vec3(0.30 - 0.02 * t, b.y - 0.13 + 0.07 * t, b.z - 0.12 - 0.26 * t), vec3(0.86 - 0.16 * t, b.y + 0.24 - 0.10 * t, b.z + 0.20 - 0.38 * t), show);
		r = pick(r, vec2(plume(q, a, e, 0.062), i % 2 == 1 ? DECO : SKIN));
	}
	r = pick(r, vec2(ball(side(p - hd, 0.0), vec3(0.056, 0.022, 0.050), 0.019), EYE));
	return r;
}
#elif KIND == 13      // a nest with `show` eggs; 10: only an egg; 11: a tied bundle
vec2 beast(vec3 p) {
	vec2 r = vec2(1e3, 0.0);
	if (show > 10.5) {
		float d = egg(p, vec3(0, 0.24, 0), vec3(0.42, 0.27, 0.34)) - 0.05 * fbm(p * 7.0);
		d = smin(d, egg(p, vec3(0.05, 0.50, 0.02), vec3(0.12, 0.11, 0.12)), 0.05);
		r = pick(r, vec2(d, SOFT));
		return pick(r, vec2(length(vec2(length(p.xz - vec2(0.05, 0.02)) - 0.10, p.y - 0.44)) - 0.028, DECO));
	}
	if (show < 9.5) {
		for (int i = 0; i < 26; i++) {
			float a = float(i) * 2.399, k = fract(sin(float(i) * 7.3) * 91.0), l = 0.34 + 0.12 * k; vec3 c = vec3(cos(a), 0, sin(a)) * (0.60 + 0.07 * k) + vec3(0, 0.05 + 0.17 * fract(k * 7.0), 0), t = normalize(vec3(-sin(a) + 0.5 * (k - 0.5), 0.25 * (fract(k * 13.0) - 0.5), cos(a)));
			r = pick(r, vec2(bone(p, c - t * l, c + t * l, 0.036, 0.022) - 0.008 * noise(p * 30.0), DECO));
		}
		r = pick(r, vec2(egg(p, vec3(0, 0.0, 0), vec3(0.62, 0.10, 0.62)) - 0.03 * fbm(p * 14.0), SOFT));
	}
	for (int i = 0; i < 3; i++) {
		if (show < 9.5 && float(i) + 0.5 > show || show > 9.5 && i > 0) break;
		float a = float(i) * 2.1 + 0.5; vec3 c = show > 9.5 ? vec3(0, 0.24, 0) : vec3(cos(a) * 0.22, 0.22, sin(a) * 0.20), q = p - c; q.xy = rot(0.9 + a) * q.xy; float w = 0.20 - 0.10 * q.y;
		r = pick(r, vec2(egg(q, vec3(0), vec3(w, 0.265, w)) * 0.8, HORN));
	}
	return r;
}
#else      // old king: nearly all head and chest, a crown of horns, ridges, old scars
vec2 beast(vec3 p) {
	vec3 b = j[0], n = j[1], hd = j[2];
	float d = egg(p, b, vec3(0.265, 0.31, 0.46));
	d = smin(d, egg(p, b + vec3(0, 0.02, 0.28), vec3(0.25, 0.27, 0.28)), 0.12);
	d = smin(d, bone(p, b + vec3(0, 0.10, 0.38), n, 0.22, 0.165), 0.12);
	d = smin(d, bone(p, n, hd + vec3(0, 0.02, -0.04), 0.165, 0.15), 0.08);
	vec3 h = p - hd, hs = side(h, 0.0);
	d = smin(d, egg(h, vec3(0, 0.02, 0.02), vec3(0.185, 0.17, 0.20)), 0.06);
	vec3 u = hinge(p, hd + vec3(0, 0.0, 0.10), -open * 0.25), l = hinge(p, hd + vec3(0, -0.09, 0.0), open * 0.62 + 0.03);
	float up = smin(egg(u, vec3(0, 0.02, 0.19), vec3(0.125, 0.115, 0.28)), egg(u, vec3(0, 0.0, 0.38), vec3(0.108, 0.092, 0.12)), 0.05);
	d = smin(d, up, 0.05);
	d = smin(d, smin(egg(l, vec3(0, -0.03, 0.22), vec3(0.112, 0.055, 0.30)), egg(l, vec3(0, -0.02, 0.02), vec3(0.145, 0.09, 0.12)), 0.05), 0.014);
	d = smin(d, bone(p, b + vec3(0, 0.04, -0.32), j[3], 0.22, 0.12), 0.14);
	d = smin(d, bone(p, j[3], j[4], 0.12, 0.022), 0.06);
	d = smin(d, legs2(p, vec3(0.17, -0.02, -0.10), 0.20, 0.056), 0.07);
	for (int s = 0; s < 2; s++) { float g = s == 0 ? -1.0 : 1.0; vec3 sh = b + vec3(g * 0.20, -0.12, 0.42), el = sh + vec3(g * 0.04, -0.12, -0.03);
		d = smin(d, bone(p, sh, el, 0.050, 0.034), 0.05); d = smin(d, bone(p, el, el + vec3(-g * 0.02, -0.02, 0.12), 0.030, 0.016), 0.02); }
	vec3 c = fract(p * vec3(19.0, 19.0, 17.0)) - 0.5;
	d -= 0.014 * fbm(p * 8.0) + 0.005 * smoothstep(0.5, 0.15, length(c)) + 0.004 * noise(p * 60.0);
	vec2 r = vec2(d, SKIN);
	for (int i = 0; i < 18; i++) {          // ridge from the neck to the tail
		float t = float(i) / 17.0; vec3 o = t < 0.22 ? mix(n + vec3(0, 0.16, -0.02), b + vec3(0, 0.30, 0.30), t / 0.22) : t < 0.6 ? mix(b + vec3(0, 0.31, 0.25), b + vec3(0, 0.27, -0.32), (t - 0.22) / 0.38) : mix(b + vec3(0, 0.27, -0.32), mix(j[3], j[4], 0.4) + vec3(0, 0.08, 0), (t - 0.6) / 0.4);
		vec3 k = p - o; k.x = abs(k.x) - (i % 2 == 0 ? 0.0 : 0.055);
		r = pick(r, vec2(bone(k, vec3(0, -0.03, 0), vec3(0, 0.085 * (1.15 - t * 0.6), -0.06), 0.040, 0.007), DECO));
	}
	for (int i = 0; i < 4; i++) {          // crown
		float t = float(i) / 3.0; vec3 o = vec3(0.075 + 0.055 * t, 0.13 - 0.03 * t, 0.13 - 0.18 * t);
		r = pick(r, vec2(bone(hs, o, o + vec3(0.03 + 0.05 * t, 0.10 + 0.06 * sin(t * 3.14), -0.04 - 0.09 * t), 0.042, 0.006), HORN));
	}
	r = pick(r, vec2(bone(u, vec3(0, 0.10, 0.28), vec3(0, 0.18, 0.31), 0.035, 0.008), HORN));
	for (int i = 0; i < 8; i++) { float z = 0.10 + 0.042 * float(i), w = 0.106 - 0.0025 * float(i) * step(4.0, float(i));
		r = pick(r, vec2(bone(side(u, 0.0), vec3(w, -0.055, z), vec3(w + 0.004, -0.13 - 0.03 * float(i % 3 == 1), z + 0.008), 0.018, 0.003), TOOTH));
		r = pick(r, vec2(bone(side(l, 0.0), vec3(w - 0.012, 0.0, z + 0.02), vec3(w - 0.010, 0.055, z + 0.024), 0.014, 0.003), TOOTH)); }
	r = pick(r, vec2(ball(hs, vec3(0.160, 0.085, 0.105), 0.025), EYE));
	return r;
}
#endif

vec3 local(vec3 p) {
	p.xz = rot(-yaw) * p.xz;
	if (lie > 0.0) { p.y -= lie; p.xy = rot(-1.45) * p.xy; p.y += mid; }
	return p;
}
vec2 map(vec3 p) { return beast(local(p)); }

float feather(vec3 q) { return noise(vec3(q.x * 45.0, q.y * 45.0, q.z * 13.0 + q.y * 9.0)); }
vec3 paint(float m, vec3 q, vec3 n, out float gloss) {
	gloss = 0.10; float f = fbm(q * 9.0);
	vec3 hd = KIND == 4 || KIND == 7 || KIND > 10 ? j[2] : j[1], tl = KIND == 4 || KIND == 7 || KIND > 10 ? j[4] : j[2];
	float y = q.y - (q.z > j[0].z ? mix(j[0].y, hd.y, smoothstep(j[0].z + 0.25, hd.z, q.z)) : mix(j[0].y, tl.y, smoothstep(j[0].z - 0.4, tl.z, q.z)));      // above or below the middle line
	if (m == EYE) { gloss = 1.0;
		return KIND == 4 ? vec3(0.03, 0.35, 0.65) : KIND == 7 ? vec3(0.85, 0.55, 0.05) : KIND == 10 ? vec3(0.75, 0.70, 0.45) : KIND == 12 ? vec3(0.85, 0.28, 0.02) : KIND == 3 ? vec3(0.75, 0.62, 0.05) : KIND == 11 ? vec3(0.95, 0.35, 0.02) : vec3(0.02); }
	if (m == TOOTH) { gloss = 0.7; return vec3(0.68, 0.62, 0.47); }
#if KIND == 1
	if (m == HORN) { gloss = 0.4; return mix(vec3(0.50, 0.42, 0.29), vec3(0.24, 0.19, 0.13), noise(q * vec3(40, 40, 40)) * 0.8); }
	if (m == DECO) { gloss = 0.22; vec3 e = (q - j[0]) / vec3(0.58, 0.385, 0.87); float u = atan(e.x, max(e.y, 0.001) + 0.25); vec2 g = vec2(u * 3.6, e.z * 5.2); g.x += mod(floor(g.y + 0.5), 2.0) * 0.5; float k = max(abs(fract(g.x) - 0.5), abs(fract(g.y + 0.5) - 0.5));
		vec3 c = mix(vec3(0.46, 0.21, 0.10), vec3(0.16, 0.10, 0.075), smoothstep(0.18, 0.44, k)); return mix(c, vec3(0.50, 0.38, 0.22), smoothstep(0.16, 0.0, k) * 0.7) * (0.7 + 0.6 * f); }
	return mix(vec3(0.42, 0.35, 0.25), vec3(0.23, 0.19, 0.14), smoothstep(-0.2, 0.2, y)) * (0.7 + 0.65 * f);
#elif KIND == 2
	if (m == DECO) return mix(vec3(0.30, 0.12, 0.09), vec3(0.50, 0.26, 0.10), f);
	float top = smoothstep(-0.16, 0.12, y + 0.06 * f);
	vec3 c = mix(vec3(0.44, 0.42, 0.34), vec3(0.115, 0.165, 0.185), top);
	float band = smoothstep(0.50, 0.85, sin(q.z * 19.0 + q.y * 5.0 + 3.0 * noise(q * 4.0)) * 0.5 + 0.5);
	c = mix(c, vec3(0.36, 0.37, 0.27), band * top * 0.65); gloss = 0.12;
	return c * (0.68 + 0.7 * fbm(q * 15.0));
#elif KIND == 3
	gloss = 0.55;
	if (m == DECO) { float s = 0.5 + 0.5 * sin(q.z * 17.0 + 1.57); return mix(vec3(0.55, 0.20, 0.06), vec3(0.055, 0.13, 0.13), clamp(s * 0.7 + smoothstep(0.30, 0.0, y) * 0.6, 0.0, 1.0)) * (0.7 + 0.6 * f); }
	vec3 c = mix(vec3(0.45, 0.43, 0.29), vec3(0.055, 0.115, 0.10), smoothstep(-0.09, 0.05, y + 0.05 * f));
	c = mix(c, vec3(0.16, 0.23, 0.12), smoothstep(0.45, 0.62, fbm(q * 6.0 + 2.0)) * smoothstep(-0.05, 0.05, y));
	return c * (0.65 + 0.7 * f);
#elif KIND == 4
	if (m == HORN) return vec3(0.12, 0.115, 0.13) * (0.7 + 0.6 * f);
	if (m == SOFT) { gloss = 0.5; return mix(vec3(0.17, 0.165, 0.19), vec3(0.09), f); }
	if (m == DECO) { float t = noise(q * vec3(50, 50, 12)); return mix(vec3(0.03, 0.10, 0.24), vec3(0.09, 0.32, 0.50), t); }
	vec3 c = mix(vec3(0.82, 0.83, 0.84), vec3(0.42, 0.47, 0.55), smoothstep(0.35, 0.75, feather(q)) * 0.75);
	c = mix(c, vec3(0.27, 0.31, 0.39), smoothstep(0.55, 0.72, fbm(q * vec3(8, 8, 5) + 3.0)) * smoothstep(0.0, 0.2, y) * 0.8);
	return c;
#elif KIND == 5
	gloss = 0.42;
	if (m == HORN) return vec3(0.42, 0.37, 0.33) * (0.6 + 0.6 * f);
	if (m == DECO) return mix(vec3(0.56, 0.25, 0.24), vec3(0.34, 0.20, 0.24), noise(q * vec3(30, 60, 30)));
	if (m == SOFT) return vec3(0.10, 0.04, 0.05);
	vec3 c = mix(vec3(0.60, 0.48, 0.46), vec3(0.40, 0.35, 0.40), smoothstep(-0.1, 0.35, y + 0.15 * f));
	c = mix(c, vec3(0.46, 0.20, 0.24), smoothstep(0.55, 0.50, abs(fbm(q * 5.0 + 1.0) - 0.0) + 0.0) * 0.0 + smoothstep(0.035, 0.0, abs(fbm(q * 6.0) - 0.47)) * 0.55);      // veins
	float spot = smoothstep(0.16, 0.05, length(fract(q * 7.0) - 0.5)) * step(0.62, hash(floor(q * 7.0))) * smoothstep(0.05, 0.2, y);
	return mix(c * (0.75 + 0.5 * f), vec3(0.16, 0.75, 0.66), spot);
#elif KIND == 6
	if (m == HORN) { gloss = 0.45; return mix(vec3(0.62, 0.40, 0.12), vec3(0.16, 0.10, 0.07), smoothstep(0.22, 0.40, q.z - j[1].z)); }
	if (m == DECO) return mix(vec3(0.62, 0.13, 0.05), vec3(0.75, 0.42, 0.08), f);
	if (m == SOFT) { float o = abs(q.x - j[0].x); vec3 c = mix(vec3(0.36, 0.20, 0.13), vec3(0.12, 0.075, 0.07), smoothstep(0.35, 1.35, o)); float s = smoothstep(0.10, 0.0, abs(fract(o * 2.6 + 0.25 * q.z + 0.1 * f) - 0.5) - 0.12); return mix(c, vec3(0.60, 0.48, 0.32), s * 0.75) * (0.75 + 0.5 * noise(q * vec3(20, 20, 60))); }
	return mix(vec3(0.52, 0.44, 0.34), vec3(0.17, 0.10, 0.085), smoothstep(-0.06, 0.06, y + 0.04 * f)) * (0.7 + 0.6 * feather(q));
#elif KIND == 7
	if (m == HORN) { gloss = 0.4; return mix(vec3(0.62, 0.45, 0.16), vec3(0.34, 0.25, 0.14), f); }
	if (m == DECO) return mix(vec3(0.72, 0.20, 0.04), vec3(0.80, 0.45, 0.07), noise(q * vec3(40, 40, 14)));
	if (m == SOFT) return mix(vec3(0.03, 0.14, 0.17), vec3(0.05, 0.28, 0.30), feather(q));
	vec3 c = mix(vec3(0.62, 0.52, 0.34), vec3(0.06, 0.26, 0.27), smoothstep(-0.12, 0.10, y + 0.08 * f));
	c = mix(c, vec3(0.13, 0.09, 0.07), smoothstep(0.03, 0.0, abs(q.y - j[2].y - 0.03) - 0.035) * step(j[2].z - 0.10, q.z) * 0.85);      // robber's mask
	return c * (0.55 + 0.85 * feather(q));
#elif KIND == 8
	if (m == HORN) { gloss = 0.45; return mix(vec3(0.60, 0.52, 0.36), vec3(0.20, 0.155, 0.10), noise(q * 30.0) * 0.7); }
	if (m == SOFT) return mix(vec3(0.07, 0.11, 0.025), vec3(0.21, 0.24, 0.06), noise(q * 34.0));
	if (m == DECO) { vec3 h = q - j[1]; h.yz = rot(-0.42) * h.yz; h -= vec3(0, 0.12, -0.10); h.yz = rot(1.05 - 0.40 * show) * h.yz; vec2 o = vec2(abs(h.x) - 0.235, h.y - 0.24); float r = length(o);
		vec3 c = mix(vec3(0.24, 0.20, 0.12), vec3(0.40, 0.31, 0.18), f); c = mix(c, vec3(0.66, 0.25, 0.04), smoothstep(0.125, 0.10, r)); c = mix(c, vec3(0.05, 0.035, 0.03), smoothstep(0.065, 0.045, r)); c = mix(c, vec3(0.55, 0.20, 0.05), smoothstep(0.42, 0.49, length(h.xy - vec2(0, 0.05))) * 0.7); return c * (0.75 + 0.5 * f); }
	gloss = 0.3; vec3 c = mix(vec3(0.30, 0.25, 0.16), vec3(0.16, 0.135, 0.085), smoothstep(-0.2, 0.2, y)) * (0.65 + 0.75 * f);
	return mix(c, vec3(0.075, 0.052, 0.035), smoothstep(0.34, 0.20, q.y + 0.12 * f));      // mud on the legs
#elif KIND == 9
	if (m == DECO) return mix(vec3(0.60, 0.15, 0.05), vec3(0.72, 0.36, 0.08), noise(q * vec3(20, 20, 20))) * (0.8 + 0.4 * f);
	if (m == SOFT) { gloss = 0.3; return mix(vec3(0.72, 0.42, 0.07), vec3(0.62, 0.17, 0.06), noise(q * 9.0)); }
	float top = smoothstep(-0.18, 0.05, y + 0.07 * f);
	vec3 c = mix(vec3(0.50, 0.44, 0.27), vec3(0.085, 0.155, 0.065), top);
	float s = smoothstep(0.62, 0.80, sin(q.z * 15.0 + 2.0 * noise(q * 5.0) + y * 4.0) * 0.5 + 0.5) * smoothstep(-0.30, -0.02, y);
	return mix(c, vec3(0.46, 0.43, 0.22), s * 0.75) * (0.65 + 0.7 * fbm(q * 14.0));
#elif KIND == 10
	if (m == HORN) return vec3(0.16, 0.13, 0.10);
	if (m == DECO) return mix(vec3(0.045, 0.04, 0.038), vec3(0.17, 0.13, 0.09), noise(q * 30.0));
	if (m == SOFT) { gloss = 0.45; return mix(vec3(0.50, 0.17, 0.13), vec3(0.62, 0.36, 0.28), fbm(q * 12.0)) * (0.8 + 0.4 * f); }
	vec3 c = mix(vec3(0.25, 0.20, 0.155), vec3(0.09, 0.082, 0.078), smoothstep(-0.15, 0.15, y)) * (0.5 + 1.0 * noise(vec3(q.x * 40.0, q.y * 40.0, q.z * 14.0)));
	float sore = smoothstep(0.60, 0.65, fbm(q * 5.5 + 7.0)); gloss = 0.1 + 0.4 * sore;
	return mix(c, mix(vec3(0.48, 0.13, 0.09), vec3(0.52, 0.47, 0.20), smoothstep(0.66, 0.72, fbm(q * 5.5 + 7.0))), sore * 0.9);
#elif KIND == 13
	if (m == HORN) { gloss = 0.35; return mix(vec3(0.62, 0.58, 0.44), vec3(0.28, 0.22, 0.13), smoothstep(0.52, 0.62, noise(q * 19.0))); }
	if (m == DECO) return mix(vec3(0.15, 0.095, 0.05), vec3(0.36, 0.26, 0.15), noise(q * 24.0));
	return show > 10.5 ? mix(vec3(0.24, 0.14, 0.075), vec3(0.38, 0.25, 0.14), f) : mix(vec3(0.12, 0.10, 0.05), vec3(0.33, 0.30, 0.13), noise(q * 30.0));
#elif KIND == 11
	if (m == HORN) { gloss = 0.4; return vec3(0.12, 0.10, 0.10); }
	if (m == DECO) return mix(vec3(0.75, 0.16, 0.015), vec3(1.0, 0.48, 0.05), noise(q * vec3(30, 30, 10)));
	if (m == SOFT) { float c = smoothstep(0.045, 0.0, abs(fbm(q * 8.0) - 0.47)); return mix(vec3(0.085, 0.078, 0.08) * (0.6 + 0.7 * f), vec3(1.0, 0.30, 0.02), c); }
	return mix(vec3(0.030, 0.027, 0.032), vec3(0.13, 0.12, 0.125), smoothstep(0.35, 0.8, feather(q))) + vec3(0.9, 0.20, 0.01) * smoothstep(0.70, 0.85, feather(q * 1.1 + 4.0)) * 0.8;
#else
	if (m == HORN) { gloss = 0.4; return mix(vec3(0.46, 0.37, 0.25), vec3(0.17, 0.13, 0.10), noise(q * 34.0)); }
	if (m == DECO) return mix(vec3(0.08, 0.065, 0.06), vec3(0.24, 0.17, 0.12), f);
	gloss = 0.22; float top = smoothstep(-0.20, 0.10, y + 0.08 * f);
	vec3 c = mix(vec3(0.42, 0.31, 0.22), vec3(0.135, 0.085, 0.075), top);
	c = mix(c, vec3(0.34, 0.075, 0.045), smoothstep(0.55, 0.85, sin(q.z * 13.0 + 3.0 * noise(q * 4.0)) * 0.5 + 0.5) * top * 0.85);
	c = mix(c, vec3(0.44, 0.09, 0.055), smoothstep(0.10, 0.18, q.y - j[2].y) * step(j[2].z - 0.05, q.z) * 0.8);
	vec3 h = q - j[2]; float scar = 1.0;      // old claw marks over face and flank
	for (int i = 0; i < 3; i++) { scar = min(scar, abs(h.z - 0.16 - 0.04 * float(i) + 0.6 * (h.y - 0.05) + 0.01 * noise(h * 30.0)) + step(h.x, 0.0) + step(0.20, abs(h.y))); vec3 k = q - j[0]; scar = min(scar, abs(k.z + 0.02 - 0.09 * float(i) - 0.45 * k.y) + step(k.x, 0.08) + step(0.17, abs(k.y - 0.05))); }
	c = mix(c, vec3(0.62, 0.45, 0.38), smoothstep(0.013, 0.005, scar) * 0.8);
	return c * (0.62 + 0.75 * fbm(q * 15.0));
#endif
}
float shade(vec3 p, vec3 d, float far) { float r = 1.0, t = 0.03; for (int i = 0; i < 90; i++) { float h = map(p + d * t).x; r = min(r, 9.0 * h / t); t += clamp(h, 0.012, 0.25); if (r < 0.005 || t > far) break; } return clamp(r, 0.0, 1.0); }

void fragment() {
	vec3 V = normalize(vec3(0, -sin(ELEV), -cos(ELEV))), U = vec3(0, cos(ELEV), -sin(ELEV)), S = normalize(SUN);
	vec2 px = vec2(abs(dFdx(UV.x)), abs(dFdy(UV.y)));
	vec4 sum = vec4(0); float hits = 0.0;
	int AA = layer == 0 ? 3 : 2;
	for (int k = 0; k < AA * AA; k++) {
		vec2 o = (vec2(float(k % AA), float(k / AA)) + 0.5) / float(AA) - 0.5;
		vec2 uv = UV + o * px;
		vec2 s = vec2(uv.x - 0.5, foot - uv.y) * cell;
		vec3 ro = vec3(s.x, 0, 0) + U * s.y;
		if (layer == 2) {
			vec3 g = ro + V * (ro.y / sin(ELEV));
			sum.a += (1.0 - shade(g + vec3(0, 0.01, 0), S, 3.2));
			continue;
		}
		ro -= V * 4.0; float t = 0.0; vec2 h = vec2(1.0, 0.0); bool hit = false;
		for (int i = 0; i < 160; i++) { vec3 p = ro + V * t; h = map(p); if (h.x < 0.0012) { hit = true; break; } t += h.x * 0.8; if (t > 8.0) break; }
		vec3 p = ro + V * t;
		if (!hit || p.y < -0.03) continue;
		vec2 e = vec2(0.0022, 0.0);
		vec3 n = normalize(vec3(map(p + e.xyy).x - map(p - e.xyy).x, map(p + e.yxy).x - map(p - e.yxy).x, map(p + e.yyx).x - map(p - e.yyx).x));
		hits += 1.0;
		if (layer == 1) { sum.rgb += vec3(n.x, dot(n, U), 0.0) * 0.5 + 0.5; continue; }
		float gl; vec3 c = paint(h.y, local(p), n, gl);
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
	else if (layer == 1) COLOR = vec4(sum.rg / hits, 0.0, 1.0);
	else { vec3 c = sum.rgb / hits; c = c * (1.0 + c * 0.12) / (1.0 + c * 0.62); COLOR = vec4(pow(c, vec3(1.0 / 2.2)), hits / N); }
}
