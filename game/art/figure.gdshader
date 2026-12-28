shader_type canvas_item;
// People and animals. The blue of the normal picture marks cloth, which takes the player's colour.
uniform vec3 cloth = vec3(0.6);
uniform float flash = 0.0;
uniform float fade = 1.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float m = texture(NORMAL_TEXTURE, UV).b;
	c.rgb = mix(c.rgb, c.rgb * cloth * 1.75, m);
	c.rgb = mix(c.rgb, vec3(0.75, 0.10, 0.06), flash * 0.5);
	c.a *= fade;
	COLOR = c;
}
