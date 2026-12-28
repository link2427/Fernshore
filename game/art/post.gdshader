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
	vec3 round = (texture(screen, uv + vec2(px.x, 0)).rgb + texture(screen, uv - vec2(px.x, 0)).rgb + texture(screen, uv + vec2(0, px.y)).rgb + texture(screen, uv - vec2(0, px.y)).rgb) * 0.25;
	col = max(col + (col - round) * 0.30 * (1.0 - blur), 0.0);
	vec2 w = middle + (SCREEN_UV - 0.5) * across;
	float cloud = texture(grain, w * 0.00015 + TIME * vec2(0.0012, 0.0004)).r * 0.72 + texture(grain, w * 0.00055 + TIME * vec2(0.0022, 0.0005)).r * 0.28;
	col *= mix(vec3(1.0), vec3(0.66, 0.70, 0.78), smoothstep(0.50, 0.66, cloud) * clouds);
	float grey = dot(col, vec3(0.30, 0.55, 0.15));
	col = mix(vec3(grey), col, saturation * (1.0 - low * 0.55) * (1.0 - gone * 0.85) * (1.0 - fear * 0.35));
	col = col * gain + lift * (1.0 - col);
	col = mix(col, col * col * (3.0 - 2.0 * col), 0.28);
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
