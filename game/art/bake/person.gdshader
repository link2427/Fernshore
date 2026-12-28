shader_type canvas_item;
render_mode unshaded, blend_disabled;
// People, their clothes and what they carry, made of formulas. Only used to make the pictures in art/.
// Metres; x right, y up, z towards the viewer. The model faces z before it is turned by yaw.

uniform int thing = 0;           // 0 a person; otherwise something stiff on its own, see gear()
uniform int part = 0;            // person: 0 body, 1 coat, 2 armour (only that is drawn, hidden where the body is in front)
uniform int layer = 0;           // 0 colour, 1 normals + leather, 2 shadow, 3 mask: cloth, bare legs, hair
uniform float yaw = 0.0;
uniform float cell = 2.1;
uniform float foot = 0.68;
uniform float fat = 0.0;
uniform float muscle = 0.0;
uniform vec3 j[14];              // 0 pelvis 1 chest 2 head 3,4 left elbow, hand 5,6 right 7,8 left knee, foot 9,10 right 11,12 which way the feet point
uniform vec3 tx; uniform vec3 ty; uniform vec3 tz;      // the chest's own directions
uniform vec3 hx; uniform vec3 hy; uniform vec3 hz;      // the head's
uniform vec3 sx; uniform vec3 sy; uniform vec3 sz;      // the skirt's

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
float bone(vec3 p, vec3 a, vec3 b, float ra, float rb) { vec3 q = p - a, d = b - a; float h = clamp(dot(q, d) / max(dot(d, d), 1e-6), 0.0, 1.0); return length(q - d * h) - mix(ra, rb, h); }
float slab(vec3 p, vec3 b, float r) { vec3 q = abs(p) - b; return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r; }
float ring(vec3 p, float R, float r) { return length(vec2(length(p.xz) - R, p.y)) - r; }
mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(vec2(c, s), vec2(-s, c)); }
vec2 pick(vec2 a, vec2 b) { return a.x < b.x ? a : b; }
vec3 into(vec3 p, vec3 x, vec3 y, vec3 z) { return vec3(dot(p, x), dot(p, y), dot(p, z)); }
vec3 out_of(vec3 p, vec3 x, vec3 y, vec3 z) { return x * p.x + y * p.y + z * p.z; }

