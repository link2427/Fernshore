shader_type canvas_item;
render_mode unshaded;
// A soft shadow from the flat picture of one
uniform float dark = 0.6;
global uniform vec3 fs_sun;
global uniform vec3 fs_gold;
uniform bool in_world = false;
uniform vec3 fire_cast = vec3(0.0);
void vertex() {
	if (in_world) VERTEX.x -= (0.12 + 0.17 * mix(fs_sun.x, fire_cast.x, fire_cast.z)) * 0.5 / TEXTURE_PIXEL_SIZE.x;
}
void fragment() {
	float a = 0.0;
	for (int x = -2; x < 3; x++) for (int y = -2; y < 3; y++) a += texture(TEXTURE, UV + vec2(float(x), float(y)) * TEXTURE_PIXEL_SIZE * 1.1).a * (3.0 - abs(float(x))) * (3.0 - abs(float(y)));
	float density = in_world ? mix(dark * (0.90 - 0.40 * fs_gold.z), 0.60, fire_cast.z) : dark;
	COLOR = vec4(0.037, 0.061, 0.10, a / 81.0 * density);
}
