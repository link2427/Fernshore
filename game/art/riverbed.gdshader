shader_type canvas_item;
#include "res://art/daylight.gdshaderinc"

// One texel per square of the hydraulic grid. The first map holds excavation,
// waterline, signed deposition and how much of the original ground to replace.
// The second holds current, depth and shoals or ice. Keep dry banks world-anchored.
uniform sampler2D motion : filter_linear, repeat_disable;
uniform sampler2D sand : repeat_enable, filter_linear_mipmap;
uniform sampler2D rock : repeat_enable, filter_linear_mipmap;
uniform sampler2D cells : repeat_enable, filter_linear_mipmap;
uniform sampler2D fs_contact : filter_linear, repeat_disable;
uniform vec4 fs_region = vec4(0., 0., 1., 1.);
uniform sampler2D water_mirror : filter_linear, repeat_disable, hint_default_black;
uniform vec4 water_window = vec4(0., 0., 1., 1.);
varying vec2 p;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 0., 1.)).xy;
}

// Crossfade two overlapping sweeps so a changing flow field never stretches
// the detail, even where a swift tributary joins a still pool.
float drift(vec2 uv, vec2 flow) {
	float t = fract(TIME * 0.39);
	float a = texture(noise, uv - flow * (t - 0.5)).r;
	float b = texture(noise, uv - flow * (fract(t + 0.5) - 0.5) + 0.29).r;
	return mix(a, b, abs(t - 0.5) * 2.0);
}

// A returning shoal faces upstream. Fade each fish into the depths before it
// would cross into the next reach, where the direction of travel can change.
float shoal(vec2 q, vec2 v) {
	vec2 dir = v / max(length(v), 0.02);
	vec2 across = vec2(-dir.y, dir.x);
	float seed = fract(sin(dot(floor(q), vec2(17.25, 73.92))) * 1652.21);
	vec2 pos = fract(q) - 0.5;
	float fish = 0.0;
	for (int i = 0; i < 2; i++) {
		float t = fract(TIME * (0.20 + 0.15 * seed) + seed + float(i) * 0.37);
		vec2 local = vec2(dot(pos, dir) + t - 0.5, dot(pos, across) + (0.11 - 0.19 * float(i)) * (0.80 + seed * 0.41) + (seed - 0.5) * 0.16);
		local.y += (0.013 + 0.12 * local.x) * sin(TIME * 9.5 - local.x * 19.0 + seed * 51.0);
		float body = 1.0 - smoothstep(0.09, 0.12, length(local * vec2(1.0, 3.2)));
		float tail = step(0.078, local.x) * step(local.x, 0.15) * (1.0 - smoothstep(0.0, 0.014, abs(local.y) - (local.x - 0.078) * 0.6));
		fish = max(fish, max(body, tail) * smoothstep(0.06, 0.29, min(t, 1.0 - t)));
	}
	return fish;
}

