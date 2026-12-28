shader_type canvas_item;
render_mode unshaded, blend_add;
// Many small moving pictures at once. Every one knows when it was born and how it started; the rest is worked out here.
uniform float now = 0.0;
uniform float cycle = 16.0;
uniform float life = 1.0;
uniform float cell = 0.0;             // which picture of the sheet (4 by 4)
uniform float grow = 1.0;             // how big it is at the end, compared to the start
uniform float gravity = 0.0;
uniform float drag = 2.0;
uniform float spin = 0.0;
uniform float along = 0.0;            // 1: points the way it flies
uniform float wander = 0.0;
uniform float hold = 0.0;             // part of its life before it starts to fade
varying float fade;
varying flat float own;

void vertex() {
	float age = mod(now - INSTANCE_CUSTOM.x * cycle, cycle);
	float t = age / life;
	own = float(INSTANCE_ID);
	float r = fract(sin(own * 12.9898) * 43758.5453);
	vec2 v = INSTANCE_CUSTOM.yz;
	float size = INSTANCE_CUSTOM.w * mix(1.0, grow, clamp(t, 0.0, 1.0));
	float a = spin * (age * (r * 2.0 - 1.0) * 4.0) + r * 6.283 * min(spin, 1.0);
	vec2 now_v = v * exp(-drag * age) + vec2(0.0, gravity * age);
	if (along > 0.5) a = atan(now_v.y, now_v.x);
	float c = cos(a), s = sin(a);
	VERTEX = mat2(vec2(c, s), vec2(-s, c)) * VERTEX * size;
	VERTEX += v * (1.0 - exp(-drag * age)) / max(drag, 0.001) + vec2(0.0, 0.5 * gravity * age * age);
	VERTEX += wander * vec2(sin(age * (7.0 + r * 5.0) + r * 40.0) * 7.0 + sin(age * 3.1 + r * 90.0) * 6.0, cos(age * (6.0 + r * 6.0) + r * 70.0) * 5.0);
	fade = t > 1.0 ? 0.0 : (1.0 - smoothstep(hold, 1.0, t)) * smoothstep(0.0, 0.06, t + step(hold, 0.0) * 0.06);
	UV = (vec2(mod(cell, 4.0), floor(cell / 4.0)) + UV) / 4.0;
}
void fragment() {
	COLOR = texture(TEXTURE, UV) * COLOR;
	COLOR.a *= fade;
}
