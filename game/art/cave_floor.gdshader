shader_type canvas_item;
#include "res://art/surface.gdshaderinc"
#include "res://art/cave_rock.gdshaderinc"
varying vec2 world;
varying float roughness;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	Rock r = cave(UV, world, TIME);
	vec2 m = world / 26.0;
	float footprint = tile_lod(m);
	roughness = 1.0;
	// The additive bioluminescence pass stays independent of the torch.
	if (r.solid == 0.0 && r.wet < 1.0) {
		vec2 warp = vec2(texture(noise, m * 0.11).r, texture(noise, m * 0.08 + 0.5).r) - 0.5;
		bool wall = r.face >= 0.0;
		vec2 at = m + warp * 0.38;
		Surface beds = surface(4, at, 5.3, footprint);
		Surface chips = surface(wall ? 5 : 3, at, 4.3, footprint);
		float layer = blend_height(smoothstep(-0.14, 0.15, warp.x), chips.height, beds.height);
		vec4 detail = mix(beds.detail, chips.detail, layer);
		float grain = mix(beds.height, chips.height, layer);
		vec3 mineral = mix(beds.base * vec3(0.80, 0.97, 1.16), chips.base * (wall ? 1.53 : 1.12), layer);
		r.color *= mix(vec3(1.0), mineral * 2.4, 0.45) * (0.94 + grain * 0.32) * detail.w;
		vec2 bump = detail.xy * vec2(1.0, -1.0) * (wall ? 0.63 : 0.40) * (1.0 - r.wet * 0.65);
		r.normal = normalize(r.normal + vec3(bump, 0.0));
		roughness = mix(max(detail.z, 0.32), 0.28, r.wet);
	}
	NORMAL = r.normal;
	COLOR = vec4(r.color, 1.0);
}

// Torch glints on the wet rock lose intensity around grazing angles.
void light() {
	float nl = max(dot(NORMAL, LIGHT_DIRECTION), 0.0);
	vec3 halfway = normalize(LIGHT_DIRECTION + vec3(0.0, 0.0, 1.0));
	float nh = clamp(dot(NORMAL, halfway), 0.0, 1.0);
	float a = roughness * roughness;
	float d = 1.0 + nh * nh * (a * a - 1.0);
	float glint = 0.04 * a * a / (PI * d * d);
	vec3 lit = COLOR.rgb + min(glint, 0.36) * (1.0 - roughness);
	LIGHT = vec4(lit * LIGHT_COLOR.rgb * LIGHT_ENERGY * nl, LIGHT_COLOR.a);
}
