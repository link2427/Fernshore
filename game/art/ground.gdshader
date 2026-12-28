shader_type canvas_item;
// The whole ground in one picture. TEXTURE holds, for every spot: height, how wooded it is, and how far into a pond, and the climate.
uniform sampler2D grass : repeat_enable, filter_linear_mipmap;
uniform sampler2D litter : repeat_enable, filter_linear_mipmap;
uniform sampler2D sand : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform float night = 0.0;
uniform float chill = 0.0;          // what the season adds to the climate
varying vec2 world;

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy / 26.0; }

vec3 soil(sampler2D t, vec2 m) {          // two sizes and angles together, so the repeat does not show
	vec2 r = vec2(m.x * 0.80 - m.y * 0.60, m.x * 0.60 + m.y * 0.80);
	float k = smoothstep(0.42, 0.58, texture(noise, m * 0.021).r);
	return mix(texture(t, m / 9.3).rgb, texture(t, r / 10.9 + 0.37).rgb, k);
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
	g = mix(g, g * vec3(1.22, 1.06, 0.74), smoothstep(-0.02, 0.25, big + mid * 0.5));           // dry patches
	g = mix(g, mix(vec3(dot(g, vec3(0.4, 0.5, 0.1))), g, 0.62) * vec3(1.62, 1.36, 0.98), smoothstep(-0.12, -0.42, d.a + mid * 0.12));           // the dry south
	vec3 w = soil(litter, m) * (1.08 + mid * 0.5);
	w = mix(w, g * 0.74, smoothstep(0.0, 0.20, mid + small * 0.6 + 0.02));                         // moss and grass between the leaves
	vec3 c = mix(g, w, smoothstep(0.03, 0.17, d.g + mid * 0.20 + small * 0.08));
	vec3 s = soil(sand, m) * (1.0 + mid * 0.16) * (0.965 + 0.05 * sin(m.y * 5.0 + mid * 16.0 + m.x * 1.2));
	float cliff = smoothstep(0.62, 0.70, d.r + mid * 0.10 + small * 0.05);
	float crack = abs(texture(noise, m * 0.13 + 0.2).r - 0.5), grain = texture(noise, m * 1.3).r - 0.5;
	vec3 stone = vec3(0.41, 0.395, 0.37) * (0.92 + mid * 0.35 + grain * 0.55) * mix(0.50, 1.0, smoothstep(0.0, 0.022, crack));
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
		vec3 bed = soil(sand, m + tilt * 0.35) * mix(vec3(0.82), vec3(0.40, 0.36, 0.25), in_pond * (1.0 - sea));
		float ca = 1.0 - abs(texture(noise, m * 0.16 + f2 * 1.6).r - texture(noise, m * 0.17 - f1 * 1.5 + 0.4).r) * 5.0;
		bed *= 1.0 + 0.45 * pow(clamp(ca, 0.0, 1.0), 6.0) * exp(-depth * 1.3);                       // sunlight dancing on the bottom
		vec3 far = mix(vec3(0.045, 0.165, 0.215), vec3(0.075, 0.125, 0.095), in_pond * (1.0 - sea));
		vec3 through = exp(-depth * mix(vec3(2.6, 0.80, 0.72), vec3(1.9, 1.15, 1.7), in_pond * (1.0 - sea)));
		vec3 water = bed * through + far * (1.0 - through);
		vec3 n = normalize(vec3(-tilt, 1.0));
		float sky = smoothstep(-0.5, 1.6, tilt.y * 0.8 + tilt.x * 0.4);
		water = mix(water, vec3(0.56, 0.68, 0.76), sky * 0.26 * (1.0 - night * 0.7));
		water += vec3(1.0, 0.95, 0.82) * pow(clamp(dot(n, normalize(vec3(-0.38, -0.30, 0.87))), 0.0, 1.0), 90.0) * 0.10 * (1.0 - night);
		float edge = deep + small * 0.011 + mid * 0.006;
		float foam = smoothstep(0.012, 0.004, abs(edge - 0.010)) * 0.85;
		foam += smoothstep(0.008, 0.0, abs(edge - 0.038 - 0.010 * sin(TIME * 0.8 + big * 25.0))) * 0.55;
		foam *= smoothstep(0.36, 0.58, texture(noise, m * 0.45 + f1 * 3.0).r + 0.12);
		water = mix(water, vec3(0.93, 0.95, 0.94), clamp(foam, 0.0, 1.0) * sea);
		c = mix(c, water, wet);
		NORMAL = normalize(vec3(-tilt * 0.8, 1.0));
	} else NORMAL = normalize(vec3(small * 0.5, mid * 0.4, 1.0));
	COLOR = vec4(c, 1.0);
}
