// Both meshes use the same resting string at z = -.155. Pull its centre to
// the fingers, flex the limbs and close the tips as the bow bends.
uniform float bow_pull = 0.0;
vec3 draw_bow(vec3 p) {
	if (bow_pull <= 0.0) return p;
	float span = min(1.0, abs(p.y) / 0.50);
	float on_string = smoothstep(0.136, 0.149, -p.z);
	p.z -= mix(0.13 * span * span, 0.34 - 0.21 * span, on_string) * bow_pull;
	p.y *= 1.0 - 0.10 * bow_pull * bow_pull;
	return p;
}
