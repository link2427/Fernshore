shader_type canvas_item;
// Puts the live picture of a person or animal into the world
uniform float flash = 0.0;
varying vec4 own;
void vertex() { own = COLOR; }
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	c.rgb /= max(c.a, 0.001);
	c.rgb = mix(c.rgb, vec3(0.75, 0.10, 0.06), flash * 0.5);
	COLOR = c * own;
}
