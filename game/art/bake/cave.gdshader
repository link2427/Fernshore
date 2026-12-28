shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Sculptures for the caves, the ways into them and what people left behind. Same light and view as sculpt.gdshader.
// Metres; x right, y up, z towards the viewer.

uniform int kind = 0;
uniform int layer = 0;           // 0 colour, 1 normals, 2 shadow on the ground
uniform float yaw = 0.0;
uniform float cell = 2.2;
uniform float foot = 0.66;
uniform float seed = 0.0;
uniform float part = 1.0;        // how far a thing is built
uniform vec3 ore = vec3(0.5);
uniform float shine = 0.0;
uniform float floor_at = -0.02;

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


float rnd(float n) { return fract(sin(n * 12.9898 + seed * 7.1) * 43758.5453); }
float cone(vec3 p, float r, float h) { float k = clamp(p.y / h, 0.0, 1.0); return (length(p.xz) - r * pow(1.0 - k, 0.8)) * 0.72 + max(p.y - h, 0.0) * 0.3; }
float box(vec3 p, vec3 b) { return slab(p, b, 0.0); }
float gem(vec3 p, float r, float h) {          // a six-sided crystal
	vec3 q = abs(p); float side = max(q.x * 0.866 + p.z * 0.5, max(q.x * 0.866 - p.z * 0.5, q.z)) - r;
	return max(max(side, p.y - h), (p.y - h * 0.72) * 0.55 + max(q.x * 0.866 + q.z * 0.5, q.z) * 0.8 - r * 0.74) * 0.8;
}
float boulder(vec3 q, vec3 r, float s) {
	float d = egg(q, vec3(0.0), r);
	for (int i = 0; i < 8; i++) { float a = float(i) * 2.4 + s * 5.0; vec3 n = normalize(vec3(cos(a), 0.2 + 0.7 * fract(sin(a * 7.0) * 9.0), sin(a))); d = max(d, dot(q, n) - (0.66 + 0.2 * fract(sin(a * 3.3) * 7.0)) * min(r.x, r.y) * 1.15); }
	return d + 0.045 * (fbm(q * 5.0 + s) - 0.5) + 0.014 * (noise(q * 21.0) - 0.5);
}
// what they are made of: 1 rock 2 ore 3 crystal 4 cap 5 stem 6 ice 7 bone 8 wood 9 rope 10 cloth 11 dark inside 12 earth 13 fish 14 painted rock 15 leather
vec2 map(vec3 p) {
	p.xz = rot(-yaw) * p.xz;
	vec2 r = vec2(1e3, 0.0);
	if (kind == 0) {          // stalagmites
		for (int i = 0; i < 5; i++) { float a = float(i) * 2.4 + seed, k = rnd(float(i)); vec3 c = vec3(cos(a), 0.0, sin(a) * 0.8) * (i == 0 ? 0.0 : 0.30 + 0.22 * k); float h = i == 0 ? 1.25 + 0.4 * rnd(9.0) : 0.35 + 0.5 * k;
			vec3 q = p - c; q.x += 0.05 * sin(q.y * 3.0 + a); float d = cone(q, 0.11 + 0.15 * h, h); d -= 0.018 * sin(q.y * 26.0 + 3.0 * fbm(q * 3.0)) * smoothstep(h, 0.0, q.y); r.x = smin(r.x, d, 0.08); }
		r.x = smin(r.x, egg(p, vec3(0, -0.02, 0), vec3(0.62, 0.12, 0.5)), 0.12) + 0.02 * (fbm(p * 7.0) - 0.5); r.y = 1.0;
	} else if (kind == 1) {   // rock with ore in it
		float d = boulder(p - vec3(0, 0.16, 0), vec3(0.62, 0.52, 0.48), seed);
		d = smin(d, boulder(p - vec3(0.42, 0.05, 0.24), vec3(0.32, 0.28, 0.27), seed + 2.0), 0.03);
		r = vec2(d * 0.8, 1.0);
		for (int i = 0; i < 9; i++) { float a = float(i) * 2.4 + seed * 3.0, u = 0.15 + 0.8 * rnd(float(i) + 20.0); vec3 n = normalize(vec3(cos(a), u * 1.2, sin(a) * 0.9 + 0.25)); vec3 c = vec3(0, 0.14, 0) + n * vec3(0.55, 0.47, 0.43);
			r = pick(r, vec2(boulder(p - c, vec3(0.13, 0.11, 0.12) * (0.7 + 0.7 * rnd(float(i) + 40.0)), float(i)) * 0.8, 2.0)); }
	} else if (kind == 2) {   // crystals
		for (int i = 0; i < 8; i++) { float a = float(i) * 2.4 + seed, k = rnd(float(i)); vec3 c = vec3(cos(a), 0.0, sin(a) * 0.8) * (i == 0 ? 0.0 : 0.12 + 0.30 * k); vec3 q = p - c; float lean = i == 0 ? 0.08 : 0.35 + 0.35 * k;
			q.xy = rot(lean * cos(a)) * q.xy; q.yz = rot(-lean * sin(a)) * q.yz; r = pick(r, vec2(gem(q, i == 0 ? 0.15 : 0.06 + 0.06 * k, i == 0 ? 1.25 : 0.45 + 0.5 * k), 3.0)); }
		r = pick(r, vec2(boulder(p, vec3(0.55, 0.16, 0.45), seed), 1.0));
	} else if (kind == 3) {   // small caps
		for (int i = 0; i < 9; i++) { float a = float(i) * 2.4 + seed, k = rnd(float(i)); vec3 c = vec3(cos(a), 0.0, sin(a) * 0.8) * (0.08 + 0.42 * sqrt(float(i) / 9.0)); float h = 0.16 + 0.42 * k * (1.0 - 0.05 * float(i)), w = 0.09 + 0.11 * k; vec3 t = c + vec3(0.05 * cos(a), h, 0.05 * sin(a));
			r = pick(r, vec2(bone(p, c, t, 0.032, 0.018), 5.0)); float cap = max(egg(p, t, vec3(w, w * 0.75, w)), -(p.y - t.y) - 0.01); r = pick(r, vec2(cap * 0.8, 4.0)); }
	} else if (kind == 4) {   // a tree of a mushroom
		float h = 2.1 + 0.7 * rnd(1.0); vec3 t = vec3(0.16 * cos(seed), h, 0.10);
		float s = smin(bone(p, vec3(0), t, 0.24, 0.13), egg(p, vec3(0), vec3(0.42, 0.22, 0.40)), 0.2); s -= 0.012 * sin(atan(p.z, p.x) * 14.0); r = vec2(s * 0.8, 5.0);
		float w = 1.15 + 0.35 * rnd(2.0); float ang = atan(p.z - t.z, p.x - t.x); vec3 q = p - t; q.y += 0.05 * sin(ang * 5.0 + seed) * length(q.xz);
		float cap = max(egg(q, vec3(0, -0.10, 0), vec3(w, 0.62, w)), -q.y - 0.02); r = pick(r, vec2(cap * 0.75, 4.0));
		for (int i = 0; i < 3; i++) { float a = float(i) * 2.1 + seed; vec3 c = vec3(cos(a) * 0.55, 0.0, sin(a) * 0.45), u = c + vec3(0, 0.35 + 0.3 * rnd(float(i) + 5.0), 0); r = pick(r, vec2(bone(p, c, u, 0.05, 0.03), 5.0)); r = pick(r, vec2(max(egg(p, u, vec3(0.20, 0.13, 0.20)), u.y - p.y - 0.01) * 0.8, 4.0)); }
	} else if (kind == 5) {   // ice
		for (int i = 0; i < 7; i++) { float a = float(i) * 2.4 + seed, k = rnd(float(i)); vec3 c = vec3(cos(a), 0.0, sin(a) * 0.8) * (i == 0 ? 0.0 : 0.18 + 0.32 * k); vec3 q = p - c; q.x += q.y * 0.15 * cos(a); r = pick(r, vec2(cone(q, i == 0 ? 0.22 : 0.09 + 0.08 * k, i == 0 ? 1.35 : 0.4 + 0.6 * k) + 0.02 * (noise(q * 9.0) - 0.5), 6.0)); }
		r.x = smin(r.x, egg(p, vec3(0), vec3(0.6, 0.10, 0.5)), 0.15);
	} else if (kind == 6) {   // bones
		int v = int(seed) % 3; float d = 1e3;
		if (v == 0) { d = bone(p, vec3(-0.9, 0.10, 0.1), vec3(0.9, 0.16, -0.05), 0.07, 0.05) - 0.03 * abs(sin(p.x * 13.0)); for (int i = 0; i < 7; i++) { float x = -0.65 + 0.21 * float(i), k = 1.0 - abs(float(i) - 2.5) * 0.10; for (int s = -1; s < 2; s += 2) { vec3 a = vec3(x, 0.14, 0), b = vec3(x - 0.05, 0.62 * k, float(s) * 0.36 * k), c = vec3(x + 0.05, 0.25 * k, float(s) * 0.55 * k); d = min(d, min(bone(p, a, b, 0.035, 0.03), bone(p, b, c, 0.03, 0.014))); } } }
		else if (v == 1) { d = smin(egg(p, vec3(-0.15, 0.24, 0), vec3(0.32, 0.25, 0.24)), egg(p, vec3(0.28, 0.16, 0.05), vec3(0.42, 0.14, 0.15)), 0.12); d = max(d, -egg(p, vec3(0.02, 0.32, 0.20), vec3(0.09, 0.08, 0.1))); d = max(d, -egg(p, vec3(-0.28, 0.27, 0.2), vec3(0.10, 0.09, 0.1))); d = max(d, -egg(p, vec3(0.55, 0.2, 0.16), vec3(0.06, 0.04, 0.1))); for (int i = 0; i < 6; i++) d = min(d, bone(p, vec3(0.15 + 0.08 * float(i), 0.10, 0.17), vec3(0.16 + 0.08 * float(i), 0.0, 0.19), 0.022, 0.006)); d = min(d, bone(p, vec3(-0.6, 0.05, 0.3), vec3(0.0, 0.05, 0.5), 0.04, 0.04)); }
		else for (int i = 0; i < 9; i++) { float a = float(i) * 1.7, k = rnd(float(i)); vec3 c = vec3(cos(a * 2.0) * 0.45 * k, 0.05 + 0.035 * float(i % 3), sin(a * 2.0) * 0.38 * k), w = vec3(cos(a), 0.12 * k, sin(a)) * (0.18 + 0.18 * k); d = min(d, bone(p, c - w, c + w, 0.032, 0.026)); d = min(d, min(ball(p, c - w, 0.05), ball(p, c + w, 0.045))); }
		r = vec2(d * 0.9, 7.0);
	} else if (kind == 7) {   // the mouth of a cave: a heap of rock with a dark opening towards us
		float d = boulder(p - vec3(0, 0.7, -0.7), vec3(2.3, 2.0, 1.5), 1.0 + seed); d = smin(d, boulder(p - vec3(-1.6, 0.2, 0.2), vec3(1.0, 1.1, 0.9), 2.0), 0.1); d = smin(d, boulder(p - vec3(1.65, 0.1, 0.15), vec3(1.0, 0.95, 0.9), 3.5), 0.1); d = smin(d, boulder(p - vec3(0.3, 0.0, -1.5), vec3(2.2, 1.3, 1.0), 5.0), 0.2);
		float hole = smin(bone(p, vec3(0, 0.25, 2.2), vec3(0, 0.45, -1.1), 0.86, 0.80), box(p - vec3(0, 0.0, 0.8), vec3(0.72, 0.5, 1.9)), 0.2) + 0.12 * (fbm(p * 3.0) - 0.5);
		r = vec2(max(d, -hole) * 0.8, 1.0); if (-hole > d - 0.02 && p.z < 0.55) r.y = 11.0;
		r = pick(r, vec2(max(p.y + 0.01, max(hole + 0.05, p.z - 0.75 - 0.15 * fbm(p * 4.0))), 11.0));
		for (int i = 0; i < 6; i++) { float a = float(i) * 1.9; r = pick(r, vec2(boulder(p - vec3(cos(a) * 2.0, 0.02, 0.9 + 0.5 * sin(a)), vec3(0.22, 0.16, 0.2) * (0.6 + rnd(float(i))), float(i)), 1.0)); }
	} else if (kind == 8 || kind == 9) {   // a hole in the floor; 9 has steps
		float a = atan(p.z, p.x), w = 1.0 + 0.10 * sin(a * 3.0 + seed) + 0.06 * sin(a * 7.0);
		float in_ = length(p.xz * vec2(1.0, 1.15)) - w; float d = max(p.y - 0.10 * smoothstep(0.7, 0.0, in_) + 0.05 * fbm(p * 5.0), -in_ * 0.8); d = max(d, in_ - 0.75 + 0.3 * fbm(p * 2.0));
		r = vec2(max(d, -p.y - 3.0) * 0.8, in_ < 0.02 && p.y < -0.05 ? 11.0 : 1.0);
		for (int i = 0; i < 12; i++) { float b = float(i) * 0.524; r = pick(r, vec2(boulder(p - vec3(cos(b), 0.05, sin(b) * 0.88) * (1.18 + 0.1 * rnd(float(i))), vec3(0.24, 0.17, 0.20) * (0.7 + 0.6 * rnd(float(i) + 7.0)), float(i)) * 0.9, 1.0)); }
		if (kind == 9) for (int i = 0; i < 5; i++) r = pick(r, vec2(box(p - vec3(0, -0.12 - 0.24 * float(i), 0.62 - 0.30 * float(i)), vec3(0.62 - 0.05 * float(i), 0.12, 0.2)) - 0.03 * fbm(p * 6.0), 1.0));
	} else if (kind == 10) {  // fallen rocks
		for (int i = 0; i < 9; i++) { float a = float(i) * 2.4 + seed, k = rnd(float(i)); vec3 c = vec3(cos(a), 0.0, sin(a) * 0.8) * 0.75 * sqrt(float(i) / 9.0); c.y = 0.12 + (i < 3 ? 0.32 : 0.0); r = pick(r, vec2(boulder(p - c, vec3(0.44, 0.36, 0.38) * (0.65 + 0.5 * k), float(i) + seed) * 0.85, 1.0)); }
	} else if (kind == 11) {  // a post with rope round it
		r = vec2(bone(p, vec3(0, -0.1, 0), vec3(0.05, 0.62, 0), 0.075, 0.06) - 0.01 * noise(p * vec3(30, 6, 30)), 8.0);
		for (int i = 0; i < 4; i++) { vec3 q = p - vec3(0.02, 0.26 + 0.05 * float(i), 0); r = pick(r, vec2(length(vec2(length(q.xz) - 0.085, q.y)) - 0.028, 9.0)); }
		for (int i = 0; i < 5; i++) { float a = float(i) * 1.256; r = pick(r, vec2(boulder(p - vec3(cos(a) * 0.2, 0.0, sin(a) * 0.2), vec3(0.14), float(i)), 1.0)); }
		r = pick(r, vec2(length(vec2(length(p.xz - vec2(0.35, 0.18)) - 0.15, p.y - 0.03)) - 0.032, 9.0));
	} else if (kind == 12) {  // pale fish
		for (int i = 0; i < 3; i++) { float a = 0.5 + float(i) * 0.5 + seed; vec3 q = p - vec3(-0.35 + 0.35 * float(i), 0.03, 0.22 * sin(float(i) * 2.4)); q.xz = rot(a) * q.xz; float d = smin(egg(q, vec3(0), vec3(0.20, 0.05, 0.06)), egg(q, vec3(-0.22, 0, 0), vec3(0.07, 0.012, 0.075)), 0.04); r = pick(r, vec2(d, 13.0)); }
	} else if (kind == 13) {  // what is left of a tent, a chest and a fire
		float cloth = 1e3; vec3 q = p - vec3(-0.35, 0, -0.35); float sag = 0.12 * sin(q.z * 2.4 + 1.0) + 0.05 * fbm(q * 3.0);
		cloth = abs(q.y - (0.95 - sag - abs(q.x) * 0.95)) * 0.62 - 0.015; cloth = max(cloth, box(q - vec3(0, 0.5, 0), vec3(0.95 + 0.2 * fbm(q * 4.0), 0.7, 0.95))); cloth = max(cloth, -(length(q - vec3(0.62, 0.35, 0.3)) - 0.30 - 0.1 * noise(q * 7.0)));
		r = pick(r, vec2(cloth, 10.0)); r = pick(r, vec2(bone(p, vec3(-0.35, 0, 0.65), vec3(-0.35, 1.08, 0.62), 0.035, 0.03), 8.0)); r = pick(r, vec2(bone(p, vec3(-0.45, 0, -1.3), vec3(-0.15, 0.85, -1.2), 0.035, 0.03), 8.0));
		vec3 b = p - vec3(0.95, 0.17, 0.25); b.xz = rot(0.4) * b.xz; r = pick(r, vec2(slab(b, vec3(0.28, 0.15, 0.17), 0.02), 8.0)); vec3 lid = b - vec3(0, 0.28, -0.26); lid.yz = rot(-0.9) * lid.yz; r = pick(r, vec2(slab(lid, vec3(0.28, 0.02, 0.17), 0.015), 8.0));
		for (int i = 0; i < 8; i++) { float a = float(i) * 0.785; r = pick(r, vec2(boulder(p - vec3(0.45 + cos(a) * 0.27, 0.02, 1.05 + sin(a) * 0.27), vec3(0.10), float(i)), 1.0)); }
	} else if (kind == 14 || kind == 16) {   // a hull: 14 broken on the beach, 16 the ship somebody is building (part says how far)
		vec3 q = p; if (kind == 14) { q.xy = rot(0.30) * q.xy; q.y += 0.15; }
		float z = q.x / 3.3, w = 1.05 * sqrt(max(0.0, 1.0 - pow(abs(z), 2.6))), top = 1.05 + 0.45 * z * z; float d;
		float keel = bone(q, vec3(-3.2, 0.12, 0), vec3(3.2, 0.12, 0), 0.10, 0.10); keel = min(keel, bone(q, vec3(3.1, 0.1, 0), vec3(3.55, 1.75, 0), 0.10, 0.07)); r = vec2(keel, 8.0);
		float prof = w * sqrt(clamp(q.y / 1.1, 0.0, 1.0)); float skin = (abs(abs(q.z) - prof) - 0.045) * 0.6;
		float ribs = max(skin, abs(fract(q.x * 1.6) - 0.5) / 1.6 - 0.055); ribs = max(ribs, max(q.y - top, abs(z) - 0.97)); ribs = max(ribs, 0.05 - q.y); if (kind == 14 || part > 0.2) r = pick(r, vec2(ribs, 8.0));
		float up = kind == 14 ? 0.62 + 0.5 * fbm(vec3(q.x * 1.7, 0.0, sign(q.z) * 3.0)) - 0.35 * smoothstep(-0.2, 0.9, z) : (part - 0.4) * 2.2; float plank = max(skin - 0.02 + 0.012 * smoothstep(0.4, 0.5, abs(fract(q.y * 5.0) - 0.5)), max(max(q.y - min(top, up), 0.05 - q.y), abs(z) - 0.985)); if (kind == 14) plank = max(plank, -(length(q.xy - vec2(0.7, 0.45)) - 0.38 - 0.15 * noise(q * 5.0))); if (kind == 14 || part > 0.4) r = pick(r, vec2(plank, 8.0));
		if (kind == 16 && part > 0.7) { r = pick(r, vec2(max(box(q - vec3(0, 0.78, 0), vec3(2.8, 0.03, 1.0)), (abs(q.z) - w) * 0.6), 8.0)); }
		if (kind == 16 && part > 0.8) { r = pick(r, vec2(bone(q, vec3(0.4, 0.1, 0), vec3(0.4, 5.2, 0), 0.10, 0.06), 8.0)); r = pick(r, vec2(bone(q, vec3(0.4, 1.7, 0), vec3(-2.3, 1.75, 0.25), 0.06, 0.05), 8.0)); }
		if (kind == 16 && part > 0.95) { float s = clamp((q.y - 1.8) / 3.1, 0.0, 1.0); float sail = max(abs(q.z - 0.28 * sin(3.1 * s) * smoothstep(0.4, -1.4, q.x)) * 0.7 - 0.02, max(max(-(q.x + 2.2 * (1.0 - s) - 0.35), q.x - 0.32), max(1.8 - q.y, q.y - 4.95))); r = pick(r, vec2(sail * 0.8, 10.0)); }
		if (kind == 14) { r = pick(r, vec2(bone(p, vec3(-1.2, 0.05, 1.5), vec3(1.6, 0.10, 2.1), 0.10, 0.06), 8.0)); r = pick(r, vec2(slab(p - vec3(2.5, 0.12, 1.6), vec3(0.24, 0.17, 0.2), 0.02), 8.0)); r.x = max(r.x, -p.y - 0.02 + 0.06 * fbm(p * 2.0)); }
	} else if (kind == 15) {  // a grave: stones along the edge and a marker
		r = vec2(egg(p, vec3(0, -0.02, 0), vec3(0.42, 0.20, 0.85)) + 0.03 * fbm(p * 9.0), 12.0);
		for (int i = 0; i < 14; i++) { float a = float(i) * 0.449; r = pick(r, vec2(boulder(p - vec3(cos(a) * 0.46, 0.03, sin(a) * 0.90), vec3(0.13, 0.11, 0.13) * (0.8 + 0.5 * rnd(float(i))), float(i)), 1.0)); }
		r = pick(r, vec2(bone(p, vec3(0, 0, -0.85), vec3(0.03, 1.0, -0.88), 0.045, 0.04), 8.0)); r = pick(r, vec2(bone(p, vec3(-0.30, 0.72, -0.84), vec3(0.32, 0.76, -0.84), 0.04, 0.036), 8.0)); r = pick(r, vec2(length(vec2(length(p.xy - vec2(0.01, 0.74)) - 0.07, p.z + 0.83)) - 0.03, 9.0));
	} else if (kind == 17) {  // somebody who sat down against the wall and stayed
		vec3 h = vec3(0.0, 0.72, -0.12); float d = max(egg(p, h, vec3(0.105, 0.13, 0.12)), -min(ball(p, h + vec3(0.04, 0.0, 0.11), 0.032), ball(p, h + vec3(-0.04, 0.0, 0.11), 0.032)));
		d = min(d, bone(p, vec3(0, 0.08, -0.15), vec3(0, 0.6, -0.17), 0.035, 0.03)); for (int i = 0; i < 5; i++) { float y = 0.28 + 0.065 * float(i); d = min(d, length(vec2(length((p - vec3(0, y, -0.09)).xz * vec2(1.0, 1.4)) - 0.125, p.y - y)) - 0.013); }
		for (int s = -1; s < 2; s += 2) { float k = float(s); d = min(d, min(bone(p, vec3(k * 0.08, 0.08, -0.12), vec3(k * 0.20, 0.36, 0.28), 0.035, 0.03), bone(p, vec3(k * 0.20, 0.36, 0.28), vec3(k * 0.17, 0.03, 0.55), 0.03, 0.025))); d = min(d, min(bone(p, vec3(k * 0.15, 0.55, -0.12), vec3(k * 0.24, 0.28, -0.02), 0.026, 0.022), bone(p, vec3(k * 0.24, 0.28, -0.02), vec3(k * 0.08, 0.20, 0.20), 0.022, 0.018))); }
		r = vec2(d, 7.0); r = pick(r, vec2(slab(p - vec3(0.02, 0.19, 0.24), vec3(0.11, 0.018, 0.08), 0.008), 15.0)); r = pick(r, vec2(egg(p, vec3(0.55, 0.12, 0.15), vec3(0.22, 0.17, 0.13)), 15.0)); r = pick(r, vec2(bone(p, vec3(-0.45, 0.02, 0.1), vec3(-0.6, 0.03, 0.55), 0.03, 0.02), 8.0));
		r = pick(r, vec2(max(abs(length((p - vec3(0, 0.3, -0.1)) * vec3(1.0, 0.8, 1.2)) - 0.23) - 0.012, max(p.y - 0.42 + 0.2 * noise(p * 9.0), -p.z - 0.1)), 10.0));
	} else if (kind == 18) {  // a painted rock face
		float d = boulder(p - vec3(0, 0.55, -0.1), vec3(1.5, 1.35, 0.55), 1.3 + seed); d = max(d, p.z - 0.22 - 0.03 * fbm(p * 3.0)); r = vec2(d * 0.85, p.z > 0.10 ? 14.0 : 1.0);
		for (int i = 0; i < 6; i++) r = pick(r, vec2(boulder(p - vec3(-1.2 + 0.5 * float(i), 0.0, 0.35 + 0.1 * rnd(float(i))), vec3(0.18, 0.13, 0.15), float(i)), 1.0));
	} else if (kind == 19) {  // cut-off stems
		for (int i = 0; i < 6; i++) { float a = float(i) * 2.4 + seed; vec3 c = vec3(cos(a), 0.0, sin(a) * 0.8) * 0.4 * rnd(float(i)); r = pick(r, vec2(bone(p, c, c + vec3(0, 0.05, 0), 0.03, 0.025), 5.0)); }
	} else if (kind == 20) {  // worked-out rock
		for (int i = 0; i < 7; i++) { float a = float(i) * 2.4 + seed; r = pick(r, vec2(boulder(p - vec3(cos(a), 0.03, sin(a) * 0.8) * 0.5 * rnd(float(i) + 3.0), vec3(0.20, 0.13, 0.17) * (0.6 + rnd(float(i))), float(i)), 1.0)); }
	}
	return r;
}
float beast(vec2 q, float s) { q /= s; float d = length((q - vec2(0, 0.02)) * vec2(0.55, 1.0)) - 0.10; vec3 p = vec3(q, 0.0); d = min(d, bone(p, vec3(0.13, 0.05, 0), vec3(0.27, 0.19, 0), 0.035, 0.022)); d = min(d, bone(p, vec3(0.27, 0.19, 0), vec3(0.36, 0.17, 0), 0.03, 0.012)); d = min(d, bone(p, vec3(-0.14, 0.03, 0), vec3(-0.40, 0.10, 0), 0.035, 0.006)); d = min(d, min(bone(p, vec3(-0.05, -0.04, 0), vec3(-0.09, -0.22, 0), 0.03, 0.012), bone(p, vec3(0.06, -0.04, 0), vec3(0.09, -0.22, 0), 0.03, 0.012))); return d * s; }
float man(vec2 q, float s) { q /= s; vec3 p = vec3(q, 0.0); float d = length(q - vec2(0, 0.17)) - 0.035; d = min(d, bone(p, vec3(0, 0.12, 0), vec3(0, -0.02, 0), 0.018, 0.014)); d = min(d, min(bone(p, vec3(0, -0.02, 0), vec3(-0.06, -0.18, 0), 0.013, 0.008), bone(p, vec3(0, -0.02, 0), vec3(0.06, -0.18, 0), 0.013, 0.008))); d = min(d, min(bone(p, vec3(0, 0.10, 0), vec3(-0.10, 0.02, 0), 0.010, 0.006), bone(p, vec3(0, 0.10, 0), vec3(0.11, 0.14, 0), 0.010, 0.006))); return d * s; }
vec3 paint(float m, vec3 p, vec3 n, out float gloss, inout vec3 own) {
	gloss = 0.10; vec3 q = p; q.xz = rot(-yaw) * q.xz; float f = fbm(q * 9.0);
	if (m < 1.5 || (m > 13.5 && m < 14.5)) {
		vec3 c = mix(vec3(0.13, 0.125, 0.125), vec3(0.33, 0.31, 0.29), fbm(q * 4.0 + seed)); c *= 0.75 + 0.5 * noise(q * 38.0); c = mix(c, c * vec3(1.25, 1.0, 0.75), smoothstep(0.5, 0.7, fbm(q * 2.3 + 4.0)) * 0.6);
		if (kind == 0) c = mix(c * 1.1, vec3(0.42, 0.36, 0.29), 0.45 + 0.25 * sin(q.y * 26.0 + 3.0 * f));
		if (kind == 7) c = mix(c, vec3(0.09, 0.13, 0.035), smoothstep(0.55, 0.8, n.y * 0.6 + fbm(q * 3.0 + 9.0) * 0.7) * 0.9);
		if (m > 13.5) {
			c = mix(c, vec3(0.36, 0.31, 0.25), 0.55); vec2 u = q.xy - vec2(0.0, 0.62); float v = seed;
			float red = min(beast(u - vec2(-0.45, 0.20), 1.15), beast(vec2(-u.x, u.y) - vec2(-0.48, -0.10), 1.35 + 0.3 * v)); red = min(red, beast(u - vec2(0.55, 0.42), 0.7));
			float black = 1e3; for (int i = 0; i < 6; i++) black = min(black, man(u - vec2(-0.85 + 0.22 * float(i), -0.34 + 0.03 * sin(float(i) * 3.0)), 0.75)); black = min(black, abs(length(u - vec2(-0.02, 0.42)) - 0.13) - 0.012);
			float wear_ = 0.55 + 0.45 * smoothstep(0.35, 0.55, fbm(q * 11.0 + 2.0)); c = mix(c, vec3(0.36, 0.075, 0.03), smoothstep(0.012, -0.012, red) * wear_); c = mix(c, vec3(0.03, 0.022, 0.02), smoothstep(0.010, -0.008, black) * wear_);
		}
		return c;
	}
	if (m < 2.5) { gloss = 0.15 + shine; float v = noise(q * 24.0); vec3 c = ore * (0.55 + 0.9 * v); return mix(c, vec3(dot(c, vec3(0.33))) * 0.5, 0.25 * f); }
	if (m < 3.5) { gloss = 1.0; vec3 c = mix(vec3(0.20, 0.10, 0.42), vec3(0.55, 0.42, 0.85), smoothstep(0.0, 1.0, q.y + 0.4 * f)); own = c * (0.10 + 0.5 * pow(1.0 - abs(n.z * 0.64 + n.y * 0.76), 2.0)); return c; }
	if (m < 4.5) { gloss = 0.35; float un = smoothstep(0.1, -0.3, n.y); float dots = smoothstep(0.60, 0.72, noise(q * (kind == 4 ? 9.0 : 34.0))); vec3 c = kind == 4 ? mix(vec3(0.10, 0.16, 0.30), vec3(0.20, 0.34, 0.50), f) : mix(vec3(0.06, 0.26, 0.25), vec3(0.18, 0.50, 0.42), f); own = (kind == 4 ? vec3(0.10, 0.45, 0.75) : vec3(0.08, 0.80, 0.62)) * (0.12 + 0.55 * dots + 0.8 * un); return c; }
	if (m < 5.5) { own = vec3(0.02, 0.06, 0.07) * smoothstep(0.3, 1.0, q.y / (kind == 4 ? 2.2 : 0.4)); return mix(vec3(0.30, 0.28, 0.24), vec3(0.50, 0.48, 0.42), noise(q * vec3(40, 5, 40))); }
	if (m < 6.5) { gloss = 1.0; vec3 c = mix(vec3(0.28, 0.46, 0.60), vec3(0.66, 0.80, 0.88), fbm(q * 6.0)); own = c * 0.10; return c; }
	if (m < 7.5) { gloss = 0.18; return mix(vec3(0.33, 0.27, 0.18), vec3(0.62, 0.55, 0.42), f * 0.8 + 0.3 * n.y) * (0.8 + 0.3 * noise(q * 40.0)); }
	if (m < 8.5) { vec3 g = kind == 14 || kind == 16 ? vec3(6, 60, 60) : vec3(50, 9, 50); vec3 c = mix(vec3(0.15, 0.105, 0.07), vec3(0.36, 0.27, 0.18), noise(q * g)); if (kind == 14 || kind == 13) c = mix(c, vec3(dot(c, vec3(0.36))), 0.55); if (kind == 14) c = mix(c, vec3(0.08, 0.11, 0.05), smoothstep(0.45, 0.1, q.y) * 0.6 * f * 1.5); return c * (0.85 + 0.3 * smoothstep(0.42, 0.48, abs(fract(q.y * 5.0) - 0.5)) * -1.0 + 0.1); }
	if (m < 9.5) return vec3(0.42, 0.33, 0.19) * (0.6 + 0.6 * step(0.5, fract((q.x + q.y + q.z) * 16.0)));
	if (m < 10.5) { vec3 c = vec3(0.46, 0.41, 0.31) * (0.65 + 0.6 * f + 0.08 * sin(q.x * 200.0) * sin(q.y * 200.0)); return mix(c, vec3(0.13, 0.12, 0.08), kind == 16 ? 0.0 : smoothstep(0.5, 0.75, fbm(q * 3.0 + 7.0)) * 0.7); }
	if (m < 11.5) return vec3(0.02, 0.02, 0.022) * smoothstep(-1.2, 0.2, q.y) * (kind == 7 ? 0.8 : 1.5);
	if (m < 12.5) return mix(vec3(0.13, 0.09, 0.055), vec3(0.22, 0.17, 0.10), f) * (0.7 + 0.6 * noise(q * 30.0));
	if (m < 13.5) { gloss = 0.8; own = vec3(0.05, 0.07, 0.08); return vec3(0.72, 0.66, 0.66) * (0.8 + 0.3 * f); }
	gloss = 0.2; return mix(vec3(0.14, 0.075, 0.035), vec3(0.27, 0.15, 0.07), f);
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
		ro -= V * 6.0; float t = 0.0; vec2 h = vec2(1.0, 0.0); bool hit = false;
		for (int i = 0; i < 170; i++) { vec3 p = ro + V * t; h = map(p); if (h.x < 0.0012) { hit = true; break; } t += h.x * 0.8; if (t > 12.0) break; }
		vec3 p = ro + V * t;
		if (!hit || p.y < floor_at) continue;
		if ((kind == 8 || kind == 9) && p.y < -0.06) { float a = atan(p.z, p.x); if (length(p.xz * vec2(1.0, 1.15)) > 1.04 + 0.10 * sin(a * 3.0 + seed) + 0.06 * sin(a * 7.0)) continue; }
		vec2 e = vec2(0.0022, 0.0);
		vec3 n = normalize(vec3(map(p + e.xyy).x - map(p - e.xyy).x, map(p + e.yxy).x - map(p - e.yxy).x, map(p + e.yyx).x - map(p - e.yyx).x));
		hits += 1.0;
		if (layer == 1) { sum.rgb += vec3(n.x, dot(n, U), 0.0) * 0.5 + 0.5; continue; }
		float gl; vec3 own = vec3(0.0); vec3 c = paint(h.y, p, n, gl, own);
		float ao = 0.0, w = 1.0; for (int i = 1; i < 6; i++) { float r = 0.028 * float(i) * float(i) * 0.6 + 0.01; ao += (r - map(p + n * r).x) * w; w *= 0.72; }
		ao = clamp(1.0 - 2.6 * ao, 0.12, 1.0) * mix(0.55, 1.0, smoothstep(-0.02, 0.35, p.y));
		float sh = shade(p + n * 0.012, S, 2.5), dif = clamp(dot(n, S), 0.0, 1.0);
		vec3 lit = vec3(2.25, 1.98, 1.60) * dif * sh + vec3(0.40, 0.48, 0.62) * ao * (0.55 + 0.45 * n.y) + vec3(0.28, 0.30, 0.16) * ao * clamp(-n.y * 0.6 + 0.4, 0.0, 1.0);
		vec3 H = normalize(S - V);
		c = c * lit + gl * (pow(clamp(dot(n, H), 0.0, 1.0), 26.0) * dif * sh * 0.9 + 0.06 * ao * pow(1.0 - clamp(dot(n, -V), 0.0, 1.0), 3.0));
		sum.rgb += c + own;
	}
	float N = float(AA * AA);
	if (layer == 2) COLOR = vec4(0, 0, 0, sum.a / N);
	else if (hits < 0.5) COLOR = vec4(0);
	else if (layer == 1) COLOR = vec4(sum.rg / hits, cloth / hits, 1.0);
	else { vec3 c = sum.rgb / hits; c = c * (1.0 + c * 0.12) / (1.0 + c * 0.62); COLOR = vec4(pow(c, vec3(1.0 / 2.2)), hits / N); }
}
