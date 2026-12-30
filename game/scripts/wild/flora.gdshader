shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Colours are hand-graded, alpha identifies the surface in the baked meshes.
// INSTANCE_CUSTOM packs a per-plant tint and the climate at the root.
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform sampler2D history : repeat_disable, filter_linear;
uniform sampler2D cover : repeat_disable, filter_linear, hint_default_black;
uniform sampler2D fs_contact : repeat_disable, filter_linear, hint_default_black;
uniform vec4 fs_region = vec4(0.0, 0.0, 1.0, 1.0);
uniform float dissolve;
uniform vec2 corner;
uniform vec2 wind;
uniform vec4 weather; // season cold, rain, fresh snow or ash, ash
uniform vec2 season; // spring and autumn
uniform float parched = 0.0; // the ground cover turns to straw in a drought
uniform float elapsed;
uniform vec3 eye;
uniform int count;
uniform vec4 walkers[6]; // head/torso centre, reveal radius
uniform vec4 impact; // last harvested root (xz), time and strength
varying vec3 place;
varying vec3 local;
varying float exposure;
varying float cold;
varying float ash;
varying float reveal;
varying vec3 tone;
varying float fresh;   // newly broken stone
varying flat float gone; // above 0 this leaf has fallen

float chance(vec3 p) { return fract(sin(dot(p, vec3(12.99, 78.23, 37.72))) * 43758.5); }

