shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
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
uniform bool outside = false;
uniform float impact = 0.0;
uniform float damage[7]; // Fresh blood under the clothing and dressing meshes
varying float sort;
varying vec3 row0;
varying vec3 row1;
varying vec3 row2;
varying vec3 colour;
varying float gl;
varying vec3 turned;
varying float high;
varying vec3 still;

const vec3 SUN = vec3(-0.50, 0.98, 0.34);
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
	high = outside ? VERTEX.y : (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	if (mode == 1 && (no_hair && abs(m - 3.0) < 0.5 || no_pelt && m > 6.5)) VERTEX = vec3(0.0, -90.0, 0.0);
}

void fragment() {
	vec3 n = normalize(turned), S = normalize(SUN);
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
		if (!outside && high < -0.05) discard;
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
	if (outside && mode == 1) {
		// Bind the marks in rest space so they follow the animated skin.
		float h = still.y;
		bool arm = abs(still.x) > 0.23 && h > 0.84;
		int part = arm ? (still.x > 0.0 ? 3 : 4) : h > 1.51 ? 0 : h > 1.17 ? 1 : h > 0.84 ? 2 : (still.x > 0.0 ? 5 : 6);
		float mid = arm ? 1.18 : part == 0 ? 1.64 : part == 1 ? 1.36 : part == 2 ? 1.02 : 0.53;
		float stain = smoothstep(.22, .04, abs(h-mid)+.155*noise(still*18.0));
		c = mix(c, vec3(.21,.009,.007), stain * min(.93, damage[part]*2.5));
	}
	float ao = open * mix(0.55, 1.0, smoothstep(-0.02, 0.35, high));
	if (outside) {
		NORMAL = normalize(mat3(VIEW_MATRIX) * n);
		ALBEDO = pow(max(c, vec3(0.0)), vec3(1.0 / 2.2)) * (0.58 + 0.50 * ao);
		ROUGHNESS = clamp(0.88 - 0.56 * shine, 0.24, 1.0);
		SPECULAR = 0.24 + 0.28 * shine;
		EMISSION = vec3(0.83,0.38,0.22) * impact * impact;
	} else {
	float dif = clamp(dot(n, S), 0.0, 1.0), sh = mix(0.25, 1.0, smoothstep(0.20, 0.62, open));
	vec3 lit = vec3(2.25, 1.98, 1.60) * dif * sh + vec3(0.40, 0.48, 0.62) * ao * (0.55 + 0.45 * n.y) + vec3(0.28, 0.30, 0.16) * ao * clamp(-n.y * 0.6 + 0.4, 0.0, 1.0);
	vec3 H = normalize(S - LOOKS);
	c = c * lit + shine * (pow(clamp(dot(n, H), 0.0, 1.0), 26.0) * dif * sh * 0.9 + 0.06 * ao * pow(1.0 - clamp(dot(n, -LOOKS), 0.0, 1.0), 3.0));
	c = c * (1.0 + c * 0.12) / (1.0 + c * 0.62);
	ALBEDO = vec3(0.0);
	SPECULAR = 0.0;
	EMISSION = pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));
	}
}
