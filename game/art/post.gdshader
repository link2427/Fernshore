shader_type canvas_item;
render_mode unshaded;
// Over the whole world, under the signs: how the player feels, and the light of the hour.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D grain : repeat_enable, filter_linear;
uniform vec3 lift = vec3(0.0);
uniform vec3 gain = vec3(1.0);
uniform float saturation = 1.05;
uniform float vignette = 0.16;
uniform float low = 0.0;              // near death
uniform float pain = 0.0;             // just hit
uniform float blur = 0.0;             // concussion
uniform float fear = 0.0;
uniform float cold = 0.0;
uniform float heat = 0.0;
uniform float deep = 0.0;             // under the ground
uniform float gone = 0.0;             // dead
uniform float beat = 0.0;             // the heart, 0 to 1
uniform float aspect = 1.78;
uniform vec2 middle;                  // of the view, in the world
uniform vec2 across;                  // size of the view in the world
uniform float clouds = 0.0;           // shadows of single clouds that drift over the land

global uniform vec3 fs_gold;
uniform vec3 palette = vec3(0.0);    // spring, autumn, snow

float luma(vec3 c) { return dot(c, vec3(0.25, 0.63, 0.12)); }

// Follow the local contour with two short strokes. Keep silhouettes intact.
vec3 wash(vec3 col, vec2 uv, vec2 px, vec2 w) {
	vec3 left = textureLod(screen, uv - vec2(px.x, 0.0), 0.0).rgb;
	vec3 right = textureLod(screen, uv + vec2(px.x, 0.0), 0.0).rgb;
	vec3 up = textureLod(screen, uv - vec2(0.0, px.y), 0.0).rgb;
	vec3 down = textureLod(screen, uv + vec2(0.0, px.y), 0.0).rgb;
	vec2 edge = vec2(luma(up - down), luma(right - left));
	float power = dot(edge, edge);
	vec2 brush = edge * inversesqrt(power + 0.003);
	float tooth = texture(grain, vec2(w.x + w.y * 0.65, w.y - w.x * 0.65) * vec2(0.010, 0.037)).r - 0.5;
	vec2 offset = px * (brush * (1.54 + tooth) + vec2(0.31, -0.23));
	vec3 a = textureLod(screen, uv + offset, 0.0).rgb;
	vec3 b = textureLod(screen, uv - offset, 0.0).rgb;
	float wa = 0.22 / (1.0 + 42.0 * dot(col-a, col-a));
	float wb = 0.22 / (1.0 + 42.0 * dot(col-b, col-b));
	vec3 stroke = col + (a-col) * wa + (b-col) * wb;
	vec3 detail = col - (left + right + up + down) * 0.25;
	return max(vec3(0.0), stroke + detail * (0.10 + 0.12 * smoothstep(0.02, 0.28, power)) + 0.018 * tooth * col);
}

vec3 sunlight(vec3 c, vec2 uv) {
	float day = fs_gold.y * (1.0 - deep);
	float gold = fs_gold.x * (1.0 - deep);
	float light = luma(c);
	float soft = 1.0 - smoothstep(0.10, 0.58, light);
	// Cool, shaded greens and warm leaf tips.
	float leaf = smoothstep(0.005, 0.060, min(c.g - c.r * 0.96, c.g - c.b));
	float fresh = leaf * day * (1.0 - 0.76 * palette.y);
	c += vec3(-0.043, 0.024, 0.050) * fresh * (0.55 + soft);
	c += vec3(0.035, 0.038, 0.002) * palette.x * fresh * (1.0 - soft);
	c += vec3(0.05, 0.007, -0.017) * palette.y * day * max(0.0, c.r - c.b);
	c = mix(c, c * vec3(0.84, 1.00, 1.15) + vec3(0.007, 0.029, 0.056), soft * day);
	c += vec3(0.022, 0.030, 0.034) * soft * day * (1.0 - 0.65 * fs_gold.z);
	c += vec3(0.054, 0.025, -0.014) * gold * smoothstep(0.24, 0.79, light);
	c += vec3(-0.03, 0.002, 0.032) * palette.z * day * (1.0 - soft);
	// Two scales of light bleed from white water, sunlit sand and fires.
	vec3 halo = mix(textureLod(screen, uv, 2.4).rgb, textureLod(screen, uv, 4.1).rgb, 0.45);
	float bright = smoothstep(0.49, 0.85, max(luma(halo), halo.r * 0.9));
	c += halo * bright * (1.0 - c) * (0.17 + gold * 0.17) * (1.0 - 0.7 * palette.z);
	return c;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r = length(c * vec2(aspect / 1.45, 1.0)) * 1.25;
	if (heat > 0.0) uv += (texture(grain, vec2(uv.x * 2.5, uv.y * 3.5 + TIME * 0.22)).rg - 0.5) * vec2(0.0025, 0.0045) * heat * smoothstep(0.75, 0.2, uv.y);
	uv += blur * 0.006 * vec2(sin(TIME * 1.7), cos(TIME * 1.3));
	uv = 0.5 + (uv - 0.5) * (1.0 - fear * 0.018 * beat);
	vec3 col = textureLod(screen, uv, blur * 1.1 * smoothstep(0.0, 0.7, r) + blur * 0.3).rgb;
	if (blur > 0.02) {
		vec2 o = vec2(0.006 + 0.003 * sin(TIME * 0.9), 0.003) * blur;
		col = (col * 0.5 + textureLod(screen, uv + o, blur).rgb * 0.27 + textureLod(screen, uv - o, blur).rgb * 0.23);
	}
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 w = middle + (SCREEN_UV - 0.5) * across;
	if (blur < 0.02) col = wash(col, uv, px, w);
	float cloud = texture(grain, w * 0.00015 + TIME * vec2(0.0012, 0.0004)).r * 0.72 + texture(grain, w * 0.00055 + TIME * vec2(0.0022, 0.0005)).r * 0.28;
	col *= mix(vec3(1.0), vec3(0.76, 0.83, 0.94), smoothstep(0.46, 0.68, cloud) * clouds);
	col = sunlight(col, uv);
	float grey = dot(col, vec3(0.30, 0.55, 0.15));
	col = mix(vec3(grey), col, saturation * (1.0 - low * 0.55) * (1.0 - gone * 0.85) * (1.0 - fear * 0.35));
	col = col * gain + lift * (1.0 - col);
	col = mix(col, col * col * (3.0 - 2.0 * col), 0.22);
	float edge = smoothstep(0.35, 1.15, r);
	col *= 1.0 - edge * (vignette + fear * 0.55 + deep * 0.45 + gone * 0.4);
	col = mix(col, vec3(0.42, 0.02, 0.02), clamp(smoothstep(0.45, 1.15, r) * (low * (0.50 + 0.28 * beat) + pain * 0.55), 0.0, 0.85));
	if (cold > 0.01) {
		float f = texture(grain, SCREEN_UV * vec2(3.0, 2.0)).r * 0.6 + texture(grain, SCREEN_UV * vec2(9.0, 6.0)).r * 0.4;
		float ice = smoothstep(1.22 - cold * 0.36, 1.45 - cold * 0.32, r + f * 0.55);
		col = mix(col, vec3(0.80, 0.90, 1.0) * (0.35 + grey * 0.8), ice * 0.75);
		col *= mix(vec3(1.0), vec3(0.92, 0.97, 1.08), cold);
	}
	COLOR = vec4(col, 1.0);
}