void fragment() {
	vec2 m = p / 26.0;
	vec2 f = UV / TEXTURE_PIXEL_SIZE - 0.5;
	vec2 local = fract(f);
	vec2 at = (floor(f) + mix(local, smoothstep(vec2(0.), vec2(1.), local), 0.72) + 0.5) * TEXTURE_PIXEL_SIZE;
	vec4 bed = texture(TEXTURE, at);
	vec4 flow = texture(motion, at);
	if (bed.r < 0.10 || (bed.a < 0.025 && flow.w < 0.04)) discard;
	float fleck = texture(noise, m * 1.3).r - 0.5;
	float eddy = texture(noise, m * 0.31).r - 0.5;
	float wobble = 0.18 * eddy + 0.09 * fleck;
	float bank = bed.r + wobble;
	float waterline = bed.g + wobble;
	float cover = smoothstep(0.14, 0.36, bank) * smoothstep(0.04, 0.48, bed.a);
	float wet = smoothstep(0.38, 0.47, waterline);
	vec3 grain = texture(cells, m / 9.0 + 0.012 * eddy).rgb;
	float silt = smoothstep(0.01, 0.35, bed.b);
	float scoured = smoothstep(0.01, 0.31, -bed.b);
	vec3 base = texture(sand, m / 5.3).rgb;
	vec3 stone = texture(rock, m / 4.7).rgb;
	// Sunlit banks, an inset wall of wet earth and exposed gravel after scour.
	vec3 earth = base * mix(vec3(0.55, 0.49, 0.42), vec3(0.90, 0.75, 0.52), silt);
	float ledge = 1.0 - smoothstep(0.31, 0.52, bank);
	float stones = smoothstep(0.11, 0.19, grain.b) * smoothstep(-0.02, 0.14, eddy + scoured * 0.22);
	earth = mix(earth, stone * 0.86, stones * (0.64 + 0.32 * ledge));
	earth *= (0.83 + 0.18 * smoothstep(0.0, 0.065, grain.r) + fleck * 0.25 + eddy * 0.24);
	earth *= (1.0 + ledge * 0.28 - smoothstep(0.18, 0.4, waterline) * 0.38);
	vec2 offset = fs_sun.xy * TEXTURE_PIXEL_SIZE * 0.09;
	float slope = texture(TEXTURE, at + offset).r - texture(TEXTURE, at - offset).r;
	earth *= 1.0 + slope * 1.7 * fs_gold.y;
	vec3 c = earth;
	if (wet > 0.0) {
		float speed = length(flow.xy);
		float run = drift(m * 0.42 + 0.054 * eddy, flow.xy + vec2(0.021, -0.04));
		vec2 bend = vec2(run - 0.5, texture(noise, m * 0.72 - TIME * 0.021).r - 0.5);
		float depth = max(0.0, flow.z) * smoothstep(0.35, 0.66, waterline);
		float sun = fs_gold.y * (1.0 - 0.85 * fs_gold.z);
		// Shallow water borrows the same sand, silt and veins of light as the island.
		float lens = texture(cells, (m + bend * 0.35) / 9.0 + TIME * 0.005).r;
		float caustic = (1.0 - smoothstep(0.024, 0.14, lens)) * sun;
		vec3 bottom = mix(base * vec3(0.63, 0.79, 0.65), earth, 0.18 + silt * 0.38);
		bottom += vec3(0.19, 0.22, 0.18) * caustic;
		vec3 far = mix(vec3(0.048, 0.24, 0.225), vec3(0.11, 0.46, 0.38), exp(-depth * 0.85));
		vec3 water = mix(far, bottom, exp(-depth * vec3(2.10, 1.08, 1.28)));
		water = mix(water, vec3(0.45, 0.37, 0.19), silt * 0.34);
		vec3 sky = mix(vec3(0.53, 0.73, 0.82), vec3(0.98, 0.73, 0.51), fs_gold.x);
		water = mix(water, sky, clamp(0.13 + dot(bend, vec2(0.45, 0.21)), 0.0, 0.32) * fs_gold.y);
		if (water_window.z > 1.0) {
			vec2 uv = (p - water_window.xy + bend * vec2(6.5, 11.0)) / water_window.zw;
			vec4 mirror = texture(water_mirror, uv);
			vec2 edge = min(uv, 1.0 - uv);
			float a = mirror.a * smoothstep(0.0, 0.02, min(edge.x, edge.y));
			water = mix(water, mirror.rgb * vec3(0.55, 0.72, 0.81) / max(mirror.a, 0.015), a * 0.52);
		}
		float wake = 0.0;
		if (fs_region.z > 1.0) {
			vec2 q = (p - fs_region.xy) / fs_region.zw;
			wake = smoothstep(0.09, 0.29, texture(fs_contact, q).a - 0.502);
		}
		float froth = drift(m * 1.1 + bend * 0.12, flow.xy * 2.1);
		float streak = smoothstep(0.58, 0.74, run * 0.57 + froth * 0.43);
		float edge = 1.0 - smoothstep(0.018, 0.085, abs(waterline - 0.48));
		float foam = streak * min(0.61, speed * 0.53) + edge * smoothstep(0.41, 0.7, froth) * 0.58;
		foam += smoothstep(0.62, 1.87, speed) * smoothstep(0.31, 0.72, froth) + wake * 0.64;
		water = mix(water, vec3(0.89, 0.96, 0.93), min(0.93, foam));
		if (flow.w < -0.08) {
			vec3 sheet = mix(vec3(0.62, 0.76, 0.84), vec3(0.84, 0.91, 0.95), smoothstep(-0.15, 0.2, eddy + fleck * 0.3));
			sheet += vec3(0.08) * (1.0 - smoothstep(0.0, 0.034, grain.b));
			water = mix(water, sheet, smoothstep(0.08, 0.34, -flow.w));
			bend *= 1.0 - smoothstep(0.08, 0.34, -flow.w);
		}
		c = mix(earth, water, wet);
		if (flow.w > 0.04 && speed > 0.02) {
			float school = 0.47 * wet * flow.w * shoal(p / vec2(52.0, 40.0), flow.xy);
			float opacity = cover + school * (1.0 - cover);
			c = mix(c, vec3(0.028, 0.087, 0.080), school / max(0.001, opacity));
			cover = opacity;
		}
		NORMAL = normalize(vec3(-bend, 1.0));
	}
	COLOR = vec4(c * fs_light(p, 0.0), cover);
}
