shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Things people make, put together from simple shapes that made.gd hands over. Same view and light as sculpt.gdshader.

const int MOST = 150;
uniform int count = 0;
uniform vec4 pa[150];      // a or middle, shape: 0 rod 1 box 2 egg 3 tube 4 ring 5 plank 6 blade
uniform vec4 pb[150];      // b or size, how softly it melts into the rest (below 0: cuts away)
uniform vec4 pc[150];      // thickness a, thickness b, pattern, gloss
uniform vec4 pd[150];      // turn (quaternion) or which way is up
uniform vec4 pe[150];      // colour, glow
uniform int layer = 0;     // 0 colour, 1 normals, 2 shadow on the ground
uniform float elev = 0.87;
uniform vec2 cell = vec2(2.0);
uniform vec2 mid = vec2(0.5, 0.7);      // where the ground point is
uniform float grain = 1.0;      // size of the patterns
uniform bool ground = true;
uniform vec3 SUN = vec3(-0.50, 0.98, 0.34);

float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x) {
	vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float fbm(vec3 p) { return noise(p) * 0.5 + noise(p * 2.1) * 0.27 + noise(p * 4.3) * 0.14 + noise(p * 8.7) * 0.08; }
vec3 spin(vec4 q, vec3 v) { return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v); }

