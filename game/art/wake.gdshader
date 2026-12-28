shader_type canvas_item;
render_mode unshaded, blend_disabled;

// The first quad clears the field to still water. Others are low expanding rings,
// stamped from oldest to newest before the additive land pass.
void fragment() {
	float wave = 0.0;
	if (COLOR.r > 0.0) {
		float age = COLOR.g;
		float front = age * 0.68 + 0.22;
		float r = length(UV * 2.0 - 1.0);
		float d = r - front;
		if (abs(d) > 0.26) discard;
		float mask = (1.0 - smoothstep(0.01, 0.25, abs(d))) * smoothstep(0.0, 0.18, r);
		wave = cos(d * 27.0) * mask * COLOR.r * (1.0 - age) * 0.38;
	}
	COLOR = vec4(0.0, 0.0, 0.0, 128.0 / 255.0 + wave);
}
