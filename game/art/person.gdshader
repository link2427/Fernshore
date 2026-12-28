shader_type canvas_item;
// People. The mask says what is cloth (red), bare legs (green) and hair (blue); the blue of the normal picture is leather.
uniform sampler2D mask : filter_linear;
uniform sampler2D grain : repeat_enable, filter_linear;
uniform vec2 grid = vec2(56.0, 16.0);
uniform vec3 cloth = vec3(0.6);
uniform vec3 skin = vec3(1.0);
uniform vec3 hair = vec3(0.3, 0.2, 0.12);
uniform vec3 leather = vec3(1.0);
uniform vec4 legs = vec4(0.0);        // trousers: colour, and whether there are any
uniform float flash = 0.0;
uniform float wet = 0.0;
uniform float mud = 0.0;
uniform float burnt = 0.0;            // by the sun
uniform float pale = 0.0;             // lost blood
uniform float cold = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec3 m = texture(mask, UV).rgb;
	vec3 n = texture(NORMAL_TEXTURE, UV).rgb;
	vec2 at = fract(UV * grid);
	float bare = clamp(1.0 - m.r - m.g - m.b - n.b, 0.0, 1.0);
	float grey = dot(c.rgb, vec3(0.35, 0.45, 0.20));
	vec3 flesh = c.rgb * skin;
	flesh = mix(flesh, flesh * vec3(1.18, 0.72, 0.66), burnt);
	flesh = mix(flesh, vec3(grey) * vec3(1.18, 1.10, 1.02) * max(skin.r, 0.4), pale * 0.75);
	flesh = mix(flesh, flesh * vec3(0.86, 0.90, 1.12), cold);
	vec3 r = c.rgb * n.b * leather + flesh * bare + c.rgb * cloth * 1.75 * m.r + c.rgb * hair * 1.35 * m.b;
	r += mix(flesh, vec3(grey * 1.05) * legs.rgb * 1.75, legs.a) * m.g;
	float g = texture(grain, at * 1.7 + floor(UV.yy * grid.y) * 0.13).r;
	r = mix(r, vec3(0.20, 0.135, 0.08) * (0.55 + grey), smoothstep(1.05 - mud * 0.75, 1.25 - mud * 0.75, g * 0.75 + smoothstep(0.30, 0.72, at.y) * 0.75) * step(0.01, mud));
	r *= 1.0 - wet * 0.30;
	vec2 slope = n.rg * 2.0 - 1.0;
	r += wet * 0.30 * pow(clamp(slope.y * 0.7 - slope.x * 0.45 + 0.25, 0.0, 1.0), 5.0);
	r = mix(r, vec3(0.75, 0.10, 0.06), flash * 0.5);
	COLOR = vec4(r, c.a) * COLOR.a;
	COLOR.rgb = r;
}
