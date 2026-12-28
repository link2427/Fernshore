shader_type canvas_item;
// A map drawn with charcoal on bark. TEXTURE is a tile of facts: height, relief, biome number, how well known.
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec2 origin;          // where the tile starts, in tile pixels, so that strokes run on from tile to tile
varying vec2 px;

void vertex() { px = VERTEX; }

float own(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float stroke(vec2 p, vec2 a, vec2 b, float w) {
	vec2 ab = b - a, ap = p - a;
	return smoothstep(w, w * 0.35, length(ap - ab * clamp(dot(ap, ab) / dot(ab, ab), 0.0, 1.0)));
}

void fragment() {
	vec2 one = TEXTURE_PIXEL_SIZE;
	vec2 shake = (vec2(texture(noise, px / 90.0).r, texture(noise, px / 90.0 + 0.5).r) - 0.5) * 2.6;
	vec2 uv = UV + shake * one * 0.6;
	vec4 d = texture(TEXTURE, uv);
	float fiber = texture(noise, vec2(px.x / 700.0, px.y / 38.0)).r, knot = texture(noise, px / 260.0).r, fine = texture(noise, vec2(px.x / 130.0, px.y / 9.0)).r;
	vec3 bark = mix(vec3(0.70, 0.56, 0.39), vec3(0.80, 0.67, 0.49), smoothstep(0.3, 0.7, fiber * 0.4 + knot * 0.6)) * (0.94 + fine * 0.12);
	bark *= 1.0 - 0.22 * smoothstep(0.60, 0.63, texture(noise, vec2(px.x / 420.0, px.y / 30.0) + 0.3).r);
	float coal = 0.0;
	float sea = step(d.r, 0.5);
	float n1 = texture(TEXTURE, uv + vec2(1.0, 0.0) * one).r, n2 = texture(TEXTURE, uv + vec2(-1.0, 0.0) * one).r, n3 = texture(TEXTURE, uv + vec2(0.0, 1.0) * one).r, n4 = texture(TEXTURE, uv + vec2(0.0, -1.0) * one).r;
	float edge = max(max(abs(step(n1, 0.5) - sea), abs(step(n2, 0.5) - sea)), max(abs(step(n3, 0.5) - sea), abs(step(n4, 0.5) - sea)));
	float inner = min(min(texture(TEXTURE, uv + vec2(2.0, 0.0) * one).a, texture(TEXTURE, uv - vec2(2.0, 0.0) * one).a), min(texture(TEXTURE, uv + vec2(0.0, 2.0) * one).a, texture(TEXTURE, uv - vec2(0.0, 2.0) * one).a));
	coal = max(coal, edge * step(0.9, inner));
	float lev = floor(d.g * 10.0);
	float up = max(abs(floor(texture(TEXTURE, uv + vec2(1.0, 0.0) * one).g * 10.0) - lev), abs(floor(texture(TEXTURE, uv + vec2(0.0, 1.0) * one).g * 10.0) - lev));
	coal = max(coal, min(up, 1.0) * 0.55 * (1.0 - sea) * step(0.9, inner));
	vec2 q = px + vec2(0.0, own(vec2(floor(px.x / 13.0), 1.0)) * 13.0);
	vec2 cell = floor(q / 13.0), f = fract(q / 13.0) * 13.0;
	int b = int(texture(TEXTURE, UV + (vec2(6.5) - f) * one * 0.72).b * 255.0 + 0.5);
	float r = own(cell);
	vec2 at = vec2(6.5, 7.0) + (vec2(r, own(cell + 5.0)) - 0.5) * 5.0;
	if (sea > 0.5) {
		float near = smoothstep(0.40, 0.49, d.r);
		coal = max(coal, smoothstep(0.75, 0.98, sin(px.y * 0.72 + sin(px.x * 0.12 + px.y * 0.02) * 1.4)) * near * 0.55 * step(0.42, texture(noise, px / 60.0).r));
		bark = mix(bark, bark * vec3(0.82, 0.86, 0.86), 0.7);
	} else if (b == 2 || b == 3 || b == 8 || b == 12) {      // trees
		float big = b == 3 ? 1.35 : 1.0;
		if (r > 0.18) coal = max(coal, max(max(stroke(f, at + vec2(0.0, -4.0) * big, at + vec2(-2.6, 2.0) * big, 0.9), stroke(f, at + vec2(0.0, -4.0) * big, at + vec2(2.6, 2.0) * big, 0.9)), stroke(f, at + vec2(0.0, 1.0), at + vec2(0.0, 4.0), 0.8)) * 0.85);
	} else if (b == 4 || b == 6) coal = max(coal, step(0.55, r) * smoothstep(1.4, 0.7, length(f - at)) * 0.7);
	else if (b == 5) coal = max(coal, step(0.45, r) * max(stroke(f, at + vec2(-4.0, 2.5), at + vec2(0.0, -3.5), 0.9), stroke(f, at + vec2(0.0, -3.5), at + vec2(3.5, 2.5), 0.9)) * 0.9);
	else if (b == 7 || b == 11) coal = max(coal, step(0.35, r) * max(stroke(f, at + vec2(-3.0, 0.0), at + vec2(3.0, 0.0), 0.8), stroke(f, at + vec2(0.0, 0.0), at + vec2(0.0, -3.0), 0.8)) * 0.8);
	else if (b == 9 || b == 10) coal = max(coal, step(0.5, r) * stroke(f, at + vec2(-3.0, 1.0), at + vec2(3.0, -1.0), 0.8) * 0.6);
	else if (b == 13 || b == 17) coal = max(coal, smoothstep(0.35, 0.65, texture(noise, px / 34.0).r) * 0.75);
	float grain = texture(noise, px / 11.0).r * 0.6 + texture(noise, px / 4.3).r * 0.4;
	coal *= smoothstep(0.22, 0.46, grain + 0.12);
	float known = smoothstep(0.25, 0.75, d.a + (texture(noise, px / 45.0).r - 0.5) * 0.5);
	vec3 c = mix(bark, vec3(0.115, 0.10, 0.095), coal * 0.88 * known);
	c = mix(c, c * (0.90 + 0.10 * (1.0 - lev * 0.08)), known);
	c *= mix(1.0, 0.93, known * (1.0 - sea) * smoothstep(0.4, 0.7, grain));      // smudges where hands have been
	COLOR = vec4(c, 1.0);
}
