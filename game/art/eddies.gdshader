shader_type canvas_item;
render_mode unshaded;
// From quiet motes to the long, hanging eddies raised by a running herd.
uniform float now = 0.0;
uniform vec2 wind = vec2(0.0);
uniform vec3 lamp = vec3(1.0);
varying flat int kind;
varying flat float age;
varying flat float seed;

void vertex() {
	age = mod(now - INSTANCE_CUSTOM.x * 32.0, 32.0);
	kind = int(INSTANCE_CUSTOM.y + 0.5);
	seed = fract(0.61803399 * float(INSTANCE_ID));
	float angle = INSTANCE_CUSTOM.w;
	vec2 dir = vec2(cos(angle), sin(angle));
	vec2 normal = vec2(-dir.y, dir.x);
	vec2 size = vec2(INSTANCE_CUSTOM.z);
	vec2 shift = vec2(0.0);
	float t = age;
	float ph = 6.28318 * seed;
	vec2 bob = vec2(sin(1.7 * age + ph), cos(2.4 * age - ph));
	if (kind == 0) { // pollen
		t /= 4.0 + 2.0 * seed;
		shift = (wind * 28.0 + vec2(0.0, 3.0)) * age + bob * 3.6;
		COLOR.a *= 0.78 + 0.22 * sin(3.0 * age + ph);
	} else if (kind == 1) { // droplets from branches
		t /= 0.49;
		size *= vec2(0.26, 0.65 + t);
		shift = vec2(wind.x * 6.0 * t, 43.0 * t * t);
	} else if (kind == 2) { // wisps over the wet earth
		t /= 4.1;
		size *= vec2(0.55 + t, 0.48 + t * 0.50);
		shift = wind * age * 11.0 + vec2(0.0, -31.0 * t) + bob * 1.8;
	} else if (kind == 3) { // exhalation
		t /= 1.45;
		size *= 0.24 + t * 1.35;
		shift = dir * 13.0 * (1.0 - exp(-3.8 * age)) + wind * age * 9.0 + vec2(0.0, -11.0 * t * t);
	} else if (kind == 4) { // dust
		t /= 2.15;
		size *= vec2(1.3, 0.8) * (0.25 + t);
		shift = dir * 14.0 * (1.0 - exp(-2.6 * age)) + wind * age * 13.0 + vec2(0.0, -9.0 * t);
	} else if (kind == 5) { // smoke spreading under the trees
		t /= 6.8;
		size *= vec2(0.6 + 1.35 * t, 0.34 + 0.44 * t);
		shift = wind * age * 22.0 + vec2(0.0, -28.0 * (1.0 - exp(-age))) + bob * 2.5;
	} else if (kind == 6) { // firefly
		t /= 6.2;
		shift = wind * age * 4.0 + vec2(4.0 * age, cos(1.1 * age) * 8.0) + bob * 4.5;
		COLOR.a *= 0.08 + 0.92 * smoothstep(-0.4, 0.92, sin(age * 3.2 + ph));
	} else { // butterfly
		t /= 7.7;
		float wing = abs(sin(age * (23.0 + seed * 7.0)));
		size.x *= 0.16 + 0.84 * wing;
		shift = dir * age * 11.0 + normal * 13.0 * sin(1.6 * age) + bob * 5.0;
		VERTEX = normal * VERTEX.x * size.x - dir * VERTEX.y * size.y;
		size = vec2(1.0);
	}
	float fade = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.34, 1.0, t));
	if (kind != 6) COLOR.rgb *= lamp;
	COLOR.a *= fade;
	VERTEX = fade * COLOR.a > 0.0 ? VERTEX * size + shift : vec2(0.0);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q);
	if (kind == 7) {
		vec2 lobe = vec2(abs(q.x), q.y);
		float wing = min(length((lobe - vec2(0.43, -0.23)) * vec2(1.0, 1.05)),
		                 length((lobe - vec2(0.29, 0.35)) * vec2(1.31, 1.15)));
		COLOR.a *= 1.0 - smoothstep(0.42, 0.57, wing);
		COLOR.rgb *= mix(1.0, 0.45, smoothstep(0.31, 0.50, wing));
	} else if (kind == 6) {
		COLOR.a *= 0.76 * (1.0 - smoothstep(0.07, 0.32, d)) + 0.24 * (1.0 - smoothstep(0.04, 0.98, d));
	} else if (kind >= 2) {
		// Two curls break up the edge of each plume without a texture read.
		q.x += 0.10 * sin(5.0 * q.y + seed * 8.0 + age);
		q.y += 0.12 * sin(6.0 * q.x + age * 1.4);
		COLOR.a *= 1.0 - smoothstep(0.05, 0.88, length(q));
	} else {
		COLOR.a *= 1.0 - smoothstep(0.22, 1.0, d);
	}
}