float skull(vec3 h) {
	float s = egg(h, vec3(0, 0.015, 0), vec3(0.096, 0.130, 0.112));
	s = smin(s, egg(h, vec3(0, -0.06, 0.03), vec3(0.063, 0.060, 0.068)), 0.04);
	s = smin(s, egg(h, vec3(0, -0.008, 0.115), vec3(0.015, 0.028, 0.024)), 0.02);
	return min(s, min(egg(h, vec3(0.095, 0, 0), vec3(0.015, 0.032, 0.022)), egg(h, vec3(-0.095, 0, 0), vec3(0.015, 0.032, 0.022))));
}
// materials: 1 skin, 1.6 bare legs, 2 tunic, 3 hair, 4 boots, 5 belt, 6 eyes, 7 coat, 8 armour, 9 straps
vec2 person(vec3 p) {
	vec3 pel = j[0], ch = j[1], hd = j[2];
	float len = length(ch - pel);
	vec3 q = into(p - pel, tx, ty, tz), h = into(p - hd, hx, hy, hz), k = into(p - pel, sx, sy, sz);
	float w = 0.178 + muscle * 0.055 + fat * 0.02;
	vec3 sl = ch + out_of(vec3(-w, 0.05, 0), tx, ty, tz), sr = ch + out_of(vec3(w, 0.05, 0), tx, ty, tz);
	float arm = 0.048 + muscle * 0.024 + fat * 0.012, leg = 0.074 + muscle * 0.022 + fat * 0.022;
	float s = smin(bone(p, ch, hd, 0.064 + muscle * 0.02, 0.055), skull(h), 0.03);
	float al = smin(bone(p, sl, j[3], arm * 1.35, arm), bone(p, j[3], j[4], arm, arm * 0.70), 0.03);
	float ar = smin(bone(p, sr, j[5], arm * 1.35, arm), bone(p, j[5], j[6], arm, arm * 0.70), 0.03);
	float a = min(min(al, ar), min(ball(p, j[4], 0.047), ball(p, j[6], 0.047)));
	vec2 r = vec2(smin(s, a, 0.02), 1.0);
	vec3 hl = pel + out_of(vec3(-0.09, -0.02, 0), tx, ty, tz), hr = pel + out_of(vec3(0.09, -0.02, 0), tx, ty, tz);
	float l = min(smin(bone(p, hl, j[7], leg * 1.25, leg * 0.85), bone(p, j[7], j[8], leg * 0.85, leg * 0.5), 0.03), smin(bone(p, hr, j[9], leg * 1.25, leg * 0.85), bone(p, j[9], j[10], leg * 0.85, leg * 0.5), 0.03));
	r = pick(r, vec2(l, 1.6));
	float b = min(bone(p, mix(j[7], j[8], 0.45), j[8], leg * 0.9, leg * 0.72), bone(p, mix(j[9], j[10], 0.45), j[10], leg * 0.9, leg * 0.72));
	b = min(b, min(bone(p, j[8] - j[11] * 0.03, j[8] + j[11] * 0.12, 0.056, 0.046), bone(p, j[10] - j[12] * 0.03, j[10] + j[12] * 0.12, 0.056, 0.046)));
	r = pick(r, vec2(b - 0.004 * sin(p.y * 95.0 + p.x * 30.0), 4.0));
	float belly = 0.122 + fat * 0.115;
	float puff = part == 1 ? 0.034 : 0.0;
	float t = egg(q, vec3(0, len - 0.02, 0), vec3(w + 0.03, 0.20, 0.120 + muscle * 0.025 + fat * 0.055) + puff);
	t = smin(t, egg(q, vec3(0, len * 0.36, fat * 0.05), vec3(belly + 0.045, 0.24, belly) + puff), 0.16);
	float sleeve = part == 1 ? 1.0 : 0.42;
	float slv = min(bone(p, sl, mix(sl, j[3], sleeve), arm + 0.032 + puff * 0.7, arm + 0.028 + puff * 0.5), bone(p, sr, mix(sr, j[5], sleeve), arm + 0.032 + puff * 0.7, arm + 0.028 + puff * 0.5));
	if (part == 1) slv = min(slv, min(bone(p, j[3], mix(j[3], j[4], 0.72), arm + 0.034, arm + 0.030), bone(p, j[5], mix(j[5], j[6], 0.72), arm + 0.034, arm + 0.030)));
	t = smin(t, slv, 0.05);
	float ang = atan(k.x, k.z), hem = part == 1 ? 0.40 : 0.27;
	float sk = length(k.xz * vec2(1.0, 1.12)) - (0.190 - 0.075 * smoothstep(-0.03, 0.09, k.y) + puff + fat * 0.085 + clamp(-k.y, 0.0, 0.4) * 0.32 + 0.010 * sin(ang * 9.0 + 1.0) * smoothstep(0.02, -0.25, k.y));
	sk = max(sk * 0.85, max(k.y - 0.09, -k.y - hem + 0.02 * sin(ang * 13.0)));
	t = smin(smin(t, ball(q, vec3(0, 0.0, 0), 0.158 + puff + fat * 0.09), 0.08), sk, 0.05);
	if (part == 1) {
		t = smin(t, ring(q - vec3(0, len + 0.125, -0.005), 0.095, 0.050), 0.03);
		t = max(t, -bone(q, vec3(0, len + 0.1, 0.22), vec3(0, len - 0.10, 0.20), 0.05, 0.02));
		t -= 0.016 * noise(q * vec3(70, 26, 70)) + 0.008 * noise(q * 23.0);
		r = pick(r, vec2(t * 0.85, 7.0));
	} else r = pick(r, vec2(t - 0.0035 * noise(p * 60.0), 2.0));
	float bl = max(abs(q.y - 0.055 - 0.01 * sin(ang * 2.0)) - 0.026, length(q.xz * vec2(1.0, 1.12)) - (0.180 + puff + fat * 0.115));
	r = pick(r, vec2(bl, 5.0));
	if (part == 2) {
		float o = abs(egg(q, vec3(0, len - 0.03, 0), vec3(w + 0.055, 0.225, 0.150 + muscle * 0.03 + fat * 0.06))) - 0.012;
		o = max(o, max(q.y - len - 0.10, -q.y + 0.10));
		o -= 0.010 * smoothstep(0.35, 0.0, abs(fract(q.y * 13.0) - 0.5)) ;
		o = min(o, min(egg(into(p - sl, tx, ty, tz), vec3(-0.03, 0.02, 0), vec3(0.105, 0.075, 0.098)), egg(into(p - sr, tx, ty, tz), vec3(0.03, 0.02, 0), vec3(0.105, 0.075, 0.098))));
		float lam = length(k.xz * vec2(1.0, 1.12)) - (0.215 + fat * 0.09 + clamp(-k.y, 0.0, 0.3) * 0.36);
		lam = max(max(abs(lam) - 0.012, max(k.y - 0.02, -k.y - 0.24)), 0.030 - abs(fract(ang * 1.2732) - 0.5) * 0.4);
		o = min(o, lam);
		o = min(o, min(bone(p, mix(j[7], j[8], 0.05) , mix(j[7], j[8], 0.75), leg * 0.95, leg * 0.75), bone(p, mix(j[9], j[10], 0.05), mix(j[9], j[10], 0.75), leg * 0.95, leg * 0.75)));
		o = min(o, min(bone(p, mix(j[3], j[4], 0.15), mix(j[3], j[4], 0.75), arm * 1.12, arm * 0.95), bone(p, mix(j[5], j[6], 0.15), mix(j[5], j[6], 0.75), arm * 1.12, arm * 0.95)));
		r = pick(r, vec2(o * 0.8, 8.0));
	}
	// cropped hair; longer hair is a thing of its own
	float hr2 = egg(h, vec3(0, 0.040, -0.016), vec3(0.108, 0.118, 0.116));
	hr2 = max(hr2, -egg(h, vec3(0, -0.035, 0.112), vec3(0.086, 0.112, 0.080)));
	r = pick(r, vec2(hr2 - 0.008 * noise(h * vec3(75, 18, 75)), 3.0));
	r = pick(r, vec2(min(ball(h, vec3(0.037, 0.02, 0.099), 0.0135), ball(h, vec3(-0.037, 0.02, 0.099), 0.0135)), 6.0));
	return r;
}

