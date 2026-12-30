shader_type spatial;
render_mode blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx;

#include "wild_land_height.gdshaderinc"

uniform vec2 wind;
uniform vec3 diver;
uniform sampler2D river_flow : repeat_disable, filter_linear, hint_default_black;
uniform sampler2D water_mirror : filter_linear, repeat_disable, hint_default_black;
uniform vec4 water_window = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 water_fire[4];
uniform vec2 water_drift;
uniform vec4 rings[8]; // centre XZ, time of footfall, strength

void vertex() {
	vec2 y = underground ? cavern(UV) : profile(UV);
	vec2 m = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float river = y.y + waterline.y;
	inland = river - waterline.x;
	float tide = waterline.x;
	float swell = sin(dot(m, vec2(0.87, 1.53)) + elapsed * 1.4);
	swell += 0.56 * sin(dot(m, vec2(-1.24, 0.39)) + elapsed * 0.83);
	float ice = smoothstep(0.37, 0.45, textureLod(fields, facts_uv(UV), 0.0).a + climate.x);
	tide += swell * (0.013 + length(wind) * 0.023) * (1.0 - ice);
	if (!underground) { y = channel(UV, y, tide); }
	VERTEX.y = y.y;
	depth = VERTEX.y - y.x;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	slope = gradient(UV, true);
	NORMAL = slope;
}

