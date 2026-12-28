shader_type canvas_item;
// Everything that falls or drifts between the player and the ground.
uniform sampler2D noise : repeat_enable, filter_linear;
uniform float rain = 0.0;
uniform float snow = 0.0;
uniform float fog = 0.0;
uniform float dust = 0.0;
uniform float ash = 0.0;
uniform float smoke = 0.0;
uniform float storm = 0.0;
uniform float cloud = 0.0;
uniform float flash = 0.0;
uniform float frost = 0.0;
uniform vec2 wind = vec2(0.3, 0.1);
uniform vec3 lamp = vec3(1.0);
uniform vec2 corner;
uniform vec2 size = vec2(948.0, 533.0);
uniform vec2 advection = vec2(0.0);
uniform vec3 snow_drift = vec3(0.0);
uniform sampler2D hollows : filter_linear, repeat_disable;
uniform vec4 hollow_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float valley = 0.0;
uniform sampler2D fs_grove : filter_linear, repeat_disable, hint_default_black;
uniform vec4 fs_grove_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 toward_sun = vec2(0.0, -1.0);
uniform float shafts = 0.0;

float own(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void over(inout vec3 c, inout float a, vec3 n, float k) {      // lays a colour over what is there already
	k = clamp(k, 0.0, 1.0);
	float both = k + a * (1.0 - k);
	c = both > 0.0 ? (n * k + c * a * (1.0 - k)) / both : n;
	a = both;
}

float flakes(vec2 p, float dense, vec3 drift) {
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		float f = float(i);
		float big = 46.0 - f * 7.0;
		vec2 q = (p + vec2(-drift.x * (1.0 + f * 0.2) + sin(TIME * 0.7 + f * 2.0) * 12.0, -drift.z * (1.0 + f * 0.25) - drift.y)) / big + f * 7.3;
		vec2 id = floor(q), g = fract(q) - 0.5;
		float n = own(id);
		vec2 at = (vec2(n, own(id + 4.7)) - 0.5) * 0.7;
		vec2 far = g - at;
		far.x -= far.y * wind.x * 0.6;
		s += smoothstep(0.075 + 0.02 * f, 0.02, length(far)) * step(own(id + 9.1), dense) * (0.95 - f * 0.12);
	}
	return s;
}

// Project a thin slice of the crown along the sunlight. Interpolating
// between world-space slices keeps each shaft rooted as the sun turns.
float slits(vec2 p, float slope) {
	float strip = floor(p.y / 210.0);
	float along = p.y / 210.0 - strip;
	vec2 uv = vec2((p.x - 210.0 * along * slope) / 274.0, strip * 0.13);
	uv += vec2(sin(TIME * 0.7 + strip) * 0.003, TIME * 0.0017);
	float edge = texture(noise, uv).r;
	float next_edge = texture(noise, uv + vec2(210.0 * slope / 274.0, 0.13)).r;
	return mix(edge, next_edge, smoothstep(0.0, 1.0, along));
}

float columns(vec2 p) {
	vec2 uv = (p - fs_grove_rect.xy) / fs_grove_rect.zw;
	vec2 dir = toward_sun / max(0.001, length(toward_sun));
	vec2 stride = dir * 48.0 / fs_grove_rect.zw;
	vec2 shade = texture(fs_grove, uv).rg;
	vec2 crown = texture(fs_grove, uv + stride).rg;
	vec2 behind = texture(fs_grove, uv + 2.0 * stride).rg;
	float wood = max(crown.g, max(shade.g, behind.g));
	float gap = 1.0 - 0.6 * shade.r - 0.4 * crown.r;
	float mask = smoothstep(0.03, 0.63, wood) * (0.21 + 0.79 * gap);
	if (mask < 0.002) return 0.0;
	float across = smoothstep(0.55, 0.84, abs(dir.x));
	float fine = mix(slits(p, dir.x * sign(dir.y) / max(0.47, abs(dir.y))),
	                 slits(p.yx, dir.y * sign(dir.x) / max(0.47, abs(dir.x))), across);
	return mask * (0.22 + 0.78 * smoothstep(0.47, 0.70, fine));
}

