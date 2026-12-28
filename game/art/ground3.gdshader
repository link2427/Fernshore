shader_type canvas_item;
#include "res://art/daylight.gdshaderinc"
#include "surface.gdshaderinc"
// The ground of the archipelago in one picture, for one chunk.
//   TEXTURE                      height, how wooded, how far into a pond or river, climate        (101 x 101, edge to edge)
//   NORMAL_TEXTURE               relief in levels, distance from a way up, BIOME NUMBER, lava     (71 x 71, 160 units wider on every side)
//   SPECULAR_SHININESS_TEXTURE   what happened here: trampled, burned                             (50 x 50)
// The biome number is the place in World3.NAMES. 18 cave_floor, 19 cave_wall, 20 cave_lava, 21 cave_crystal, 22 cave_moss, 23 cave_water. 24 is a lake.
// Everything about caves follows from that number: walls are one level up (relief 1.6) and so get a lit face to the south and a dark top.
uniform sampler2D grass : repeat_enable, filter_linear_mipmap;
uniform sampler2D litter : repeat_enable, filter_linear_mipmap;
uniform sampler2D sand : repeat_enable, filter_linear_mipmap;
uniform sampler2D rock : repeat_enable, filter_linear_mipmap;
uniform sampler2D cells : repeat_enable, filter_linear_mipmap;      // red: distance to the edge of a cell, green: the cell's own number, blue: the same edges, smaller
uniform sampler2D fs_contact : filter_linear, repeat_disable;
uniform vec4 fs_region = vec4(0.0, 0.0, 1.0, 1.0);                // contact.gd: top left and size in island units
uniform float night = 0.0;
uniform float chill = 0.0;         // what the season adds to the climate
uniform float spring = 0.0;
uniform float summer = 0.0;
uniform float autumn = 0.0;
uniform float tide = 0.0;
// Reflected sprites in a world-space window, updated by reflections.gd.
uniform sampler2D water_mirror : filter_linear, repeat_disable, hint_default_black;
uniform vec4 water_window = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 water_drift = vec2(0.0);
uniform vec4 water_fire[4]; // reflected position and radius of flames on the shore
uniform float flood = 0.0;
uniform float lava_rise = 0.0;
uniform float rain = 0.0;
uniform float dusting = 0.0;       // snow or ash that fell just now
uniform vec3 fallen = vec3(0.80, 0.86, 0.94);
uniform float slant = 1.0;         // how long the shadows are
uniform vec2 wind = vec2(0.3, 0.1);
uniform vec3 lamp = vec3(1.0);     // what the evening does to every colour; light of its own is divided by it
varying vec2 world;
varying vec2 inside;

const float FACE = 84.0;
const float WAY_UP = 0.075;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy / 26.0;
	inside = UV * 801.0 - 0.5;
}

vec3 soil(sampler2D t, vec2 m) {          // two sizes and angles together, so the repeat does not show
	vec2 r = vec2(m.x * 0.80 - m.y * 0.60, m.x * 0.60 + m.y * 0.80);
	float k = smoothstep(0.42, 0.58, texture(noise, m * 0.021).r);
	return mix(texture(t, m / 6.0).rgb, texture(t, r / 7.1 + 0.37).rgb, k);
}

vec2 on_map(vec2 at) { return ((at + 160.0) / 16.0 + 0.5) / 71.0; }

float cell_noise(vec2 p) { return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453); }

// The wave slope bends reflections and light. Its height stirs the shallows.
vec3 water_contact(vec2 p) {
	vec2 q = (p - fs_region.xy) / fs_region.zw;
	if (fs_region.z < 2.0 || any(lessThan(q, vec2(0.0))) || any(greaterThan(q, vec2(1.0)))) return vec3(0.0);
	vec2 px = 1.0 / vec2(textureSize(fs_contact, 0));
	float dx = texture(fs_contact, q + vec2(px.x, 0.0)).a - texture(fs_contact, q - vec2(px.x, 0.0)).a;
	float dy = texture(fs_contact, q + vec2(0.0, px.y)).a - texture(fs_contact, q - vec2(0.0, px.y)).a;
	return vec3(dx, dy, texture(fs_contact, q).a - 128.0 / 255.0);
}

// Two overlapping passes let water keep moving along a bend without stretching the noise forever.
float current_at(vec2 at, vec2 direction) {
	float phase = fract(TIME * 0.24);
	float first = texture(noise, at - direction * (phase - 0.5)).r;
	float next = texture(noise, at - direction * (fract(phase + 0.5) - 0.5) + 0.37).r;
	return mix(first, next, abs(phase - 0.5) * 2.0);
}

float water_grass(vec2 p, float ripple) {
	// Small fans of ribbon weed below the waterline. One tuft per occupied patch.
	vec2 tile = p * vec2(0.85, 1.20);
	float id = cell_noise(tile);
	vec2 q = fract(tile) - vec2(0.5, 0.88);
	q.x += (id - 0.5) * 0.23;
	float height = -q.y * (1.35 + 0.44 * id);
	q.x += (0.08 * sin(1.4 * TIME + id * 112.0) + ripple + id * 0.12) * height * height;
	float blade = min(abs(q.x), abs(abs(q.x) - 0.19 * height));
	float width = 0.036 * (1.0 - height * height);
	return (1.0 - smoothstep(width, width + 0.032, blade)) * smoothstep(0.0, 0.19, height) * (1.0 - smoothstep(0.68, 0.96, height)) * step(0.25, id);
}

