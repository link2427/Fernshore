shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
// The sky behind the land, for the views in which the horizon can be seen. It ends in the colour of the haze.
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 haze = vec3(0.6, 0.7, 0.75);
uniform vec3 top = vec3(0.2, 0.4, 0.65);
uniform vec3 glow = vec3(1.0, 0.8, 0.6);
uniform vec3 sun = vec3(0.0, 1.0, 0.0);
uniform float night = 0.0;
uniform float cloud = 0.2;
uniform float drift = 0.0;
varying vec3 way;

void vertex() { way = VERTEX; }

float own(vec3 p) { return fract(sin(dot(p, vec3(12.99, 78.23, 37.72))) * 43758.5); }

void fragment() {
	vec3 d = normalize(way);
	float up = max(0.0, d.y);
	vec3 c = mix(haze, top, 1.0 - exp(-up * 4.2));
	float near_sun = max(0.0, dot(d, sun));
	c += glow * (pow(near_sun, 9.0) * 0.20 + pow(near_sun, 90.0) * 0.35) * (1.0 - night * 0.85) * (1.0 - cloud * 0.8);
	c = mix(c, vec3(1.0, 0.97, 0.90) * mix(1.0, 0.85, night), smoothstep(0.99955, 0.9998, near_sun) * (1.0 - cloud));
	if (up > 0.01) {
		vec3 cell = floor(d * 170.0);
		float star = step(0.9975, own(cell)) * (1.0 - smoothstep(0.1, 0.45, length(fract(d * 170.0) - 0.5)));
		c += star * night * (1.0 - cloud) * smoothstep(0.02, 0.3, up) * 0.8;
		vec2 p = d.xz / (up + 0.13);
		float n = texture(noise, p * 0.060 + drift * 0.010).r * 0.62 + texture(noise, p * 0.17 + drift * 0.017).r * 0.38;
		float cover = smoothstep(0.62 - cloud * 0.34, 0.80 - cloud * 0.22, n) * smoothstep(0.0, 0.16, up);
		vec3 white = mix(haze * 1.12, vec3(1.0), 0.45 * (1.0 - night)) * mix(1.0, 0.62, cloud);
		c = mix(c, white * mix(1.0, 0.35, night), cover * 0.8);
	}
	ALBEDO = c;
}
