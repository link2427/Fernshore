shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://art/figure_light.gdshaderinc"

// Material IDs on the lofts keep colour boundaries attached to the animal as it moves.
uniform vec4 bones[60];
uniform bool outside = false;
uniform float impact = 0.0;
uniform vec4 masses[12];
uniform vec3 dorsal;
uniform vec3 hide;
uniform vec3 belly;
uniform vec3 accent;
uniform int pattern;
uniform float phase;
uniform float hip;
uniform bool sheen;
uniform bool plumes;
uniform bool lifelike; // weathered hide: folds, scutes, dust and broken colour
varying vec3 rest;
varying vec3 normal_world;
varying vec3 normal_rest;
varying vec3 eye;
varying float height;
varying float occlusion;

float hash3(vec3 p) {
	p = fract(p * vec3(0.129, 0.119, 0.163));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float grain(vec3 p) {
	vec3 cell = floor(p);
	vec3 t = fract(p);
	t = t * t * (3.0 - 2.0 * t);
	return mix(
		mix(mix(hash3(cell), hash3(cell + vec3(1,0,0)), t.x),
			mix(hash3(cell + vec3(0,1,0)), hash3(cell + vec3(1,1,0)), t.x), t.y),
		mix(mix(hash3(cell + vec3(0,0,1)), hash3(cell + vec3(1,0,1)), t.x),
			mix(hash3(cell + vec3(0,1,1)), hash3(cell + vec3(1,1,1)), t.x), t.y), t.z);
}

void vertex() {
	rest = VERTEX;
	normal_rest = NORMAL;
	float blocked = 0.0;
	for (int i = 0; i < 12; i++) {
		vec3 delta = masses[i].xyz - rest;
		float inv_d = inversesqrt(0.0001 + dot(delta, delta));
		float facing = max(0.0, dot(delta, NORMAL) * inv_d + 0.23);
		float cover = min(1.0, masses[i].w * inv_d);
		blocked += facing * cover * cover;
	}
	occlusion = 1.0 / (1.0 + blocked * 1.1);
	vec4 a = vec4(0), b = vec4(0), c = vec4(0);
	for (int i = 0; i < 4; i++) {
		int k = int(CUSTOM0[i] + 0.5) * 3;
		a += bones[k] * CUSTOM1[i];
		b += bones[k + 1] * CUSTOM1[i];
		c += bones[k + 2] * CUSTOM1[i];
	}
	vec4 p = vec4(VERTEX, 1.0);
	VERTEX = vec3(dot(a, p), dot(b, p), dot(c, p));
	normal_world = MODEL_NORMAL_MATRIX * vec3(dot(a.xyz, NORMAL), dot(b.xyz, NORMAL), dot(c.xyz, NORMAL));
	height = outside ? VERTEX.y : (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	eye = INV_VIEW_MATRIX[2].xyz;
}

// Irregular relief between neighbouring scales in the undeformed skin.
float scales(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	vec2 best = vec2(2.0);
	for (int i = 0; i < 8; i++) {
		vec3 corner = vec3(float(i & 1), float((i >> 1) & 1), float(i >> 2));
		vec3 seed = fract((cell + corner) * vec3(0.1031, 0.1030, 0.0973));
		seed += dot(seed, seed.yxz + 33.33);
		vec3 jitter = fract((seed.xxy + seed.yzz) * seed.zyx) - 0.5;
		vec3 d = corner - f + jitter * 0.66;
		float r = dot(d, d);
		best = vec2(min(best.x, r), min(best.y, max(best.x, r)));
	}
	return smoothstep(0.0, 0.2, best.y - best.x) * 0.51 - min(0.8, best.x);
}

// Creases in loose skin: thin valleys between soft rolls, across the direction d
float folds(vec3 p, vec3 d, float many, float wander) {
	return pow(abs(sin(dot(p, d) * many + wander)), 0.42);
}

void fragment() {
	vec3 n = normalize(normal_world);
	vec3 v = normalize(eye);
	vec3 p = vec3(abs(rest.x), rest.y - hip, rest.z);
	int mat = int(UV.x + 0.5);
	float soft = grain(p * 5.3 + phase);
	float mottles = grain(p * 19.0 + phase);
	float d = normal_rest.y * 0.45 + clamp(p.y * 1.8, -0.35, 0.34) + (soft - 0.5) * 0.4;
	float shade = smoothstep(-0.25, 0.57, d);
	float marking = 0.0;
	float wave = sin(p.z * (18.0 + mod(phase, 11.0)) + phase + 3.2 * soft + p.y * 6.0 + mottles);
	if (pattern == 0) marking = smoothstep(0.4, 0.9, wave) * smoothstep(-0.4, 0.5, d);
	else if (pattern == 1) marking = smoothstep(0.52, 0.75, 0.7 * mottles + 0.3 * soft);
	else if (pattern == 2) marking = smoothstep(0.54, 0.78, soft + 0.11 * wave);
	else marking = smoothstep(0.50, 0.78, d + 0.18 * wave);
	vec3 col = mix(hide, dorsal, 0.72 * shade);
	col = mix(col, dorsal * 0.72, marking * 0.82);
	col = mix(col, belly, (1.0 - smoothstep(-0.62, -0.16, d + 0.11 * mottles)) * 0.89);
	float gloss = 0.09;
	float hide_relief = 0.0;
	if (lifelike && mat != 2 && mat != 3 && mat < 7) {
		float large = grain(p * 3.1 + phase * 1.7);
		float fine_ = grain(p * 47.0);
		float cloud = large * 0.5 + soft * 0.32 + mottles * 0.18;
		float back = smoothstep(-0.10, 0.62, normal_rest.y * 0.55 + p.y * 1.5 + (cloud - 0.5) * 0.7);
		col = mix(hide, dorsal, back * 0.86);
		// Bars that have broken up, never a clean stripe
		float bars = smoothstep(0.15, 0.85, sin(p.z * 21.0 + 5.0 * large + p.y * 4.0)) * smoothstep(0.34, 0.62, soft + 0.25 * mottles);
		col = mix(col, dorsal * 0.66, bars * 0.52 * smoothstep(-0.5, 0.1, normal_rest.y + p.y));
		col = mix(col, hide * 1.28, smoothstep(0.58, 0.76, mottles * 0.6 + fine_ * 0.4) * 0.30);
		col = mix(col, belly, (1.0 - smoothstep(-0.95, -0.38, normal_rest.y + (cloud - 0.5) * 0.8)) * 0.72);
		float skull = smoothstep(0.80, 0.92, p.z);
		col = mix(col, dorsal * 0.82, skull * smoothstep(0.35, 0.65, soft + 0.2 * normal_rest.y) * 0.62);
		col = mix(col, accent, skull * smoothstep(0.17, 0.24, p.y) * smoothstep(1.02, 0.92, p.z) * smoothstep(0.35, 0.7, mottles) * 0.55);
		// Loose skin round the neck, the shoulder, before the thigh, behind the knee
		float neck = smoothstep(0.36, 0.50, p.z) * smoothstep(0.88, 0.76, p.z);
		float flank = smoothstep(0.24, 0.10, abs(p.z - 0.11)) * smoothstep(-0.32, -0.08, p.y) * smoothstep(0.16, 0.02, p.y);
		float knee = smoothstep(0.10, 0.03, abs(p.y + 0.31)) + smoothstep(0.08, 0.02, abs(p.y + 0.55));
		float tail = smoothstep(-0.30, -0.55, p.z);
		float warp = 3.4 * soft + 1.3 * mottles;
		hide_relief = neck * 0.95 * folds(p, vec3(0.2, -0.55, 0.85), 58.0, warp) + flank * 0.8 * folds(p, vec3(0.0, 0.45, 0.9), 66.0, warp)
			+ knee * 0.8 * folds(p, vec3(0.0, 1.0, 0.25), 92.0, warp) + tail * 0.42 * folds(p, vec3(0.0, 0.12, 1.0), 74.0, warp * 0.6);
		float lines = clamp(neck + flank + knee + tail, 0.0, 1.0);
		hide_relief += (1.0 - lines) * 0.45 * folds(p, vec3(0.1, 0.8, 0.6), 48.0, 5.0 * soft + 2.2 * mottles);
		// Rows of larger scutes on the back and the snout
		float big = scales(p * 21.0 + soft * 0.4);
		float armour = max(smoothstep(0.45, 0.85, normal_rest.y) * smoothstep(0.42, 0.6, cloud), skull * 0.8);
		hide_relief += big * armour * 0.75;
		col *= 0.80 + 0.24 * clamp(hide_relief, 0.0, 1.2) + 0.10 * big * armour;
		// Old scars, and dust that climbs from the feet
		float scar = smoothstep(0.018, 0.004, abs(sin(p.z * 6.3 + p.y * 9.0 + large * 2.0)) * 0.12 + abs(p.y - 0.02 - 0.3 * soft) * 0.10) * step(0.0, rest.x) * smoothstep(0.62, 0.74, large) * smoothstep(-0.1, 0.05, p.z);
		col = mix(col, belly * 1.05, scar * 0.32);
		col = mix(col, vec3(0.50, 0.39, 0.28), smoothstep(-0.42, -0.76, p.y + 0.12 * mottles) * 0.55);
		gloss = 0.055 + 0.05 * fine_;
	}
	if (mat == 1) col = belly;
	if (mat == 2) { col = mix(dorsal, vec3(0.13,0.10,0.08), 0.44); gloss = 0.21; }
	if (mat == 3) { col = mix(vec3(0.74,0.61,0.43), vec3(0.94,0.87,0.69), soft); gloss = 0.18; }
	if (mat == 4) col = mix(accent, accent * 0.54, marking * 0.7);
	if (mat == 5) col = dorsal * (lifelike ? 0.42 : 0.71);
	if (mat == 6 && !lifelike) { col = mix(hide, dorsal, 0.38 + 0.42 * soft); gloss = 0.23; }
	if (mat == 7) { col = vec3(0.33,0.11,0.10); gloss = 0.28; }
	if (mat == 8) col = mix(col, dorsal, 0.15);
	if (mat == 9) { col = vec3(0.058,0.04,0.034); gloss = 0.015; }
	if (mat == 10) col = mix(belly, vec3(1.0), 0.21);
	if (mat == 11) { col = vec3(0.94,0.61,0.14); gloss = 0.6; }
	if (mat == 12) { col = vec3(0.023,0.018,0.012); gloss = 0.4; }
	if (mat == 13) col = vec3(1.0);
	float edge = 1.0 - clamp(dot(n, v), 0.0, 1.0);
	// Filter the surface detail as the camera recedes.
	bool vane = mat == 8 || (plumes && mat < 2);
	vec3 detail = p * (vane ? vec3(138.0, 148.0, 18.0) : vec3(64.0)) + soft;
	float fade = 1.0 - smoothstep(0.32, 1.42, length(fwidth(detail)));
	float fleck = grain(detail * 1.63) - 0.5;
	float relief = fleck;
	if (fade > 0.0 && !vane && mat < 7 && mat != 2 && mat != 3) {
		relief = scales(detail + 0.68 * vec3(mottles, fleck * 0.4, 1.0 - mottles)) + fleck * 0.34;
	}
	relief *= fade;
	if (lifelike) {
		relief = relief * 0.75 + hide_relief * 1.35 * (1.0 - smoothstep(0.5, 2.0, length(fwidth(p * 60.0))));
	}
	if (mat < 9) {
		col *= 1.0 + 0.17 * (soft - 0.5) + 0.15 * (mottles - 0.5) + 0.14 * relief;
		n = normalize(n - 0.24 * (normalize(INV_VIEW_MATRIX[0].xyz) * dFdx(relief) - normalize(INV_VIEW_MATRIX[1].xyz) * dFdy(relief)));
		if (sheen) { col += vec3(0.06,0.15,0.23) * edge; gloss = 0.33; }
	}
	float ao = mix(0.40, 1.0, smoothstep(-0.02, 0.27, height)) * occlusion;
	if (outside) {
		ALBEDO = col * (0.45 + 0.55 * ao);
		NORMAL = normalize(mat3(VIEW_MATRIX) * n);
		ROUGHNESS = clamp(0.88 - 0.86 * gloss, 0.24, 1.0);
		SPECULAR = 0.24 + 0.44 * gloss;
		EMISSION = vec3(0.83, 0.38, 0.22) * impact * impact;
	} else {
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		vec3 c = pow(col, vec3(2.2));
		if (in_world) {
			c = fs_figure(c, n, v, ao, occlusion, gloss, mat >= 11 ? 48.0 : 25.0);
		} else {
			vec3 sun = normalize(vec3(-0.50,0.98,0.34));
			float diffuse = max(0.0, dot(n, sun));
			vec3 light = vec3(0.40,0.48,0.60) * (0.67 + n.y * 0.33) + vec3(0.24,0.20,0.14) * max(-n.y,0.0);
			float rim = max(0.0, dot(n, normalize(vec3(0.62, 0.46, -0.64))));
			light = light * ao + vec3(2.13,1.91,1.60) * diffuse * occlusion;
			light += vec3(0.54,0.60,0.68) * rim * edge * ao;
			float spec = pow(max(dot(n, normalize(v + sun)), 0.0), mat >= 11 ? 48.0 : 25.0);
			c = c * light + gloss * (spec * diffuse + 0.095 * edge * edge * edge);
		}
		c = c * (1.0 + c * 0.12) / (1.0 + c * 0.62);
		EMISSION = mat == 13 ? vec3(1.0) : pow(max(c, vec3(0.0)), vec3(0.455));
	}
}
