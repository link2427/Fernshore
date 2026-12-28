shader_type spatial;
render_mode unshaded, cull_disabled;
// The same model pressed flat on the ground along the sunlight
uniform vec4 bones[60];
const vec3 SUN = vec3(-0.50, 0.98, 0.34);

void vertex() {
	vec4 a = vec4(0), b = vec4(0), c = vec4(0);
	for (int i = 0; i < 4; i++) { int k = int(CUSTOM0[i] + 0.5) * 3; a += bones[k] * CUSTOM1[i]; b += bones[k + 1] * CUSTOM1[i]; c += bones[k + 2] * CUSTOM1[i]; }
	vec4 p = vec4(VERTEX, 1.0);
	vec4 w = MODEL_MATRIX * vec4(dot(a, p), dot(b, p), dot(c, p), 1.0);
	w.xyz -= SUN * (max(w.y, 0.0) / SUN.y);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * w;
}
void fragment() { ALBEDO = vec3(0.0); }
