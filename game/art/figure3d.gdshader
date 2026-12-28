shader_type spatial;
render_mode unshaded, cull_disabled;
// People and animals in the game, their clothes and tools: bends the model to the pose, then lights it. The colours are painted
// on the model by bake/model.gd, with the gloss in the alpha. UV.x is the material (50 more on hair, fur and feathers),
// UV.y says how open to the sky a point is.
uniform vec4 bones[60];
uniform int mode = 0;                // 0 an animal, 1 a person, 2 something worn or held
uniform vec3 cloth = vec3(0.6);      // the tunic, or what a thing is made of
uniform bool painted = false;        // has pictures of its skin, made in Blender: colour with the shade of folds in alpha, and relief
uniform sampler2D skin : filter_linear_mipmap_anisotropic;
uniform sampler2D relief : filter_linear_mipmap_anisotropic;
uniform vec3 flesh = vec3(1.0);
uniform vec3 hair = vec3(0.23, 0.14, 0.09);
uniform vec3 leather = vec3(1.0);
uniform vec4 legs = vec4(0.0);       // trousers: colour, and whether there are any
uniform bool no_hair = false;        // under a hat or another way to wear it
uniform bool no_pelt = false;        // under a coat
uniform float puff = 0.0;            // clothes for a bigger body
uniform float wet = 0.0;
uniform float mud = 0.0;
uniform float burnt = 0.0;           // by the sun
uniform float pale = 0.0;            // lost blood
uniform float cold = 0.0;
uniform vec4 hearth = vec4(0.0);   // direction to the strongest local flame and its influence
varying float sort;
varying vec3 row0;
varying vec3 row1;
varying vec3 row2;
varying vec3 colour;
varying float gl;
varying vec3 turned;
varying float high;
varying vec3 still;

global uniform vec3 fs_sun;
global uniform vec3 fs_gold;
const vec3 LOOKS = vec3(0.0, -0.7643, -0.6448);      // the way the camera looks
const vec3 G = vec3(2.2);

float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x) {
	vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}

void vertex() {
	float m = mod(UV.x, 50.0);
	still = VERTEX;
	vec4 a = vec4(0), b = vec4(0), c = vec4(0);
	for (int i = 0; i < 4; i++) { int k = int(CUSTOM0[i] + 0.5) * 3; a += bones[k] * CUSTOM1[i]; b += bones[k + 1] * CUSTOM1[i]; c += bones[k + 2] * CUSTOM1[i]; }
	colour = pow(COLOR.rgb, G); gl = COLOR.a;
	if (mode > 0 && abs(m - 2.0) < 0.5) colour *= pow(mix(vec3(dot(cloth, vec3(0.35, 0.5, 0.15))), cloth, mode == 1 ? 0.62 : 0.85) * (mode == 1 ? 1.62 : 1.75), G);
	vec4 p = vec4(VERTEX + NORMAL * puff, 1.0);
	VERTEX = vec3(dot(a, p), dot(b, p), dot(c, p));
	vec3 n = vec3(dot(a.xyz, NORMAL), dot(b.xyz, NORMAL), dot(c.xyz, NORMAL));
	turned = mat3(MODEL_MATRIX) * n;
	sort = UV.x;
	mat3 all = mat3(MODEL_MATRIX) * transpose(mat3(a.xyz, b.xyz, c.xyz));
	row0 = all[0]; row1 = all[1]; row2 = all[2];
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	if (mode == 1 && (no_hair && abs(m - 3.0) < 0.5 || no_pelt && m > 6.5)) VERTEX = vec3(0.0, -90.0, 0.0);
}

void fragment() {
	vec3 n = normalize(turned), S = fs_sun.xzy;
	vec3 c = colour;
	float open = UV.y, shine = gl;
	if (painted && sort < 49.5) {
		vec4 t = texture(skin, UV2);
		c *= pow(t.rgb, G);
		vec3 r = texture(relief, UV2).rgb * 2.0 - 1.0;
		n = normalize(row0 * r.x + row1 * r.y + row2 * r.z);
		open = mix(UV.y, 1.0, 0.45) * t.a;
	}
	if (mode == 1) {
		if (high < -0.05) discard;      // under water
		float m = mod(sort, 50.0), grey = dot(c, vec3(0.35, 0.45, 0.20));
		if (m < 1.5) {
			float leg = smoothstep(0.90, 0.86, still.y) * step(abs(still.x), 0.32);
			c *= pow(flesh, G);
			c = mix(c, c * vec3(1.44, 0.49, 0.40), burnt);
			c = mix(c, vec3(grey) * vec3(1.44, 1.23, 1.04) * max(flesh.r * flesh.r, 0.16), pale * 0.75);
			c = mix(c, c * vec3(0.72, 0.79, 1.28), cold);
			c = mix(c, vec3(grey * 1.1) * pow(legs.rgb * 1.75, G), leg * legs.a);
			shine *= 1.0 - leg * legs.a;
		} else if (m > 2.5 && m < 3.5) c = pow(mix(vec3(dot(hair, vec3(0.35, 0.5, 0.15))), hair, 0.80), G) * (0.22 + grey * 8.5);
		else if (m > 3.5 && m < 5.5) c *= pow(leather, G);
	}
	if (mud > 0.0) c = mix(c, vec3(0.045, 0.024, 0.010) * (0.7 + 6.0 * dot(c, vec3(0.33))), 0.92 * smoothstep(1.05 - mud * 0.75, 1.25 - mud * 0.75, noise(still * 13.0) * 0.75 + smoothstep(1.7, 0.2, still.y) * 0.75));
	c *= 1.0 - wet * 0.42;
	shine += wet * 0.55;
	float ao = open * mix(0.55, 1.0, smoothstep(-0.02, 0.35, high));
	float dif = clamp(dot(n, S), 0.0, 1.0), sh = mix(0.25, 1.0, smoothstep(0.20, 0.62, open));
	float sun = fs_gold.y * (1.0 - fs_gold.z * 0.84);
	vec3 beam = mix(vec3(2.24, 2.02, 1.73), vec3(2.80, 1.85, 1.08), fs_gold.x);
	vec3 sky = mix(vec3(1.18, 1.28, 1.44), vec3(0.42, 0.57, 0.76), sun);
	vec3 ground = vec3(0.36, 0.39, 0.20) * ao * clamp(-n.y * 0.6 + 0.4, 0.0, 1.0);
	vec3 lit = beam * dif * sh * sun + sky * ao * (0.67 + 0.33 * n.y) + ground;
	// The 2D light supplies attenuation and colour. Wrap its direction around
	// the actual relief of the face, garments and scales inside this viewport.
	float side = dot(n, hearth.xyz);
	lit *= mix(vec3(1.0), vec3(0.42, 0.48, 0.61) + (vec3(1.89, 1.59, 1.26) * smoothstep(-0.4, 0.95, side)), hearth.w);
	// Rim catches low sunlight on the silhouette of feathers and scales.
	float edge = pow(1.0 - clamp(dot(n, -LOOKS), 0.0, 1.0), 3.0);
	lit += beam * edge * sh * (0.09 + 0.40 * fs_gold.x) * sun * smoothstep(-0.35, 0.68, dot(n, S));
	vec3 H = normalize(S - LOOKS);
	c = c * lit + shine * (pow(clamp(dot(n, H), 0.0, 1.0), 26.0) * dif * sh * 0.9 * sun + 0.06 * ao * edge);
	c = c * (1.0 + c * 0.12) / (1.0 + c * 0.62);
	ALBEDO = pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));      // the picture is used as it is, so this makes it ready for the screen
}
