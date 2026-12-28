// The inside of a cave in one picture, shared by what the lamps light up (cave_floor) and what shines by itself (cave_glow).
// Rock walls stand up: looking north one sees their faces, everything else of the rock is dark.
uniform sampler2D facts : filter_linear;         // room, how low, water, cracks
uniform sampler2D kinds : filter_linear;         // crystal, fungus, ice, lava
uniform sampler2D glow : filter_linear;          // light that is always there; a = bad air
uniform sampler2D noise : repeat_enable, filter_linear;
uniform sampler2D sand : repeat_enable, filter_linear_mipmap;
uniform sampler2D grass : repeat_enable, filter_linear_mipmap;
uniform sampler2D litter : repeat_enable, filter_linear_mipmap;
uniform float flood = 0.0;
uniform float deep = 0.0;
const float SIDE = 105.0;
const float FACE = 74.0;

vec2 spot(vec2 u) { return ((u * 800.0 + 120.0) / 10.0 + 0.5) / SIDE; }
float rough(vec2 w) { return (texture(noise, w / 26.0 * 0.075).r - 0.5) * 34.0 + (texture(noise, w / 26.0 * 0.29).r - 0.5) * 13.0; }
float room(vec2 u, vec2 w) { return texture(facts, spot(u)).r * 100.0 + rough(w); }

struct Rock { vec3 color; vec3 shine; vec3 normal; float solid; float face; float wet; };

