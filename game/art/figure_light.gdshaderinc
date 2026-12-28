// The three body, skin and equipment shaders all use the same in-world light.
// Menus and the field guide keep their own fixed studio lights.
global uniform vec3 fs_sun;
global uniform vec3 fs_gold;
uniform bool in_world = false;
uniform vec4 hearth = vec4(0.0);   // direction to the strongest local flame and its influence

vec3 fs_figure(vec3 c, vec3 n, vec3 eye_dir, float ao, float sh, float shine, float exponent) {
	vec3 S = fs_sun.xzy;
	float dif = clamp(dot(n, S), 0.0, 1.0);
	float sun = fs_gold.y * (1.0 - fs_gold.z * 0.84);
	vec3 beam = mix(vec3(2.24, 2.02, 1.73), vec3(2.80, 1.85, 1.08), fs_gold.x);
	vec3 sky = mix(vec3(1.18, 1.28, 1.44), vec3(0.42, 0.57, 0.76), sun);
	vec3 ground = vec3(0.36, 0.39, 0.20) * ao * clamp(-n.y * 0.6 + 0.4, 0.0, 1.0);
	vec3 lit = beam * dif * sh * sun + sky * ao * (0.67 + 0.33 * n.y) + ground;
	// The 2D light supplies attenuation and colour. Wrap its direction around
	// the actual relief of the face, garments and scales inside this viewport.
	float side = dot(n, hearth.xyz);
	lit *= mix(vec3(1.0), vec3(0.42, 0.48, 0.61) + (vec3(1.89, 1.59, 1.26) * smoothstep(-0.4, 0.95, side)), hearth.w);
	float edge = pow(1.0 - clamp(dot(n, eye_dir), 0.0, 1.0), 3.0);
	lit += beam * edge * sh * (0.09 + 0.40 * fs_gold.x) * sun * smoothstep(-0.35, 0.68, dot(n, S));
	vec3 H = normalize(S + eye_dir);
	return c * lit + shine * (pow(clamp(dot(n, H), 0.0, 1.0), exponent) * dif * sh * 0.9 * sun + 0.06 * ao * edge);
}
