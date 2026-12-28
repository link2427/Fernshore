shader_type canvas_item;
#include "res://art/daylight.gdshaderinc"
// Trees, bushes, grass, rocks and everything else that grows: they sway, change with the seasons and carry snow.
uniform vec2 wind = vec2(0.0);
uniform float sway = 1.0;          // how far the top moves
uniform float flex = 0.0;          // how far feet can push it over
uniform float rainfall = 0.0;
uniform bool submerged = false;
uniform sampler2D fs_contact : repeat_disable, filter_linear;
uniform vec4 fs_region = vec4(0.0, 0.0, 1.0, 1.0);
uniform float leaves = 0.0;        // 1 turns yellow and red in autumn, 0.35 only fades
uniform float autumn = 0.0;
uniform float spring = 0.0;
uniform float snow = 0.0;
uniform bool canopy = false;
uniform vec2 viewer;
uniform float tremble = 0.0;       // how far leaves move by themselves
varying flat float gust;
varying flat vec2 where;
varying vec2 place;
varying flat float crushed;
varying flat float dew;
varying float own;                 // a number of its own for every plant
varying vec4 tint;

void vertex() {
	vec2 at = MODEL_MATRIX[3].xy;
	own = fract(sin(dot(floor(at), vec2(12.9898, 78.233))) * 43758.5453);
	float id = own * 6.28 + float(INSTANCE_ID) * 0.7;
	where = at;
	gust = 0.35 + 1.3 * smoothstep(0.35, 0.70, textureLod(noise, at * 0.00042 + vec2(-TIME * 0.035, TIME * 0.008), 0.0).r);
	float s = length(wind);
	float move = wind.x * 5.0 * gust + s * 2.4 * sin(TIME * (1.6 + s * 2.4) + id) + 0.5 * sin(TIME * 1.1 + id);
	float up = 1.0 - UV.y;
	crushed = 0.0;
	dew = 0.0;
	vec2 field = (at - fs_region.xy) / fs_region.zw;
	if (flex > 0.0 && all(greaterThan(field, vec2(0.0))) && all(lessThan(field, vec2(1.0)))) {
		vec3 mark = textureLod(fs_contact, field, 0.0).rgb;
		dew = mark.b;
		// Part to either side of a passing animal, then spring back. Older tracks stay low.
		float force = smoothstep(0.0, 0.63, mark.r);
		crushed = flex * max(force, mark.g * 0.91);
		if (crushed > 0.001) {
			vec2 dx = vec2(5.0 / fs_region.z, 0.0);
			float push = textureLod(fs_contact, field - dx, 0.0).r - textureLod(fs_contact, field + dx, 0.0).r;
			// Bending about the origin keeps the roots fixed, including scaled sprites.
			VERTEX.x -= VERTEX.y * crushed * clamp(push * 1.6 + (own - 0.5) * 0.7, -1.0, 1.0);
			VERTEX.y *= 1.0 - crushed * 0.83;
		}
	}
	VERTEX.x += move * sway * up * up * (1.0 - crushed) / max(length(MODEL_MATRIX[0].xy), 0.001);
	VERTEX.y *= 1.0 - rainfall * flex * (0.14 + 0.04 * gust);
	place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	tint = COLOR;
}

void fragment() {
	vec2 q = UV * 7.0 + where * 0.01;
	vec2 uv = UV + vec2(sin(TIME * 4.1 + q.y * 5.0 + q.x * 3.0), cos(TIME * 3.3 + q.x * 6.0)) * tremble * (1.0 - UV.y) * gust;
	vec2 ripple = vec2(0.0);
	if (submerged) {
		vec2 w = place / 26.0 * 0.085 + TIME * vec2(0.022, 0.013);
		ripple = vec2(texture(noise, w + vec2(0.03825, 0.0)).r, texture(noise, w + vec2(0.0, 0.03825)).r) - texture(noise, w).r;
		uv += ripple * 0.087;
	}
	vec4 c = texture(TEXTURE, uv);
	NORMAL_MAP = texture(NORMAL_TEXTURE, uv).rgb;
	// Thin blades transmit firelight even when the painted normal faces away.
	NORMAL_MAP_DEPTH = mix(0.52, 0.12, flex);
	vec2 n = NORMAL_MAP.rg - 0.5;
	float live = smoothstep(0.0, 0.10, c.g - max(c.r * 0.96, c.b));
	float green = live * leaves;
	float light = dot(c.rgb, vec3(0.35, 0.55, 0.10));
	vec3 fall = mix(mix(vec3(1.75, 1.18, 0.30), vec3(1.85, 0.72, 0.22), smoothstep(0.3, 0.6, own)), vec3(1.55, 0.38, 0.20), smoothstep(0.68, 0.92, own));
	c.rgb = mix(c.rgb, light * fall, green * autumn * (0.72 + 0.28 * own));
	c.rgb = mix(c.rgb, c.rgb * vec3(1.02, 1.12, 0.85), green * spring);
	// Fresh flowers catch the light at the tips of flowering branches.
	float tips = smoothstep(0.34, 0.55, light + n.y * 0.22);
	c.rgb = mix(c.rgb, light * vec3(1.85, 1.52, 1.26), tips * green * spring * step(0.86, own) * step(0.9, leaves));
	if (submerged) {
		c.rgb = mix(c.rgb * vec3(0.83, 0.99, 1.02), vec3(0.09, 0.52, 0.57), 0.27);
		c.rgb += smoothstep(0.14, 0.40, abs(ripple.x - ripple.y)) * fs_gold.y * vec3(0.13, 0.21, 0.20);
		c.a *= 0.70;
	} else {
		float wet = max(dew, rainfall);
		c.rgb *= 1.0 - crushed * 0.24 - wet * (0.16 - 0.05 * live);
		// The sprite bake stores the two signed normal components in red and green.
		vec3 normal = vec3(n * 2.0, sqrt(max(0.0, 1.0 - 4.0 * dot(n, n))));
		float gloss = clamp(dot(normal, normalize(vec3(fs_sun.x * 0.62, -0.19, 1.0))), 0.0, 1.0);
		c.rgb += vec3(0.84, 0.93, 1.0) * pow(gloss, 27.0) * wet * (0.08 + live * 0.12) * fs_gold.y;
		c.rgb = mix(c.rgb, vec3(0.80, 0.86, 0.95) * (0.72 + light * 0.75), snow * smoothstep(-0.02, 0.26, n.g) * 0.94);
	}
	c.rgb = fs_leaf(c.rgb, NORMAL_MAP, place, uv, 1.0 - uv.y);
	c.a *= 1.0 - crushed * 0.63;
	// A soft grounding shadow for the thousands of little unshadowed meadow plants.
	if (flex > 0.8) {
		vec2 root = (uv - vec2(0.5, 0.67)) * vec2(2.65, 5.4);
		float shade = 0.20 * (1.0 - smoothstep(0.0, 1.0, dot(root, root))) * (1.0 - c.a) * (1.0 - crushed);
		c.rgb = mix(c.rgb, vec3(0.075, 0.092, 0.070), shade / max(c.a + shade, 0.001));
		c.a += shade;
	}
	// Let the player see the edge beneath the trees immediately ahead.
	if (canopy) {
		float foreground = smoothstep(-6.0, 34.0, where.y - viewer.y);
		float near_feet = 1.0 - smoothstep(22.0, 102.0, length((place - viewer) * vec2(0.93, 1.09)));
		c.a *= 1.0 - 0.77 * foreground * near_feet;
	}
	COLOR = c * tint;
}
