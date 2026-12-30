shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Fog of war, over everything in the land. See scripts/modules/fog.gd
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D now_before : repeat_enable, filter_linear;
uniform sampler2D now_after : repeat_enable, filter_linear;
uniform sampler2D been_before : repeat_enable, filter_linear;
uniform sampler2D been_after : repeat_enable, filter_linear;
uniform float blend = 1.0;
uniform float size = 160.0;           // cells across
uniform float metre = 0.8125;         // cells for one metre
uniform vec2 middle;                  // the cell the player is in
uniform vec3 mist : source_color = vec3(0.4);
uniform vec3 shade : source_color = vec3(0.05);
uniform float dim = 0.45;
uniform float calm = 0.0;             // seen flat along the ground, wisps turn into streaks

void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }

void fragment() {
	float raw = texture(depth, SCREEN_UV).r;
	vec4 eye = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, raw) * 2.0 - 1.0, 1.0);
	if (raw <= 0.000001 || raw >= 0.999999) discard;      // the sky
	vec3 at = (INV_VIEW_MATRIX * vec4(eye.xyz / eye.w, 1.0)).xyz;
	vec2 p = at.xz * metre;
	vec2 far = abs(p - middle);
	float slow = texture(noise, at.xz * 0.021 + vec2(TIME * 0.006, TIME * 0.002)).r;
	float fine = texture(noise, at.xz * 0.083 - vec2(TIME * 0.009, TIME * 0.004)).r;
	vec2 uv = (p + (vec2(slow, fine) - 0.5) * 2.2) / size;
	float seen = mix(texture(now_before, uv).r, texture(now_after, uv).r, blend);
	float been = mix(texture(been_before, uv).r, texture(been_after, uv).r, blend);
	float inside = 1.0 - smoothstep(size * 0.5 - 6.0, size * 0.5 - 2.0, max(far.x, far.y));
	seen = smoothstep(0.04, 0.72, seen) * inside;
	been = max(smoothstep(0.18, 0.82, been + (fine - 0.5) * 0.25) * inside, seen);
	vec3 cloud = mist * mix(0.80 + 0.42 * (slow * 0.65 + fine * 0.35), 1.0, calm * 0.8);
	float covered = 0.97 * (1.0 - been);
	float dark = dim * (1.0 - seen) * been;
	ALPHA = covered + dark;
	ALBEDO = mix(shade, cloud, covered / max(0.001, covered + dark));
}