// things: 1-19 held (grip at the middle, y along it), 20-29 on the back (origin: chest), 30-49 on the head (origin: head)
// materials: 10 wood, 11 blade (takes a colour), 12 binding, 13 char, 14 straw or wicker, 15 leather, 16 fur, 17 bone, 3 hair, 99 only hides
vec2 gear(vec3 p) {
	vec2 r = vec2(1e3, 0.0);
	if (thing < 20) {
		float top = 0.42, low = 0.16, thick = 0.018;
		if (thing == 1) {
			vec3 q = p - vec3(0, 0.36, 0);
			r = pick(r, vec2(slab(q - vec3(0, 0, 0.07), vec3(0.030 - clamp(q.z, 0.0, 0.16) * 0.17, 0.047 + max(q.z, 0.0) * 0.34, 0.095), 0.004) * 0.7 - 0.006 * noise(p * 32.0), 11.0));
			r = pick(r, vec2(bone(p, vec3(0, 0.30, 0), vec3(0, 0.41, 0), 0.028, 0.028) - 0.004 * sin(p.y * 190.0), 12.0));
		} else if (thing == 2) {
			top = 0.86; low = 0.62; thick = 0.016;
			vec3 q = p - vec3(0, 0.95, 0);
			r = pick(r, vec2((abs(q.z) * 0.95 + abs(q.x) * 2.3 + max(-q.y * 0.7, q.y * 0.42) - 0.066) * 0.42, 11.0));
			r = pick(r, vec2(bone(p, vec3(0, 0.80, 0), vec3(0, 0.90, 0), 0.024, 0.024) - 0.004 * sin(p.y * 190.0), 12.0));
		} else if (thing == 3) {
			top = 0.34; low = 0.12;
			r = pick(r, vec2(bone(p, vec3(0, 0.31, 0), vec3(0, 0.43, 0), 0.038, 0.045) - 0.014 * noise(p * 40.0), 13.0));
		} else if (thing == 4) {
			top = 0.06; low = 0.07; thick = 0.019;
			vec3 q = p - vec3(0, 0.19, 0.0);
			r = pick(r, vec2((max(abs(q.z + max(q.y, 0.0) * 0.12) * 0.95 - 0.030, 0.0) + abs(q.x) * 1.6 + max(abs(q.y) - 0.10, 0.0) * 0.55 - 0.018 + max(q.y, 0.0) * 0.08) * 0.55, 11.0));
			r = pick(r, vec2(bone(p, vec3(0, 0.03, 0), vec3(0, 0.08, 0), 0.024, 0.024) - 0.003 * sin(p.y * 190.0), 12.0));
		} else if (thing == 5) {
			top = 0.30; low = 0.14; thick = 0.022;
			r = pick(r, vec2(bone(p, vec3(0, 0.22, 0), vec3(0, 0.48, 0), 0.032, 0.066) - 0.012 * noise(p * 26.0), 10.0));
			for (int i = 0; i < 5; i++) { float a = float(i) * 1.257; r = pick(r, vec2(bone(p, vec3(0, 0.44, 0), vec3(cos(a) * 0.12, 0.45, sin(a) * 0.12), 0.022, 0.004), 11.0)); }
		} else if (thing == 6) {
			top = 0.36; low = 0.14;
			r = pick(r, vec2(slab(p - vec3(0, 0.36, 0), vec3(0.040, 0.045, 0.095), 0.016) - 0.008 * noise(p * 22.0), 11.0));
			r = pick(r, vec2(bone(p, vec3(0, 0.29, 0), vec3(0, 0.44, 0), 0.030, 0.030) - 0.004 * sin(p.y * 190.0), 12.0));
		} else if (thing == 7) {
			top = 0.50; low = 0.20;
			vec3 q = p - vec3(0, 0.46 - abs(p.z) * abs(p.z) * 1.1, 0);
			r = pick(r, vec2((length(vec2(q.x, q.y)) - 0.034 + abs(p.z) * 0.105 + max(abs(p.z) - 0.29, 0.0)) * 0.6, 11.0));
			r = pick(r, vec2(bone(p, vec3(0, 0.39, 0), vec3(0, 0.51, 0), 0.030, 0.030) - 0.004 * sin(p.y * 190.0), 12.0));
		} else if (thing == 8) {
			float y = clamp(p.y, -0.62, 0.62), z = 0.10 - y * y * 0.62 + 0.10 * smoothstep(0.45, 0.62, abs(y));
			r = pick(r, vec2((length(p - vec3(0, y, z - 0.10)) - 0.021 + abs(y) * 0.014) * 0.75, 10.0));
			r = pick(r, vec2(bone(p, vec3(0, -0.60, -0.155), vec3(0, 0.60, -0.155), 0.0055, 0.0055), 12.0));
			r = pick(r, vec2(bone(p, vec3(0, -0.06, 0.0), vec3(0, 0.06, 0.0), 0.027, 0.027), 15.0));
			return r;
		} else if (thing == 9) {
			top = 0.60; low = 0.36;
			vec3 q = p - vec3(0, 0.70, 0.02 + 0.4 * p.x * p.x);
			r = pick(r, vec2(max(slab(q, vec3(0.085 - max(q.y, 0.0) * 0.45, 0.13, 0.010), 0.008), -1.0) * 0.7, 11.0));
			r = pick(r, vec2(bone(p, vec3(0, 0.53, 0), vec3(0, 0.62, 0), 0.026, 0.026) - 0.004 * sin(p.y * 190.0), 12.0));
		} else if (thing == 10) {
			r = pick(r, vec2(bone(p, vec3(0, -0.18, 0), vec3(0, 0.60, 0.02), 0.017, 0.011), 10.0));
			r = pick(r, vec2(bone(p, vec3(0, 0.60, 0.02), vec3(0, 1.02, 0.09), 0.011, 0.006), 10.0));
			r = pick(r, vec2(bone(p, vec3(0, 1.02, 0.09), vec3(0, 0.70, 0.30), 0.004, 0.004), 12.0));
			return r;
		} else if (thing == 11) {
			top = 0.62; low = 0.36;
			r = pick(r, vec2(slab(p - vec3(0, 0.60 - p.z * 0.35, 0.09), vec3(0.060 , 0.014, 0.085), 0.006) * 0.8, 11.0));
			r = pick(r, vec2(bone(p, vec3(0, 0.54, 0), vec3(0, 0.64, 0), 0.028, 0.028) - 0.004 * sin(p.y * 190.0), 12.0));
		} else {
			float d = egg(p, vec3(0, -0.14, 0), vec3(0.13, 0.12, 0.13));
			d = max(abs(d) - 0.012, p.y + 0.06);
			r = pick(r, vec2(min(d, ring(p - vec3(0, -0.06, 0), 0.105, 0.016)), 11.0));
			r = pick(r, vec2(max(abs(length(p.xy - vec2(0, -0.07)) - 0.10) - 0.006, max(abs(p.z) - 0.006, -p.y - 0.07)), 12.0));
			return r;
		}
		return pick(r, vec2(bone(p, vec3(0, -low, 0), vec3(0, top, 0), thick, thick * 0.9) - 0.003 * noise(p * 50.0), 10.0));
	}
	if (thing < 30) {
		// the chest and head hide what is behind them
		r = vec2(egg(p, vec3(0, -0.02, 0), vec3(0.205, 0.21, 0.125)), 99.0);
		r = pick(r, vec2(egg(p, vec3(0, -0.22, 0), vec3(0.175, 0.26, 0.13)), 99.0));
		r = pick(r, vec2(skull(p - vec3(0, 0.27, 0.03)), 99.0));
		float st = min(abs(p.x - 0.105), abs(p.x + 0.105)) - 0.017;
		if (thing != 22) r = pick(r, vec2(max(max(st, abs(egg(p, vec3(0, -0.03, 0), vec3(0.215, 0.215, 0.137))) - 0.008), -p.y - 0.17) * 0.8, 15.0));
		if (thing == 20) {          // basket
			vec3 q = p - vec3(0, -0.06, -0.25); float R = 0.135 + q.y * 0.14;
			float d = max(length(q.xz) - R, abs(q.y) - 0.19);
			d = max(d, -max(length(q.xz) - R + 0.02, -q.y - 0.10));
			r = pick(r, vec2(d * 0.85 - 0.006 * sin(atan(q.x, q.z) * 14.0) * sin(q.y * 75.0), 14.0));
			r = pick(r, vec2(ring(q - vec3(0, 0.19, 0), 0.162, 0.016), 14.0));
			r = pick(r, vec2(egg(q, vec3(0, 0.12, 0), vec3(0.13, 0.05, 0.13)) + 0.02 * noise(q * 30.0), 13.0));
		} else if (thing == 21) {   // leather pack with a rolled blanket
			vec3 q = p - vec3(0, -0.08, -0.225);
			r = pick(r, vec2(slab(q, vec3(0.115, 0.15, 0.055), 0.045) - 0.010 * fbm(q * 14.0), 15.0));
			r = pick(r, vec2(slab(q - vec3(0, 0.075, -0.075), vec3(0.105, 0.065, 0.010), 0.030), 15.5));
			r = pick(r, vec2(bone(p, vec3(-0.19, 0.155, -0.20), vec3(0.19, 0.155, -0.20), 0.066, 0.066) - 0.006 * noise(p * 40.0), 16.0));
			r = pick(r, vec2(min(ball(vec3(p.x - 0.09, (p.yz - vec2(0.155, -0.20)) ), vec3(0), 0.073), ball(vec3(p.x + 0.09, (p.yz - vec2(0.155, -0.20))), vec3(0), 0.073)) + 0.0 , 12.0));
		} else {                    // quiver
			vec3 a = vec3(-0.10, -0.26, -0.17), b = vec3(0.12, 0.16, -0.19);
			r = pick(r, vec2(bone(p, a, b, 0.050, 0.062), 15.0));
			vec3 d = normalize(b - a);
			for (int i = 0; i < 4; i++) { vec3 o = vec3(cos(float(i) * 1.7), 0.0, sin(float(i) * 1.7)) * 0.028; r = pick(r, vec2(bone(p, b + o, b + o + d * 0.17, 0.007, 0.007), 10.0)); r = pick(r, vec2(bone(p, b + o + d * 0.11, b + o + d * 0.17, 0.018, 0.018), 17.0)); }
			r = pick(r, vec2(max(abs(dot(p, normalize(vec3(0.7, -0.75, 0.0))) + 0.02) - 0.018, abs(egg(p, vec3(0, -0.03, 0), vec3(0.215, 0.215, 0.137))) - 0.008), 15.0));
		}
		return r;
	}
	r = vec2(skull(p), 99.0);
	r = pick(r, vec2(egg(p, vec3(0, -0.29, -0.03), vec3(0.23, 0.14, 0.13)), 99.0));
	float cap = egg(p, vec3(0, 0.040, -0.016), vec3(0.114, 0.124, 0.122));
	float face = egg(p, vec3(0, -0.035, 0.118), vec3(0.086, 0.112, 0.082));
	float strand = noise(p * vec3(80, 16, 80));
	if (thing == 30) {              // tied at the back
		float h = max(cap, -face);
		h = smin(h, ball(p, vec3(0, 0.05, -0.135), 0.036), 0.02);
		h = smin(h, bone(p, vec3(0, 0.05, -0.15), vec3(0, -0.20, -0.17), 0.046, 0.018), 0.03);
		r = pick(r, vec2(h - 0.009 * strand, 3.0));
	} else if (thing == 31) {       // long and loose
		float h = max(cap - 0.006, -face);
		h = smin(h, max(egg(p, vec3(0, -0.09, -0.055), vec3(0.128, 0.21, 0.092)), -face), 0.05);
		r = pick(r, vec2(h - 0.012 * strand, 3.0));
	} else if (thing == 32) {       // knot on top
		float h = max(cap, -face);
		h = smin(h, ball(p, vec3(0, 0.175, -0.05), 0.058), 0.025);
		r = pick(r, vec2(h - 0.009 * strand, 3.0));
	} else if (thing == 33) {       // curls
		float h = max(cap - 0.026, -face - 0.004);
		r = pick(r, vec2((h - 0.030 * noise(p * 34.0)) * 0.8, 3.0));
	} else if (thing == 34) {       // braids
		float h = max(cap, -face);
		for (float s = -1.0; s < 2.0; s += 2.0) h = smin(h, bone(p, vec3(s * 0.10, -0.02, -0.01), vec3(s * 0.125, -0.26, 0.05), 0.030, 0.018) - 0.008 * sin(p.y * 110.0), 0.02);
		r = pick(r, vec2(h - 0.006 * strand, 3.0));
	} else if (thing == 36 || thing == 37) {   // beards
		float big = thing == 37 ? 1.0 : 0.0;
		float h = egg(p, vec3(0, -0.072 - big * 0.055, 0.055 + big * 0.012), vec3(0.070 + big * 0.006, 0.054 + big * 0.070, 0.066));
		h = smin(h, min(bone(p, vec3(0.088, 0.0, 0.02), vec3(0.05, -0.07, 0.06), 0.017, 0.03), bone(p, vec3(-0.088, 0.0, 0.02), vec3(-0.05, -0.07, 0.06), 0.017, 0.03)), 0.03);
		h = max(h, -egg(p, vec3(0, 0.012, 0.13), vec3(0.052, 0.052, 0.06)));
		r = pick(r, vec2(h - 0.008 * strand, 3.0));
	} else if (thing == 40) {       // straw hat
		float R = length(p.xz);
		float h = min(max(abs(p.y - 0.075 + R * R * 0.75) - 0.010, R - 0.255), max(egg(p, vec3(0, 0.07, -0.01), vec3(0.128, 0.135, 0.132)), -p.y + 0.05));
		r = pick(r, vec2(h * 0.8 - 0.004 * sin(R * 260.0), 14.0));
		r = pick(r, vec2(max(abs(p.y - 0.085) - 0.016, length(p.xz + vec2(0, 0.01)) - 0.134), 12.0));
	} else if (thing == 41) {       // fur hood
		float h = max(egg(p, vec3(0, 0.018, -0.022), vec3(0.142, 0.160, 0.150)), -egg(p, vec3(0, -0.02, 0.150), vec3(0.082, 0.112, 0.105)));
		h = smin(h, egg(p, vec3(0, -0.17, -0.03), vec3(0.160, 0.065, 0.135)), 0.05);
		r = pick(r, vec2(h * 0.85 - 0.016 * noise(p * vec3(60, 24, 60)), 16.0));
	} else if (thing == 42) {       // helmet of bone and hide
		float h = max(egg(p, vec3(0, 0.040, -0.010), vec3(0.128, 0.140, 0.136)), -p.y - 0.005 - max(0.0, -p.z) * 0.5);
		r = pick(r, vec2(h - 0.012 * smoothstep(0.02, 0.0, abs(p.x)) , 11.0));
		r = pick(r, vec2(max(abs(p.y - 0.015) - 0.020, length(p.xz * vec2(1.0, 0.95) + vec2(0, 0.01)) - 0.134), 15.0));
		for (float s = -1.0; s < 2.0; s += 2.0) r = pick(r, vec2(bone(p, vec3(s * 0.115, 0.07, 0.01), vec3(s * 0.215, 0.165, 0.045), 0.028, 0.006), 17.0));
	} else if (thing == 43) {       // leather cap
		float h = max(egg(p, vec3(0, 0.035, -0.014), vec3(0.120, 0.130, 0.128)), -egg(p, vec3(0, -0.055, 0.112), vec3(0.092, 0.112, 0.085)));
		r = pick(r, vec2(h - 0.004 * smoothstep(0.012, 0.0, abs(p.x)), 15.0));
	} else {                        // headband
		r = pick(r, vec2(max(abs(p.y - 0.052 + p.z * 0.1) - 0.017, length(p.xz * vec2(1.0, 0.93) + vec2(0, 0.012)) - 0.114), 15.0));
	}
	return r;
}
vec3 turned(vec3 p) { p.xz = rot(-yaw) * p.xz; return p; }
vec2 map(vec3 p) {
	p = turned(p);
	return thing == 0 ? person(p) : gear(into(p, tx, ty, tz));
}
vec3 paint(float m, vec3 p, vec3 n, out float gloss) {
	gloss = 0.10; vec3 q = turned(p);
	vec3 u = thing == 0 ? into(q - j[0], tx, ty, tz) : into(q, tx, ty, tz); float f = fbm(u * 9.0 + 3.0);
	if (m < 1.8) {
		vec3 c = mix(vec3(0.50, 0.29, 0.19), vec3(0.58, 0.36, 0.25), f);
		if (m < 1.5) { vec3 h = into(q - j[2], hx, hy, hz); c = mix(c, vec3(0.52, 0.19, 0.15), smoothstep(0.03, 0.0, length((h - vec3(0, -0.056, 0.096)) * vec3(0.7, 2.2, 1.0)))); }
		gloss = 0.22; return c;
	}
	if (m < 2.5) { float w = sin(u.x * 330.0) * sin(u.y * 330.0) * 0.06; return vec3(0.34) * (0.70 + 0.6 * f + w) * (1.0 - 0.30 * smoothstep(-0.16, -0.26, u.y)) * (1.0 - 0.18 * smoothstep(0.012, 0.0, abs(u.x)) * step(0.1, u.y)); }
	if (m < 3.5) { gloss = 0.3; return mix(vec3(0.17, 0.155, 0.145), vec3(0.42, 0.385, 0.36), noise(u * vec3(90, 22, 90))); }
	if (m < 4.5) return vec3(0.13, 0.082, 0.05) * (0.7 + 0.7 * f);
	if (m < 5.5) return vec3(0.07, 0.042, 0.027) * (0.8 + 0.6 * f);
	if (m < 6.5) { gloss = 1.0; return vec3(0.015); }
	if (m < 7.5) return vec3(0.36) * (0.45 + 0.85 * noise(u * vec3(75, 24, 75))) * (0.75 + 0.5 * f);
	if (m < 8.5) { gloss = 0.45; return vec3(0.34) * (0.62 + 0.6 * f) * (1.0 - 0.45 * smoothstep(0.12, 0.02, abs(fract(u.y * 13.0) - 0.5))); }
	if (m < 10.5) return mix(vec3(0.17, 0.10, 0.055), vec3(0.30, 0.19, 0.11), noise(u * vec3(70, 14, 70)));
	if (m < 11.5) { gloss = 0.5; return mix(vec3(0.20), vec3(0.42), fbm(u * 26.0)); }
	if (m < 12.5) return vec3(0.33, 0.26, 0.15) * (0.7 + 0.5 * f);
	if (m < 13.5) return vec3(0.06, 0.04, 0.03);
	if (m < 14.5) return mix(vec3(0.30, 0.21, 0.10), vec3(0.52, 0.41, 0.21), noise(u * vec3(60, 90, 60)));
	if (m < 15.2) { gloss = 0.22; return vec3(0.20, 0.118, 0.068) * (0.65 + 0.75 * f); }
	if (m < 15.8) { gloss = 0.22; return vec3(0.15, 0.085, 0.05) * (0.65 + 0.75 * f); }
	if (m < 16.5) return vec3(0.36) * (0.45 + 0.85 * noise(u * vec3(60, 24, 60)));
	return vec3(0.62, 0.55, 0.42) * (0.75 + 0.4 * f);
}
float shade(vec3 p, vec3 d, float far) { float r = 1.0, t = 0.03; for (int i = 0; i < 70; i++) { float h = map(p + d * t).x; r = min(r, 9.0 * h / t); t += clamp(h, 0.012, 0.25); if (r < 0.005 || t > far) break; } return clamp(r, 0.0, 1.0); }
bool wanted(float m) {
	if (thing > 0) return m < 90.0;
	return part == 0 || part == 1 && m > 6.5 && m < 7.5 || part == 2 && m > 7.5 && m < 8.5;
}