Rock cave(vec2 u, vec2 w, float time) {
	Rock r; r.shine = vec3(0.0); r.normal = vec3(0.0, 0.0, 1.0); r.solid = 0.0;
	r.face = -1.0; r.wet = 0.0;
	vec2 m = w / 26.0;
	float here = room(u, w);
	float big = texture(noise, m * 0.017).r - 0.5, mid = texture(noise, m * 0.09).r - 0.5, small = texture(noise, m * 0.42).r - 0.5, grain = texture(noise, m * 1.7).r - 0.5;
	vec4 k = texture(kinds, spot(u));
	k = smoothstep(0.35, 0.65, k + mid * 0.5);
	if (here < 0.0) {
		float t = 0.0; bool face = false;
		for (int i = 1; i < 15; i++) { t = float(i) * FACE / 14.0; if (room(u + vec2(0.0, t / 800.0), w + vec2(0.0, t)) > 0.0) { face = true; break; } }
		if (!face) {      // the top: nothing to see but the edge
			r.color = vec3(0.030, 0.029, 0.030) * (1.0 + 2.0 * grain) * smoothstep(-90.0, 0.0, here) + vec3(0.004); r.solid = 1.0; return r;
		}
		float a = t - FACE / 14.0, b = t; for (int i = 0; i < 4; i++) { float c = (a + b) * 0.5; if (room(u + vec2(0.0, c / 800.0), w + vec2(0.0, c)) > 0.0) b = c; else a = c; }
		float high = b / FACE;                                      // 0 at the floor, 1 at the top
		r.face = high;
		vec2 q = vec2(m.x, high * 2.8);
		float f1 = texture(noise, q * vec2(0.13, 0.07) + 0.3).r - 0.5, f2 = texture(noise, q * vec2(0.5, 0.16)).r - 0.5, f3 = texture(noise, q * vec2(1.1, 1.3)).r - 0.5;
		float fx = texture(noise, (q + vec2(0.12, 0.0)) * vec2(0.5, 0.16)).r - 0.5 - f2, layers = sin(high * 17.0 + f1 * 16.0 + m.x * 0.25);
		vec3 c = vec3(0.42, 0.385, 0.35) * (0.92 + f1 * 1.0 + f2 * 0.55 + f3 * 0.35 + 0.13 * layers);
		c = mix(c, vec3(0.40, 0.30, 0.20) * (0.9 + f2 * 1.2), smoothstep(0.08, 0.30, f1 + 0.2 * big) * 0.7);
		c = mix(c, vec3(0.30, 0.25, 0.44) * (0.9 + f2 * 2.0), k.r * 0.75);
		c = mix(c, mix(c, vec3(0.15, 0.24, 0.13), 0.75), k.g * smoothstep(0.1, 0.5, 0.8 - high + f2));
		c = mix(c, vec3(0.50, 0.64, 0.74) * (0.95 + f2 * 0.9 + f3 * 0.3), k.b * 0.92);
		c = mix(c, vec3(0.13, 0.115, 0.115) * (0.9 + f2 * 1.6), k.a);
		c = mix(c, mix(c, vec3(0.13, 0.21, 0.09), 0.8), deep * smoothstep(0.0, 0.5, f1 + f2 + 0.45 - high * 0.3));
		r.shine += vec3(1.0, 0.30, 0.05) * k.a * smoothstep(0.035, 0.0, abs(f2)) * smoothstep(0.7, 0.0, high) * 1.2;
		r.shine += vec3(0.55, 0.42, 1.0) * k.r * smoothstep(0.30, 0.42, f3 + f2 * 0.4) * 0.5;
		c *= mix(0.42, 1.0, smoothstep(0.0, 0.22, high)) * mix(1.0, 0.55, smoothstep(0.62, 1.0, high));
		r.color = c * 1.15; r.normal = normalize(vec3(-fx * 3.2, 0.85 + 0.35 * layers * 0.4 + f3 * 0.6, 0.55)); return r;
	}
	vec4 d = texture(facts, spot(u));
	// floor: worn stone with cracks, gravel in the hollows
	float crack = abs(texture(noise, m * 0.115 + 0.2).r - 0.5), crack2 = abs(texture(noise, m * 0.27 + 0.6).r - 0.5);
	vec3 stone = vec3(0.43, 0.40, 0.37) * (0.98 + mid * 0.75 + small * 0.16 + grain * 0.22 + (texture(noise, m * 0.21 + 0.4).r - 0.5) * 0.5) * mix(0.42, 1.0, smoothstep(0.0, 0.020, crack)) * mix(0.72, 1.0, smoothstep(0.0, 0.026, crack2));
	vec3 gravel = texture(sand, m / 6.0).rgb; gravel = mix(vec3(dot(gravel, vec3(0.35))), gravel, 0.35) * vec3(0.70, 0.64, 0.58) * (0.95 + grain * 0.5);
	vec3 c = mix(stone, gravel, smoothstep(0.02, 0.20, big + mid * 0.8));
	vec2 slope = vec2(texture(noise, (m + vec2(0.14, 0.0)) * 0.42).r - 0.5 - small, texture(noise, (m + vec2(0.0, 0.14)) * 0.42).r - 0.5 - small);
	vec3 crystal = vec3(0.34, 0.30, 0.46) * (1.0 + mid + small * 0.8 + grain * 0.5) * mix(0.5, 1.0, smoothstep(0.0, 0.02, crack));
	vec3 moss = mix(texture(litter, m / 7.0).rgb * vec3(0.40, 0.48, 0.38), vec3(0.12, 0.23, 0.17) * (1.0 + small * 1.2 + grain * 0.9), smoothstep(-0.10, 0.12, mid + small * 0.5));
	vec3 ice = mix(vec3(0.46, 0.60, 0.70), vec3(0.72, 0.80, 0.86), smoothstep(-0.05, 0.16, mid + small * 0.4)) * (0.95 + grain * 0.2) * mix(0.78, 1.0, smoothstep(0.0, 0.012, crack));
	vec3 basalt = vec3(0.17, 0.155, 0.15) * (1.0 + small * 1.1 + grain * 1.0) * mix(0.55, 1.0, smoothstep(0.0, 0.03, crack));
	c = mix(c, crystal, k.r * 0.85); c = mix(c, moss, k.g * 0.92); c = mix(c, ice, k.b); c = mix(c, basalt, k.a);
	vec3 green = texture(grass, m / 9.3).rgb * (1.0 + big * 0.5 + mid * 0.3);
	c = mix(c, green, deep * smoothstep(20.0, 95.0, here + mid * 90.0));
	r.shine += vec3(1.0, 0.33, 0.05) * k.a * smoothstep(0.016, 0.0, crack) * smoothstep(-0.02, 0.18, big + mid * 0.6) * (1.0 + 0.3 * sin(time * 1.3 + big * 30.0));
	r.shine += vec3(0.10, 0.75, 0.60) * k.g * smoothstep(0.24, 0.36, texture(noise, vec2(m.x * 0.8 - m.y * 0.6, m.x * 0.6 + m.y * 0.8) * 0.77).r - 0.5 + mid * 0.5) * 0.35;
	r.shine += vec3(0.6, 0.5, 1.0) * k.r * smoothstep(0.40, 0.46, grain + small * 0.3) * 0.7;
	if (d.a > 0.0) { float s = abs(texture(noise, m * 0.19 + 0.7).r - 0.5); c *= mix(0.12, 1.0, smoothstep(0.0, 0.030 * min(1.0, d.a * 2.0), s)); }      // the rock is cracked: the roof may come down
	r.normal = normalize(vec3(-slope * 0.22 - vec2(grain, texture(noise, m * 1.7 + 0.5).r - 0.5) * 0.20 - vec2(texture(noise, (m + vec2(0.3, 0.0)) * 0.21 + 0.4).r - texture(noise, m * 0.21 + 0.4).r, texture(noise, (m + vec2(0.0, 0.3)) * 0.21 + 0.4).r - texture(noise, m * 0.21 + 0.4).r) * 0.35, 1.0));
	// water, or lava
	float rise = flood * 1.1 - d.g + mid * 0.05;
	float pool = max(d.b + mid * 0.05, min(rise * 1.6, 0.8));
	r.wet = smoothstep(-0.23, 0.0, pool);
	float hot = k.a * step(rise, 0.0) * step(0.0, d.b + mid * 0.05);
	if (hot > 0.5) {
		float a = texture(noise, m * 0.10 + time * vec2(0.006, 0.004)).r, b = texture(noise, m * 0.31 - time * vec2(0.008, 0.003)).r;
		float skin = smoothstep(0.42, 0.62, a * 0.65 + b * 0.35 + 0.10 - pool * 0.25);
		r.color = vec3(0.05, 0.03, 0.028); r.shine = mix(vec3(1.5, 0.55, 0.09), vec3(0.32, 0.035, 0.005), skin) * smoothstep(0.0, 0.10, pool + 0.02);
	} else if (pool > 0.0) {
		vec2 f = vec2(time * 0.020, time * 0.011);
		float a = texture(noise, m * 0.10 + f).r, ax = texture(noise, (m + vec2(0.4, 0.0)) * 0.10 + f).r, ay = texture(noise, (m + vec2(0.0, 0.4)) * 0.10 + f).r;
		vec2 tilt = vec2(ax - a, ay - a) * 2.4;
		float depth = pool * 2.6;
		c = c * 0.75 * exp(-depth * vec3(2.4, 1.1, 0.9)) + vec3(0.016, 0.055, 0.060) * (1.0 - exp(-depth * 2.0));
		c += vec3(0.10, 0.13, 0.13) * smoothstep(0.045, 0.0, abs(pool - 0.03)) * smoothstep(0.4, 0.6, texture(noise, m * 0.6 + f * 2.0).r);
		r.normal = normalize(vec3(-tilt, 1.0)); r.shine *= 0.3;
		r.shine += vec3(0.10, 0.14, 0.15) * pow(clamp(tilt.y * 2.5 + 0.35, 0.0, 1.0), 6.0) * 0.4;
	} else c *= mix(0.55, 1.0, smoothstep(0.0, -0.22, pool));      // wet stone by the water
	// the foot of the walls lies in shade
	c = hot > 0.5 ? r.color : c * mix(0.38, 1.0, smoothstep(-4.0, 34.0, here));
	r.color = c; return r;
}
