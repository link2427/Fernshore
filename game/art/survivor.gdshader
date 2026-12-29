shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://art/figure_light.gdshaderinc"

// Pose.moves supplies three affine rows per bone. Mesh coordinates stay in bind space for
// textile grain, facial features and pigment, so they sit still when the player bends.
uniform vec4 bones[60];
uniform bool outside = false;
uniform float impact = 0.0;
uniform float damage[7];
uniform vec3 flesh;
uniform vec3 hair;
uniform vec3 iris;
uniform vec3 cloth;
uniform vec3 legs;
uniform vec3 trim;
uniform vec3 leather;
uniform vec3 dye;
uniform int outfit;
uniform int detail;
uniform int paint;
uniform bool portrait;
uniform float blink;
uniform float wet;
uniform float mud;
uniform float burnt;
uniform float pale;
uniform float cold;
varying vec3 rest;
varying vec3 normal;
varying vec3 world;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.13313, 0.16387, 0.11191));
	q += dot(q, q.yzx + 23.23);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p), f = smoothstep(vec2(0), vec2(1), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1,0)), f.x), mix(hash(i + vec2(0,1)), hash(i + vec2(1)), f.x), f.y);
}

void vertex() {
	vec4 a = vec4(0), b = vec4(0), c = vec4(0);
	for (int i = 0; i < 2; i++) {
		int k = int(CUSTOM0[i] + 0.5) * 3;
		a += bones[k] * CUSTOM1[i]; b += bones[k + 1] * CUSTOM1[i]; c += bones[k + 2] * CUSTOM1[i];
	}
	rest = VERTEX * 1000.0;
	if (blink > 0.0 && (UV.x == 4.0 || UV.x == 13.0)) {
		float across = clamp((abs(rest.x) - 32.0) / 17.0, -1.0, 1.0);
		float eye = 1.587 + 0.0013 * across - 0.0046 * cos(across * 1.5708);
		VERTEX.y = mix(VERTEX.y, eye, blink * (UV.x == 4.0 ? 1.0 : 0.68));
	}
	vec4 p = vec4(VERTEX, 1.0);
	VERTEX = vec3(dot(a, p), dot(b, p), dot(c, p));
	normal = MODEL_NORMAL_MATRIX * vec3(dot(a.xyz, NORMAL), dot(b.xyz, NORMAL), dot(c.xyz, NORMAL));
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float band(float d, float width) { return 1.0 - smoothstep(width - 0.75, width + 0.75, abs(d)); }

vec3 features(vec3 colour, vec3 p) {
	vec2 cheek = vec2(abs(p.x), p.y);
	vec2 q = cheek - vec2(34, -11);
	colour *= mix(vec3(1), vec3(1.05, 0.91, 0.93), exp(-dot(q, q) * 0.0013));
	// Soft lid fold, tear duct, nose bridge and the groove under the lower lip.
	float eye = (cheek.x - 32.0) / 17.5;
	float arc = max(0.0, 1.0 - eye * eye);
	colour *= 1.0 - arc * 0.25 * band(p.y - 9.5 - 8.5 * arc, 0.6);
	colour *= 1.0 - arc * 0.15 * band(p.y - 6.5 + 8.5 * arc, 1.0);
	colour *= 1.0 + 0.06 * band(p.x, 5.0) * band(p.y, 23.0);
	colour *= 1.0 - 0.12 * band(p.x, 14.0) * band(p.y + 65.0, 1.5);
	if (detail == 1 || detail == 2) {
		vec2 s = p.xy / (detail == 1 ? 5.1 : 9.8);
		vec2 center = vec2(hash(floor(s)), hash(floor(s) + 71.0)) * 0.8 + 0.1;
		float spot = 1.0 - smoothstep(0.09, 0.24, distance(fract(s), center));
		colour *= 1.0 - 0.44 * exp(-dot(q, q) * 0.0013) * spot;
	}
	if (detail == 3 || detail == 4) {
		float d = detail == 3 ? p.x - 36.0 - p.y * 0.25 : p.x + 42.0 + p.y * 0.39;
		float w = detail == 3 ? band(p.y - 16.0, 29.0) : band(p.y + 26.0, 18.0);
		colour = mix(colour, colour * vec3(1.4, 1.12, 1.16), w * band(d, 1.3));
		colour *= 1.0 - w * band(d + 1.8, 0.6) * 0.38;
	}
	if (detail == 5) {
		float crow = band(cheek.y - 6.0 + 4.0 * sin(cheek.x * 0.4), 0.6) * smoothstep(40.0, 55.0, cheek.x);
		float crease = band(cheek.x - 10.0 + (p.y + 17.0) * 0.59, 1.2) * band(p.y + 42.0, 17.0);
		colour *= 1.0 - 0.23 * (crow + crease + pow(max(0.0, cos(p.y * 1.1)), 5.0) * band(p.y - 44.0, 8.0) * band(p.x, 33.0));
	}
	float d = 0.0;
	if (paint == 1) d = band(p.y - 7.0 - cheek.x * 0.06, 13.0);
	else if (paint == 2) d = max(band(q.y - q.x * 0.35, 3.4), band(q.y + 11.0 - q.x * 0.35, 2.1)) * band(q.x - 12.0, 24.0);
	else if (paint == 3) {
		float r = length(vec2(p.x, p.y - 41.0));
		d = max(band(r, 9.0), band(r - 14.0, 1.6));
	} else if (paint == 4) d = smoothstep(-1.0, 1.0, p.x) * smoothstep(-37.0, -33.0, p.y + p.x * 0.43);
	else if (paint == 5) d = max(band(p.x, 3.4), band(cheek.x - 11.0, 1.8)) * smoothstep(66.0, 70.0, -p.y);
	return mix(colour, dye, d * (0.68 + 0.26 * noise(p.xy * 0.85)));
}

void fragment() {
	if (!outside && world.y < -0.05) discard;
	int m = int(UV.x + 0.5);
	vec3 n = normalize(normal);
	vec3 h = rest - vec3(0, 1580, 50);
	vec2 xy = rest.xy + rest.z * vec2(0.31, 0.47);
	vec3 c = flesh;
	float gloss = 0.03;
	float grain = noise(xy * 0.78);
	if (m <= 2) {
		if (m == 1 && h.z > 22.0) c = features(c, h);
		if (m == 2) c *= vec3(1.02, 0.72, 0.78);
		c *= mix(vec3(1), vec3(1.18, 0.64, 0.58), burnt);
		c = mix(c, vec3(dot(c, vec3(0.5, 0.36, 0.14))) * vec3(1.14, 1.09, 1.04), pale * 0.81);
		c *= mix(vec3(1), vec3(0.88, 0.90, 1.12), cold);
		c *= 0.95 + grain * 0.09;
	} else if (m == 3) {
		float strand = noise(vec2(h.x * 0.55 + h.z * 0.33 + sin(h.y * 0.06), h.y * 0.04));
		c = hair * (0.72 + strand * 0.65);
		gloss = 0.06;
	} else if (m == 4) {
		vec2 eye = vec2(abs(h.x) - 31.6, h.y - 8.1);
		float r = length(eye);
		c = mix(iris * (0.85 - 0.06 * eye.y), vec3(0.79, 0.75, 0.68), smoothstep(6.4, 7.0, r));
		c *= 1.0 - 0.64 * band(r - 6.2, 0.63);
		c = mix(c, vec3(0.052, 0.04, 0.038), band(r, 3.3));
		c = mix(c, vec3(1.0), 1.0 - smoothstep(0.6, 1.7, length(eye - vec2(-2.3 * sign(h.x), 2.3))));
		c *= 1.0 - 0.3 * smoothstep(2.0, 5.8, eye.y);
		gloss = 0.17;
	} else if (m == 5 || m == 13) c = vec3(0.13, 0.085, 0.067);
	else if (m == 6 || m == 7 || m == 9) {
		c = m == 6 ? cloth : m == 7 ? legs : trim;
		// Skins and nettle cloth, coloured with earth, bark and berries: nothing is bright
		c = mix(vec3(dot(c, vec3(0.34, 0.52, 0.14))) * vec3(1.16, 0.96, 0.73), c, 0.42) * 0.92;
		float seam = 0.0;
		if (m == 6 && rest.z > 21.0 && abs(rest.x) < 186.0) {
			float braid = outfit == 1 ? rest.x - (rest.y - 1180.0) * 0.59 : outfit == 3 ? abs(rest.x) - 27.0 : rest.x;
			float border = band(braid, outfit == 1 ? 18.0 : 10.0) * smoothstep(960.0, 1020.0, rest.y);
			c = mix(c, trim, border);
			float stitch = band(abs(braid) - (outfit == 1 ? 14.0 : 7.0), 1.0);
			c *= 1.0 + border * stitch * (0.32 * sign(sin(rest.y * 0.52)));
			if (outfit == 2) c *= 0.82 + 0.18 * noise(xy * 0.12);
			if (outfit != 1 && rest.y > 1000.0 && rest.y < 1380.0) {
				float loop = band(length(vec2(braid, mod(rest.y, 65.0) - 32.5)), 5.0);
				c = mix(c, vec3(0.80, 0.70, 0.50), loop * 0.0);
				float lace = band(abs(braid) - abs(mod(rest.y, 44.0) - 22.0) * 0.62, 1.7) * band(braid, 13.0);
				c = mix(c, vec3(0.70, 0.56, 0.38), lace);      // laced with sinew
			}
		}
		if (m == 9) {
			vec2 thread = vec2(rest.y, atan(rest.x, rest.z - 20.0) * 162.0);
			float hairs = noise(vec2(thread.y * 0.42 + sin(thread.x * 0.05) * 3.0, thread.x * 0.035));
			c *= 0.62 + 0.62 * hairs;      // fur
			float bottom = outfit == 1 ? 718.0 : outfit == 2 ? 770.0 : outfit == 3 ? 541.0 : 660.0;
			if (rest.y < bottom + 34.0 && abs(rest.x) < 330.0 && rest.y > bottom - 4.0 && rest.y < bottom + 34.0 * hash(vec2(floor(thread.y * 0.16), 3.0))) discard;
		}
		if (m == 6) {
			float waist = band(rest.y - 1000.0, 55.0);
			c *= 1.0 - 0.09 * waist * (1.0 + sin(rest.x * 0.083 + 1.3 * sin(rest.y * 0.038)));
			c *= 1.0 - 0.16 * exp(-abs(rest.y - 972.0) / 46.0);
			c *= 1.0 - 0.28 * exp(-length(vec2(rest.x, rest.y - 1430.0)) / 126.0);
		}
		if (m == 6) {
			// Pieced together from several skins
			vec2 cell = vec2(rest.x * 0.0074 + 0.5 + 0.35 * noise(xy * 0.018), rest.y * 0.0061 + 0.4 * noise(xy.yx * 0.016));
			vec2 to = abs(fract(cell) - 0.5);
			float line = max(to.x, to.y);
			c *= 0.84 + 0.30 * hash(floor(cell) + 5.0);
			seam = smoothstep(0.478, 0.490, line);
			c *= 1.0 - 0.36 * seam;
			c = mix(c, vec3(0.66, 0.55, 0.38), smoothstep(0.450, 0.462, line) * (1.0 - seam) * step(0.45, fract((rest.x + rest.y) * 0.055)) * 0.6);
		} else if (m == 7) {
			// Strips wound crosswise around the leg
			float across = abs(abs(rest.x) - 105.0) * 0.55;
			float wrap = min(abs(mod(rest.y + across, 84.0) - 42.0), abs(mod(rest.y - across, 84.0) - 42.0));
			c = mix(c, leather * 0.86, 1.0 - smoothstep(5.0, 6.5, wrap));
			c *= 1.0 - 0.28 * band(wrap - 7.0, 1.0);
		}
		c *= 0.80 + 0.20 * grain + 0.24 * noise(xy * 0.034) * (0.6 + 0.4 * noise(xy * 0.11));
		gloss = 0.012;
	} else if (m == 8) {
		c = leather * (0.82 + 0.3 * noise(xy * 0.09) + 0.12 * grain);
		gloss = 0.09;
	} else if (m == 10) {
		c = vec3(0.70, 0.46, 0.22) * (0.8 + 0.3 * grain);      // amber
		gloss = 0.35;
	} else if (m == 11) c = vec3(0.84, 0.77, 0.61) * (0.88 + 0.16 * grain);
	else if (m == 12) { c = vec3(0.36, 0.46, 0.37); gloss = 0.35; }
	if (mud > 0.0) c = mix(c, vec3(0.27, 0.18, 0.12), smoothstep(1.2 - 0.65 * mud, 1.4 - 0.65 * mud, noise(xy * 0.012) * 0.77 + clamp(1.0 - rest.y * 0.0007, 0.0, 1.0) * 0.76));
	c *= (1.0 - 0.25 * wet) * UV.y;
	gloss += 0.40 * wet;
	vec3 view = portrait ? vec3(0, 0.1, 0.995) : vec3(0, 0.7643, 0.6448);
	float ao = mix(0.55, 1.0, smoothstep(-0.03, 0.30, outside ? rest.y * 0.001 : world.y));
	if (outside) {
		// Stains stay in the bind pose. Bandages, splints and scars have their own geometry.
		float h = rest.y * 0.001;
		bool arm = abs(rest.x) > 230.0 && h > 0.84;
		int part = arm ? (rest.x < 0.0 ? 3 : 4) : h > 1.51 ? 0 : h > 1.17 ? 1 : h > 0.84 ? 2 : (rest.x < 0.0 ? 5 : 6);
		float mid = arm ? 1.18 : part == 0 ? 1.64 : part == 1 ? 1.36 : part == 2 ? 1.02 : 0.53;
		float stain = 1.0 - smoothstep(0.04, 0.22, abs(h - mid) + 0.155 * noise(xy * 0.018));
		c = mix(c, vec3(0.49, 0.06, 0.04), stain * min(0.93, damage[part] * 2.5));
		ALBEDO = c * ao;
		NORMAL = normalize(mat3(VIEW_MATRIX) * n);
		ROUGHNESS = clamp(0.88 - 0.86 * gloss, 0.24, 1.0);
		SPECULAR = 0.24 + 0.44 * gloss;
		EMISSION = vec3(0.83, 0.38, 0.22) * impact * impact;
	} else {
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		c = pow(c, vec3(2.2));
		if (in_world) {
			c = fs_figure(c, n, view, ao, ao, gloss, 48.0);
		} else {
			vec3 key = normalize(portrait ? vec3(-0.53, 0.67, 0.86) : vec3(-0.50, 0.98, 0.34));
			vec3 half_way = normalize(key + view);
			float wrap = clamp(dot(n, key) * 0.76 + 0.24, 0.0, 1.0);
			float edge = pow(max(0.0, 1.0 - abs(dot(view, n))), 3.2);
			vec3 light = vec3(1.32, 1.17, 1.01) * wrap + vec3(0.32, 0.37, 0.46) * (0.92 + 0.32 * n.y);
			light += vec3(0.32, 0.38, 0.40) * max(0.0, n.x * 0.85 - n.z * 0.35);
			c = c * light * ao + gloss * pow(max(0.0, dot(n, half_way)), 48.0) * wrap;
			c += edge * (portrait ? 0.15 : 0.07) * max(0.0, n.x * 0.8 + n.y * 0.6);
		}
		EMISSION = pow(max(c * (1.0 + c * 0.09) / (1.0 + c * 0.40), vec3(0)), vec3(1.0 / 2.2));
	}
}
