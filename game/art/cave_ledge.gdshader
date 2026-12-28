shader_type canvas_item;
// A step in the floor of a passage, seen from below
uniform sampler2D noise : repeat_enable, filter_linear;
varying vec2 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	vec2 m = world / 26.0; float high = 1.0 - UV.y;
	float edge = (texture(noise, vec2(m.x * 0.21, 0.3)).r - 0.5) * 0.30;
	float lip = 1.0 - abs(edge) - 0.04, foot = 0.08 + (texture(noise, vec2(m.x * 0.34, 0.8)).r - 0.5) * 0.16;
	float f1 = texture(noise, vec2(m.x * 0.40, high * 0.4)).r - 0.5, f2 = texture(noise, vec2(m.x * 1.1, high * 2.0)).r - 0.5, fx = texture(noise, vec2((m.x + 0.12) * 0.40, high * 0.4)).r - 0.5 - f1;
	vec3 c = vec3(0.33, 0.305, 0.28) * (0.9 + f1 * 1.5 + f2 * 0.6 + 0.10 * sin(high * 15.0 + f1 * 14.0));
	c *= mix(0.35, 1.0, smoothstep(foot, foot + 0.3, high)); c = mix(c, vec3(0.46, 0.43, 0.39), smoothstep(lip - 0.09, lip - 0.02, high) * 0.8);
	NORMAL = normalize(vec3(-fx * 7.0, 0.8 + f2, 0.6));
	COLOR = vec4(c, smoothstep(lip + 0.015, lip - 0.015, high) * smoothstep(foot - 0.05, foot, high) * smoothstep(0.0, 0.05, UV.x) * smoothstep(1.0, 0.95, UV.x));
}
