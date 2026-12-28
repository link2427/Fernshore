shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
uniform bool path = false;

// Accumulate pressure, depression and retained water. Zero alpha leaves wave heights intact.
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = dot(p, p);
	float fold = max(0.0, 1.0 - r);
	float hollow = 1.0 - smoothstep(0.18, 1.0, r);
	COLOR = vec4(COLOR.rgb * vec3(fold * fold, hollow, hollow), 0.0);
	if (path) {
		vec2 wear = texture(TEXTURE, UV).rg;
		COLOR.r = smoothstep(0.10, 0.69, max(wear.r, wear.g)) * 0.68;
		COLOR.gb = vec2(0.0);
	}
}