float hash21(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// A raindrop grows from a pinprick into a single vanishing ring.
float rain_at(vec2 p) {
	vec2 id = floor(p);
	float n = hash21(id);
	float age = fract(n + elapsed * 1.45);
	vec2 at = fract(p) - 0.5 - (vec2(hash21(id + 4.9), hash21(id + 3.6)) - 0.5) * 0.35;
	float ring = 1.0 - smoothstep(0.0, 0.075, abs(length(at) - age * 0.36));
	return step(hash21(id + 11.7), climate.y * 0.61) * ring * (1.0 - age);
}

void fragment() {
	if (depth <= 0.001) { discard; }
	vec2 m = place.xz;
	float t = elapsed;
	vec4 field = texture(fields, facts_uv(UV));
	float fresh = underground ? 1.0 : smoothstep(-0.09, 0.04, inland);
	vec4 current = vec4(0.0);
	vec4 bank = vec4(0.0);
	if (surveyed) {
		current = texture(river_flow, survey_uv(UV));
		bank = texture(river_bed, survey_uv(UV));
		fresh = max(fresh, smoothstep(0.1, 0.76, bank.a));
	}
	vec2 flow = wind * t * 0.13 - (1.0 - fresh) * water_drift * t * 0.036;
	vec2 a = m + flow + vec2(0.29, -0.22) * t;
	vec2 b = m + vec2(-0.11, 0.19) * t;
	float tide = noise_at(a * 0.077);
	float wave = noise_at(b * 0.16);
	float small = noise_at(a * vec2(0.26, 0.72));
	float fine = noise_at(b * 1.13);
	// Short ripples catch the light at different speeds to the broad swell.
	vec2 ripples = m + 0.08 * vec2(wave, small) + t * (wind * 0.17 + vec2(0.08, 0.21));
	float ripple = noise_at(ripples * vec2(0.22, 1.52));
	// Offset two copies out of phase, keeping distortions bounded even after
	// hours of play and carrying small eddies through bends and open gates.
	float speed = length(current.xy);
	if (speed > 0.01) {
		float turn = fract(t * 0.5);
		vec2 drift = current.xy * 2.0;
		float p = noise_at((m - drift * turn) * 0.52);
		float q = noise_at((m - drift * fract(turn + 0.5)) * 0.52);
		ripple = mix(ripple, mix(p, q, abs(turn * 2.0 - 1.0)), min(1.0, speed * 3.4));
	}
	vec2 coords = UV * 25.0 + 5.0 + vec2(noise_at(m * 0.069), noise_at(m * 0.062 + 0.39)) * 1.25;
	vec4 ids = underground ? vec4(24.0) : kinds(coords);
	vec4 w = shares(coords);
	float lake = biome(ids, w, 24.0);
	float bog = biome(ids, w, 7.0) + biome(ids, w, 8.0);
	float spring = biome(ids, w, 14.0) * fresh;
	float tar = biome(ids, w, 11.0) * fresh;
	float reef = biome(ids, w, 15.0);
	float cold = field.a + climate.x + noise_at(m * 0.29) * 0.036;
	float freeze_at = mix(1.0, 0.4, max(lake, step(0.0, field.r)));
	float ice = underground ? 0.0 : smoothstep(freeze_at - 0.02, freeze_at + 0.02, cold);
	ice = mix(ice, current.a, smoothstep(0.1, 0.76, bank.a));
	float breeze = length(wind);
	float gust = (1.0 - fresh * 0.54) * (0.54 + breeze * 0.62);
	float falling = smoothstep(0.06, 0.58, 1.0 - normalize(slope).y) * fresh;
	float tilt = (tide * 0.072 + wave * 0.052 + small * 0.022 + fine * 0.009) * gust + ripple * 0.012;
	float rain = 0.0;
	if (climate.y > 0.015) {
		rain = rain_at(m * 1.59) + rain_at(m * 2.37 + 1.9);
		tilt += rain * 0.011;
	}
	float wake = 0.0;
	for (int i = 0; i < 8; i++) {
		float age = t - rings[i].z;
		if (age < 1.42 && rings[i].w > 0.0) {
			float away = distance(m, rings[i].xy) - 0.11 - age * 1.18 + small * 0.042;
			float swell = (1.0 - smoothstep(0.0, 0.09, abs(away))) + 0.46 * (1.0 - smoothstep(0.0, 0.055, abs(away + 0.18)));
			wake += swell * (1.0 - smoothstep(0.06, 1.42, age)) * rings[i].w;
		}
	}
	float crossed = underground ? 0.0 : impressions(m).a;
	tilt += wake * 0.022 + crossed * 0.094;
	vec3 n = bump(VERTEX, NORMAL, mix(tilt, noise_at(m * 0.31) * 0.004, ice));
	vec3 world_n = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
	float fresnel = pow(clamp(1.0 - dot(VIEW, n), 0.0, 1.0), 3.0);
	float reflection = 0.062 + 0.51 * fresnel + 0.09 * smoothstep(-0.34, 0.17, world_n.z + world_n.x * 0.58);
	vec3 sky = mix(vec3(0.71, 0.85, 0.92), vec3(0.50, 0.57, 0.59), climate.y);
	sky = mix(sky, vec3(0.98, 0.72, 0.49), fs_gold.x * 0.85);

	// Clear, bright shallows become opaque at swimming depth. Near-bank detail,
	// including feet and submerged rocks, comes from the real geometry below.
	float pond = max(fresh, lake);
	vec3 shallow = mix(vec3(0.17, 0.43, 0.41), vec3(0.20, 0.28, 0.19), pond);
	vec3 deep = mix(vec3(0.018, 0.105, 0.150), vec3(0.047, 0.098, 0.078), pond);
	deep = mix(deep, vec3(0.030, 0.225, 0.260), reef);
	shallow = mix(shallow, vec3(0.17, 0.22, 0.12), bog);
	deep = mix(deep, vec3(0.058, 0.078, 0.046), bog);
	vec3 tint = mix(shallow, deep, 1.0 - exp(-depth * 1.83));
	tint = mix(tint, vec3(0.12, 0.50, 0.53) * (1.0 + tide * 0.4), spring);
	tint = mix(tint, vec3(0.039, 0.033, 0.044), tar);
	tint = mix(tint, vec3(0.52, 0.41, 0.25), smoothstep(0.022, 0.34, bank.b) * 0.7);
	tint *= 1.0 + 0.12 * tide + 0.23 * wave - 0.24 * world_n.x + 0.21 * world_n.z + ripple * 0.12;
	tint = mix(tint, sky, reflection);
	tint = mix(tint, vec3(0.49, 0.39, 0.24), min(1.0, abs(crossed) * 3.0) * fresh * exp(-depth * 1.7));
	if (!underground && water_window.z > 1.0 && tar < 0.5) {
		vec2 distortion = world_n.xz * vec2(13.0, 22.0) + vec2(ripple, wave) * 4.0;
		vec2 q = (m * 26.0 - water_window.xy + distortion) / water_window.zw;
		vec4 mirror = texture(water_mirror, q);
		vec2 inset = min(q, 1.0 - q);
		float image = mirror.a * smoothstep(0.0, 0.03, min(inset.x, inset.y));
		tint = mix(tint, mirror.rgb / max(0.015, mirror.a) * vec3(0.53, 0.68, 0.77), image * (0.42 - climate.y * 0.16));
		for (int i = 0; i < 4; i++) {
			vec4 flame = water_fire[i];
			if (flame.z <= 0.0) { break; }
			vec2 p = (m * 26.0 - flame.xy + distortion * 1.9) / flame.zw;
			float streak = max(0.0, 1.0 - abs(p.x) - abs(p.y - 0.2)) * smoothstep(-0.25, 0.12, p.y);
			tint += vec3(0.94, 0.45, 0.09) * streak * (1.2 - fs_gold.y * 0.89);
		}
	}
	float shine = pow(max(0.0, dot(world_n, normalize(vec3(-0.23, 0.91, -0.28)))), 97.0);
	shine += smoothstep(0.37, 0.52, ripple + small * 0.41 + wave * 0.36) * 0.17;
	tint += mix(vec3(0.58, 0.55, 0.42), vec3(0.82, 0.44, 0.16), fs_gold.x) * shine * (1.0 - climate.y);
	if (!underground) { tint *= mix(vec3(1.0), fs_light(m * 26.0, 0.0), 0.53); }
	float opacity = 1.0 - exp(-depth * (2.8 - 0.89 * fresh + 3.0 * bog));
	opacity = mix(0.17, 0.96, opacity) + reflection * 0.28 + tar + 0.27 * spring;

	// Shoreline foam follows the moving intersection of the two meshes.
	// Scale its width by local gradient so it hugs steep banks and flat sands.
	float grade = length(vec2(dFdx(depth), dFdy(depth))) / max(length(dFdx(VERTEX)), 0.0001);
	float shore = depth / clamp(grade, 0.083, 0.67) + wave * 0.21 + small * 0.096;
	float lace = noise_at(a * 0.51) * 0.49 + fine * 0.33 + noise_at(b * 2.77) * 0.18;
	float wash = 1.0 - smoothstep(0.0, 0.26, shore);
	float band = 0.58 + 0.19 * sin(t * 1.26 + tide * 5.0);
	wash += (1.0 - smoothstep(0.03, 0.21, abs(shore - band))) * 0.49;
	float foam = smoothstep(0.10, 0.39, wash * 0.41 + lace) * smoothstep(0.02, 0.21, wash);
	foam *= (1.0 - fresh * 0.91) * (1.0 - bog * 0.78);
	foam += smoothstep(0.25, 0.4, ripple + wave * 0.22) * smoothstep(0.03, 0.32, depth) * 0.14 * fresh;
	float crest = smoothstep(0.19, 0.35, tide + small * 0.32) * smoothstep(0.43, 0.91, breeze);
	foam += crest * 0.53 * smoothstep(0.31, 0.74, depth) * (1.0 - pond);
	float streaks = noise_at(vec2((m.x + m.y) * 1.42, place.y * 0.41 + t * 0.85));
	foam += falling * (0.67 + streaks * 0.59);
	foam += smoothstep(0.19, 0.43, ripple + lace * 0.66) * smoothstep(0.11, 0.86, speed) * 0.72;
	foam += 0.41 * wake + rain * 0.29;
	foam = clamp(foam, 0.0, 1.0) * (1.0 - tar);
	tint = mix(tint, vec3(0.64, 0.73, 0.74), foam);
	if (current.z > 0.02 && ice < 0.5) {
		// A migrating shoal moves against the measured flow.
		vec2 dir = speed > 0.03 ? current.xy / speed : vec2(0.66, 0.75);
		vec2 q = vec2(dot(m, dir), dot(m, vec2(-dir.y, dir.x)));
		q.x += t * 0.24;
		vec2 fish = fract(q * vec2(0.86, 1.8)) - 0.5;
		fish.y += sin(fish.x * 14.0 + t * 7.0) * 0.037;
		float fin = 1.0 - smoothstep(0.04, 0.1, length(fish * vec2(0.48, 1.0)));
		tint *= 1.0 - fin * current.z * 0.55;
	}
	float fault = texture(cells, m / 28.0 + noise_at(m * 0.14) * 0.05).r;
	vec3 sheet = mix(vec3(0.60, 0.77, 0.84), vec3(0.84, 0.91, 0.96), smoothstep(-0.14, 0.19, noise_at(m * 0.056)));
	sheet += (1.0 - smoothstep(0.001, 0.037, fault)) * 0.15;
	ALBEDO = mix(tint * 0.92, sheet * 0.57, ice);
	if (underground) {
		ALBEDO *= vec3(0.58, 0.67, 0.75);
		EMISSION = texture(glow, (UV * 20.0 + 0.5) / 21.0).rgb * (0.072 + fresnel * 0.28);
	}
	float dive = diver.z * (1.0 - smoothstep(2.6, 9.0, distance(m, diver.xy)));
	float cover = clamp(opacity + foam * 0.65 + ice, 0.0, 1.0) * smoothstep(0.001, mix(0.018, 0.092, fresh), depth + fresh * (small * 0.091 + fine * 0.037));
	ALPHA = cover * (1.0 - dive * 0.76);
	NORMAL = n;
	ROUGHNESS = mix(0.21 + 0.07 * breeze + foam * 0.29, 0.4, ice);
	SPECULAR = 0.48;
}