// A leaf without water goes from green to yellow, brown and at last grey
vec3 withered(vec3 c, float w) {
	float l = dot(c, vec3(0.36, 0.55, 0.09));
	c = mix(c, vec3(1.42, 1.20, 0.40) * l, smoothstep(0.06, 0.40, w) * 0.86);
	c = mix(c, vec3(1.46, 0.98, 0.56) * (l * 0.95 + 0.022), smoothstep(0.38, 0.70, w));
	return mix(c, vec3(1.18, 0.98, 0.78) * (l * 0.80 + 0.045), smoothstep(0.76, 1.0, w) * 0.85);
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	local = VERTEX - root;
	float h = max(0.0, local.y);
	float mode = COLOR.a;
	bool grass = mode > 0.55 && mode < 0.8;
	bool leaf = mode > 0.24 && mode < 0.8;
	bool wood = mode < 0.06;
	// How far this plant is gone, and this leaf of it: they do not all go at once
	vec2 above = floor(INSTANCE_CUSTOM.rg);
	float taken = floor(above.y * 0.5) / 7.0;
	float step_of = above.x * 2.0 + mod(above.y, 2.0);
	float patchy = textureLod(noise_tex, root.xz * 0.043, 0.0).r - 0.5;
	float w = step_of > 0.5 ? (step_of - 1.0) / 16.0 : clamp(parched * (1.0 + patchy * 0.9) * 0.94, 0.0, 1.0);
	float own = chance(floor(local * (grass ? 9.0 : 4.6)) + floor(root * 3.0));
	float dying = clamp(w + (own - 0.5) * 1.5 * w * (1.0 - w) + (grass ? 0.16 : 0.05) * w * (1.0 - w) * 4.0 * min(1.0, h), 0.0, 1.0);
	gone = leaf ? smoothstep(0.42, 1.0, w) * (grass ? 0.62 : 0.93) - own : -1.0;
	if (mode > 0.68 && mode < 0.8 && h > 1.6) gone = smoothstep(0.12, 0.55, w) * 1.02 - own; // blossom falls first
	fresh = 0.0;
	if (leaf && taken > 0.0) {
		// Whole stems and leaves are missing. Cut grass and herbs leave stubble
		float clump = chance(floor(local * 5.0) + floor(root * 5.0) + 3.0);
		if (grass && taken > 0.95) VERTEX.y = root.y + min(h, 0.10 + 0.12 * clump);
		else gone = max(gone, taken * 0.92 - clump);
	}
	if (mode > 0.08 && mode < 0.2 && taken > 0.0) {
		// Each piece leaves a flat fracture. The stone around it keeps its size
		float size = length(MODEL_MATRIX[1].xyz);
		for (int i = 0; i < 4; i++) {
			if (taken < float(i) * 0.25 + 0.05) break;
			float a = chance(floor(root * 7.0) + float(i)) * 1.3 + float(i) * 2.2;
			vec3 face = normalize(vec3(cos(a), 0.55 + 0.75 * chance(root + float(i)), sin(a)));
			float over = dot(VERTEX - root, face) - size * (0.80 - 0.06 * float(i));
			if (over > 0.0) {
				VERTEX -= face * over;
				NORMAL = normalize(mix(NORMAL, face, 0.88));
				fresh = 1.0;
			}
		}
	}
	if (leaf && w > 0.0) {
		vec2 out_ = local.xz;
		float limp = smoothstep(0.08, 0.85, dying);
		if (h > 1.6) {
			VERTEX.y -= limp * min(0.55, 0.05 + dot(out_, out_) * 0.07); // the crown hangs
			VERTEX.xz -= out_ * limp * 0.09;
		} else {
			// Stems bend over under their own tips, then shrivel
			VERTEX.y = root.y + h * (1.0 - limp * (0.30 + 0.24 * own));
			VERTEX.xz += out_ * limp * 0.16 * min(1.0, h * 2.0) - out_ * smoothstep(0.7, 1.0, w) * 0.26;
			VERTEX.xz += vec2(own - 0.5, fract(own * 7.0) - 0.5) * limp * 0.16 * min(1.0, h);
		}
	}
	float soft = grass ? min(1.0, h * 2.6) : min(1.0, h);
	vec2 uv = (root.xz - corner) * (26.0 / 800.0);
	vec2 memory = textureLod(history, uv, 0.0).rg;
	vec2 shade = textureLod(cover, uv, 0.0).rg;
	ash = memory.g;
	float stamp = grass ? smoothstep(0.1, 0.64, max(memory.r, memory.g)) * 0.89 : 0.0;

	// A long gust travels through the canopy. Impulses use the height above
	// each root so trunks stay planted and leaves flutter independently.
	if (leaf || wood || (mode > 0.85 && mode < 0.95)) {
		float phase = dot(root.xz, vec2(0.92, 0.48));
		float strength = length(wind);
		float crest = sin(dot(root.xz, wind) * 0.78 - elapsed * 2.03);
		float sway = 0.54 + crest * 0.42 + sin(elapsed * 3.3 + phase) * 0.25;
		float flex = grass ? soft * 0.19 : min(0.47, h * 0.052);
		VERTEX.xz += wind * flex * sway;
		if (leaf) {
			float tremble = sin(elapsed * 6.4 + dot(VERTEX, vec3(3.7, 4.1, 2.5)));
			VERTEX.xz += (wind + vec2(0.21, 0.08)) * tremble * 0.042 * soft;
			VERTEX.y += tremble * (0.006 + strength * 0.019) * soft;
		}
		if (grass) {
			// Contact also carries the fading pressure of runners, sledges,
			// animals and falling trunks beyond the six close walker capsules.
			vec2 footprint = (VERTEX.xz * 26.0 - fs_region.xy) / fs_region.zw;
			if (all(greaterThan(footprint, vec2(0.0))) && all(lessThan(footprint, vec2(1.0)))) {
				vec2 pressure = textureLod(fs_contact, footprint, 0.0).rg;
				stamp = max(stamp, max(smoothstep(0.0, 0.63, pressure.r), pressure.g) * 0.82);
			}
			for (int i = 0; i < count; i++) {
				vec2 away = VERTEX.xz - walkers[i].xz;
				float d = dot(away, away);
				float pressure = 1.0 - smoothstep(0.02, 0.62, d);
				stamp = max(stamp, pressure * 0.84);
				VERTEX.xz += away * pressure * soft * 0.86;
			}
			VERTEX.y -= h * stamp;
		}
	}
	float age = elapsed - impact.z;
	if (age >= 0.0 && age < 0.58 && distance(root.xz, impact.xy) < 0.12) {
		float swing = sin(age * 32.0) * exp(-age * 7.2) * impact.w;
		VERTEX.xz += vec2(1.0, 0.4) * swing * min(1.0, h);
	}
	if (INSTANCE_CUSTOM.a >= 0.5 && shade.g > 0.05) {
		VERTEX.y = mix(VERTEX.y, root.y - 0.08, smoothstep(0.1, 0.96, shade.g));
	}
	place = VERTEX;
	exposure = NORMAL.y;
	reveal = 0.0;
	if (h > 0.48) {
		for (int i = 0; i < count; i++) {
			vec3 delta = place - walkers[i].xyz;
			float forward = dot(delta, eye);
			vec3 across = delta - eye * forward;
			float reach = walkers[i].w;
			float edge = 1.0 - smoothstep(0.65 * reach, reach * 1.62, length(across));
			reveal = max(reveal, edge * smoothstep(0.19, 0.84, forward));
		}
	}
	cold = fract(INSTANCE_CUSTOM.a * 2.0) * 2.0 - 1.0 + weather.x;
	vec3 tint = vec3(fract(INSTANCE_CUSTOM.rg), INSTANCE_CUSTOM.b) * 2.0;
	float age_colour = mode > 0.37 && mode < 0.51 ? 1.0 : grass ? 0.5 : 0.06;
	vec3 col = COLOR.rgb * tint;
	if (grass) col *= 0.57 + 0.16 * shade.r;
	else if (leaf) col *= vec3(0.76, 0.70, 0.60);      // needles are olive, not blue
	else if (mode < 0.2) col *= 0.83;
	// Keep ripe fruit and flowers legible from the highest camera setting.
	if (mode > 0.7 && mode < 0.8) col = mix(vec3(dot(col, vec3(0.34, 0.53, 0.13))), col, 0.56) * 0.98;
	if (mode < 0.2 || mode > 0.85 && mode < 0.95) col = mix(vec3(dot(col, vec3(0.34, 0.53, 0.13))) * vec3(1.05, 1.0, 0.94), col, mode < 0.2 ? 0.50 : 0.70);      // bark, stone and fruit are duller than one remembers
	if (leaf && mode < 0.68) {
		col = mix(col, vec3(dot(col, vec3(0.34, 0.53, 0.13))) * vec3(1.05, 1.02, 0.80), 0.34);
		col *= mix(vec3(1.0), vec3(1.02, 1.04, 0.98), season.x);
		float variant = fract(root.x * 0.513 + root.z * 0.318);
		vec3 autumn = mix(vec3(1.64, 0.78, 0.32), vec3(1.72, 1.29, 0.34), variant);
		col = mix(col, autumn * dot(col, vec3(0.36, 0.55, 0.09)), season.y * age_colour);
	}
	if (leaf) col = withered(col, dying);
	else if (wood) col = mix(col, vec3(dot(col, vec3(0.34, 0.53, 0.13))) * vec3(1.16, 1.06, 0.95), 0.5 * w);
	tone = col;
}