// the point as the shape sees it: x along it, y up
vec3 local(int i, vec3 p) {
	int t = int(pa[i].w); vec3 q = p - pa[i].xyz;
	if (t == 1 || t == 2) return spin(vec4(-pd[i].xyz, pd[i].w), q);
	if (t == 4) { vec3 n = normalize(pb[i].xyz); vec3 u = normalize(cross(n, vec3(0.31, 0.92, 0.2))); vec3 v = cross(n, u); float a = atan(dot(q, v), dot(q, u)); return vec3(a * pc[i].x, dot(q, n), length(q - n * dot(q, n)) - pc[i].x); }
	vec3 d = normalize(pb[i].xyz - pa[i].xyz); vec3 up = normalize(pd[i].xyz - d * dot(pd[i].xyz, d)); return vec3(dot(q, d), dot(q, up), dot(q, cross(d, up)));
}
float one(int i, vec3 p) {
	int t = int(pa[i].w);
	if (t == 0) { vec3 q = p - pa[i].xyz, d = pb[i].xyz - pa[i].xyz; float h = clamp(dot(q, d) / dot(d, d), 0.0, 1.0); return length(q - d * h) - mix(pc[i].x, pc[i].y, h); }
	vec3 q = local(i, p);
	if (t == 1) { vec3 e = abs(q) - pb[i].xyz + pc[i].x; return length(max(e, 0.0)) + min(max(e.x, max(e.y, e.z)), 0.0) - pc[i].x; }
	if (t == 2) { vec3 r = pb[i].xyz; float k0 = length(q / r), k1 = length(q / (r * r)); return k0 * (k0 - 1.0) / max(k1, 1e-4); }
	float l = length(pb[i].xyz - pa[i].xyz);
	if (t == 3) { float r = mix(pc[i].x, pc[i].y, clamp(q.x / l, 0.0, 1.0)); vec2 e = vec2((length(q.yz) - r) * 0.95, abs(q.x - l * 0.5) - l * 0.5); return length(max(e, 0.0)) + min(max(e.x, e.y), 0.0) - 0.004; }
	if (t == 4) return length(q.yz) - pc[i].y;
	if (t == 5) { vec3 e = abs(q - vec3(l * 0.5, 0, 0)) - vec3(l * 0.5, pc[i].y, pc[i].x) + 0.006; return length(max(e, 0.0)) + min(max(e.x, max(e.y, e.z)), 0.0) - 0.006; }
	float h = clamp(q.x / l, 0.0, 1.0);      // a leaf or blade: widest at a third, sharp at the end
	float w = pc[i].x * pow(max(h, 0.0001), 0.45) * (1.0 - pow(h, 2.2)) * 1.55;
	vec3 e = vec3(max(-q.x, q.x - l), abs(q.y), abs(q.z));
	return max(max((e.z - w) * 0.62, e.y - pc[i].y * (1.0 - 0.75 * clamp(e.z / max(w, 0.001), 0.0, 1.0))), e.x) * 0.8;
}
float bump(int i, vec3 p) {
	float s = pc[i].z; if (s < 0.5) return 0.0;
	vec3 q = local(i, p) / grain;
	if (s < 1.5) return 0.004 * noise(q * vec3(7, 55, 55)) * grain;                                   // wood
	if (s < 2.5) return 0.028 * noise(q * vec3(5, 42, 42)) * grain;                                   // straw
	if (s < 3.5) return (0.05 * fbm(p / grain * 4.5) + 0.012 * noise(p / grain * 21.0)) * grain;      // rock
	if (s < 4.5) return 0.003 * sin(q.x * 150.0) * sin(q.z * 150.0 + q.y * 150.0) * grain;            // cloth
	if (s < 5.5) return 0.003 * noise(q * 22.0) * grain;                                              // metal
	if (s < 6.5) return 0.012 * fbm(q * 8.0) * grain;                                                 // soft: meat, clay, skin
	if (s < 7.5) return 0.030 * noise(q * vec3(6, 26, 26)) * grain;                                   // bark
	if (s < 8.5) return 0.0;                                                                          // glassy
	if (s < 9.5) return 0.030 * noise(p / grain * vec3(38, 16, 38)) * grain;                          // fur
	if (s < 10.5) return 0.010 * sin(q.x * 62.0 + 3.0 * sign(q.y)) * grain;                           // twisted rope
	if (s < 11.5) return (0.05 * fbm(p / grain * 7.0) + 0.02 * noise(p / grain * 34.0)) * grain;      // earth
	return 0.006 * abs(sin(q.x * 40.0)) * grain + 0.004 * abs(sin(q.z * 40.0)) * grain;               // 12 basket
}
vec2 map(vec3 p) {
	float d = 1e3; int m = 0;
	for (int i = 0; i < count; i++) {
		float n = one(i, p), k = pb[i].w;
		if (k < 0.0) { if (-n > d) { d = -n; m = i; } continue; }
		if (n < d) m = i;
		float h = max(k - abs(d - n), 0.0) / max(k, 1e-4);
		d = min(d, n) - h * h * k * 0.25;
	}
	if (d < 0.07 * grain) d -= bump(m, p);
	return vec2(d, float(m));
}
vec3 paint(int i, vec3 p, vec3 n) {
	float s = pc[i].z; vec3 q = local(i, p) / grain, w = p / grain; vec3 c = pe[i].rgb; float f = fbm(w * 7.0 + float(i) * 3.7);
	float own = 0.86 + 0.28 * hash(vec3(float(i) * 1.7, 3.1, 0.4));
	if (s < 0.5) return c * (0.92 + 0.16 * f);
	c *= own;
	if (s < 1.5) return c * (0.62 + 0.75 * noise(q * vec3(5, 48, 48)));
	if (s < 2.5) return c * (0.45 + 1.0 * noise(q * vec3(5, 42, 42)));
	if (s < 3.5) { c *= 0.62 + 0.75 * f; c = mix(c, vec3(0.42, 0.42, 0.33), smoothstep(0.55, 0.75, fbm(w * 12.0)) * 0.2); return c; }
	if (s < 4.5) return c * (0.80 + 0.14 * sin(q.x * 150.0) * sin(q.z * 150.0 + q.y * 150.0) + 0.2 * f);
	if (s < 5.5) return c * (0.75 + 0.5 * f);
	if (s < 6.5) return c * (0.70 + 0.6 * f);
	if (s < 7.5) return c * (0.42 + 1.0 * noise(q * vec3(6, 26, 26)));
	if (s < 8.5) return c * (0.75 + 0.5 * noise(w * 9.0));
	if (s < 9.5) return c * (0.50 + 0.95 * noise(w * vec3(38, 16, 38)));
	if (s < 10.5) return c * (0.72 + 0.35 * sin(q.x * 62.0 + 3.0 * sign(q.y)));
	if (s < 11.5) return c * (0.55 + 0.9 * noise(w * 30.0));
	return c * (0.55 + 0.55 * abs(sin(q.x * 40.0)) * (0.5 + abs(cos(q.z * 40.0))));
}
float shade(vec3 p, vec3 d, float far) { float r = 1.0, t = 0.03; for (int i = 0; i < 70; i++) { float h = map(p + d * t).x; r = min(r, 9.0 * h / t); t += clamp(h, 0.014, 0.35); if (r < 0.005 || t > far) break; } return clamp(r, 0.0, 1.0); }

