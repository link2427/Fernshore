shader_type canvas_item;
// Plants sway: the whole plant bends a little, and the leaves tremble. `foot` is where it stands in its picture.
uniform float foot = 0.8;
uniform float bend = 2.0;        // units the top moves
uniform float tremble = 0.0016;
uniform sampler2D noise : repeat_enable, filter_linear;
varying vec4 tone;
varying flat vec2 where;
varying flat float gust;

void vertex() {
	where = MODEL_MATRIX[3].xy;
	gust = 0.35 + 1.3 * smoothstep(0.35, 0.70, textureLod(noise, where * 0.00042 + vec2(-TIME * 0.035, TIME * 0.008), 0.0).r);
	float up = max(foot - UV.y, 0.0) / foot;
	float sway = sin(TIME * 1.25 + where.x * 0.021 + where.y * 0.013) * 0.6 + sin(TIME * 2.7 + where.x * 0.05) * 0.25 + 0.5;
	VERTEX.x += up * up * sway * gust * bend / length(MODEL_MATRIX[0].xy);
	tone = COLOR;
}

void fragment() {
	float up = clamp((foot - UV.y) / foot, 0.0, 1.0);
	vec2 q = UV * 7.0 + where * 0.01;
	vec2 uv = UV + vec2(sin(TIME * 4.1 + q.y * 5.0 + q.x * 3.0), cos(TIME * 3.3 + q.x * 6.0)) * tremble * up * gust;
	COLOR = texture(TEXTURE, uv) * tone;
	NORMAL_MAP = texture(NORMAL_TEXTURE, uv).rgb;
}
