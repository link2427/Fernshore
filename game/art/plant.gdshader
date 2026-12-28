shader_type canvas_item;
// Trees, bushes, grass, rocks and everything else that grows: they sway, change with the seasons and carry snow.
uniform vec2 wind = vec2(0.0);
uniform float sway = 1.0;          // how far the top moves
uniform float leaves = 0.0;        // 1 turns yellow and red in autumn, 0.35 only fades
uniform float autumn = 0.0;
uniform float spring = 0.0;
uniform float snow = 0.0;
uniform float tremble = 0.0;       // how far leaves move by themselves
uniform sampler2D noise : repeat_enable, filter_linear;
varying flat float gust;
varying flat vec2 where;
varying float own;                 // a number of its own for every plant
varying vec4 tint;

void vertex() {
	vec2 at = MODEL_MATRIX[3].xy;
	own = fract(sin(dot(floor(at), vec2(12.9898, 78.233))) * 43758.5453);
	float id = own * 6.28 + float(INSTANCE_ID) * 0.7;
	where = at;
	gust = 0.35 + 1.3 * smoothstep(0.35, 0.70, textureLod(noise, at * 0.00042 + vec2(-TIME * 0.035, TIME * 0.008), 0.0).r);
	float s = length(wind);
	float move = wind.x * 5.0 * gust + s * 2.4 * sin(TIME * (1.6 + s * 2.4) + id) + 0.5 * sin(TIME * 1.1 + id);
	float up = 1.0 - UV.y;
	VERTEX.x += move * sway * up * up / max(length(MODEL_MATRIX[0].xy), 0.001);
	tint = COLOR;
}

void fragment() {
	vec2 q = UV * 7.0 + where * 0.01;
	vec2 uv = UV + vec2(sin(TIME * 4.1 + q.y * 5.0 + q.x * 3.0), cos(TIME * 3.3 + q.x * 6.0)) * tremble * (1.0 - UV.y) * gust;
	vec4 c = texture(TEXTURE, uv);
	NORMAL_MAP = texture(NORMAL_TEXTURE, uv).rgb;
	vec2 n = NORMAL_MAP.rg - 0.5;
	float green = smoothstep(0.0, 0.10, c.g - max(c.r * 0.96, c.b)) * leaves;
	float light = dot(c.rgb, vec3(0.35, 0.55, 0.10));
	vec3 fall = mix(mix(vec3(1.75, 1.18, 0.30), vec3(1.85, 0.72, 0.22), smoothstep(0.3, 0.6, own)), vec3(1.55, 0.38, 0.20), smoothstep(0.68, 0.92, own));
	c.rgb = mix(c.rgb, light * fall, green * autumn * (0.72 + 0.28 * own));
	c.rgb = mix(c.rgb, c.rgb * vec3(1.02, 1.12, 0.85), green * spring);
	c.rgb = mix(c.rgb, light * vec3(2.0, 1.45, 1.65), green * spring * step(0.86, own) * step(0.9, leaves));      // blossom
	c.rgb = mix(c.rgb, vec3(0.80, 0.86, 0.95) * (0.72 + light * 0.75), snow * smoothstep(-0.02, 0.26, n.g) * 0.94);
	COLOR = c * tint;
}