void fragment() {
	if (gone > 0.0) discard;
	// Ordered coverage leaves the depth buffer intact. A small halo follows the
	// projected actor, keeping the rest of the canopy and its silhouette.
	if (reveal > 0.01 || dissolve > 0.0) {
		float grain = fract(52.982 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711, 0.005837))));
		if (grain < max(reveal * 0.99, dissolve)) discard;
	}
	float mode = COLOR.a;
	bool bark = mode < 0.06;
	bool rock = mode > 0.08 && mode < 0.2;
	bool wax = mode > 0.85;
	// Blades are two-sided. Keep their bent, upward-biased normals even on
	// the back of each fold so both sides transmit the light of the sky.
	if (mode > 0.23 && mode < 0.8 && !FRONT_FACING) NORMAL = -NORMAL;
	vec2 uv = bark ? vec2(place.x * 0.9 + place.z * 0.68, place.y * 0.16) : place.xz + place.y * vec2(0.6, 0.25);
	float grain = texture(noise_tex, uv * (bark ? 0.58 : 0.26)).r - 0.5;
	float fine = texture(noise_tex, uv * 1.23).r - 0.5;
	float mottling = (grain * 0.62 + fine * 0.4);
	vec3 c = tone;
	if (rock || bark) {
		float flecks = smoothstep(0.14, 0.34, mottling + exposure * 0.11 - abs(cold) * 0.5);
		c = mix(c, c * vec3(0.86, 1.15, 0.71), flecks * (rock ? 0.83 : 0.54));
		c *= 1.0 + mottling * 0.49;
		if (rock) c = mix(c, vec3(dot(c, vec3(0.34, 0.53, 0.13))) * vec3(1.42, 1.38, 1.30), fresh * 0.75);
	} else {
		c *= 1.0 + mottling * 0.18;
	}
	c *= mix(0.70, 1.0, smoothstep(-0.02, 0.39, local.y));
	if (!rock && !wax) c = mix(c, c * vec3(0.21, 0.16, 0.19), smoothstep(0.13, 0.84, ash));
	float snow = max(smoothstep(0.26, 0.47, cold + grain * 0.07), weather.z);
	snow *= smoothstep(0.34, 0.98, exposure + grain * 0.62 + fine * 0.35) * (bark || rock ? 1.0 : 0.66);      // the shaded needles below stay dark
	vec3 frost = weather.w > 0.05 ? vec3(0.32, 0.29, 0.29) : vec3(0.80, 0.84, 0.88);
	c = mix(c * (1.0 - weather.y * 0.105), frost * (1.0 + 0.09 * mottling), snow);
	ALBEDO = c;
	if (mode > 0.95) EMISSION = c * (0.69 + 0.08 * sin(elapsed * 1.83 + place.x));
	ROUGHNESS = (wax ? 0.39 : bark || rock ? 0.88 : 0.78) - weather.y * 0.24;
	SPECULAR = wax ? 0.46 : 0.21;
}
