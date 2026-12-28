shader_type canvas_item;
render_mode unshaded, blend_add;
#include "res://art/cave_rock.gdshaderinc"
varying vec2 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	Rock r = cave(TEXTURE, UV, world, TIME);
	vec4 g = texture(glow, (UV * 20.0 + 0.5) / 21.0);
	float beat = 0.92 + 0.08 * sin(TIME * 0.8 + world.x * 0.004 + world.y * 0.003);
	vec3 c = r.color * (1.0 - r.solid) * g.rgb * beat * mix(1.7, 0.55, deep) + r.shine;
	float haze = texture(noise, world / 26.0 * 0.045 + vec2(TIME * 0.006, TIME * 0.004)).r;
	c += vec3(0.075, 0.080, 0.018) * g.a * smoothstep(0.35, 0.75, haze) * (1.0 - r.solid);
	COLOR = vec4(c, 1.0);
}
