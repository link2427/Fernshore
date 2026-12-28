shader_type canvas_item;
render_mode unshaded;
// A tree's shadow plate is baked with the sun at (-.50, .34, .98).
// Turn its long axis in the ground plane while keeping the trunk fixed.
global uniform vec3 fs_sun;
global uniform vec3 fs_gold;
uniform bool tall = false;
varying vec4 tint;

void vertex() {
	tint = COLOR;
	if (tall) {
		vec2 scale = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy) / 0.765);
		vec2 p = VERTEX * scale;
		vec2 baked = normalize(vec2(0.50, -0.34));
		vec2 cast = -normalize(fs_sun.xy);
		float reach = mix(0.80, 1.75, 1.0 - smoothstep(0.38, 0.96, fs_sun.z));
		vec2 q = cast * dot(p, baked) * reach + vec2(-cast.y, cast.x) * dot(p, vec2(-baked.y, baked.x));
		VERTEX = q / scale;
	}
}
void fragment() {
	float shade = texture(TEXTURE, UV).a;
	float sun = fs_gold.y * (1.0 - 0.73 * fs_gold.z);
	vec3 colour = mix(vec3(0.030, 0.045, 0.065), vec3(0.060, 0.116, 0.156), sun);
	COLOR = vec4(colour, shade * tint.a * (tall ? 0.18 + 0.50 * sun : 0.48 + 0.38 * sun));
}
