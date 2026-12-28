shader_type canvas_item;
// The finished picture as a camera would take it: cloud shadows, light of the hour, soft contrast, darker corners
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec2 middle;             // of the view, in the world
uniform vec2 across;             // size of the view in the world
uniform float night = 0.0;
uniform float rain = 0.0;
uniform float low_sun = 0.0;     // 1 around sunrise and sunset

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 c = texture(screen, SCREEN_UV).rgb;
	vec3 round = (texture(screen, SCREEN_UV + vec2(px.x, 0)).rgb + texture(screen, SCREEN_UV - vec2(px.x, 0)).rgb + texture(screen, SCREEN_UV + vec2(0, px.y)).rgb + texture(screen, SCREEN_UV - vec2(0, px.y)).rgb) * 0.25;
	c = max(c + (c - round) * 0.30, 0.0);
	vec2 w = middle + (SCREEN_UV - 0.5) * across;
	float cloud = texture(noise, w * 0.00030 + TIME * vec2(0.0024, 0.0007)).r * 0.72 + texture(noise, w * 0.0011 + TIME * vec2(0.0045, 0.001)).r * 0.28;
	float shade = smoothstep(0.50, 0.66, cloud) * (1.0 - night);
	c *= mix(vec3(1.0), vec3(0.66, 0.70, 0.78), shade * (1.0 - rain) * 0.9 + rain * 0.6);
	c *= mix(vec3(1.0), vec3(1.13, 0.98, 0.80), low_sun * (1.0 - rain));
	float g = dot(c, vec3(0.30, 0.59, 0.11));
	c = mix(vec3(g), c, 0.86 - 0.12 * rain);                                      // real colours are less loud
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.30);
	c += vec3(0.012, 0.014, 0.020) * (1.0 - g);
	vec2 v = SCREEN_UV - 0.5;
	c *= 1.0 - dot(v, v) * 0.42;
	COLOR = vec4(c, 1.0);
}
