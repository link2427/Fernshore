shader_type canvas_item;
#include "res://art/daylight.gdshaderinc"
// The whole ground in one picture. TEXTURE holds, for every spot: height, how wooded it is, and how far into a pond, and the climate.
uniform sampler2D grass : repeat_enable, filter_linear_mipmap;
uniform sampler2D litter : repeat_enable, filter_linear_mipmap;
uniform sampler2D sand : repeat_enable, filter_linear_mipmap;
uniform sampler2D rock : repeat_enable, filter_linear_mipmap;
uniform float night = 0.0;
uniform float chill = 0.0;          // what the season adds to the climate
varying vec2 world;

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy / 26.0; }

vec3 soil(sampler2D t, vec2 m) {          // two sizes and angles together, so the repeat does not show
	vec2 r = vec2(m.x * 0.80 - m.y * 0.60, m.x * 0.60 + m.y * 0.80);
	float k = smoothstep(0.42, 0.58, texture(noise, m * 0.021).r);
	return mix(texture(t, m / 6.0).rgb, texture(t, r / 7.1 + 0.37).rgb, k);
}

void fragment() {
	vec2 m = world;
	float N = 1.0 / TEXTURE_PIXEL_SIZE.x;
	vec4 d = texture(TEXTURE, (UV * (N - 1.0) + 0.5) / N);          // chunks share the facts along their edges
	d.a += chill;
	float big = texture(noise, m * 0.011).r - 0.5, mid = texture(noise, m * 0.06).r - 0.5, small = texture(noise, m * 0.31).r - 0.5;
	float h = d.r + mid * 0.022 + small * 0.010;
	float pond = d.b + mid * 0.10 + small * 0.05;

	vec3 g = soil(grass, m) * (1.02 + big * 0.55 + mid * 0.22);
	g = mix(g, g * vec3(1.15, 1.04, 0.84), smoothstep(-0.02, 0.25, big + mid * 0.5));           // dry patches
	g = mix(g, mix(vec3(dot(g, vec3(0.4, 0.5, 0.1))), g, 0.62) * vec3(1.62, 1.36, 0.98), smoothstep(-0.12, -0.42, d.a + mid * 0.12));           // the dry south
	vec3 w = soil(litter, m) * (1.08 + mid * 0.5);
	w = mix(w, g * 0.74, smoothstep(0.0, 0.20, mid + small * 0.6 + 0.02));                         // moss and grass between the leaves
	vec3 c = mix(g, w, smoothstep(0.03, 0.17, d.g + mid * 0.20 + small * 0.08));
	vec3 s = soil(sand, m) * (1.0 + mid * 0.16) * (0.975 + 0.030 * sin(m.y * 6.5 + mid * 22.0 + small * 7.0 + m.x * 1.2));
	float cliff = smoothstep(0.62, 0.70, d.r + mid * 0.10 + small * 0.05);
	float grain = texture(noise, m * 1.3).r - 0.5;
	vec3 stone = soil(rock, m * 0.9) * (1.0 + mid * 0.45);
	stone = mix(stone, stone * vec3(0.80, 0.92, 0.62), smoothstep(0.05, 0.22, texture(noise, m * 0.19 + 0.6).r - 0.5) * 0.7);      // lichen
	c = mix(c, stone, smoothstep(0.35, 0.65, cliff + grain * 0.6) * 0.92);   // bare rock
	c = mix(s, c, smoothstep(0.070, 0.105, h + small * 0.035));
	c = mix(c, vec3(0.23, 0.18, 0.115) * (0.9 + small * 0.6), smoothstep(-0.42, -0.10, pond) * 0.85);   // mud round a pond
	float snow = smoothstep(0.33, 0.45, d.a + mid * 0.22 + small * 0.10) * smoothstep(0.03, 0.08, h) * smoothstep(-0.02, -0.16, pond);
	c = mix(c, vec3(0.80, 0.85, 0.92) * (0.96 + mid * 0.22 + small * 0.16), snow * 0.95);
	c *= mix(0.56, 1.0, smoothstep(-0.004, 0.024 + 0.006 * sin(TIME * 0.7 + mid * 9.0), h));        // wet sand

	float swell = 0.0045 * sin(TIME * 0.9 + mid * 14.0) + 0.0025 * sin(TIME * 0.53 + big * 20.0);
	float deep = max(swell - h, 0.0);
	float in_pond = smoothstep(-0.03, 0.03, pond) * step(0.0, h);
	float sea = smoothstep(0.0, 0.006, deep);
	float wet = max(sea, in_pond);
	if (wet > 0.0) {
		float depth = mix(deep * 9.0, max(pond, 0.0) * 1.7 + 0.25, in_pond * (1.0 - sea));
		vec2 f1 = vec2(TIME * 0.022, TIME * 0.013), f2 = vec2(-TIME * 0.017, TIME * 0.021);
		float a0 = texture(noise, m * 0.085 + f1).r + 0.35 * texture(noise, m * 0.24 + f2).r;
		float ax = texture(noise, (m + vec2(0.45, 0)) * 0.085 + f1).r + 0.35 * texture(noise, (m + vec2(0.45, 0)) * 0.24 + f2).r;
		float ay = texture(noise, (m + vec2(0, 0.45)) * 0.085 + f1).r + 0.35 * texture(noise, (m + vec2(0, 0.45)) * 0.24 + f2).r;
		vec2 tilt = vec2(ax - a0, ay - a0) * 1.5;
		vec3 bed = soil(sand, m + tilt * 0.5) * (0.85 + 0.5 * texture(noise, m * 0.12).r) * mix(vec3(0.82), vec3(0.40, 0.36, 0.25), in_pond * (1.0 - sea));
		float ca = 1.0 - abs(texture(noise, m * 0.16 + f2 * 1.6).r - texture(noise, m * 0.17 - f1 * 1.5 + 0.4).r) * 4.0;
		bed *= 1.0 + 0.16 * pow(clamp(ca, 0.0, 1.0), 3.0) * exp(-depth * 1.3);                       // sunlight dancing on the bottom
		vec3 far = mix(vec3(0.045, 0.165, 0.215), vec3(0.075, 0.125, 0.095), in_pond * (1.0 - sea));
		vec3 through = exp(-depth * mix(vec3(2.6, 0.80, 0.72), vec3(1.9, 1.15, 1.7), in_pond * (1.0 - sea)));
		vec3 water = bed * through + far * (1.0 - through);
		// small ripples on the larger waves
		vec2 r1 = m * 0.62 + f1 * 7.0, r2 = m * 1.15 - f2 * 8.0;
		vec2 fine = vec2(texture(noise, r1).r - texture(noise, r1 + vec2(0.02, 0)).r + texture(noise, r2).r - texture(noise, r2 + vec2(0.02, 0)).r,
			texture(noise, r1).r - texture(noise, r1 + vec2(0, 0.02)).r + texture(noise, r2).r - texture(noise, r2 + vec2(0, 0.02)).r);
		vec3 n = normalize(vec3(-tilt * 0.8 + fine * 0.75, 1.0));
		float slope = n.y * 0.8 + n.x * 0.5;
		water *= 1.0 - 0.34 * slope;
		water = mix(water, vec3(0.50, 0.62, 0.70), clamp(0.11 - 0.30 * slope, 0.0, 0.24) * (1.0 - night * 0.7));
		water += vec3(1.0, 0.96, 0.86) * pow(clamp(dot(n, normalize(vec3(-0.40, -0.34, 0.85))), 0.0, 1.0), 70.0) * 0.20 * (1.0 - night);
		// foam: a dense line where the wave ends, thinning out into lace behind it
		float lace = texture(noise, m * 0.55 + f1 * 2.5).r * 0.5 + texture(noise, m * 1.5 - f2 * 3.0).r * 0.32 + texture(noise, m * 3.7 + f1 * 4.0).r * 0.18;
		float edge = deep + small * 0.007 + mid * 0.004;
		float beat = 0.030 + 0.012 * sin(TIME * 0.7 + big * 25.0);
		float thick = 0.72 * smoothstep(0.010, 0.001, edge) + 0.30 * smoothstep(0.010, 0.0, abs(edge - beat)) + 0.10 * smoothstep(0.060, 0.0, edge);
		float foam = smoothstep(0.0, 0.16, thick * 0.62 + lace - 0.70) * smoothstep(0.02, 0.25, thick);
		water = mix(water, vec3(0.88, 0.91, 0.91), clamp(foam, 0.0, 1.0) * 0.88 * sea);
		c = mix(c, water, wet);
		NORMAL = normalize(vec3(-tilt * 0.8, 1.0));
	} else NORMAL = normalize(vec3(small * 0.5, mid * 0.4, 1.0));
	COLOR = vec4(c * fs_light(world * 26.0, 0.0), 1.0);
}
