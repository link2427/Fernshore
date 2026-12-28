shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
uniform float strength = 1.0;
uniform float seed = 0.0;
uniform float night = 0.0;

void fragment() {
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y);
	float t = TIME * 0.9 + seed;
	float n = texture(TEXTURE, vec2(p.x * 0.55 + seed, p.y * 0.38 - t * 0.85)).r;
	float m = texture(TEXTURE, vec2(p.x * 1.1 - seed, p.y * 0.8 - t * 1.4)).r;
	p.x += (n - 0.5) * 0.42 * p.y;
	float high = 0.42 + 0.50 * strength;
	float w = 0.30 * sqrt(clamp(p.y * 7.0 + 0.15, 0.0, 1.0)) * (1.0 - p.y / high);
	float body = 1.0 - smoothstep(0.0, 1.0, abs(p.x) / max(w, 0.001));
	float f = body * smoothstep(0.18, 0.62, m + 0.55 * body - p.y * 0.35) * step(0.0, p.y);
	vec3 c = mix(vec3(0.75, 0.13, 0.01), vec3(1.0, 0.46, 0.06), smoothstep(0.05, 0.45, f));
	c = mix(c, vec3(1.0, 0.86, 0.45), smoothstep(0.40, 0.85, f));
	float a = smoothstep(0.02, 0.35, f);
	COLOR = vec4(c * a * mix(1.0, 1.1, night), a * 0.72) * step(0.01, strength);
}
