shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "wild_land_height.gdshaderinc"

uniform sampler2D grass : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D litter : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cover : repeat_disable, filter_linear, hint_default_white;
uniform float deep;

void vertex() {
	vec2 y = cavern(UV);
	VERTEX.y = y.x;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	slope = gradient(UV, false);
	NORMAL = slope;
	depth = y.y - y.x;
}

void fragment() {
	vec2 m = place.xz;
	vec4 f = texture(fields, cave_uv(UV)); // room, flood threshold, pool, cracked roof
	vec4 k = texture(heights, cave_uv(UV)); // crystal, fungus, ice, magma
	vec4 lamps = texture(glow, (UV * 20.0 + 0.5) / 21.0);
	vec3 n = normalize(slope);
	float broad = noise_at(m * 0.047);
	float veins = noise_at(m * 0.18);
	float small = noise_at(m * 0.47);
	float grit = noise_at(m * 1.49);
	k = smoothstep(vec4(0.34), vec4(0.66), k + veins * 0.32);
	float wall = 1.0 - smoothstep(0.50, 0.89, n.y);
	float rim = smoothstep(-0.49, -0.18, f.r + veins * 0.09);
	vec2 warp = vec2(veins, small) * 0.07;
	vec3 cell = texture(cells, m / 14.0 + warp).rgb;
	float fault = 1.0 - smoothstep(0.0, 0.061, cell.r);
	float split = 1.0 - smoothstep(0.0, 0.085, cell.b);
	float bands = sin(place.y * 11.0 + broad * 19.0 + veins * 1.4);
	vec3 face = mix(texture(rock, place.xy / 4.7).rgb, texture(rock, place.zy / 4.7).rgb, smoothstep(0.18, 0.78, abs(n.x)));
	face *= (1.05 + veins * 0.44 + bands * 0.12) * vec3(1.02, 0.97, 0.96);
	vec3 pebble = texture(sand, m.yx / 5.4).rgb * vec3(0.59, 0.62, 0.66);
	vec3 stone = texture(rock, m / 6.8).rgb * (0.94 + broad * 0.6 + veins * 0.22);
	stone = mix(stone, pebble, 0.68 * smoothstep(0.0, 0.26, veins + small * 0.33));
	stone = mix(stone, face, wall);
	stone *= 1.0 - fault * 0.3 - split * 0.11;
	// The seams of a weakened roof are wider and nearly black.
	stone *= 1.0 - f.a * 0.86 * (1.0 - smoothstep(0.0, 0.029, abs(veins + grit * 0.19)));

	vec3 c = mix(stone, stone * vec3(0.76, 0.69, 1.28), k.r);
	vec3 earth = texture(litter, m / 7.0).rgb * vec3(0.57, 0.92, 0.88);
	vec3 green = texture(grass, m / 8.7).rgb * (0.93 + broad * 0.6);
	float patch = smoothstep(-0.1, 0.18, veins + small * 0.59 + broad * 0.22);
	c = mix(c, mix(earth, green * vec3(0.39, 0.58, 0.91), patch), k.g * 0.9);
	c = mix(c, mix(vec3(0.47, 0.65, 0.76), vec3(0.76, 0.84, 0.89), patch) * (1.0 - fault * 0.32 + grit * 0.13), k.b);
	c = mix(c, stone * vec3(0.43, 0.38, 0.4), k.a);
	c = mix(c, green * vec3(0.78, 1.01, 0.82), deep * smoothstep(0.03, 0.91, f.r + veins));
	c *= mix(0.48, 1.0, smoothstep(-0.04, 0.36, f.r) + wall * 0.91);

	// Seeded cave lights are shared with CaveView. Luminescent flecks pulse out
	// of phase and the magma keeps flowing independently of torch light.
	float pulse = 0.79 + 0.21 * sin(elapsed * 0.89 + cell.g * 31.0);
	vec3 light = lamps.rgb * (0.18 + c * 0.65) * pulse;
	float shards = smoothstep(0.77, 0.94, cell.g) * (fault * 0.6 + split * 0.32);
	light += vec3(0.47, 0.38, 0.95) * k.r * (shards + smoothstep(0.35, 0.46, grit + small * 0.37)) * pulse;
	float spores = smoothstep(0.29, 0.41, small + grit * 0.47 + broad * 0.47);
	light += vec3(0.09, 0.74, 0.6) * k.g * spores * pulse * 0.62;
	light += vec3(0.13, 0.27, 0.44) * k.b * (fault * 0.42 + split * 0.13);
	if (k.a > 0.0) {
		vec2 flow = m + vec2(0.12, -0.06) * elapsed;
		float crust = texture(cells, flow / 10.1 + warp).r;
		float molten = smoothstep(-0.018, 0.051, f.b + small * 0.044) * smoothstep(-0.04, 0.06, f.r);
		float heat = 1.0 - smoothstep(0.023, 0.16 + molten * 0.047, crust);
		c *= 1.0 - molten * 0.78;
		light += vec3(0.94, 0.22, 0.026) * fault * patch * k.a * pulse * 0.82;
		light += mix(vec3(0.36, 0.044, 0.006), vec3(1.2, 0.62, 0.1), heat) * molten * k.a;
	}
	float mist = noise_at(m * 0.043 + vec2(elapsed * 0.012, -elapsed * 0.023));
	light += vec3(0.28, 0.42, 0.09) * lamps.a * smoothstep(-0.11, 0.4, mist) * 0.32;
	float wet = smoothstep(-0.26, -0.019, depth + veins * 0.095);
	float relief = (dot(c, vec3(0.3, 0.58, 0.12)) + grit * 0.18 - fault * 0.21) * (0.022 + wall * 0.052);
	NORMAL = bump(VERTEX, NORMAL, relief);
	ALBEDO = c * rim * (1.0 - 0.29 * wet) * texture(cover, UV).r;
	EMISSION = light * rim * (1.0 - 0.62 * wet);
	ROUGHNESS = 0.86 - wet * 0.38 - k.b * 0.29;
	SPECULAR = 0.32 * rim;
}