void fragment() {
	vec3 V = normalize(vec3(0, -sin(ELEV), -cos(ELEV))), U = vec3(0, cos(ELEV), -sin(ELEV)), S = normalize(SUN);
	vec2 px = vec2(abs(dFdx(UV.x)), abs(dFdy(UV.y)));
	vec4 sum = vec4(0); float hits = 0.0; float blue = 0.0;
	const int AA = 4;
	for (int k = 0; k < AA * AA; k++) {
		vec2 o = (vec2(float(k % AA), float(k / AA)) + 0.5) / float(AA) - 0.5;
		vec2 uv = UV + o * px;
		vec2 s = vec2(uv.x - 0.5, foot - uv.y) * cell;
		vec3 ro = vec3(s.x, 0, 0) + U * s.y;
		if (layer == 2) {
			vec3 g = ro + V * (ro.y / sin(ELEV));
			sum.a += 1.0 - shade(g + vec3(0, 0.01, 0), S, 4.0);
			continue;
		}
		ro -= V * 3.0; float t = 0.0; vec2 h = vec2(1.0, 0.0); bool hit = false;
		for (int i = 0; i < 110; i++) { vec3 p = ro + V * t; h = map(p); if (h.x < 0.0012) { hit = true; break; } t += h.x * 0.8; if (t > 6.0) break; }
		vec3 p = ro + V * t;
		if (!hit || thing == 0 && p.y < -0.02 || !wanted(h.y)) continue;
		vec2 e = vec2(0.0022, 0.0);
		vec3 n = normalize(vec3(map(p + e.xyy).x - map(p - e.xyy).x, map(p + e.yxy).x - map(p - e.yxy).x, map(p + e.yyx).x - map(p - e.yyx).x));
		hits += 1.0;
		if (layer == 1) {
			sum.rgb += vec3(n.x, dot(n, U), 0.0) * 0.5 + 0.5;
			blue += thing > 0 ? (h.y > 10.5 && h.y < 11.5 || h.y > 15.9 && h.y < 16.5 || h.y < 3.5 ? 1.0 : 0.0) : (h.y > 3.5 && h.y < 5.5 || h.y > 6.5 ? 1.0 : 0.0);
			continue;
		}
		if (layer == 3) { sum.rgb += vec3(h.y > 1.8 && h.y < 2.5 ? 1.0 : 0.0, h.y > 1.5 && h.y < 1.8 ? 1.0 : 0.0, h.y > 2.5 && h.y < 3.5 ? 1.0 : 0.0); continue; }
		float gl; vec3 c = paint(h.y, p, n, gl);
		float ao = 0.0, w = 1.0; for (int i = 1; i < 6; i++) { float r = 0.028 * float(i) * float(i) * 0.6 + 0.01; ao += (r - map(p + n * r).x) * w; w *= 0.72; }
		ao = clamp(1.0 - 2.6 * ao, 0.12, 1.0) * (thing == 0 ? mix(0.55, 1.0, smoothstep(-0.02, 0.35, p.y)) : 1.0);
		float sh = shade(p + n * 0.012, S, 2.0), dif = clamp(dot(n, S), 0.0, 1.0);
		vec3 lit = vec3(2.25, 1.98, 1.60) * dif * sh + vec3(0.40, 0.48, 0.62) * ao * (0.55 + 0.45 * n.y) + vec3(0.28, 0.30, 0.16) * ao * clamp(-n.y * 0.6 + 0.4, 0.0, 1.0);
		vec3 H = normalize(S - V);
		c = c * lit + gl * (pow(clamp(dot(n, H), 0.0, 1.0), 26.0) * dif * sh * 0.9 + 0.06 * ao * pow(1.0 - clamp(dot(n, -V), 0.0, 1.0), 3.0));
		sum.rgb += c;
	}
	float N = float(AA * AA);
	if (layer == 2) COLOR = vec4(0, 0, 0, sum.a / N);
	else if (hits < 0.5) COLOR = vec4(0);
	else if (layer == 1) COLOR = vec4(sum.rg / hits, blue / hits, 1.0);
	else if (layer == 3) COLOR = vec4(sum.rgb / hits, 1.0);
	else { vec3 c = sum.rgb / hits; c = c * (1.0 + c * 0.12) / (1.0 + c * 0.62); COLOR = vec4(pow(c, vec3(1.0 / 2.2)), hits / N); }
}
