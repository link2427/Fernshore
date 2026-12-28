shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://art/bow.gdshaderinc"
// The same model pressed flat on the ground along the sunlight
uniform vec4 bones[60];
global uniform vec3 fs_sun;
uniform bool in_world = false;
uniform vec3 fire_cast = vec3(0.0);
uniform float cell;
varying float side;

void vertex() {
	vec4 a = vec4(0), b = vec4(0), c = vec4(0);
	for (int i = 0; i < 4; i++) { int k = int(CUSTOM0[i] + 0.5) * 3; a += bones[k] * CUSTOM1[i]; b += bones[k + 1] * CUSTOM1[i]; c += bones[k + 2] * CUSTOM1[i]; }
	vec4 p = vec4(draw_bow(VERTEX), 1.0);
	vec4 w = MODEL_MATRIX * vec4(dot(a, p), dot(b, p), dot(c, p), 1.0);
	// Re-centre the cast in its half of the atlas as it changes sides.
	if (in_world) {
		vec2 to = mix(fs_sun.xy, fire_cast.xy, fire_cast.z);
		w.x += cell * (0.12 + 0.17 * to.x);
		w.xz -= to * (max(w.y, 0.0) / max(0.80, fs_sun.z));
	} else {
		// The guide has a fixed studio light, independent of the island clock.
		w.xz -= vec2(-0.50, 0.34) * (max(w.y, 0.0) / 0.98);
	}
	w.y = min(w.y, 0.0);
	side = w.x - 0.5 * cell;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * w;
}
void fragment() {
	if (side < 0.0) discard;
	ALBEDO = vec3(0.0);
}
