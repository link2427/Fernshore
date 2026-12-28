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
uniform int only = 0;            // just the parts made of this material
uniform vec3 vol_from;           // layer 3: distances in a box, slice beside slice, for making 3D models
uniform float vol_step = 0.02;
uniform ivec3 vol_n = ivec3(1);
uniform int vol_cols = 1;
uniform sampler2D points : filter_nearest;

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
vec2 pick(vec2 a, vec2 b) {
	if (only > 0) { int ma = int(a.y + 0.5), mb = int(b.y + 0.5); if (ma != only) a.x = 1e3; if (mb != only) b.x = 1e3; }
	return a.x < b.x ? a : b;
}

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
	sk = max(sk * 0.85, max(q.y - 0.09, -q.y - 0.27 + 0.022 * sin(ang * 5.0 + 0.7) + 0.022 * sin(ang * 11.0)));
	t = smin(t, sk, 0.05) - 0.0035 * noise(p * 60.0);
	r = pick(r, vec2(t, 2.0));
	float round = atan(p.x - ch.x, p.z - ch.z);
	float fur = max(t - 0.017 - 0.020 * noise(p * vec3(48.0, 17.0, 48.0)), (ch.y - 0.015 + 0.028 * sin(round * 3.0 + 1.0) + 0.018 * sin(round * 8.0)) - p.y);
	r = pick(r, vec2(fur * 0.8, 7.0));
	for (int i = -3; i < 4; i++) {
		float u = float(i) / 3.0;
		vec3 c = ch + vec3(u * 0.085, 0.085 + 0.055 * u * u, 0.150 + muscle * 0.02 + fat * 0.05 - 0.055 * u * u);
		r = pick(r, vec2(bone(p, c, c + vec3(0.0, -0.036, 0.010), 0.0095, 0.003), 8.0));
	}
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

// Skin made of small plates: x is the distance to the closest plate's middle, y how near the crack between two plates is
vec2 scales(vec3 p) {
	vec3 i = floor(p), f = fract(p); float a = 9.0, b = 9.0;
	for (int x = -1; x < 2; x++) for (int y = -1; y < 2; y++) for (int z = -1; z < 2; z++) {
		vec3 g = vec3(float(x), float(y), float(z)); vec3 h = i + g;
		vec3 o = g + 0.5 + 0.38 * (vec3(hash(h), hash(h + 17.3), hash(h + 31.7)) * 2.0 - 1.0) - f;
		float d = dot(o, o); if (d < a) { b = a; a = d; } else if (d < b) b = d;
	}
	return vec2(sqrt(a), sqrt(b) - sqrt(a));
}
float dome(float z, vec3 c, vec3 r) { float k = (z - c.z) / r.z; return k * k < 1.0 ? c.y + r.y * sqrt(1.0 - k * k) : -9.0; }

