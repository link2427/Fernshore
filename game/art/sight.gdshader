shader_type canvas_item;
// What one player sees: blurred when dizzy or tired, dark when asleep, half gone with one eye lost
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float blur = 0.0;
uniform float dark = 0.0;
uniform float pale = 0.0;
uniform float cold = 0.0;
uniform float side = 0.0;      // -1 the left eye is gone, 1 the right

void fragment() {
	vec2 from = SCREEN_UV - 0.5;
	float edge = dot(from, from) * 2.0;
	vec2 sway = vec2(sin(TIME * 1.1), cos(TIME * 0.8)) * 0.006 * blur;
	float level = blur * (1.4 + 2.2 * edge);
	vec3 c = textureLod(screen, SCREEN_UV + sway, level).rgb;
	if (blur > 0.05) c = mix(c, textureLod(screen, SCREEN_UV - sway * 2.0, level).rgb, 0.45);
	c = mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))), pale);
	c = mix(c, vec3(0.80, 0.90, 1.0), cold * smoothstep(0.25, 0.95, edge) * 0.6);
	c *= 1.0 - clamp(dark * (0.75 + 0.9 * edge), 0.0, 1.0);
	c *= 1.0 - abs(side) * smoothstep(0.02, 0.42, from.x * side) * 0.94;
	COLOR = vec4(c, 1.0);
}
