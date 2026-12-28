shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform float strength = 1.0;
uniform float seed = 0.0;
uniform float night = 0.0;

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 2.0, 1.0 - UV.y);
	float t = TIME + seed * 7.0;
	float n1 = texture(noise, vec2(p.x * 0.22 + seed, p.y * 0.30 - t * 0.55)).r;
	float n2 = texture(noise, vec2(p.x * 0.50 - seed + 0.3, p.y * 0.55 - t * 1.05)).r;
	float high = 0.50 + 0.42 * strength;
	float y = p.y / high;
	p.x += (n1 - 0.5) * 1.5 * y + 0.10 * sin(t * 5.0 + y * 4.0) * y;
	float f = 0.0;
	for (int i = 0; i < 3; i++) {          // three tongues, each with its own height
		float k = float(i) - 1.0;
		float h = 1.0 - abs(k) * 0.34 + 0.12 * sin(t * (6.0 + float(i) * 1.7) + float(i) * 2.0);
		float v = clamp(y / h, 0.0, 1.0);
		float w = 0.46 * pow(1.0 - v, 0.75) * (0.35 + 0.65 * smoothstep(0.0, 0.20, v)) * smoothstep(-0.02, 0.05, v);
		f = max(f, 1.0 - abs(p.x - k * 0.20 * (1.0 - v * 0.5)) / max(w, 0.001));
	}
	f = clamp(f, 0.0, 1.0) * (1.0 - smoothstep(0.55, 1.05, y + (0.5 - n2) * 0.9));
	f = f * 1.15 - (1.0 - n2) * 0.45 * smoothstep(0.1, 0.9, y);
	float a = smoothstep(0.02, 0.28, f);
	vec3 c = mix(vec3(0.80, 0.16, 0.02), vec3(1.0, 0.45, 0.07), smoothstep(0.05, 0.38, f));
	c = mix(c, vec3(1.0, 0.80, 0.34), smoothstep(0.34, 0.70, f - y * 0.18));
	c = mix(c, vec3(1.0, 0.95, 0.75), smoothstep(0.66, 1.0, f - y * 0.35));
	COLOR = vec4(c * a * mix(1.0, 1.12, night), a * 0.80) * step(0.01, strength);
}
