shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform sampler2D grain : repeat_enable, filter_linear;
uniform float tick;
void fragment() {
	vec2 p = vec2((UV.x - .5)*2., 1.-UV.y);
	float t = tick * 1.26 + MODEL_MATRIX[3].x;
	vec2 drift = vec2(p.x*.38, p.y*.45-t*.7);
	float wisp = texture(grain,drift*.32).r;
	float edge = texture(grain,drift*.9+vec2(-.3,-.23*t)).g;
	p.x += (wisp-.5)*p.y*.86;
	float heat = (1.0-abs(p.x)*1.6) * (1.0-p.y) - .26 + (wisp+.4*edge-.67)*.57;
	float veil = smoothstep(-.085,.03,heat)*smoothstep(.0,.065,p.y);
	float sparks = pow(max(0.,texture(grain,drift*1.23).r), 15.) * smoothstep(1.,.25,p.y);
	vec3 red = mix(vec3(1.,.18,.018),vec3(1.,.82,.27),smoothstep(.0,.47, heat));
	ALBEDO = red * 1.9;
	ALPHA = clamp(veil + sparks + max(0.,1.-length((p-vec2(0.,.28))*1.5))*.20,0.,1.);
}
