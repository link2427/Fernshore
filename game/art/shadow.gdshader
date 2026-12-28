shader_type canvas_item;
render_mode unshaded;
// A soft shadow from the flat picture of one
uniform float dark = 0.6;
void fragment() {
	float a = 0.0;
	for (int x = -2; x < 3; x++) for (int y = -2; y < 3; y++) a += texture(TEXTURE, UV + vec2(float(x), float(y)) * TEXTURE_PIXEL_SIZE * 1.1).a * (3.0 - abs(float(x))) * (3.0 - abs(float(y)));
	COLOR = vec4(0.02, 0.03, 0.05, a / 81.0 * dark);
}
