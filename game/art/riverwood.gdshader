shader_type canvas_item;
#include "res://art/daylight.gdshaderinc"

// Shade the rope and timber with the canopy. The fine grain is fixed to
// the site rather than the screen and darkens the feet at the waterline.
varying vec2 p;
varying vec2 local;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 0., 1.)).xy;
	local = VERTEX;
}

void fragment() {
	float grain = texture(noise, p * vec2(0.031, 0.17)).r - 0.5;
	float fleck = texture(noise, p * vec2(0.25, 0.15)).r - 0.5;
	float damp = smoothstep(-4.0, 3.0, local.y + fleck * 2.0);
	vec3 timber = COLOR.rgb * (0.88 + grain * 0.60 + fleck * 0.31);
	timber *= mix(vec3(1.0), vec3(0.63, 0.74, 0.81), damp);
	COLOR.rgb = timber * fs_light(p, 0.0);
}
