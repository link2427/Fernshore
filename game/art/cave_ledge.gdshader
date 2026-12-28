shader_type canvas_item;
#include "res://art/surface.gdshaderinc"
// Ten units beyond the top and foot, so the line seen by the player stays
// aligned with Climb.top() even on the tallest steps.
uniform float drop;
uniform sampler2D noise : repeat_enable, filter_linear;
varying vec2 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	vec2 m = world / 26.0;
	float footprint = tile_lod(m);
	float seam = texture(noise, m * vec2(0.19, 0.06)).r - 0.5;
	float chips = texture(noise, m * vec2(0.68, 0.17)).r - 0.5;
	float depth = UV.y * (drop + 20.0) - 10.0 + seam * 6.0 + chips * 2.4;
	float high = 1.0 - clamp(depth / drop, 0.0, 1.0);
	vec2 at = m + vec2(chips * 0.10, seam * 0.43);
	Surface shelf = surface(4, at, 3.8, footprint);
	Surface basalt = surface(5, at, 3.2, footprint);
	float joints = blend_height(smoothstep(-0.13, 0.22, seam), basalt.height, shelf.height);
	vec4 detail = mix(shelf.detail, basalt.detail, joints);
	vec3 stone = mix(shelf.base * vec3(1.02, 1.13, 1.20), basalt.base * 1.32, joints);
	// Dark undercut, striated face, then a narrow, abraded cap.
	float rim = 1.0 - smoothstep(0.0, 3.4, depth + chips * 2.0);
	float undercut = smoothstep(0.0, 2.2, depth) * (1.0 - smoothstep(2.2, 7.0, depth));
	vec3 face = stone * detail.w * mix(vec3(0.14, 0.16, 0.20), vec3(1.21, 1.17, 1.11), smoothstep(0.0, 0.71, high));
	face *= 1.0 - 0.56 * undercut;
	float bevel = 1.0 - smoothstep(0.0, 3.0, abs(depth + 0.9 + chips));
	vec3 cap = mix(shelf.base, vec3(0.97, 0.90, 0.79), bevel * 0.73 + 0.12);
	cap *= (0.83 + shelf.height * 0.54) * shelf.detail.w;
	float fade = smoothstep(-9.0, -3.2, depth) * (1.0 - smoothstep(drop, drop + 9.0, depth));
	fade *= smoothstep(0.0, 0.06, min(UV.x, 1.0 - UV.x));
	vec3 n = normalize(vec3(detail.x * 0.54, 0.77 - detail.y * 0.54, 0.66));
	NORMAL = normalize(mix(n, vec3(0.31 * detail.x, 0.57 - 0.35 * detail.y, 0.8), rim));
	COLOR = vec4(mix(face, cap, rim), fade);
}