// Fernback, a heavy plant eater. j: 0 body 1 head 2 tail tip 3..6 feet (front left, front right, back left, back right) 7 tail middle
float stump(vec3 p, vec3 hip, vec3 knee, vec3 ft, float r) {
	vec3 ank = ft + vec3(0, 0.10, -0.015);
	float d = smin(bone(p, hip, knee, r * 1.85, r * 1.36), bone(p, knee, ank, r * 1.34, r * 1.12), 0.05);
	return smin(d, max(egg(p, ft + vec3(0, 0.02, 0.015), vec3(r * 1.08, 0.090, r * 1.20)), -p.y), 0.05);
}
vec2 fernback(vec3 p) {
	vec3 b = j[0], hd = j[1];
	vec3 rc = b + vec3(0, 0.02, -0.04), rr = vec3(0.325, 0.345, 0.52), hc = b + vec3(0, 0.13, -0.40), hr = vec3(0.285, 0.345, 0.36), sc = b + vec3(0, -0.05, 0.36), sr = vec3(0.25, 0.27, 0.30);
	float d = smin(egg(p, rc, rr), egg(p, hc, hr), 0.12);
	d = smin(d, egg(p, sc, sr), 0.12);
	vec3 nk = mix(b + vec3(0, 0.0, 0.55), hd, 0.55) + vec3(0, 0.035, 0);
	d = smin(d, bone(p, b + vec3(0, -0.02, 0.50), nk, 0.185, 0.115), 0.12);
	d = smin(d, bone(p, nk, hd + vec3(0, 0.01, -0.09), 0.112, 0.088), 0.06);
	// long narrow head: cheeks, brow, beak
	d = smin(d, egg(p, hd + vec3(0, 0.0, -0.02), vec3(0.088, 0.092, 0.135)), 0.04);
	d = smin(d, bone(p, hd + vec3(0, 0.0, 0.05), hd + vec3(0, -0.035, 0.20), 0.066, 0.042), 0.045);
	float ax = abs(p.x - hd.x);
	d = smin(d, bone(vec3(ax, p.yz), vec3(0.058, hd.y + 0.062, hd.z - 0.02), vec3(0.046, hd.y + 0.050, hd.z + 0.075), 0.020, 0.014), 0.02);
	d = -smin(-d, ball(vec3(ax, p.yz), vec3(0.092, hd.y + 0.026, hd.z + 0.032), 0.020), 0.02);
	d = -smin(-d, ball(vec3(ax, p.yz), vec3(0.036, hd.y + 0.004, hd.z + 0.205), 0.010), 0.012);
	// tail
	d = smin(d, bone(p, b + vec3(0, 0.10, -0.62), j[7], 0.205, 0.105), 0.13);
	d = smin(d, bone(p, j[7], j[2], 0.108, 0.026), 0.06);
	// legs with real knees; the back pair is longer and stronger
	float lg = min(stump(p, b + vec3(-0.21, -0.10, 0.40), mix(b + vec3(-0.25, -0.10, 0.40), j[3], 0.48) + vec3(-0.055, 0, -0.06), j[3], 0.076),
		stump(p, b + vec3(0.21, -0.10, 0.40), mix(b + vec3(0.25, -0.10, 0.40), j[4], 0.48) + vec3(0.055, 0, -0.06), j[4], 0.076));
	lg = min(lg, min(stump(p, b + vec3(-0.20, 0.04, -0.40), mix(b + vec3(-0.26, 0.0, -0.40), j[5], 0.50) + vec3(-0.02, 0, 0.10), j[5], 0.090),
		stump(p, b + vec3(0.20, 0.04, -0.40), mix(b + vec3(0.26, 0.0, -0.40), j[6], 0.50) + vec3(0.02, 0, 0.10), j[6], 0.090)));
	d = smin(d, lg, 0.075);
	if (d < 0.06) {      // folds where the skin hangs, plates of hide, and larger studs along the flanks
		float side = smoothstep(0.30, -0.10, p.y - b.y);
		d += 0.0075 * side * (noise(vec3(p.x * 9.0, p.y * 9.0, p.z * 26.0 + 3.0 * noise(p * 5.0))) - 0.5);
		d -= 0.010 * (fbm(p * 5.0) - 0.4);
		vec2 v = scales(p * 34.0); d += 0.0028 * smoothstep(0.26, 0.0, v.y);
		vec2 w = scales(p * 6.5 + 3.0); d -= 0.017 * smoothstep(0.30, 0.10, w.x) * smoothstep(-0.12, 0.10, p.y - b.y) * step(p.z, b.z + 0.45);
	}
	vec2 r = vec2(d, 20.0);
	for (int f = 3; f < 7; f++) for (int t = -1; t < 2; t++) {      // blunt nails
		vec3 c = j[f] + vec3(float(t) * 0.050, -0.012, (f < 5 ? 0.100 : 0.116) - abs(float(t)) * 0.024);
		r = pick(r, vec2(max(egg(p, c, vec3(0.026, 0.034, 0.030)), -p.y), 22.0));
	}
	for (int i = 0; i < 13; i++) {          // two staggered rows of plates, tallest over the hips
		float t = float(i) / 12.0, z = mix(0.60, -1.22, t) + b.z;
		float top = max(max(dome(z, rc, rr), dome(z, hc, hr)), dome(z, sc, sr));
		vec3 tl = mix(b + vec3(0, 0.10, -0.62), j[7], clamp((b.z - 0.62 - z) / max(b.z - 0.62 - j[7].z, 0.01), 0.0, 1.0));
		vec3 t2 = mix(j[7], j[2], clamp((j[7].z - z) / max(j[7].z - j[2].z, 0.01), 0.0, 1.0));
		float cx = b.x;
		if (z < b.z - 0.60) { cx = z < j[7].z ? t2.x : tl.x; top = max(top, z < j[7].z ? t2.y + 0.085 : tl.y + 0.15); }
		if (z > b.z + 0.45) top = max(top, nk.y + 0.12);
		float h = 0.055 + 0.135 * pow(sin(3.14 * clamp(t * 0.90 + 0.05, 0.0, 1.0)), 1.2);
		float sd = i % 2 == 0 ? 1.0 : -1.0;
		vec3 q = p - vec3(cx + sd * 0.055, top - 0.03, z);
		q.xy = rot(sd * 0.24) * q.xy; q.yz = rot(0.30) * q.yz;
		float u = clamp(q.y / (2.0 * h), 0.0, 1.0);
		float w = h * 0.86 * pow(max(u + 0.10, 0.0), 0.35) * pow(1.0 - u, 0.72);
		float pl = max(abs(q.z) - w, abs(q.x) - 0.021 * (1.0 - 0.75 * u) + 0.004 * smoothstep(0.35, 0.5, abs(fract(q.z * 26.0 + noise(q * 30.0) * 0.5) - 0.5)));
		pl = max(pl, max(-q.y - 0.03, q.y - 2.0 * h));
		r = pick(r, vec2(pl * 0.62 - 0.003, 21.0));
	}
	r = pick(r, vec2(ball(vec3(ax, p.yz), vec3(0.076, hd.y + 0.027, hd.z + 0.032), 0.019), 6.0));
	return r;
}
// Duskrunner, a lean hunter. j: 0 body 1 neck 2 head 3 tail middle 4 tail tip 5,6,7 left knee, ankle, foot 8,9,10 right 11 mouth open (x)
vec2 duskrunner(vec3 p) {
	vec3 b = j[0], n = j[1], hd = j[2];
	float d = egg(p, b + vec3(0, 0.0, 0.12), vec3(0.150, 0.205, 0.32));                       // ribs
	d = smin(d, egg(p, b + vec3(0, 0.045, -0.13), vec3(0.120, 0.150, 0.27)), 0.10);           // narrow waist
	d = smin(d, egg(p, b + vec3(0, 0.055, -0.22), vec3(0.128, 0.165, 0.20)), 0.08);           // hips
	vec3 mid = mix(b + vec3(0, 0.06, 0.36), n, 0.55) + vec3(0, -0.035, 0.035);                // an S-shaped neck
	d = smin(d, bone(p, b + vec3(0, 0.05, 0.30), mid, 0.135, 0.092), 0.10);
	d = smin(d, bone(p, mid, n, 0.092, 0.072), 0.05);
	d = smin(d, bone(p, n, hd + vec3(0, 0.0, -0.06), 0.072, 0.064), 0.05);
	float ax = abs(p.x - hd.x); vec3 m = vec3(ax, p.y - hd.y, p.z - hd.z);
	d = smin(d, egg(p, hd + vec3(0, 0.004, 0.0), vec3(0.070, 0.076, 0.115)), 0.035);          // back of the skull
	d = smin(d, egg(vec3(m), vec3(0.036, -0.030, 0.02), vec3(0.036, 0.046, 0.075)), 0.03);    // jaw muscle
	float up = bone(vec3(m.x * 1.12, m.y, m.z), vec3(0, 0.012, 0.07), vec3(0, -0.006, 0.315), 0.055, 0.030);
	up = smin(up, bone(m, vec3(0, 0.040, 0.10), vec3(0, 0.020, 0.29), 0.020, 0.014), 0.03);     // ridge along the snout
	vec3 q = p - (hd + vec3(0, -0.045, 0.02)); q.yz = rot(j[11].x) * q.yz;
	float jaw = bone(vec3(q.x * 1.1, q.y * 1.35, q.z), vec3(0, -0.012, 0.02), vec3(0, -0.012, 0.275), 0.036, 0.021);
	d = smin(d, up, 0.035); d = smin(d, jaw, 0.010);
	d = smin(d, bone(m, vec3(0.050, 0.060, 0.005), vec3(0.040, 0.050, 0.115), 0.017, 0.011), 0.016);   // brow
	d = -smin(-d, ball(m, vec3(0.076, 0.030, 0.062), 0.021), 0.016);                                     // eye socket
	d = -smin(-d, egg(m, vec3(0.052, 0.012, 0.165), vec3(0.012, 0.018, 0.040)), 0.018);                // hollow before the eye
	d = -smin(-d, ball(m, vec3(0.031, 0.012, 0.310), 0.008), 0.008);                                     // nostril
	d = smin(d, bone(p, b + vec3(0, 0.06, -0.34), j[3], 0.122, 0.060), 0.09);
	d = smin(d, bone(p, j[3], j[4], 0.060, 0.010), 0.04);
	vec2 cl = vec2(1e3, 34.0);
	for (int s = 0; s < 2; s++) {
		float sg = s == 0 ? -1.0 : 1.0; int k = 5 + s * 3;
		vec3 hip = b + vec3(sg * 0.095, 0.02, -0.15), kn = j[k], an = j[k + 1], ft = j[k + 2];
		float l = bone(p, hip, kn, 0.118, 0.055);                                               // thigh, with its muscle behind
		l = smin(l, bone(p, hip + vec3(sg * 0.02, -0.02, -0.03), mix(hip, kn, 0.70) + vec3(0, -0.01, -0.035), 0.105, 0.055), 0.05);
		l = smin(l, bone(p, kn, an, 0.050, 0.027), 0.035);
		l = smin(l, egg(p, mix(kn, an, 0.26) + vec3(0, 0.0, -0.028), vec3(0.047, 0.078, 0.052)), 0.05);        // calf
		l = smin(l, bone(p, an, ft, 0.029, 0.025), 0.022);
		l = smin(l, ball(p, an, 0.034), 0.02);
		for (int t = -1; t < 2; t++) {
			vec3 e = ft + vec3(float(t) * 0.052, -0.010, 0.125 - abs(float(t)) * 0.025), h = mix(ft, e, 0.55) + vec3(0, 0.014, 0);
			l = smin(l, smin(bone(p, ft, h, 0.024, 0.019), bone(p, h, e, 0.019, 0.014), 0.01), 0.014);
			cl = pick(cl, vec2(bone(p, e, e + vec3(float(t) * 0.010, -0.010, 0.046), 0.012, 0.003), 34.0));
		}
		vec3 si = ft + vec3(-sg * 0.040, 0.040, 0.040);                                          // raised claw
		l = smin(l, bone(p, ft + vec3(-sg * 0.02, 0.03, 0.0), si, 0.018, 0.014), 0.014);
		cl = pick(cl, vec2(min(bone(p, si, si + vec3(0, 0.030, 0.036), 0.014, 0.010), bone(p, si + vec3(0, 0.030, 0.036), si + vec3(0, 0.004, 0.072), 0.010, 0.003)), 34.0));
		d = smin(d, l, 0.055);
		vec3 sh = b + vec3(sg * 0.118, -0.075, 0.33), el = sh + vec3(sg * 0.050, -0.135, -0.075), wr = el + vec3(-sg * 0.012, -0.015, 0.155);
		float a = smin(bone(p, sh, el, 0.050, 0.030), bone(p, el, wr, 0.031, 0.020), 0.022);
		for (int t = -1; t < 2; t++) {
			vec3 e = wr + vec3(float(t) * 0.022, -0.045, 0.055);
			a = smin(a, bone(p, wr, e, 0.014, 0.010), 0.012);
			cl = pick(cl, vec2(bone(p, e, e + vec3(0, -0.034, 0.008), 0.009, 0.002), 34.0));
		}
		d = smin(d, a, 0.030);
	}
	if (d < 0.05) {
		d += 0.0050 * smoothstep(0.20, -0.05, p.y - b.y) * (noise(vec3(p.x * 14.0, p.y * 14.0, p.z * 34.0 + 3.0 * noise(p * 7.0))) - 0.5);
		d -= 0.0075 * (fbm(p * 8.0) - 0.4);
		d += 0.0018 * smoothstep(0.28, 0.0, scales(p * 46.0).y);
	}
	vec2 r = pick(vec2(d, 30.0), cl);
	float cr = 1e3;                         // a loose mane of thin quills
	for (int i = 0; i < 18; i++) {
		float t = float(i) / 17.0, sd = (float(i % 3) - 1.0);
		vec3 c = t < 0.25 ? mix(hd + vec3(0, 0.060, -0.05), n + vec3(0, 0.062, -0.015), t / 0.25) : t < 0.6 ? mix(n + vec3(0, 0.062, -0.015), b + vec3(0, 0.180, 0.22), (t - 0.25) / 0.35) : mix(b + vec3(0, 0.180, 0.22), b + vec3(0, 0.205, -0.20), (t - 0.6) / 0.4);
		c.x += sd * 0.022;
		cr = min(cr, bone(p, c, c + vec3(sd * 0.030, 0.060 - 0.032 * t, -0.105 + 0.02 * t), 0.0085, 0.002));
	}
	r = pick(r, vec2(cr, 31.0));
	if (d < 0.06 && m.z > 0.09 && m.z < 0.32) {          // teeth along the edge of the lip
		float w = mix(0.043, 0.024, (m.z - 0.08) / 0.24), k = abs(fract(m.z * 48.0) - 0.5);
		float te = max(abs(ax - w) - 0.004, abs(m.y + 0.046 - 0.02 * (m.z - 0.08) - 0.006) - 0.016 * (1.0 - 1.7 * k));
		r = pick(r, vec2(te * 0.5, 32.0));
	}
	r = pick(r, vec2(ball(m, vec3(0.056, 0.030, 0.062), 0.0195), 33.0));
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
	if (m < 2.5) {      // scraped hide: blotches, creases, sewn seams at the sides
		float blot = smoothstep(0.40, 0.62, fbm(q * 5.0 + 4.0)), crease = noise(q * vec3(38.0, 9.0, 38.0));
		float seam = smoothstep(0.012, 0.004, abs(q.z)) * step(0.10, abs(q.x)) * (0.5 + 0.5 * step(0.5, fract(q.y * 38.0)));
		return vec3(0.34) * (0.52 + 0.55 * f + 0.22 * crease) * mix(1.0, 0.66, blot) * (1.0 - 0.45 * smoothstep(0.76, 0.60, q.y)) * (1.0 - 0.6 * seam);
	}
	if (m < 3.5) { gloss = 0.3; return mix(vec3(0.045, 0.027, 0.018), vec3(0.13, 0.075, 0.045), noise(q * vec3(90, 22, 90))); }
	if (m < 4.5) return vec3(0.13, 0.082, 0.05) * (0.7 + 0.7 * f);
	if (m < 5.5) return vec3(0.07, 0.042, 0.027) * (0.8 + 0.6 * f);
	if (m < 6.5) { gloss = 1.0; return vec3(0.015); }
	if (m < 7.5) { float h = noise(q * vec3(85.0, 26.0, 85.0)); return mix(vec3(0.050, 0.034, 0.022), vec3(0.235, 0.170, 0.110), h * h * 0.8 + 0.35 * fbm(q * 7.0)) ; }      // fur
	if (m < 8.5) { gloss = 0.5; return vec3(0.50, 0.44, 0.33); }
	if (m < 10.5) return mix(vec3(0.17, 0.10, 0.055), vec3(0.30, 0.19, 0.11), noise(q * vec3(70, 14, 70)));
	if (m < 11.5) { gloss = 0.5; return mix(vec3(0.16, 0.165, 0.18), vec3(0.33, 0.34, 0.36), fbm(q * 26.0)); }
	if (m < 12.5) return vec3(0.33, 0.26, 0.15);
	if (m < 13.5) return vec3(0.06, 0.04, 0.03);
	if (m < 20.5) {      // hide: dark and mossy above, pale below, worn on the knees
		float back = smoothstep(-0.20, 0.26, q.y - j[0].y + 0.16 * (f - 0.4));
		vec3 c = mix(vec3(0.185, 0.145, 0.095), vec3(0.088, 0.080, 0.046), back);
		float spot = fbm(q * 3.6 + 3.0);
		c = mix(c, vec3(0.055, 0.056, 0.033), smoothstep(0.46, 0.60, spot) * back * 0.75);
		c = mix(c, vec3(0.185, 0.160, 0.090), smoothstep(0.60, 0.72, fbm(q * 7.0 + 11.0)) * back * 0.6);
		vec2 v = scales(q * 34.0); c *= (0.80 + 0.22 * smoothstep(0.0, 0.24, v.y)) * (0.66 + 0.68 * fbm(q * 11.0));
		c = mix(c, vec3(0.13, 0.105, 0.08), smoothstep(0.34, 0.04, q.y) * 0.75);              // muddy feet
		c = mix(c, vec3(0.075, 0.065, 0.055), smoothstep(0.13, 0.18, q.z - j[1].z) * step(j[1].z, q.z) * 0.85);      // horny beak
		gloss = 0.12; return max(mix(vec3(dot(c, vec3(0.35, 0.5, 0.15))), c, 1.50), 0.0) * 1.12;
	}
	if (m < 21.5) {      // horn plates, with growth lines and a warm edge
		float h = clamp((q.y - j[0].y - 0.30) * 2.6, 0.0, 1.0); gloss = 0.22;
		vec3 c = mix(vec3(0.085, 0.082, 0.048), vec3(0.215, 0.150, 0.075), h * h);
		return c * (0.62 + 0.75 * noise(vec3(q.x * 30.0, q.y * 16.0, q.z * 70.0)));
	}
	if (m < 22.5) { gloss = 0.35; return vec3(0.17, 0.145, 0.11) * (0.8 + 0.4 * f); }
	if (m < 30.5) {      // countershading, with broken dark bars on back and tail
		float tail = smoothstep(-0.35, -0.9, q.z);
		float back = smoothstep(-0.13, 0.13, q.y - j[0].y + 0.13 * (f - 0.4) - max(q.z - 0.4, 0.0) * 0.60 + tail * 0.05);
		vec3 c = mix(vec3(0.245, 0.185, 0.120), vec3(0.135, 0.082, 0.044), back);
		c = mix(c, vec3(0.066, 0.045, 0.030), smoothstep(0.10, 0.25, q.y - j[0].y + 0.08 * (f - 0.4) - max(q.z - 0.4, 0.0) * 0.60 + tail * 0.10) * 0.75);
		float bar = noise(vec3(q.x * 2.0, q.y * 3.5, q.z * 13.0 + 1.6 * noise(q * 6.0)));
		c = mix(c, vec3(0.040, 0.030, 0.025), smoothstep(0.56, 0.70, bar) * smoothstep(0.15, 0.8, back + tail * 0.4) * 0.85);
		c *= 0.72 + 0.56 * fbm(q * 15.0);
		vec2 v = scales(q * 46.0); c *= 0.80 + 0.22 * smoothstep(0.0, 0.24, v.y);
		vec3 h = q - j[2];
		c = mix(c, vec3(0.045, 0.034, 0.028), smoothstep(0.030, 0.0, abs(h.y - 0.025 + 0.10 * (h.z - 0.06))) * smoothstep(-0.12, 0.0, h.z) * smoothstep(0.26, 0.10, h.z) * 0.8);      // dark band through the eye
		c = mix(c, vec3(0.10, 0.075, 0.055), smoothstep(0.30, 0.06, q.y) * 0.6);
		gloss = 0.15; return max(mix(vec3(dot(c, vec3(0.35, 0.5, 0.15))), c, 1.45), 0.0) * 1.18;
	}
	if (m < 31.5) { gloss = 0.2; return mix(vec3(0.055, 0.036, 0.028), vec3(0.20, 0.075, 0.035), noise(q * 34.0)); }
	if (m < 32.5) { gloss = 0.6; return vec3(0.50, 0.44, 0.33); }
	if (m < 33.5) { gloss = 1.0; vec3 h = q - j[2] - vec3(0, 0.030, 0.066); return abs(h.z) < 0.0045 ? vec3(0.01) : vec3(0.55, 0.30, 0.03); }
	if (m < 34.5) { gloss = 0.7; return vec3(0.045, 0.038, 0.034); }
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
	if (layer > 3) {      // the paint of every point of a 3D model: 4 colour, 5 relief of the skin, 6 gloss
		vec4 o = texelFetch(points, ivec2(FRAGCOORD.xy), 0); float gl; vec3 c = paint(o.a, o.xyz, vec3(0.0, 1.0, 0.0), gl);
		if (layer == 4) COLOR = vec4(pow(clamp(c, vec3(0.0), vec3(1.0)), vec3(1.0 / 2.2)), 1.0);
		else if (layer == 6) COLOR = vec4(gl, gl, gl, 1.0);
		else {
			float size = o.a < 25.0 ? 34.0 : 46.0; vec3 e = vec3(0.004, 0.0, 0.0), q = o.xyz; float h0 = noise(q * size);
			COLOR = vec4(clamp((vec3(noise((q + e.xyy) * size), noise((q + e.yxy) * size), noise((q + e.yyx) * size)) - h0) + 0.5, 0.0, 1.0), 1.0);
		}
	} else if (layer == 3) {
		ivec2 px = ivec2(FRAGCOORD.xy);
		ivec3 c = ivec3(px.x % vol_n.x, px.y % vol_n.y, (px.y / vol_n.y) * vol_cols + px.x / vol_n.x);
		float d = map(vol_from + vec3(c) * vol_step).x;
		float v = clamp(d + 0.5, 0.0, 0.99999) * 255.0; float a = floor(v), b = fract(v) * 255.0; float e = floor(b), g = fract(b) * 255.0;
		COLOR = vec4(a / 255.0, e / 255.0, floor(g) / 255.0, 1.0);
	} else {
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
}