void fragment() {
	vec3 V = normalize(vec3(0, -sin(elev), -cos(elev))), U = vec3(0, cos(elev), -sin(elev)), S = normalize(SUN);
	vec2 px = vec2(abs(dFdx(UV.x)), abs(dFdy(UV.y)));
	vec4 sum = vec4(0); float hits = 0.0;
	const int AA = 3;
	for (int k = 0; k < AA * AA; k++) {
		vec2 uv = UV + ((vec2(float(k % AA), float(k / AA)) + 0.5) / float(AA) - 0.5) * px;
		vec2 s = vec2(uv.x - mid.x, mid.y - uv.y) * cell;
		vec3 ro = vec3(s.x, 0, 0) + U * s.y;
		if (layer == 2) { vec3 g = ro + V * (ro.y / sin(elev)); sum.a += 1.0 - shade(g + vec3(0, 0.01, 0), S, 7.0); continue; }
		ro -= V * 7.0; float t = 0.0; vec2 h = vec2(1.0, 0.0); bool hit = false;
		for (int i = 0; i < 120; i++) { h = map(ro + V * t); if (h.x < 0.0015) { hit = true; break; } t += h.x * 0.82; if (t > 14.0) break; }
		vec3 p = ro + V * t;
		if (!hit || (ground && p.y < -0.02)) continue;
		vec2 e = vec2(0.003, 0.0);
		vec3 n = normalize(vec3(map(p + e.xyy).x - map(p - e.xyy).x, map(p + e.yxy).x - map(p - e.yxy).x, map(p + e.yyx).x - map(p - e.yyx).x));
		hits += 1.0;
		if (layer == 1) { sum.rgb += vec3(n.x, dot(n, U), 0.0) * 0.5 + 0.5; continue; }
		int m = int(h.y + 0.5); vec3 c = paint(m, p, n); float gl = pc[m].w;
		float ao = 0.0, w = 1.0; for (int i = 1; i < 6; i++) { float r = 0.028 * float(i) * float(i) * 0.6 + 0.01; ao += (r - map(p + n * r).x) * w; w *= 0.72; }
		ao = clamp(1.0 - 2.4 * ao, 0.14, 1.0); if (ground) ao *= mix(0.55, 1.0, smoothstep(-0.02, 0.35, p.y));
		float sh = shade(p + n * 0.014, S, 5.0), dif = clamp(dot(n, S), 0.0, 1.0);
		vec3 lit = vec3(2.25, 1.98, 1.60) * dif * sh + vec3(0.40, 0.48, 0.62) * ao * (0.55 + 0.45 * n.y) + vec3(0.28, 0.30, 0.16) * ao * clamp(-n.y * 0.6 + 0.4, 0.0, 1.0);
		if (!ground) lit = lit * 0.62 + vec3(0.16, 0.15, 0.14) * ao;
		vec3 H = normalize(S - V);
		vec3 tint = pc[m].z > 4.5 && pc[m].z < 5.5 ? c * 4.0 : vec3(1.0);
		c = c * lit + tint * gl * (pow(clamp(dot(n, H), 0.0, 1.0), 26.0) * dif * sh * 0.9 + 0.09 * ao * pow(1.0 - clamp(dot(n, -V), 0.0, 1.0), 3.0)) + pe[m].rgb * pe[m].w;
		sum.rgb += c;
	}
	float N = float(AA * AA);
	if (layer == 2) COLOR = vec4(0, 0, 0, sum.a / N);
	else if (hits < 0.5) COLOR = vec4(0);
	else if (layer == 1) COLOR = vec4(sum.rg / hits, 0.0, 1.0);
	else { vec3 c = sum.rgb / hits; c = c * (1.0 + c * 0.12) / (1.0 + c * 0.62); COLOR = vec4(pow(c, vec3(1.0 / 2.2)), hits / N); }
}
