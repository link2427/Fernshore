shader_type canvas_item;
// Falling rain in three depths, and the grey light that comes with it
uniform float rain = 0.0;
uniform float night = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 p = FRAGCOORD.xy * SCREEN_PIXEL_SIZE.y; float a = 0.0;
	for (int i = 0; i < 3; i++) {
		float s = 26.0 + float(i) * 17.0; vec2 q = p * vec2(s, s * 0.17); q.x += p.y * s * 0.16;
		float col = floor(q.x); q.y -= TIME * (2.9 + hash(vec2(col, float(i))) * 1.3); float row = floor(q.y);
		float on = step(1.0 - 0.34 * rain, hash(vec2(col, row + float(i) * 7.0))); vec2 f = fract(q);
		a += on * smoothstep(0.09, 0.0, abs(f.x - 0.5)) * smoothstep(0.0, 0.25, f.y) * smoothstep(0.62, 0.3, f.y) * (0.34 - 0.07 * float(i));
	}
	vec3 c = mix(vec3(0.80, 0.87, 0.95), vec3(0.35, 0.42, 0.55), night);
	float grey = 0.15 * rain;
	COLOR = vec4(mix(vec3(0.16, 0.20, 0.25), c, a / max(a + grey, 0.001)), min(1.0, a + grey));
}