void fragment() {
	vec2 p = corner + UV * size;
	vec3 c = vec3(0.0);
	float a = 0.0;
	float n1 = texture(noise, p / 1500.0 - advection * 0.020).r, n2 = texture(noise, p / 620.0 - advection * 0.045 + 0.4).r, n3 = texture(noise, p / 240.0 - advection * 0.09).r;
	float soft = n1 * 0.55 + n2 * 0.32 + n3 * 0.13;
	vec2 mid = (UV - 0.5) * vec2(1.7, 1.0);
	float away = smoothstep(0.05, 0.75, length(mid));      // one can always see one's own feet
	over(c, a, vec3(0.03, 0.05, 0.10), smoothstep(0.50, 0.66, n1 * 0.7 + n2 * 0.3) * 0.26 * cloud * (1.0 - 0.6 * storm));      // shadows of clouds
	if (valley > 0.01) {
		float low = texture(hollows, (p - hollow_rect.xy) / hollow_rect.zw).r;
		float wisp = texture(noise, (p - advection * 12.0) / vec2(640.0, 158.0)).r;
		float bank = smoothstep(0.33, 0.64, soft * 0.66 + wisp * 0.34);
		over(c, a, vec3(0.80, 0.87, 0.91) * lamp, valley * bank * low * mix(0.11, 0.28, away));
	}
	if (fog > 0.01) over(c, a, vec3(0.74, 0.79, 0.81) * lamp, fog * smoothstep(0.26, 0.66, soft + fog * 0.16) * mix(0.34, 0.86, away));
	if (shafts > 0.01) {
		float brightness = columns(p) * (0.65 + 0.65 * soft + 0.5 * fog);
		over(c, a, vec3(1.0, 0.90, 0.63) * lamp, 0.33 * brightness * shafts);
	}
	if (rain > 0.01) {
		over(c, a, vec3(0.42, 0.48, 0.54) * lamp, rain * (0.10 + 0.10 * away) + storm * 0.05);
		// Advect each cell by the accumulated wind. Only the short streak
		// inside it rotates with a gust, even miles from the origin.
		float r = 0.0;
		float slant = 0.05 + wind.x * 0.45;
		for (int i = 0; i < 3; i++) {
			float f = float(i);
			vec2 span = vec2(37.0 - f * 9.0, 128.0 - f * 23.0);
			vec2 q = (p - vec2(0.05 * TIME + 0.45 * advection.x, TIME) * (640.0 - f * 114.0)) / span + f * 11.3;
			vec2 id = floor(q);
			float n = own(id);
			vec2 place = (vec2(own(id + 2.1), own(id - 7.8)) - 0.5) * vec2(0.42, 0.70);
			vec2 g = (fract(q) - 0.5 - place) * span;
			float drop = 1.0 - smoothstep(0.0, (14.0 - f * 3.2) * (0.72 + place.y), abs(g.y));
			float width = 1.0 - smoothstep(0.0, 1.13 - f * 0.21, abs(g.x - g.y * slant));
			r += drop * width * step(n, rain * 0.97) * (0.80 - f * 0.16);
		}
		over(c, a, vec3(0.80, 0.88, 0.95) * mix(lamp, vec3(1.0), 0.25), r * 0.62);
	}
	if (snow > 0.01) {
		float white = snow * storm;      // a blizzard hides everything a few steps away
		over(c, a, vec3(0.82, 0.87, 0.93) * lamp, snow * 0.12 + white * smoothstep(0.30, 0.62, soft + white * 0.12) * mix(0.30, 0.96, away));
		over(c, a, vec3(0.95, 0.97, 1.0) * mix(lamp, vec3(1.0), 0.2), flakes(p, snow * 0.75, snow_drift));
	}
	if (dust > 0.01) {
		float streak = texture(noise, vec2(dot(p, normalize(wind + 0.001)) / 900.0 - TIME * 0.55, dot(p, vec2(-normalize(wind + 0.001).y, normalize(wind + 0.001).x)) / 130.0)).r;
		over(c, a, vec3(0.74, 0.55, 0.36) * lamp, dust * smoothstep(0.22, 0.62, soft * 0.6 + streak * 0.45) * mix(0.42, 0.95, away));
	}
	if (smoke > 0.01) over(c, a, vec3(0.30, 0.26, 0.24) * mix(lamp, vec3(1.0), 0.2), smoke * smoothstep(0.34, 0.66, soft) * mix(0.25, 0.8, away));
	if (ash > 0.01) {
		over(c, a, vec3(0.30, 0.25, 0.23) * mix(lamp, vec3(1.0), 0.15), ash * smoothstep(0.24, 0.66, soft) * mix(0.25, 0.72, away));
		over(c, a, vec3(0.52, 0.49, 0.48) * mix(lamp, vec3(1.0), 0.3), flakes(p * 1.2, ash * 0.5, vec3(advection * 50.0, TIME * 24.0)) * 0.8);
	}
	if (frost > 0.01) {
		float e = smoothstep(0.62, 1.02, length(mid) + (texture(noise, UV * 2.4).r - 0.5) * 0.55);
		over(c, a, vec3(0.80, 0.90, 0.98) * mix(lamp, vec3(1.0), 0.4), e * frost * 0.55);
	}
	over(c, a, vec3(0.90, 0.94, 1.0), flash * 0.32);
	COLOR = vec4(c, a);
}
