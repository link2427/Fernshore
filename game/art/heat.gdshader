shader_type canvas_item;
// Hot air: what lies behind it trembles.
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform float much = 0.0;
void fragment() {
	vec2 n = vec2(texture(noise, UV * vec2(2.2, 3.0) + vec2(0.0, TIME * 0.22)).r, texture(noise, UV * vec2(3.0, 2.0) - vec2(0.0, TIME * 0.17)).r) - 0.5;
	vec3 c = texture(screen, SCREEN_UV + n * 0.0055 * much).rgb;
	COLOR = vec4(c * mix(vec3(1.0), vec3(1.07, 1.01, 0.90), much), 1.0);
}