void fragment() {
	vec2 m = world;
	float N = 1.0 / TEXTURE_PIXEL_SIZE.x;
	vec4 d = texture(TEXTURE, (UV * (N - 1.0) + 0.5) / N);          // chunks share the facts along their edges
	float big = texture(noise, m * 0.011).r - 0.5, mid = texture(noise, m * 0.06).r - 0.5, small = texture(noise, m * 0.31).r - 0.5, grain = texture(noise, m * 1.3).r - 0.5;
	float cold = d.a + chill;
	float h = d.r - tide - flood * 0.05 * step(d.r, 0.8) + mid * 0.022 + small * 0.010;
	float pond = d.b + mid * 0.10 + small * 0.05;

	// ---- which kind of land: the two strongest of the four samples around, with a ragged edge between them
	vec2 at = inside + vec2(mid, texture(noise, m * 0.06 + 0.5).r - 0.5) * 46.0 + vec2(small, grain) * 20.0;
	vec2 g0 = (at + 160.0) / 16.0;
	ivec2 gi = ivec2(floor(g0));
	vec2 gf = fract(g0);
	vec4 k4 = vec4(texelFetch(NORMAL_TEXTURE, gi, 0).b, texelFetch(NORMAL_TEXTURE, gi + ivec2(1, 0), 0).b, texelFetch(NORMAL_TEXTURE, gi + ivec2(0, 1), 0).b, texelFetch(NORMAL_TEXTURE, gi + ivec2(1, 1), 0).b);
	vec4 w4 = vec4((1.0 - gf.x) * (1.0 - gf.y), gf.x * (1.0 - gf.y), (1.0 - gf.x) * gf.y, gf.x * gf.y);
	int b1 = int(k4.x + 0.5), b2 = b1;
	float best = -1.0;
	for (int i = 0; i < 4; i++) {
		float w = dot(w4, vec4(equal(k4, vec4(k4[i]))));
		if (w > best) { best = w; b1 = int(k4[i] + 0.5); }
	}
	for (int i = 0; i < 4; i++) if (int(k4[i] + 0.5) != b1) b2 = int(k4[i] + 0.5);
	float share = b1 == b2 ? 0.0 : clamp((1.0 - best) * 1.0, 0.0, 0.5);

	// ---- cliffs
	vec4 r0 = texture(NORMAL_TEXTURE, on_map(inside));
	bool cave = b1 >= 18 && b1 < 24;
	float tl = texture(NORMAL_TEXTURE, on_map(inside - vec2(9.0, 0.0))).r;
	float tr = texture(NORMAL_TEXTURE, on_map(inside + vec2(9.0, 0.0))).r;
	float tu = texture(NORMAL_TEXTURE, on_map(inside - vec2(0.0, 9.0))).r;
	float td = texture(NORMAL_TEXTURE, on_map(inside + vec2(0.0, 9.0))).r;
	vec2 gradient = vec2(tr - tl, td - tu) / 18.0;
	float steepness = max(length(gradient), 0.00006);
	// Limit crumbling to a couple of world units even on almost level ground.
	float wob = (small * 4.0 + grain * 1.5) * min(steepness, 0.005);
	float t0 = r0.r + wob, lev = floor(t0);
	float tdown = texture(NORMAL_TEXTURE, on_map(inside + vec2(0.0, FACE))).r + wob;
	// Distance in world units to the next drop, on either side of a contour.
	// South-facing ledges have their lip displaced north by one face height.
	float high = fract(t0) / steepness;
	float low = (1.0 - fract(t0)) / steepness;
	float across = texture(NORMAL_TEXTURE, on_map(inside + vec2(9.0, FACE))).r - texture(NORMAL_TEXTURE, on_map(inside + vec2(-9.0, FACE))).r;
	float rise = texture(NORMAL_TEXTURE, on_map(inside + vec2(0.0, FACE + 9.0))).r - texture(NORMAL_TEXTURE, on_map(inside + vec2(0.0, FACE - 9.0))).r;
	float crest = (tdown - lev) / max(length(vec2(across, rise)) / 18.0, 0.00006);
	if (tdown >= lev && tdown < t0) high = min(high, crest);
	float solid = smoothstep(WAY_UP - 0.012, WAY_UP + 0.018, r0.g + small * 0.014 + grain * 0.006);
	float ramp = (1.0 - solid) * (1.0 - smoothstep(22.0, 79.0, min(low, high))) * float(!cave);
	float face = 0.0, down = 0.0;
	if (floor(tdown) < lev) ramp = (1.0 - solid) * float(!cave);
	if (floor(tdown) < lev && solid > 0.0) {
		face = solid;
		float lo = 0.0, hi = 1.0;
		for (int i = 0; i < 8; i++) {      // where the cliff ends, looking south
			float q = (lo + hi) * 0.5;
			if (floor(texture(NORMAL_TEXTURE, on_map(inside + vec2(0.0, FACE * q))).r + wob) < lev) hi = q; else lo = q;
		}
		down = 1.0 - (lo + hi) * 0.5;
	}
	float shade = 0.0;
	vec2 toward = cave ? vec2(-0.86, 0.5) : normalize(fs_sun.xy);
	for (int i = 1; i <= 4; i++) {
		vec2 to = toward * 58.0 * slant * float(i) / 4.0;
		vec4 s = texture(NORMAL_TEXTURE, on_map(inside + clamp(to, vec2(-150.0), vec2(150.0))));
		shade += smoothstep(-0.006, 0.007, s.r - lev - 1.0) * smoothstep(WAY_UP, WAY_UP + 0.02, s.g);
	}
	shade = min(shade / 2.5, 1.0) * (1.0 - face);
	float slope = clamp(-dot(gradient, toward) * 80.0, -1.0, 1.0);

	// ---- every material once
	float footprint = tile_lod(m);
	vec2 broken = m + vec2(big + mid, mid - big) * 0.48;
	Surface carpet = surface(0, broken, 4.6, footprint);
	Surface duff = surface(1, broken, 5.7, footprint);
	Surface beach = surface(2, broken, 6.3, footprint);
	Surface gravel = surface(3, broken, 4.2, footprint);
	Surface clay = surface(6, broken, 5.1, footprint);
	Surface powder = surface(7, broken, 6.5, footprint);
	vec3 G = mix(soil(grass, m), carpet.base, 0.68) * vec3(0.90, 0.93, 1.06);
	vec3 L = mix(soil(litter, m), duff.base, 0.75);
	vec3 S = mix(soil(sand, m), beach.base, 0.73);
	vec3 R = mix(soil(rock, m * 0.9), gravel.base, 0.56);
	R = mix(R, R * vec3(0.80, 0.92, 0.62), smoothstep(0.05, 0.22, texture(noise, m * 0.19 + 0.6).r - 0.5) * (cave ? 0.0 : 0.6));      // lichen
	vec3 V = texture(cells, m / 13.0 + vec2(mid, small) * 0.03).rgb;
	vec3 V2 = texture(cells, m.yx / 41.0 + vec2(small, mid) * 0.05).rgb;
	float crack = smoothstep(0.0, 0.10, V.r), crack2 = smoothstep(0.0, 0.08, V.b);
	float snow_here = smoothstep(0.33, 0.45, cold + mid * 0.22 + small * 0.10 + (b1 == 4 ? 0.10 : 0.0));

	vec3 g = G * (1.02 + big * 0.55 + mid * 0.22);
	g = mix(g, g * vec3(1.15, 1.04, 0.84), smoothstep(-0.02, 0.25, big + mid * 0.5 + summer * 0.14 - spring * 0.10));           // dry patches
	g *= mix(vec3(1.0), vec3(0.94, 1.12, 0.84), spring);
	g = mix(g, dot(g, vec3(0.4, 0.5, 0.1)) * vec3(1.42, 1.12, 0.62), autumn * 0.55);
	g = mix(g, mix(vec3(dot(g, vec3(0.4, 0.5, 0.1))), g, 0.62) * vec3(1.62, 1.36, 0.98), smoothstep(-0.12, -0.42, d.a + mid * 0.12));           // the dry south
	vec3 w = L * (1.08 + mid * 0.5) * mix(vec3(1.0), vec3(1.55, 0.98, 0.62), autumn * 0.8);
	w = mix(w, g * 0.74, smoothstep(0.0, 0.20, mid + small * 0.6 + 0.02 - autumn * 0.12));                         // moss and grass between the leaves
	vec3 s = S * (1.0 + mid * 0.16) * (0.975 + 0.030 * sin(m.y * 6.5 + mid * 22.0 + small * 7.0 + m.x * 1.2));
	float woods = blend_height(smoothstep(0.03, 0.17, d.g + mid * 0.20 + small * 0.08), duff.height, carpet.height);
	float grass_line = blend_height(smoothstep(0.070, 0.105, h + small * 0.035), carpet.height, beach.height);
	vec3 base = mix(s, mix(g, w, woods), grass_line);

	vec3 look[2];
	float glow = 0.0;
	vec3 shine = vec3(0.0);
	for (int i = 0; i < 2; i++) {
		int b = i == 0 ? b1 : b2;
		vec3 c = base;
		if (b == 3) {                           // redwoods: deep needles and moss
			c = mix(L * vec3(1.02, 0.66, 0.46) * (1.05 + mid * 0.5), G * vec3(0.60, 0.88, 0.42), smoothstep(-0.05, 0.16, mid + small * 0.7 + big * 0.3));
		} else if (b == 5) {                    // alpine meadow: bright grass, stones, patches of flowers
			c = G * vec3(0.98, 1.16, 0.86) * (1.08 + big * 0.4 + mid * 0.3);
			c = mix(c, dot(c, vec3(0.4, 0.5, 0.1)) * vec3(1.42, 1.12, 0.62), autumn * 0.6);
			c = mix(c, R * 1.12, smoothstep(0.10, 0.20, small + mid * 0.5 - 0.02));
		} else if (b == 6) {                    // glacier: old ice with blue cracks
			float deep = smoothstep(0.10, 0.0, V2.r) + 0.5 * smoothstep(0.05, 0.0, V.r) * smoothstep(-0.05, 0.1, mid);
			c = mix(vec3(0.80, 0.88, 0.95) * (1.0 + mid * 0.18), vec3(0.62, 0.79, 0.90), smoothstep(-0.12, 0.16, mid + small * 0.4));
			c = mix(c, vec3(0.13, 0.40, 0.58), clamp(deep, 0.0, 1.0) * 0.85);
			c = mix(c, vec3(0.90, 0.95, 1.0), smoothstep(0.10, 0.22, V2.r) * smoothstep(0.32, 0.18, V2.r) * 0.5);
		} else if (b == 7) {                    // swamp: black mud, moss, rotting leaves
			c = mix(L * vec3(0.60, 0.62, 0.44), G * vec3(0.66, 0.86, 0.44), smoothstep(-0.10, 0.12, mid + small * 0.5));
			c = mix(c, vec3(0.085, 0.080, 0.050), smoothstep(-0.55, 0.0, pond) * 0.8);
		} else if (b == 8) {                    // mangrove: grey silt
			c = mix(S * vec3(0.52, 0.50, 0.44), L * vec3(0.72, 0.72, 0.56), smoothstep(-0.10, 0.16, mid + small * 0.6));
			c = mix(c, G * vec3(0.66, 0.86, 0.5), smoothstep(0.12, 0.26, h + small * 0.1 + mid * 0.1));
		} else if (b == 9) {                    // badlands: banded red earth
			float band = sin(t0 * 26.0 + mid * 5.0 + small * 2.0);
			c = mix(vec3(0.66, 0.36, 0.22), vec3(0.80, 0.55, 0.36), smoothstep(-0.7, 0.7, band)) * (0.92 + S.r * 0.32 - 0.12 + mid * 0.2);
			c = mix(c, vec3(0.56, 0.24, 0.16), smoothstep(0.10, 0.22, mid + small * 0.5) * 0.6);
			c *= mix(0.84, 1.0, crack) * (0.76 + 0.58 * clay.base.r);
		} else if (b == 10) {                   // salt flats: white plates with raised edges
			float edge = smoothstep(0.075, 0.0, V.r);
			c = vec3(0.87, 0.84, 0.79) * (0.96 + V.g * 0.07 + mid * 0.10 + small * 0.08);
			c = mix(c, vec3(0.98, 0.97, 0.94), edge * 0.9);
			c = mix(c, vec3(0.62, 0.55, 0.48), smoothstep(0.075, 0.105, V.r) * smoothstep(0.16, 0.105, V.r) * 0.40);
			c = mix(c, vec3(0.80, 0.62, 0.55), smoothstep(0.12, 0.30, big + mid * 0.5) * 0.35);
		} else if (b == 11) {                   // tar pits: dry earth with black seeps
			c = mix(G * vec3(1.02, 0.86, 0.58), S * vec3(0.50, 0.42, 0.32), smoothstep(-0.10, 0.14, mid + small * 0.4));
			c = mix(c, vec3(0.045, 0.038, 0.034), smoothstep(-0.60, -0.10, pond + small * 0.5));
		} else if (b == 12) {                   // bamboo: pale dead leaves and moss
			c = mix(L * vec3(1.40, 1.34, 0.86), G * vec3(0.70, 1.02, 0.52), smoothstep(-0.06, 0.14, mid + small * 0.6 + big * 0.3));
		} else if (b == 13 || b == 17) {        // volcano: ash, black rock, and what glows underneath
			c = mix(vec3(0.155, 0.150, 0.155), vec3(0.26, 0.25, 0.25), smoothstep(-0.15, 0.2, mid + small * 0.4)) * (0.70 + R.g * 0.85);
			c *= mix(0.55, 1.0, crack);
			c = mix(c, vec3(0.34, 0.20, 0.15), smoothstep(0.12, 0.30, big + mid * 0.4) * 0.4);
		} else if (b == 14) {                   // hot springs: mineral crusts in rings around the pools
			float ring = pond + mid * 0.25;
			c = mix(G * vec3(1.05, 1.02, 0.72), vec3(0.80, 0.74, 0.62) * (0.9 + S.r * 0.2), smoothstep(-0.95, -0.55, ring));
			c = mix(c, vec3(0.86, 0.60, 0.26) * (0.9 + small * 0.5), smoothstep(-0.50, -0.30, ring));
			c = mix(c, vec3(0.62, 0.30, 0.12) * (0.95 + small * 0.4), smoothstep(-0.20, -0.06, ring));
		} else if (b == 18) {                   // cave floor
			c = R * vec3(0.72, 0.68, 0.64) * (0.80 + mid * 0.5);
			c = mix(c, S * vec3(0.42, 0.38, 0.33), smoothstep(0.02, 0.22, mid + big * 0.5));
			c *= mix(0.72, 1.0, crack2);
		} else if (b == 19) {                   // the top of a cave wall: solid rock, nearly black
			c = R * vec3(0.20, 0.19, 0.20) * (0.9 + mid * 0.4);
		} else if (b == 20) c = R * vec3(0.30, 0.24, 0.22);
		else if (b == 21) {                     // crystals in the floor
			c = R * vec3(0.46, 0.44, 0.58) * (0.85 + mid * 0.4);
			float vein = smoothstep(0.06, 0.0, V.r) * smoothstep(-0.08, 0.12, mid + small * 0.4);
			float gem = smoothstep(0.90, 0.98, V.g) * smoothstep(0.10, 0.3, V.r);
			shine += mix(vec3(0.35, 0.75, 1.0), vec3(0.75, 0.45, 1.0), smoothstep(-0.2, 0.2, big)) * (vein * 0.45 + gem * 0.6) * (0.75 + 0.25 * sin(TIME * 0.9 + V.g * 40.0)) * (i == 0 ? 1.0 - share : share);
		} else if (b == 22) {                   // moss that gives a little light
			c = mix(R * vec3(0.50, 0.50, 0.44), G * vec3(0.46, 0.80, 0.52), smoothstep(-0.12, 0.10, mid + small * 0.5));
			shine += vec3(0.10, 0.42, 0.30) * smoothstep(0.80, 1.0, cell_noise(m * 5.0)) * smoothstep(-0.05, 0.12, mid) * (0.6 + 0.4 * sin(TIME * 0.7 + V.g * 30.0)) * 0.6;
		} else if (b == 23) c = R * vec3(0.42, 0.44, 0.44);
		float tame = b == 9 ? 0.62 : b == 6 ? 0.55 : b == 14 ? 0.66 : b == 3 || b == 5 || b == 7 || b == 12 ? 0.74 : 1.0;      // earth and moss are duller than one thinks
		c = mix(vec3(dot(c, vec3(0.35, 0.50, 0.15))), c, tame) * (b == 9 ? 0.86 : b == 5 ? 0.90 : 1.0);
		look[i] = c;
	}
	vec3 c = mix(look[0], look[1], share > 0.0 ? smoothstep(0.30, 0.50, share + small * 0.16) * 0.5 : 0.0);
	if (b1 == 0 || b1 == 16 || b1 == 15 || b1 == 24) c = base;
	float mud_bank = blend_height(smoothstep(-0.45, -0.10, pond), clay.height, carpet.height);
	mud_bank *= b1 <= 5 || b1 == 12 || b1 == 9 || b1 == 7 || b1 == 8 ? 0.84 : 0.0;
	c = mix(c, clay.base * vec3(0.62, 0.57, 0.51) * (0.92 + small * 0.5), mud_bank);
	float humus = b1 == 3 || b1 == 7 || b1 == 12 ? 1.0 - smoothstep(-0.11, 0.15, mid + small * 0.6) : woods;
	vec4 detail = mix(beach.detail, mix(carpet.detail, duff.detail, humus), grass_line);
	detail = mix(detail, clay.detail, b1 == 9 || b1 == 8 || b1 == 11 ? 1.0 : mud_bank);
	if (b1 == 6 || b1 == 10) detail = powder.detail;
	if (b1 == 13 || b1 == 17 || cave) {
		Surface basalt = surface(5, broken.yx, 5.4, footprint);
		c *= 0.61 + basalt.height * 0.78;
		detail = mix(gravel.detail, basalt.detail, 0.65);
	}
	// Trails of loose stone run along the foot of a ledge and over the passes.
	float scree = (1.0 - smoothstep(6.0, 40.0, low + mid * 30.0)) * solid * (1.0 - face);
	float grit = blend_height(max(scree * 0.80, ramp * 0.69) + small * 0.35, gravel.height, carpet.height);
	grit *= float(!cave) * smoothstep(0.02, 0.08, h);
	vec3 trail = mix(gravel.base * vec3(1.04, 0.97, 0.84), beach.base * vec3(0.86, 0.82, 0.74), ramp * 0.64);
	c = mix(c, trail, grit);
	detail = mix(detail, gravel.detail, grit);

	// ---- what happened here
	vec4 past = texture(SPECULAR_SHININESS_TEXTURE, (inside + vec2(small, grain) * 14.0) / 800.0);
	float trod = smoothstep(0.12, 0.55, past.r + small * 0.35 + grain * 0.15);
	if (!cave) {
		float path = trod * 0.82 * smoothstep(0.05, 0.1, h);
		c = mix(c, clay.base * (0.66 + S.r * 0.26 + mid * 0.2), path);
		detail = mix(detail, clay.detail, path);
	}
	c = mix(c, vec3(0.075, 0.068, 0.066) * (0.8 + R.g * 0.9), smoothstep(0.10, 0.50, past.g + small * 0.4 + mid * 0.2) * 0.92);

	// ---- snow lies on what is flat
	float dry_land = smoothstep(0.03, 0.08, h) * smoothstep(-0.02, -0.16, pond);
	float snow = b1 == 13 || b1 == 17 || b1 == 14 || cave ? 0.0 : snow_here * dry_land * (1.0 - trod * 0.75) * (b1 == 6 ? 0.45 : 1.0);
	snow = blend_height(snow * (1.0 - 0.60 * ramp), powder.height, gravel.height);
	c = mix(c, powder.base * (0.97 + mid * 0.22 + small * 0.16 + grain * 0.05), snow * 0.95);
	detail = mix(detail, powder.detail, snow);
	if (!cave) c = mix(c, fallen * (0.95 + mid * 0.2), clamp(dusting * 1.3 - 0.3 + mid * 0.9 + small * 0.5, 0.0, 1.0) * dusting * 0.75 * dry_land);

	// The rim catches sunlight, the side nearest the sun falls into shade.
	// Use the same impressions for crushed meadow, scooped snow and pools in mud.
	vec2 mark_uv = (world * 26.0 - fs_region.xy) / fs_region.zw;
	if (fs_region.z > 1.0 && !cave && face == 0.0 && all(greaterThan(mark_uv, vec2(0.0))) && all(lessThan(mark_uv, vec2(1.0)))) {
		vec3 mark = texture(fs_contact, mark_uv).rgb;
		float pressed = clamp(mark.g + (grain + small) * mark.g * 0.32, 0.0, 1.0);
		float cover = max(snow, snow_here * dusting * dry_land);
		float soft = max(cover, max(1.0 - smoothstep(0.035, 0.13, h), smoothstep(-0.60, -0.04, pond)));
		float damp = max(rain, mark.b);
		c *= 1.0 - mark.r * 0.055;
		if (pressed > 0.003) {
			vec2 shift = fs_sun.xy * 1.85 / fs_region.zw;
			float edge = texture(fs_contact, mark_uv + shift).g - texture(fs_contact, mark_uv - shift).g;
			vec3 earth = mix(c * vec3(0.84, 0.78, 0.74), vec3(0.205, 0.145, 0.09) * (1.0 + small), 0.55 * damp);
			c = mix(c, mix(earth, vec3(0.37, 0.49, 0.61) * (1.0 + small * 0.5), cover), pressed * (0.68 + soft * 0.25));
			float pool = smoothstep(0.35, 0.75, pressed + grain * 0.15) * damp * (1.0 - cover);
			c = mix(c, vec3(0.26, 0.36, 0.40) + vec3(0.18) * smoothstep(0.05, 0.3, mid + grain * 0.23), 0.74 * pool);
			c *= 1.0 + edge * (0.28 + soft * 0.39) * (1.0 - 0.65 * night);
		}
		float stain = max(0.0, mark.b - mark.g) * (1.0 - rain * 0.55);
		c = mix(c, c * vec3(0.68, 0.19, 0.12) + vec3(0.088, 0.0, 0.0), stain * clamp(0.72 + grain * 0.4, 0.0, 1.0));
	}

	// ---- relief: light on slopes, faces, rims, shadows
	float damp = max(mud_bank * 0.72, 1.0 - smoothstep(0.0, 0.034, h));
	float dampness = max(damp, rain * 0.95) * (1.0 - snow);
	float direct = (1.0 - 0.65 * night) * (1.0 - max(rain, fs_gold.z) * 0.43) * (cave ? 0.32 : 1.0);
	vec2 grade = vec2(-gradient.x, gradient.y) * (91.0 + ramp * 208.0);
	vec3 normal = relief_normal(detail, clamp(grade, vec2(-0.68), vec2(0.68)));
	c = daylight(c, detail, normal, dampness, direct, fs_sun);
	c *= 1.0 + (0.18 * slope + 0.067 * min(lev, 5.0)) * (1.0 - 0.67 * snow);
	// The high side catches the light. The low side sees a band of fractured
	// rock under the turf, even when the long face points away from the camera.
	float rim = (1.0 - smoothstep(0.0, 11.0, high)) * solid;
	float foot = (1.0 - smoothstep(0.0, 28.0, low)) * solid;
	vec3 rim_colour = mix(vec3(0.88, 0.78, 0.55), vec3(0.96, 0.98, 1.0), snow);
	c = mix(c, c * 1.22 + rim_colour * (0.10 + 0.12 * gravel.height), rim * float(!cave) * (1.0 - snow * 0.75));
	if (foot > 0.0 && face == 0.0 && !cave) {
		// Keep the chipped silhouette out of the stone coordinates. Projecting
		// the grain twice makes the bedding shimmer on narrow, receding faces.
		float depth = (lev + 1.0 - r0.r) / steepness;
		vec2 outcrop = vec2(broken.x + broken.y * 0.31, broken.y * 0.36 + depth * 0.051);
		Surface scarp = surface(4, outcrop, 4.2, footprint * 1.78);
		float margin = low - scarp.height * 5.0 + small * 3.0;
		float ledge = 1.0 - smoothstep(7.0, 12.0, margin);
		vec3 cut = scarp.base * (b1 == 9 ? vec3(1.23, 0.76, 0.57) : vec3(0.87, 0.96, 1.05));
		cut = mix(cut, vec3(0.42, 0.56, 0.67) * (0.65 + scarp.height), snow);
		normal = relief_normal(scarp.detail, grade * 0.5);
		cut = daylight(cut, scarp.detail, normal, dampness, direct, fs_sun);
		cut *= (0.48 + 0.54 * smoothstep(0.0, 5.0, low)) * (1.0 - 0.55 * smoothstep(4.0, 10.0, margin));
		c = mix(c * (1.0 - 0.56 * foot), cut, ledge * solid);
		shade *= 1.0 - ledge * 0.74;
	}
	if (face > 0.0) {
		float col = texture(noise, vec2(m.x * 0.16 + lev * 0.37, m.y * 0.02)).r - 0.5, ribs = texture(noise, vec2(m.x * 0.55, m.y * 0.05 + lev)).r - 0.5;
		vec2 wall = vec2(m.x + mid * 0.34 + lev * 5.1, down * 2.3 + m.y * 0.22 + col * 0.41);
		Surface beds = surface(4, wall, 5.8, footprint);
		Surface pillars = surface(5, wall, 4.4, footprint);
		float dark = cave || b1 == 13 || b1 == 17 ? 0.90 : b1 == 9 ? 0.06 : smoothstep(-0.17, 0.21, col + ribs * 0.35) * 0.72;
		detail = mix(beds.detail, pillars.detail, dark);
		vec3 stone = mix(beds.base * vec3(0.93, 1.04, 1.14), pillars.base, dark);
		if (b1 == 9) stone = beds.base * vec3(1.28, 0.81, 0.64);
		else if (b1 == 6) stone = mix(vec3(0.22, 0.52, 0.78), vec3(0.84, 0.95, 0.98), pillars.height);
		else if (b1 == 10) stone *= 1.44;
		else if (b1 == 3 || b1 == 7 || b1 == 12) stone = mix(stone, G * vec3(0.76, 0.91, 0.66), smoothstep(0.02, 0.2, col + small * 0.6 + 0.10 - down * 0.2));
		if (b1 == 21) stone *= vec3(0.75, 0.8, 1.25);
		float turn = gradient.x / steepness;
		normal = relief_normal(detail, vec2(-turn * 0.63, -0.35));
		stone = daylight(stone, detail, normal, rain, direct, fs_sun);
		stone *= max(0.40, 0.93 + turn * -toward.x * 0.27 + ribs * 0.50 + col * 0.28);
		stone = mix(stone, powder.base, snow_here * float(!cave && b1 != 13) * smoothstep(0.12, 0.31, detail.y + ribs + 0.10 - down * 0.23));
		stone *= mix(vec3(1.20, 1.16, 1.10), vec3(0.56, 0.61, 0.72), smoothstep(0.02, 1.0, down));
		stone *= 1.0 - 0.48 * smoothstep(0.88, 1.0, down);
		float lip = 0.042 + small * 0.043 + (beds.height - 0.5) * 0.035;
		stone *= 0.56 + 0.44 * smoothstep(lip, lip + 0.12, down);
		vec3 cap = mix(stone, c * 1.17 + rim_colour * 0.08, (1.0 - smoothstep(lip - 0.012, lip + 0.009, down)) * float(!cave));
		c = mix(c, cap, face);
	}
	c *= 1.0 - 0.40 * shade * float(!cave) * (1.0 - night * 0.7) * (1.0 - fs_gold.z * 0.65) - 0.30 * shade * float(cave);
	float puddle = rain * smoothstep(0.13, 0.20, mid + small * 0.25 + rain * 0.06) * (1.0 - face) * dry_land * (1.0 - snow) * float(!cave);
	c *= mix(0.76, 1.0, smoothstep(-0.004, 0.024 + 0.006 * sin(TIME * 0.7 + mid * 9.0), h));        // wet sand

	// ---- water
	float swell = 0.0045 * sin(TIME * 0.9 + mid * 14.0) + 0.0025 * sin(TIME * 0.53 + big * 20.0);
	float deep = max(swell - h, 0.0);
	float spill = flood * 0.35;
	float shore = pond + spill * step(-0.95, d.b);
	float in_pond = smoothstep(-0.10, 0.075, shore + 0.065 * grain) * step(0.0, h) * (b1 == 17 ? 0.0 : 1.0);
	if (!cave && h > 0.03 && (b1 <= 5 || b1 == 9 || b1 == 12)) {
		// A ragged shelf of silt, pale stones and moss at the water's edge.
		float fringe = smoothstep(-0.51, -0.14, shore + 0.19 * small + 0.12 * grain) * (1.0 - snow) * (1.0 - face);
		vec3 alluvium = mix(s * vec3(0.65, 0.62, 0.57), R * 0.87, smoothstep(0.16, 0.29, V.b) * smoothstep(-0.04, 0.14, small));
		alluvium = mix(alluvium, g * 0.88, smoothstep(-0.02, 0.19, mid - small * 0.34 - shore * 0.33));
		c = mix(c, alluvium * (1.0 - 0.21 * rain - 0.32 * shade), fringe * 0.75);
	}
	float sea = cave ? 0.0 : smoothstep(0.0, 0.006, deep);
	float wet = max(sea, in_pond);
	float ice = wet * smoothstep(0.40, 0.44, cold + small * 0.05) * float(b1 != 14 && b1 != 11 && !cave) * ((b1 == 16 || b1 == 15 || b1 == 0) && sea > 0.5 ? smoothstep(0.98, 1.02, cold) : 1.0);
	bool tar = b1 == 11 && sea < 0.5;
	NORMAL = normal * vec3(1.0, -1.0, 1.0);
	if (wet > 0.0 || puddle > 0.0) {
		float fresh = in_pond * (1.0 - sea);
		// Follow the bank downhill. Finite differences keep the half-float terrain
		// from breaking into speckles as it approaches a flat patch.
		vec2 slope_x = texture(TEXTURE, UV + vec2(0.02, 0.0)).rb - texture(TEXTURE, UV - vec2(0.02, 0.0)).rb;
		vec2 slope_y = texture(TEXTURE, UV + vec2(0.0, 0.02)).rb - texture(TEXTURE, UV - vec2(0.0, 0.02)).rb;
		vec2 downhill = -vec2(slope_x.x, slope_y.x);
		vec2 bank = vec2(slope_x.y, slope_y.y);
		vec2 along = downhill - bank * dot(bank, downhill) / max(dot(bank, bank), 0.003);
		vec2 river_flow = along / max(length(along), 0.003);
		float depth = mix(deep * 9.0, max(pond + spill, 0.0) * 1.7 + 0.25, fresh);
		float fast = face * fresh;
		float sun = fs_gold.y * (1.0 - fs_gold.z * 0.85) * (1.0 - shade * 0.75) * float(!cave);
		vec3 wave = water_contact(m * 26.0) * (1.0 - ice);
		float agitation = min(1.0, length(wave.xy) * 1.8 + abs(wave.z) * 2.2);
		vec2 motion = mix(water_drift, river_flow * float(b1 != 24 && b1 != 7 && !cave), fresh);
		vec2 f1 = vec2(TIME * 0.022, TIME * 0.013), f2 = vec2(-TIME * 0.017, TIME * 0.021);
		float flow = current_at(m * 0.24 + mid * 0.18, motion * 0.68 + wind * 0.16);
		vec2 mw = m + motion * (flow - 0.5) * 0.38;
		float a0 = texture(noise, mw * 0.085 + f1).r + 0.35 * texture(noise, m * 0.24 + f2).r;
		float ax = texture(noise, (mw + vec2(0.45, 0)) * 0.085 + f1).r + 0.35 * texture(noise, (m + vec2(0.45, 0)) * 0.24 + f2).r;
		float ay = texture(noise, (mw + vec2(0, 0.45)) * 0.085 + f1).r + 0.35 * texture(noise, (m + vec2(0, 0.45)) * 0.24 + f2).r;
		vec2 tilt = vec2(ax - a0, ay - a0) * (1.10 + length(wind) * (0.45 + 0.85 * sea)) + wave.xy * 0.95;
		if (rain > 0.02) {      // rings where drops fall
			vec2 q = m * 1.7;
			for (int i = 0; i < 2; i++) {
				vec2 id = floor(q), f = fract(q) - 0.5;
				float n0 = cell_noise(id + float(i) * 17.0), age = fract(TIME * 1.4 + n0);
				vec2 off = f - (vec2(cell_noise(id + 3.1), cell_noise(id + 7.7)) - 0.5) * 0.5;
				float ring = smoothstep(0.05, 0.0, abs(length(off) - age * 0.38)) * (1.0 - age) * step(n0, rain);
				tilt += normalize(off + 0.0001) * ring * 0.25;
				q = q * 1.31 + 5.3;
			}
		}
		vec2 bottom = m + tilt * min(depth * 0.4, 0.24);
		float shoal = texture(noise, bottom * 0.12).r;
		vec3 bed = soil(sand, bottom) * (0.85 + 0.5 * shoal) * mix(vec3(0.94, 1.04, 1.10), vec3(0.63, 0.79, 0.65), fresh);
		if (depth < 1.35 && shoal > 0.49 && !tar && !cave && b1 != 14) {
			float weed = water_grass(bottom, (flow - 0.5) * 0.15);
			bed = mix(bed, vec3(0.15, 0.33, 0.18), weed * smoothstep(0.49, 0.69, shoal) * smoothstep(0.15, 0.34, depth) * (1.0 - smoothstep(0.82, 1.35, depth)) * 0.74);
		}
		if (b1 == 15 && fresh < 0.5) {      // a reef: patches of colour on the bottom
			vec2 q = m + tilt * 0.4;
			vec3 v = texture(cells, q / 7.0).rgb;
			float reef = smoothstep(-0.02, 0.10, texture(noise, q * 0.05).r - 0.5 + (texture(noise, q * 0.4).r - 0.5) * 0.35);
			vec3 hue = v.g < 0.25 ? vec3(0.86, 0.42, 0.34) : v.g < 0.5 ? vec3(0.80, 0.62, 0.30) : v.g < 0.75 ? vec3(0.55, 0.36, 0.60) : vec3(0.30, 0.55, 0.46);
			bed = mix(bed, hue * (0.45 + 0.9 * smoothstep(0.0, 0.3, v.r)), reef * 0.85 * smoothstep(0.02, 0.07, deep));
		}
		// Sunlight focuses in broken, wandering seams on the bed.
		vec2 lens = bottom + vec2(flow - 0.5, a0 - 0.675) * 0.35;
		float net = texture(cells, lens / 10.0 + f1 * 0.32).r;
		float net2 = texture(cells, lens.yx / 17.0 + f2 * 0.44).b;
		float caustic = 1.0 - smoothstep(0.025, 0.15, min(net, net2) + abs(net - net2) * 0.18);
		bed += vec3(0.24, 0.27, 0.22) * caustic * sun * smoothstep(0.035, 0.23, depth) * exp(-depth * 0.6);
		vec3 far = mix(vec3(0.026, 0.155, 0.24), vec3(0.048, 0.24, 0.225), fresh);
		vec3 dim = mix(vec3(2.9, 0.82, 0.67), vec3(2.1, 1.08, 1.28), fresh);
		far = mix(far, mix(vec3(0.10, 0.57, 0.56), vec3(0.11, 0.46, 0.38), fresh), exp(-depth * 0.85));
		if (b1 == 15) {
			far = vec3(0.045, 0.29, 0.34);
			dim = vec3(1.72, 0.58, 0.46);
			bed *= vec3(0.93, 0.89, 0.93);
		}
		if (b1 == 7 || b1 == 8) { far = vec3(0.065, 0.085, 0.045); dim = vec3(3.0, 2.4, 3.6); }
		if (b1 == 14 && fresh > 0.5) { far = vec3(0.03, 0.42, 0.50); dim = vec3(2.2, 0.35, 0.40); bed = vec3(0.86, 0.80, 0.62); }
		if (b1 == 23 || cave) { far = vec3(0.02, 0.10, 0.13); dim = vec3(2.6, 0.9, 0.8); bed *= 0.7; }
		float fish = 0.0;      // dark shapes that glide by
		if (depth > 0.35 && b1 != 14 && !tar) {
			vec2 q = m * 0.16 + vec2(TIME * 0.045, sin(TIME * 0.11) * 0.4);
			vec2 id = floor(q);
			float n1 = cell_noise(id), n2 = cell_noise(id + 9.2);
			vec2 f = (fract(q) - 0.5 - (vec2(n1, n2) - 0.5) * 0.5) / 0.16;
			float a = 0.5 * sin(TIME * 0.4 + n1 * 30.0);
			f = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * f;
			f.y += 0.05 * sin(TIME * 5.0 + f.x * 5.0 + n1 * 9.0);
			fish = step(0.62, n2) * max(smoothstep(0.24, 0.14, length(f * vec2(0.55, 1.6))), smoothstep(0.09, 0.02, abs(f.y) - (-f.x - 0.32) * 0.55) * step(f.x, -0.32) * step(-0.62, f.x)) * smoothstep(0.35, 0.7, depth);
		}
		bed *= 1.0 - fish * 0.6;
		vec3 through = exp(-depth * dim);
		vec3 water = bed * through + far * (1.0 - through);
		water *= 1.0 - fish * 0.25;
		vec2 r1 = mw * 0.62 + f1 * 7.0, r2 = m * 1.15 - f2 * 8.0;      // small ripples on the larger waves
		vec2 fine = vec2(texture(noise, r1).r - texture(noise, r1 + vec2(0.02, 0)).r + texture(noise, r2).r - texture(noise, r2 + vec2(0.02, 0)).r,
			texture(noise, r1).r - texture(noise, r1 + vec2(0, 0.02)).r + texture(noise, r2).r - texture(noise, r2 + vec2(0, 0.02)).r);
		vec3 n = normalize(vec3(-tilt * 0.8 + fine * 0.75, 1.0));
		float sky = smoothstep(-0.5, 1.6, tilt.y * 0.8 + tilt.x * 0.4), slope2 = n.y * 0.8 + n.x * 0.5;
		water *= 1.0 - 0.25 * slope2;
		vec3 horizon = mix(vec3(0.53, 0.73, 0.82), vec3(0.98, 0.73, 0.51), fs_gold.x);
		horizon = mix(horizon, vec3(0.43, 0.50, 0.54), fs_gold.z);
		water = mix(water, horizon, clamp(0.13 - 0.25 * slope2, 0.0, 0.26) * (cave ? 0.23 : 1.0) * (1.0 - night * 0.7));
		// Sediment kicked up by feet, then the silhouettes on the surface.
		water = mix(water, vec3(0.49, 0.40, 0.25), agitation * fresh * exp(-depth * 1.7) * 0.55);
		vec2 distortion = tilt * vec2(6.5, 11.0) + fine * vec2(5.0, 8.0);
		vec2 uv_mirror = (m * 26.0 - water_window.xy + distortion) / water_window.zw;
		if (water_window.z > 1.0 && !tar && wet > 0.0) {
			vec4 mirror = texture(water_mirror, uv_mirror);
			vec3 image = mirror.rgb / max(mirror.a, 0.015);
			vec2 inset = min(uv_mirror, 1.0 - uv_mirror);
			float cover = mirror.a * smoothstep(0.0, 0.017, min(inset.x, inset.y));
			water = mix(water, image * vec3(0.55, 0.72, 0.81), cover * (0.52 - 0.12 * sea - 0.14 * rain - 0.09 * agitation));
			// Broken amber streaks directly below campfires and carried torches.
			for (int i = 0; i < 4; i++) {
				vec4 flame = water_fire[i];
				if (flame.z <= 0.0) break;
				vec2 p = (m * 26.0 - flame.xy + distortion * 2.0) / flame.zw;
				float streak_light = max(0.0, 1.0 - abs(p.x) - abs(p.y - 0.2)) * smoothstep(-0.25, 0.12, p.y);
				water += vec3(0.95, 0.47, 0.12) * streak_light * max(0.0, 0.5 - slope2 * 0.65) * (night + 0.25) / max(lamp, vec3(0.25));
			}
		}
		vec3 glint = mix(vec3(1.0, 0.97, 0.83), vec3(1.0, 0.69, 0.36), fs_gold.x);
		vec3 half_ray = normalize(fs_sun + vec3(0.0, 0.64, 0.77));
		float flash = pow(clamp(dot(n, half_ray), 0.0, 1.0), 110.0);
		water += glint * sun * (flash * 0.54 + smoothstep(0.04, 0.24, wave.z) * 0.23);
		float crest = smoothstep(0.63, 0.84, flow + 0.18 * texture(noise, m * 0.5 - f1 * 2.0).r) * smoothstep(0.35, 0.9, length(wind)) * smoothstep(0.08, 0.25, deep);
		float steep = length(downhill) / 32.0;
		float edge = deep / clamp(steep / 0.0006, 0.08, 1.3) + small * 0.011 + mid * 0.006;      // foam is as wide on a flat shore as on a steep one
		// a dense line where the wave ends, thinning out into lace behind it
		float lace = texture(noise, m * 0.55 + f1 * 2.5).r * 0.5 + texture(noise, m * 1.5 - f2 * 3.0).r * 0.32 + texture(noise, m * 3.7 + f1 * 4.0).r * 0.18;
		float beat = 0.030 + 0.012 * sin(TIME * 0.7 + big * 25.0);
		float thick = 0.72 * smoothstep(0.010, 0.001, edge) + 0.30 * smoothstep(0.010, 0.0, abs(edge - beat)) + 0.10 * smoothstep(0.060, 0.0, edge);
		float foam = smoothstep(0.0, 0.16, thick * 0.62 + lace - 0.70) * smoothstep(0.02, 0.25, thick) * 0.92;
		float shoals = (1.0 - smoothstep(0.0, 0.11, shore)) * smoothstep(0.42, 0.69, lace + (flow - 0.5) * 0.42);
		float froth = (smoothstep(0.68, 0.91, flow + lace * 0.21) * 0.33 + shoals * 0.34) * length(motion) * fresh;
		float wake = smoothstep(0.09, 0.29, wave.z + wave.y * 0.15) * (0.24 + lace * 0.44);
		water = mix(water, vec3(0.89, 0.96, 0.93), clamp((foam + crest * 0.5) * sea * (b1 == 8 ? 0.3 : 1.0) + froth + wake, 0.0, 1.0));
		if (tar) {
			water = vec3(0.022, 0.020, 0.022) + vec3(0.30, 0.31, 0.34) * smoothstep(0.10, 0.9, tilt.y * 2.0 + tilt.x) * 0.6;
			vec2 q = m * 0.55, f = fract(q) - 0.5;
			float age = fract(TIME * 0.16 + cell_noise(q));
			water += vec3(0.10) * smoothstep(0.04, 0.0, abs(length(f) - age * 0.22)) * step(0.7, cell_noise(q + 3.0)) * step(age, 0.9);
		}
		if (b1 == 14 && fresh > 0.5) water += vec3(0.10) * smoothstep(0.02, 0.2, texture(noise, m * 0.12 + vec2(0.0, TIME * 0.05)).r - 0.5);
		// Keep the river's colour under falling water. Blend at both sides of
		// the contour so the whitewater can spill into the pool below.
		if (fresh > 0.0 && !tar) {
			vec4 above = texture(NORMAL_TEXTURE, on_map(inside - vec2(0.0, 26.0)));
			float rise = above.r + wob - t0;
			float foot = min(t0 - lev, lev + 1.0 - t0);
			float plunge = (1.0 - smoothstep(0.0, max(0.001, rise), foot)) * float(above.g > WAY_UP && rise > 0.0);
			if (fast > 0.0) {
				vec2 run = vec2(m.x + mid * 0.36, m.y - TIME * 5.8);
				float curtain = texture(noise, run * vec2(0.35, 0.063)).r;
				float ribbon = texture(noise, run * vec2(1.5, 0.21) + curtain * 0.18).r;
				float white = smoothstep(0.50, 0.80, curtain * 0.50 + ribbon * 0.50 + (lace - 0.5) * 0.19);
				float lip = smoothstep(0.0, 0.27, (lev - tdown) / max(0.001, t0 - tdown));
				lip *= smoothstep(0.0, 0.038, r0.g - WAY_UP);
				vec3 falling = mix(water * vec3(0.86, 0.94, 1.04), vec3(0.37, 0.79, 0.81), curtain);
				falling = mix(falling, vec3(0.92, 0.99, 0.98), white);
				water = mix(water, falling, fast * lip * (0.90 - plunge * 0.4));
			}
			float spray = smoothstep(0.24, 0.78, lace + (flow - 0.5) * 0.44 + plunge * 0.19);
			water = mix(water, vec3(0.86, 0.96, 0.95), fresh * spray * plunge * 0.87);
		}
		vec3 sheet = mix(vec3(0.62, 0.76, 0.84), vec3(0.84, 0.91, 0.95), smoothstep(-0.1, 0.15, mid + small * 0.3));
		sheet = mix(sheet, vec3(0.93, 0.97, 1.0), smoothstep(0.030, 0.0, V2.r) * 0.9 + smoothstep(0.02, 0.0, V.r) * 0.35);
		water = mix(water, sheet * (0.96 + grain * 0.05), ice);
		if (wet <= 0.0) water = mix(c * 0.55, vec3(0.40, 0.46, 0.50), 0.35 + sky * 0.45);
		c = mix(c, water, max(wet, puddle * 0.8));
		NORMAL = normalize(vec3(-tilt * 0.8, 1.0));
	}

	// ---- lava
	if (!cave) c *= fs_light(world * 26.0, 0.0);
	float hot = r0.a + lava_rise + mid * 0.30 + small * 0.12;
	if (b1 == 20 || b2 == 20) hot = max(hot, r0.a + 0.10 + mid * 0.5 + small * 0.2);
	if (r0.a > -0.95 && hot > -0.9) {
		float on = smoothstep(-0.02, 0.05, hot) * (1.0 - face * 0.4);
		vec2 q = m + vec2(0.0, 1.0) * TIME * 0.06;
		float crust = mix(texture(cells, q / 11.0 + vec2(small, mid) * 0.06).r, texture(cells, q.yx / 37.0 + vec2(mid, big) * 0.12).r * 1.5, smoothstep(0.35, 0.75, r0.a + big * 0.8));
		float skin = smoothstep(0.02, 0.26, crust + small * 0.25 - 0.10 * smoothstep(0.1, 0.6, hot));
		vec3 fire = mix(vec3(1.35, 0.92, 0.30), vec3(1.10, 0.28, 0.05), smoothstep(0.0, 0.7, skin));
		fire *= 0.9 + 0.25 * sin(TIME * 1.3 + V2.g * 30.0 + mid * 20.0);
		vec3 dark = vec3(0.10, 0.065, 0.06) * (0.7 + R.g);
		c = mix(c, dark, on * skin);
		shine = mix(shine, mix(fire, vec3(0.55, 0.07, 0.01) * 0.6, skin * 0.92), on);
		shine += vec3(0.95, 0.30, 0.07) * smoothstep(-0.55, 0.0, hot) * (1.0 - on) * (0.16 + 0.34 * (1.0 - crack)) * (0.55 + 0.45 * night);
		c *= 1.0 - on * 0.7;
	}
	c += shine / max(lamp, vec3(0.12));
	COLOR = vec4(c, 1.0);
}
