shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "wild_land_height.gdshaderinc"
#include "res://art/surface.gdshaderinc"

uniform float parched = 0.0; // 0 green to 1 after a long drought
uniform sampler2D grass : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D litter : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D history : repeat_disable, filter_linear;
uniform sampler2D cover : repeat_disable, filter_linear, hint_default_white;
uniform vec4 seasons; // spring, summer, autumn and lava rise

void vertex() {
	vec2 y = channel(UV, profile(UV), waterline.x);
	VERTEX.y = y.x;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	slope = gradient(UV, false);
	NORMAL = slope;
	depth = y.y - y.x;
}

// Each material has two projections. The larger patches turn through 37 degrees
// to break up repeating stones, fallen leaves and footprints.
vec3 soil(sampler2D tex, vec2 p, float patches) {
	vec2 turned = vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8);
	return mix(texture(tex, p / 5.8).rgb, texture(tex, turned / 8.3 + 0.27).rgb, patches);
}

void fragment() {
	vec2 m = place.xz;
	vec4 data = texture(fields, facts_uv(UV));
	vec4 hill = texture(heights, relief_uv(UV));
	vec3 up = normalize(slope);
	float broad = noise_at(m * 0.013);
	float patch = noise_at(m * 0.069);
	float grit = noise_at(m * 0.29);
	float grain = noise_at(m * 1.44);
	float moss = patch + grit * 0.45 + grain * 0.18;
	float blend = smoothstep(-0.11, 0.11, broad + patch * 0.26);
	float h = data.r - waterline.x / 5.4 + patch * 0.017 + grit * 0.008;
	float bank = data.b + waterline.y / 1.15 + patch * 0.12 + grit * 0.06;
	vec2 coords = UV * 25.0 + 5.0 + vec2(patch, noise_at(m * 0.062 + 0.39)) * 1.25 + vec2(grit, grain) * 0.4;
	vec4 ids = kinds(coords);
	vec4 w = shares(coords);
	float conifer = biome(ids, w, 3.0);
	float glacier = biome(ids, w, 6.0);
	float bog = biome(ids, w, 7.0);
	float mangrove = biome(ids, w, 8.0);
	float badlands = biome(ids, w, 9.0);
	float salt = biome(ids, w, 10.0);
	float tar = biome(ids, w, 11.0);
	float hot = biome(ids, w, 13.0) + biome(ids, w, 17.0);
	float springs = biome(ids, w, 14.0);
	float heat = hill.a + seasons.a + patch * 0.25 + grit * 0.12;
	float cold = data.a + climate.x + patch * 0.16 + grit * 0.06 + biome(ids, w, 4.0) * 0.09;
	vec3 cracks = texture(cells, m / 12.0 + vec2(patch, grit) * 0.032).rgb;
	float seam = 1.0 - smoothstep(0.005, 0.084, cracks.r);
	vec3 s = soil(sand, m, blend);
	vec3 g = soil(grass, m, blend);
	vec3 l = soil(litter, m, blend);
	vec3 r = soil(rock, m, blend);
	// Retain the island's material atlas and its fine relief. 3D lighting now
	// handles the actual sun, shadows, wet highlights and local lights.
	vec2 broken = m + vec2(broad + patch, patch - broad) * 0.48;
	float footprint = tile_lod(m);
	Surface turf = surface(0, broken, 4.6, footprint);
	Surface duff = surface(1, broken, 5.7, footprint);
	Surface beach = surface(2, broken, 6.3, footprint);
	Surface gravel = surface(3, broken, 4.2, footprint);
	Surface clay_bed = surface(6, broken, 5.1, footprint);
	Surface fleece = surface(7, broken, 6.5, footprint);
	g = mix(g, turf.base, 0.32);
	l = mix(l, duff.base, 0.38);
	s = mix(s, beach.base, 0.29);
	r = mix(r, gravel.base, 0.24);
	float sand_wave = sin(m.y * 10.0 + m.x * 2.8 + patch * 13.0 + grit * 2.0);
	s *= 1.0 + patch * 0.15 + grain * 0.065 + sand_wave * 0.025;
	s *= mix(vec3(1.0, 1.015, 1.04), vec3(1.04, 1.02, 0.95), blend);
	g *= (1.02 + broad * 0.52 + patch * 0.24) * mix(vec3(1.0), vec3(0.93, 1.13, 0.88), seasons.x);
	float dryness = smoothstep(-0.06, 0.32, broad + moss * 0.58 + seasons.y * 0.14 - seasons.x * 0.11);
	g *= mix(vec3(1.0), vec3(1.17, 1.045, 0.92), dryness);
	// Without rain the turf yellows, bleaches to straw and opens on pale, dusty earth
	float thirst = clamp(parched * 1.25 + (moss * 0.5 + broad * 0.4) * parched, 0.0, 1.0);
	float turf_l = dot(g, vec3(0.42, 0.48, 0.1));
	g = mix(g, vec3(1.27, 1.13, 0.52) * turf_l, smoothstep(0.05, 0.5, thirst) * 0.9);
	g = mix(g, vec3(1.42, 1.17, 0.78) * turf_l * 1.12, smoothstep(0.45, 0.95, thirst));
	g = mix(g, vec3(1.32, 1.02, 0.62) * dot(g, vec3(0.42, 0.48, 0.1)), seasons.z * 0.62);
	g = mix(g, g * vec3(1.20, 1.04, 0.92), 1.0 - smoothstep(-0.48, -0.13, data.a + moss * 0.18));
	// Nothing here is a lawn. Mosses, clubmosses and seedling ferns cover the earth in patches.
	float bare_earth = smoothstep(-0.10, 0.24, grit * 0.8 + patch * 0.7 + grain * 0.35 - broad * 0.3);
	g = mix(vec3(dot(g, vec3(0.42, 0.48, 0.1))) * vec3(1.02, 1.0, 0.74), g, 0.62);
	g = mix(g, l * vec3(1.22, 1.10, 0.92), bare_earth * 0.52);
	l *= (1.15 + patch * 0.5) * mix(vec3(1.0), vec3(1.55, 1.04, 0.72), seasons.z);

	// Forest floor, openings, cold high meadows and river banks.
	float wooded = smoothstep(0.01, 0.18, data.g + moss * 0.21);
	float glade = smoothstep(-0.16, 0.27, moss + broad * 0.2 - seasons.z * 0.12);
	vec3 c = mix(g, mix(l, g * vec3(0.76, 0.74, 1.04), glade), wooded);
	c = mix(c, mix(l * vec3(1.01, 0.91, 0.83), g * vec3(0.68, 0.72, 0.75), glade), conifer);
	c = mix(c, mix(l * vec3(1.57, 1.52, 1.12), g * vec3(0.65, 0.98, 0.57), glade), biome(ids, w, 12.0));
	c = mix(c, mix(g * vec3(0.98, 1.14, 0.94), r, smoothstep(0.10, 0.30, grit + patch * 0.67 + grain * 0.2 + 0.34 * smoothstep(4.0, 11.0, hill.r))), biome(ids, w, 5.0));
	float strand = blend_height(smoothstep(0.062, 0.109, h + moss * 0.037), turf.height, beach.height);
	c = mix(s, c, strand);
	vec4 detail = mix(beach.detail, mix(turf.detail, duff.detail, wooded), strand);
	vec3 mud = mix(l * 0.86, s * vec3(0.32, 0.33, 0.29), blend);
	c = mix(c, mud, smoothstep(-0.49, -0.03, bank) * smoothstep(0.01, 0.09, h) * 0.9);
	c = mix(c, mix(mud * 0.78, g * vec3(0.59, 0.78, 0.51), glade), bog);
	c = mix(c, mix(s * vec3(0.61, 0.6, 0.52), l, glade), mangrove);
	// Washed stone and gravel are visible through the shallow margins of streams.
	vec3 shingle = texture(cells, m / 1.69 + vec2(grit, grain) * 0.048).rgb;
	float pebble = smoothstep(0.06, 0.22, shingle.r) * smoothstep(0.24, 0.73, shingle.g + patch);
	vec3 stones = mix(r * vec3(0.76, 0.81, 0.82), s * 0.67, pebble);
	float margin = smoothstep(-0.69, -0.03, bank + moss * 0.52) * smoothstep(0.02, 0.092, h);
	c = mix(c, stones, margin * (0.27 + 0.69 * pebble) * (1.0 - bog * 0.8));
	detail = mix(detail, gravel.detail, margin);

	// Stone, mineral and volcanic regions carry through the ledges.
	float banding = sin(place.y * (5.0 + 3.0 * sin(place.y * 1.7)) + broad * 9.0 + patch * 3.0 + grit * 1.6) * (0.6 + grain);
	// Mudstone laid down by rivers: buff and grey, with a dull red where old soils were buried.
	vec3 clay = mix(vec3(0.44, 0.37, 0.31), vec3(0.70, 0.61, 0.48), 0.51 + banding * 0.30 + patch * 0.5);
	clay = mix(clay, vec3(0.50, 0.32, 0.25), smoothstep(0.04, 0.30, broad + patch * 0.7 + banding * 0.10) * 0.72);
	vec3 crazed = texture(cells, m / 3.4 + vec2(patch, grit) * 0.11).rgb;
	float hair_seam = (1.0 - smoothstep(0.004, 0.055, crazed.r)) * smoothstep(-0.16, 0.12, patch + grit * 0.6);
	c = mix(c, clay * (0.42 + s.r * 0.42 + r.g * 0.44 + moss * 0.34 + grit * 0.20 - 0.20 * hair_seam), badlands);
	vec3 pan = mix(vec3(0.64, 0.56, 0.47), vec3(0.69, 0.67, 0.62), smoothstep(-0.19, 0.16, broad + moss * 0.42));
	pan *= 0.92 + crazed.g * 0.07 + moss * 0.22 + grain * 0.12 + hair_seam * 0.16;
	pan = mix(pan, clay * 0.86, smoothstep(0.05, 0.26, moss + broad * 0.5) * 0.6);
	c = mix(c, pan, salt);
	c = mix(c, mix(s * vec3(0.57, 0.46, 0.33), vec3(0.063, 0.053, 0.053), smoothstep(-0.76, -0.09, bank)), tar);
	c = mix(c, r * vec3(0.55, 0.5, 0.51) * (0.92 + patch * 0.57 - seam * 0.26), hot);
	vec3 mineral = mix(s * vec3(1.05, 1.15, 1.25), vec3(0.85, 0.52, 0.19), smoothstep(-0.69, -0.34, bank));
	mineral = mix(mineral, vec3(0.53, 0.22, 0.09), smoothstep(-0.29, -0.11, bank));
	// (dry beds and bare earth come after the survey below)
	c = mix(c, mineral * (0.96 + grit * 0.27), springs * smoothstep(-1.0, -0.6, bank));
	vec3 shelf = texture(cells, m.yx / 35.0 + vec2(grit, patch) * 0.05).rgb;
	float fissure = 1.0 - smoothstep(0.008, 0.068, shelf.r);
	vec3 ice = mix(vec3(0.41, 0.55, 0.63), vec3(0.63, 0.68, 0.72), glade);
	ice = mix(ice, vec3(0.17, 0.46, 0.63), clamp(fissure * 0.72 + seam * 0.21, 0.0, 1.0));
	c = mix(c, ice, glacier);

	// The cliff's two vertical projections follow its orientation.
	float face = 1.0 - smoothstep(0.48, 0.88, up.y + moss * 0.12);
	vec3 wall = mix(texture(rock, place.xy / 4.2).rgb, texture(rock, place.zy / 4.2).rgb, smoothstep(0.21, 0.79, abs(up.x)));
	vec2 wall_uv = vec2(dot(m, vec2(0.71, 0.73)), place.y);
	Surface scarp = surface(4, wall_uv, 5.8, footprint * 1.45);
	Surface basalt = surface(5, wall_uv, 4.4, footprint * 1.45);
	wall = mix(wall, mix(scarp.base, basalt.base, hot), 0.46);
	detail = mix(detail, mix(scarp.detail, basalt.detail, hot), face);
	wall *= (0.96 + 0.07 * banding + 0.44 * patch + 0.30 * grit + 0.2 * grain) * vec3(1.03, 1.02, 0.96);
	wall = mix(wall, clay * (0.75 + wall.r * 0.57), badlands);
	wall = mix(wall, ice * (0.64 + wall.r * 0.84), glacier);
	wall *= 1.0 - hot * 0.52 + salt * 0.46;
	wall = mix(wall, g * vec3(0.67, 0.85, 0.55), (conifer + bog + wooded * 0.43) * glade * 0.48);
	c = mix(c, wall, face);

	// Existing saves remember worn tracks and burns. Snow sticks less readily
	// to packed earth and slides away from the steepest slopes.
	vec2 memory = texture(history, UV + vec2(grit, grain) * 0.012).rg;
	float tread = smoothstep(0.10, 0.59, memory.x + (grit + grain * 0.33) * 0.29);
	c = mix(c, mix(mud, s * 0.6, 0.6), tread * 0.9 * smoothstep(0.04, 0.1, h));
	detail = mix(detail, clay_bed.detail, max(tread, badlands));
	c = mix(c, r * vec3(0.212, 0.191, 0.18), smoothstep(0.13, 0.49, memory.y + moss * 0.23));
	if (surveyed) {
		vec4 cut = texture(river_bed, survey_uv(UV));
		float exposed = smoothstep(0.13, 0.77, cut.a + moss * 0.17);
		vec3 dug = mix(mud * 1.14, stones, 0.3 + 0.21 * banding + 0.28 * face);
		vec3 alluvium = mix(dug, s * vec3(0.89, 0.81, 0.72), smoothstep(0.015, 0.18, cut.b));
		c = mix(c, alluvium, exposed * 0.94);
		detail = mix(detail, clay_bed.detail, exposed);
	}
	// Earth that has dried out: lighter as the water leaves it, dusty, then split into plates.
	// The beds of pools and rivers crack deepest; a dark wet rim follows the last water down.
	if (parched > 0.0 || waterline.y < -0.01) {
		float bed = smoothstep(-0.16, 0.12, data.b + patch * 0.10) * step(0.5, 1.0 - salt - tar - hot - glacier);
		if (surveyed) bed = max(bed, smoothstep(0.2, 0.7, texture(river_bed, survey_uv(UV)).a));
		float bared = bed * smoothstep(0.0, 0.05, -depth);
		float since = bared * smoothstep(0.05, 0.42, -depth + parched * 0.16); // how long it has lain dry
		float open_ground = smoothstep(0.42, 1.0, parched + moss * 0.75 + broad * 0.5) * parched * strand * (1.0 - face) * (1.0 - bed) * (1.0 - badlands - salt - hot - glacier);
		vec2 warp = vec2(patch, grit) * 0.09;
		vec3 big = texture(cells, m / 6.4 + warp).rgb;
		vec3 small = texture(cells, m.yx / 2.9 + warp.yx).rgb;
		float wide = mix(0.02, 0.085, since);
		float split = 1.0 - smoothstep(wide * 0.35, wide, big.r);
		split = max(split, 0.62 * (1.0 - smoothstep(0.0, 0.05, small.r)) * smoothstep(0.3, 0.9, since));
		float plate = 0.93 + (big.g - 0.5) * 0.16 + smoothstep(0.03, 0.22, big.r) * 0.08; // the edges curl up and catch dust
		vec3 wet_mud = vec3(0.23, 0.185, 0.14) * (0.85 + l.g * 0.7 + grain * 0.22);
		vec3 dry_mud = vec3(0.60, 0.51, 0.40) * (0.80 + s.g * 0.30 + grain * 0.20 + patch * 0.22) * plate;
		c = mix(c, mix(wet_mud, dry_mud, since), bared * 0.94);
		c *= 1.0 - bared * split * smoothstep(0.12, 0.6, since) * 0.66;
		vec3 dust = vec3(0.63, 0.51, 0.37) * (0.78 + s.g * 0.34 + grain * 0.24 + grit * 0.18);
		float hair = 1.0 - smoothstep(0.008, 0.042, big.r + grain * 0.02);
		c = mix(c, dust * (1.0 - hair * 0.46 * smoothstep(0.6, 1.0, parched)), open_ground * 0.82);
		// Fallen leaves gather below the trees, and dark drops soak in when it rains at last
		c = mix(c, l * vec3(1.62, 1.18, 0.74), wooded * parched * (1.0 - bed) * (1.0 - face) * 0.55);
		c *= 1.0 - (open_ground + bared) * climate.y * smoothstep(-0.12, 0.10, grain + climate.y * 0.16) * 0.42;
		detail = mix(detail, clay_bed.detail, max(bared, open_ground * 0.7));
	}
	float lie = smoothstep(0.42, 0.86, up.y + grit * 0.2) * (1.0 - hot - springs) * (1.0 - tread * 0.78);
	float snow = smoothstep(0.33, 0.44, cold) * lie * (1.0 - glacier * 0.75) * smoothstep(0.005, 0.069, h);
	float drift = noise_at(m * vec2(0.028, 0.34) + vec2(patch, broad) * 0.077);
	vec3 powder = vec3(0.60, 0.64, 0.68) * (1.0 + patch * 0.21 + drift * 0.16 + grit * 0.12 + grain * 0.068);
	c = mix(c, powder, snow);
	detail = mix(detail, fleece.detail, max(snow, max(salt, glacier)));
	vec3 fresh = climate.w > 0.05 ? vec3(0.31, 0.29, 0.29) : powder;
	c = mix(c, fresh, smoothstep(0.19, 1.0, climate.z + moss * 0.48) * lie * (0.81 - glacier * 0.53));
	vec4 print = impressions(m);
	float pressed = clamp(print.g * (1.0 + grain * 0.29 + grit * 0.19), 0.0, 1.0) * (1.0 - face);
	c = mix(c, mix(clay_bed.base * 0.82, vec3(0.37, 0.49, 0.61), snow), pressed * 0.74);
	float damp = smoothstep(-0.19, -0.015, depth + moss * 0.11) * (1.0 - snow);
	float puddle = max(print.b * pressed, climate.y * smoothstep(0.13, 0.21, moss + climate.y * 0.08)) * lie * (1.0 - snow);
	c *= 1.0 - 0.16 * climate.y * (1.0 - snow) - damp * 0.22;
	c = mix(c, mix(c * 0.75, vec3(0.37, 0.5, 0.56), 0.34), puddle);

	// Sun patterns move over the bed itself, under a separate sheet of water.
	if (depth > 0.0) {
		float t = elapsed * 0.04;
		vec2 drift = vec2(noise_at(m * 0.095 + t), noise_at(m * 0.14 - t));
		float ca = texture(cells, m / 7.8 + drift * 0.085 + t * 0.31).r;
		float cb = texture(cells, m.yx / 9.1 - drift * 0.11 - t * 0.23).b;
		float rays = exp(-min(ca * 19.0, cb * 25.0)) * exp(-depth * 0.98);
		float reef = biome(ids, w, 15.0) * smoothstep(-0.16, 0.22, moss) * smoothstep(0.036, 0.29, depth);
		vec3 coral = mix(vec3(0.62, 0.42, 0.33), vec3(0.36, 0.48, 0.38), smoothstep(0.24, 0.68, cracks.g));
		c = mix(c, coral * (0.65 + cracks.r * 1.1), reef * 0.62);
		c *= mix(vec3(1.0), vec3(0.64, 0.96, 0.88), smoothstep(0.0, 0.42, depth));
		c *= 1.0 + rays * 0.47 * smoothstep(0.0, 0.14, depth) * (1.0 - climate.y * 0.8);
	}

	// Advect broken crust over emissive lava.
	if (hill.a > -0.95 && heat > -0.48) {
		vec2 flow = m + vec2(0.06, -0.18) * elapsed;
		float crust = texture(cells, flow / 10.0 + vec2(grit, patch) * 0.063).r;
		float open = smoothstep(-0.05, 0.045, heat);
		float lava = (1.0 - smoothstep(0.025, 0.16 + open * 0.1, crust)) * smoothstep(-0.42, 0.0, heat);
		c = mix(c, vec3(0.12, 0.07, 0.057), open * 0.82);
		EMISSION = mix(vec3(1.0, 0.13, 0.021), vec3(1.0, 0.75, 0.13), lava * open) * (lava * 1.3 + open * 0.37);
	}

	float relief = (dot(c, vec3(0.3, 0.59, 0.11)) + grain * 0.19 + grit * 0.16) * (0.014 + face * 0.032) - pressed * 0.015;
	vec3 fine_n = (VIEW_MATRIX * vec4(detail.x, 0.0, -detail.y, 0.0)).xyz;
	NORMAL = normalize(bump(VERTEX, NORMAL, relief * (1.0 - puddle * 0.74)) + fine_n * 0.32);
	// Leave headroom for the warm midday key light, especially on dry sand.
	c = mix(vec3(dot(c, vec3(0.37, 0.51, 0.12))), c, 0.74);
	c *= mix(vec3(1.0), fs_light(m * 26.0, 0.0), 0.42);
	ALBEDO = c * vec3(0.77, 0.79, 0.80) * texture(cover, UV).r * mix(1.0, detail.w, 0.35);
	ROUGHNESS = clamp(mix(0.91, detail.z, 0.38) - damp * 0.36 - glacier * 0.38 - puddle * 0.71 - climate.y * 0.09, 0.14, 0.96);
	SPECULAR = 0.23 + damp * 0.15 + puddle * 0.22;
}
