shader_type canvas_item;
#include "res://art/daylight.gdshaderinc"
// Puts the live picture of a person or animal into the world
uniform bool in_world = false;
uniform float flash = 0.0;
uniform vec3 waterline = vec3(0.0); // depth at the feet, slope along the body, overall immersion
varying vec4 own;
varying vec2 world;
varying vec2 from_feet;
void vertex() {
	own = COLOR;
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	from_feet = world - MODEL_MATRIX[3].xy;
}
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	c.rgb /= max(c.a, 0.001);
	if (in_world) c.rgb *= fs_light(world, 0.15);
	if (waterline.x > 0.0 && c.a > 0.01) {
		float depth = waterline.x + from_feet.y - from_feet.x * waterline.y;
		depth += sin(TIME * 3.5 + world.x * 0.38) * 0.67 + sin(TIME * 1.8 + world.y * 0.15);
		float submerged = max(waterline.z, smoothstep(-1.0, 5.0, depth));
		c.rgb = mix(c.rgb, vec3(0.10, 0.27, 0.26), submerged * 0.53);
		c.rgb += vec3(0.21, 0.32, 0.31) * (1.0 - smoothstep(0.0, 1.24, abs(depth))) * (1.0 - waterline.z);
		c.a *= 1.0 - submerged * 0.83;
	}
	c.rgb = mix(c.rgb, vec3(0.75, 0.10, 0.06), flash * 0.5);
	COLOR = c * own;
}
