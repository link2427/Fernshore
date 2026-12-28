// Island plane X,Y and height Z. The same light also drives the live 3D figures.
global uniform vec3 fs_sun;
global uniform vec3 fs_gold; // amber light, daylight, overcast
uniform sampler2D fs_grove : filter_linear, repeat_disable, hint_default_black;
uniform vec4 fs_grove_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform sampler2D noise : repeat_enable, filter_linear;

vec3 fs_cover(vec2 p) {
	vec2 q = (p - fs_grove_rect.xy) / fs_grove_rect.zw;
	vec3 wood = texture(fs_grove, q).rgb;
	vec2 border = min(q, vec2(1.0) - q);
	return wood * smoothstep(0.0, 0.05, min(border.x, border.y));
}

// Broken light beneath crowns. World coordinates keep shafts and sunflecks
// fixed to the plants as the camera moves or zooms.
vec3 fs_light(vec2 p, float openness) {
	vec3 wood = fs_cover(p) * (1.0 - openness);
	float sun = fs_gold.y * (1.0 - 0.82 * fs_gold.z);
	vec2 stir = vec2(sin(TIME * 0.49 + p.y * 0.011), cos(TIME * 0.71 + p.x * 0.014));
	float gaps = texture(noise, (p + stir * 2.2) * 0.005).r;
	gaps = smoothstep(0.40, 0.62, gaps * 0.68 + texture(noise, (p + stir) * 0.016).r * 0.32);
	float shade = clamp(wood.r * (1.0 - gaps * 0.95) + wood.g * 0.18, 0.0, 1.0);
	vec3 cool = vec3(0.72, 0.84, 0.96);
	vec3 warm = vec3(1.065, 1.043, 0.996) + fs_gold.x * vec3(0.10, 0.038, -0.082);
	vec3 cast = mix(warm, cool, shade);
	cast += vec3(0.22, 0.195, 0.11) * wood.r * gaps * gaps;
	return mix(vec3(1.0), cast, sun) * (1.0 - 0.20 * wood.b);
}

vec3 fs_leaf(vec3 colour, vec3 normal_map, vec2 anchor, vec2 uv, float top) {
	vec3 n = normal_map * 2.0 - 1.0;
	// The art is already shaded. Only add the change from its baked light.
	float turn = n.x * (fs_sun.x + 0.44) + n.y * (fs_sun.z - 0.85);
	float sun = fs_gold.y * (1.0 - fs_gold.z * 0.84);
	float green = smoothstep(0.0, 0.08, colour.g - colour.r * 0.92);
	float facing = clamp(0.54 + (uv.x - 0.5) * fs_sun.x + (top - 0.55) * fs_sun.z, 0.0, 1.0);
	vec3 c = colour * fs_light(anchor, smoothstep(0.15, 0.82, top) * 0.78);
	c *= 1.0 + sun * (turn * 0.21 + (facing - 0.55) * 0.36);
	// Soft transmitted light on leaf tips and blue sky fill in deep foliage.
	c += colour * green * sun * vec3(0.21, 0.18, 0.025) * facing * facing;
	c += vec3(0.003, 0.018, 0.028) * (1.0 - facing) * green;
	return c;
}
