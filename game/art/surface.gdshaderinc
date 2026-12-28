// Dielectric surfaces shared by both generations of island. Each tile has an
// eight texel repeat gutter so a bilinear tap can cross any of its four edges.
uniform sampler2D strata : filter_linear_mipmap, repeat_disable;
uniform sampler2D strata_n : filter_linear_mipmap, repeat_disable;

struct Surface {
	vec3 base;
	float height;
	vec4 detail; // tangent normal XY, perceptual roughness, ambient occlusion
};

float tile_lod(vec2 metres) {
	vec2 pixel = fwidth(metres) * 512.0;
	return max(pixel.x, pixel.y);
}

Surface surface(int tile, vec2 metres, float span, float footprint) {
	vec2 cell = vec2(float(tile % 4), float(tile / 4));
	vec2 uv = (cell * 528.0 + 8.0 + fract(metres / span) * 512.0) / vec2(2112.0, 1056.0);
	// Explicit derivatives before fract avoid blurred lines at tile edges.
	float lod = clamp(log2(footprint / span), 0.0, 3.0);
	vec4 a = textureLod(strata, uv, lod);
	vec4 n = textureLod(strata_n, uv, lod);
	return Surface(a.rgb, a.a, vec4(n.rg * 2.0 - 1.0, n.ba));
}

// High fragments of the upper layer break through first.
float blend_height(float amount, float raised, float below) {
	return smoothstep(0.06, 0.94, amount + (raised - below) * 0.40 * (1.0 - abs(amount * 2.0 - 1.0)));
}

vec3 relief_normal(vec4 detail, vec2 grade) {
	return normalize(vec3(detail.xy + grade, sqrt(max(0.08, 1.0 - dot(detail.xy, detail.xy)))));
}

// The canvas renderer has no 3D light pass. Evaluate diffuse and GGX in
// linear light here and also supply the normal to local 2D lights.
vec3 daylight(vec3 colour, vec4 detail, vec3 n, float wetness, float daylight_strength, vec3 sun) {
	vec3 l = normalize(sun * vec3(1.0, -1.0, 1.0));
	vec3 h = normalize(l + vec3(0.0, 0.0, 1.0));
	float nv = max(n.z, 0.08);
	float nl = max(dot(n, l), 0.0);
	float nh = clamp(dot(n, h), 0.0, 1.0);
	// Even a saturated bed of leaves or gravel scatters light. A wider
	// highlight keeps the fine normals from sparkling as the camera moves.
	float rough = clamp(detail.z * (1.0 - 0.60 * wetness), 0.40, 1.0);
	float a = rough * rough;
	float d = nh * nh * (a * a - 1.0) + 1.0;
	float distribution = a * a / (3.141593 * d * d);
	float k = (rough + 1.0) * (rough + 1.0) * 0.125;
	float visibility = 0.25 / (mix(nv, 1.0, k) * mix(nl, 1.0, k));
	float fresnel = 0.04 + 0.96 * pow(1.0 - h.z, 5.0);
	float spec = distribution * visibility * fresnel * nl;
	vec3 sky_light = vec3(0.79, 0.93, 1.08) * (0.62 - 0.29 * daylight_strength);
	vec3 sun_light = vec3(1.05, 1.0, 0.91) * daylight_strength;
	vec3 albedo = colour * colour * (1.0 - 0.40 * wetness);
	vec3 reflected = albedo * (sky_light * detail.w + sun_light * nl * 0.95);
	reflected += sun_light * min(spec * (0.52 + wetness), 0.42) * detail.w;
	return sqrt(max(reflected, vec3(0.0)));
}
