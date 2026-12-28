shader_type canvas_item;
#include "res://art/daylight.gdshaderinc"
// Each instance is a stand. Keep roots still and turn the little plants
// around the parent, so the same arrangement never repeats in a line.
uniform vec2 wind;
uniform float spring;
uniform float autumn;
uniform float snow;
uniform float rainfall;
uniform sampler2D fs_contact : repeat_disable, filter_linear, hint_default_black;
uniform vec4 fs_region = vec4(0.0, 0.0, 1.0, 1.0);
varying flat vec2 cell;
varying flat vec3 hue;
varying flat float fade;
varying flat float mirror;
varying flat vec2 ground_uv;
varying flat float crushed;
varying flat float wet;
varying flat float occlusion;
varying vec2 place;

void vertex() {
	float index = floor(UV.x * 0.5);
	UV.x -= index * 2.0;
	bool main_plant = index == 19.0;
	float form = floor(fract(INSTANCE_CUSTOM.x) * 20.0);
	float row = main_plant ? floor(INSTANCE_CUSTOM.x) : INSTANCE_CUSTOM.y;
	float seed = float(INSTANCE_ID) * 0.618034 + form * 0.1311;
	float own = fract(sin(seed * 3.7 + index * 13.73) * 41.89);
	float phase = fract(seed + index * 0.381966 + own * 0.27);
	float col = main_plant ? form : mod(form + index * 7.0 + 1.0, 20.0);
	cell = vec2(col, row);
	float width = main_plant ? INSTANCE_CUSTOM.z : 3.4 + own * own * 7.3;
	float radius = main_plant ? 0.0 : sqrt((index + 1.0) / 19.0) * (8.0 + fract(seed) * 16.0);
	vec2 root = vec2(cos(phase * TAU), sin(phase * TAU) * (0.43 + 0.45 * own)) * radius;
	vec2 offset = mat2(MODEL_MATRIX) * root;
	vec2 world = MODEL_MATRIX[3].xy + offset;
	ground_uv = fract(MODEL_MATRIX[3].xy / 800.0) + offset / 800.0;
	float water = float(row == 6.0 || row == 7.0);
	occlusion = (main_plant ? 0.26 : 0.06) * (1.0 - water * 0.76);
	float stiff = float(row == 4.0 || row == 9.0 || row == 11.0 || row == 13.0 || row == 14.0);
	float flex = 1.0 - 0.44 * stiff - 0.78 * water;
	// Bend about each individual root, including the little plants around a crown.
	vec2 blade = (UV - vec2(0.5, 0.76)) * width;
	vec2 field = (world - fs_region.xy) / fs_region.zw;
	crushed = 0.0;
	wet = rainfall;
	if (all(greaterThan(field, vec2(0.0))) && all(lessThan(field, vec2(1.0)))) {
		vec3 mark = textureLod(fs_contact, field, 0.0).rgb;
		wet = max(mark.b, rainfall);
		crushed = flex * max(smoothstep(0.0, 0.63, mark.r), mark.g * 0.91);
		if (crushed > 0.001) {
			vec2 dx = vec2(5.0 / fs_region.z, 0.0);
			float push = textureLod(fs_contact, field - dx, 0.0).r - textureLod(fs_contact, field + dx, 0.0).r;
			blade.x -= blade.y * crushed * clamp(push * 1.6 + (own - 0.5) * 0.7, -1.0, 1.0);
			blade.y *= 1.0 - crushed * 0.83;
		}
	}
	float bending = (1.0 - water) * pow(max(0.76 - UV.y, 0.0), 2.0);
	float gust = 0.66 + 0.34 * sin(dot(world, vec2(0.033, 0.019)) - TIME * 2.4);
	float wave = wind.x * gust + (0.10 + length(wind) * 0.32) * sin(TIME * 3.1 + phase * TAU);
	blade.y *= 1.0 - rainfall * flex * (0.14 + 0.04 * gust);
	VERTEX = root + blade;
	VERTEX.x += wave * bending * width * 0.26 * (1.0 - crushed);
	VERTEX.y += water * sin(TIME * 1.8 + phase * TAU) * width * 0.017;
	place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	mirror = step(0.5, own);
	float light = INSTANCE_CUSTOM.w * (0.88 + 0.24 * own);
	hue = vec3(0.97 + 0.09 * phase, 1.0, 1.02 - 0.13 * phase) * light;
	float change = row == 14.0 ? 1.0 : row == 9.0 ? 0.78 : row == 13.0 || row == 4.0 ? 0.05 : 0.26;
	hue *= mix(vec3(1.0), vec3(1.78, 0.88, 0.45), autumn * change);
	hue *= mix(vec3(1.0), vec3(1.04, 1.11, 0.92), spring * (1.0 - water));
	fade = (main_plant ? 1.0 : 0.79 - snow * 0.39) * (1.0 - crushed * 0.63);
}

void fragment() {
	vec2 q = vec2(mix(UV.x, 1.0 - UV.x, mirror), UV.y);
	// Cap the footprint inside each cell's transparent gutter when zoomed out.
	float lod = clamp(log2(max(fwidth(q.x), fwidth(q.y)) * 128.0), 0.0, 3.0);
	vec2 atlas = (cell + q) / vec2(20.0, 16.0);
	vec4 c = textureLod(TEXTURE, atlas, lod);
	vec2 memory = texture(SPECULAR_SHININESS_TEXTURE, ground_uv).rg;
	float trampled = smoothstep(0.12, 0.65, memory.r);
	float burn = smoothstep(0.08, 0.46, memory.g);
	vec3 n = textureLod(NORMAL_TEXTURE, atlas, lod).rgb;
	n.r = mix(n.r, 1.0 - n.r, mirror);
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = 0.18;
	vec3 half_ray = normalize(vec3(fs_sun.x, fs_sun.z - 0.56, 1.5));
	float sheen = pow(clamp(dot(n * 2.0 - 1.0, half_ray), 0.0, 1.0), 16.0) * fs_gold.y;
	c.rgb = c.rgb * hue * (1.0 - 0.17 * wet) + vec3(0.14, 0.17, 0.15) * sheen * wet;
	c.rgb = mix(c.rgb, vec3(0.78, 0.83, 0.91), snow * smoothstep(0.48, 0.78, n.g));
	c.rgb = fs_leaf(c.rgb, n, place, UV, 1.0 - UV.y) * (1.0 - 0.24 * crushed);
	// A low, soft contact shadow at each root. Blend behind the blades
	// before fading the entire plant with the path and fire masks.
	vec2 foot = (UV - vec2(0.5, 0.76)) * vec2(2.7, 6.2);
	float shade = occlusion * (1.0 - c.a) * (1.0 - smoothstep(0.0, 1.0, dot(foot, foot)));
	c.rgb = mix(c.rgb, vec3(0.065, 0.092, 0.082), shade / max(c.a + shade, 0.001));
	COLOR = vec4(c.rgb * (1.0 - burn * 0.82), (c.a + shade) * fade * (1.0 - trampled * 0.91) * (1.0 - burn * 0.88));
}
