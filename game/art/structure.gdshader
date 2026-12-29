shader_type spatial;

// Palette colours arrive in the same space as the vertex pigments. Keep
// ironwork, lashings, and provision colours recognisable across finishes.
uniform bool painted = false;
uniform vec3 timber;
uniform vec3 trim;
uniform vec3 straw;
uniform vec3 clay;
uniform vec3 fabric;

// Grain follows the long axis of every adzed face, even on angled rafters.
// A family tag packed into vertex alpha saves material and surface switches.
float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.1030,.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y) - .5;
}
void fragment() {
	float family = round(COLOR.a * 10.0);
	float fleck = noise2(UV * 62.0);
	float stain = noise2(UV * 5.0);
	float lum = 1.0 + .09 * fleck + .10 * stain;
	vec3 dye = COLOR.rgb;
	if (painted) {
		float value = dot(dye, vec3(.4,.45,.15));
		if (family == 1.0) {
			float edge = smoothstep(.29,.43,value);
			vec3 wash = mix(trim, timber, edge) * (.71 + .65*value);
			dye = mix(wash, dye, .08 + .21*smoothstep(.21,.47,stain + .25*fleck));
		} else if (family == 2.0) {
			if (dye.r > dye.g * 1.37) {
				dye = mix(dye, clay*(.62+value), .93);
			} else {
				dye = mix(dye, timber*value, .27);
			}
		} else if (family == 5.0 && value < .67) {
			dye = mix(dye, fabric*(.63+value), .77);
		} else if (family == 7.0) {
			dye = mix(dye, straw*(.34+value), .93);
		}
	}
	ROUGHNESS = .91;
	if (family == 1.0 || family == 8.0) {
		vec2 grain = UV * vec2(2.8, 53.);
		grain.y += 2.6 * noise2(UV * vec2(2.,7.));
		float cut = noise2(grain);
		lum += .22 * cut + .12 * noise2(grain * vec2(.59,.27));
		lum -= .16 * smoothstep(.32, .46, cut);
	} else if (family == 2.0) {
		lum += .14 * noise2(UV * 16.) + .07 * fleck;
		dye = mix(dye, vec3(.42,.47,.23), .42 * smoothstep(.24,.49,stain + .3*fleck));
	} else if (family == 3.0 || family == 7.0) {
		lum += .12 * noise2(UV * vec2(4.,95.));
	} else if (family == 4.0) {
		METALLIC = .44;
		ROUGHNESS = .43 + .26 * stain;
	} else if (family == 0.0) {
		// Clay with chopped straw in it, and cracks
		lum += .16 * noise2(UV * 9.) - .30 * smoothstep(.40, .47, noise2(UV * vec2(15., 11.) + 7.));
		lum += .22 * smoothstep(.40, .46, noise2(UV * vec2(28., 150.)));
	} else if (family == 5.0) {
		lum += .16 * noise2(UV * 9.) + .16 * noise2(UV * vec2(170., 46.));      // hair on the skin
	} else if (family == 6.0) {
		ROUGHNESS = .18;
		lum += .16 * noise2(UV * vec2(3.,42.));
	}
	vec3 surface = dye * lum;
	ALBEDO = OUTPUT_IS_SRGB ? surface : pow(surface, vec3(2.2));
}
