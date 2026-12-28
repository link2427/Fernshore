// Chunk textures belong to Scenery. Only the first two channels of heights
// are continuous terrain data. Blue is a categorical World3 biome number.
uniform sampler2D fields : repeat_disable, filter_linear;
uniform sampler2D heights : repeat_disable, filter_linear;
#include "res://art/daylight.gdshaderinc"
uniform sampler2D cells : repeat_enable, filter_linear_mipmap;
uniform sampler2D fs_contact : filter_linear, repeat_disable, hint_default_black;
uniform vec4 fs_region = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 waterline; // sea height and flood increase in rivers, in metres
uniform vec4 climate;   // cold, rain, fresh snow/ash cover, ash in the air
uniform float elapsed;
uniform bool underground = false;
uniform vec4 ledges[4]; // extents, approach, rise, relative to a CaveView chunk
uniform sampler2D glow : repeat_disable, filter_linear;
uniform bool surveyed = false;
uniform vec2 survey_origin;
uniform sampler2D river_bed : repeat_disable, filter_linear, hint_default_black;

varying vec3 place;
varying vec3 slope;
varying float depth;
varying float inland;

vec2 facts_uv(vec2 uv) { return (uv * 100.0 + 0.5) / 101.0; }
vec2 relief_uv(vec2 uv) { return (uv * 50.0 + 10.5) / 71.0; }
vec2 cave_uv(vec2 uv) { return (uv * 80.0 + 12.5) / 105.0; }

// Only the front rim is cut low to keep nearby actors visible. North-facing
// ledges remain steep. Low chambers admit floodwater before the higher ones.
vec2 cavern(vec2 uv) {
	vec2 sample_uv = cave_uv(uv);
	vec4 f = textureLod(fields, sample_uv, 0.0);
	float north = textureLod(fields, sample_uv - vec2(0.0, 4.0 / 105.0), 0.0).r;
	float front = smoothstep(0.0, 0.29, north - f.r);
	float wall = 1.0 - smoothstep(-0.32, 0.06, f.r);
	float y = (2.15 - front * 1.28) * wall;
	vec2 at = uv * 800.0;
	for (int i = 0; i < 4; i++) {
		vec4 e = ledges[i];
		if (e.w <= 0.0) { break; }
		float across = smoothstep(-34.0, 0.0, min(at.x - e.x, e.y - at.x));
		float along = smoothstep(-235.0, -39.0, at.y - e.z) * (1.0 - smoothstep(-14.0, 6.0, at.y - e.z));
		y += e.w * across * along;
	}
	float cut = textureLod(heights, sample_uv, 0.0).a < 0.5 ? f.b : -1.0;
	float pool = max(min(0.0, cut), waterline.x - f.g * 2.6);
	return vec2(y - max(0.0, cut), pool);
}

// At the marked ways up, the terraces ease back into the original hillside.
// Keep this function in sync with Tile.vertex() in scripts/wild/terrain.gd.
vec2 profile(vec2 uv) {
	vec4 field = textureLod(fields, facts_uv(uv), 0.0);
	vec2 hill = textureLod(heights, relief_uv(uv), 0.0).rg;
	float ledge = floor(hill.x + 0.5);
	float cliff = ledge - 1.0 + smoothstep(-0.035, 0.035, hill.x - ledge);
	float rise = mix(hill.x - 0.5, cliff, 0.84 * smoothstep(0.052, 0.11, hill.y));
	float y = field.r * 5.4 + max(rise * 1.85, rise * 0.54);
	float cut = field.b * 1.15;
	return vec2(y - max(0.0, cut), y + min(0.0, cut));
}

// Coordinates in RiverFlow's building squares, with a narrow level section
// through each centre. The survey crosses terrain chunk seams continuously.
vec2 survey_uv(vec2 uv) {
	vec2 q = survey_origin + uv * 800.0 / vec2(52.0, 40.0) - 0.5;
	return (floor(q) + smoothstep(vec2(0.1), vec2(0.9), fract(q)) + 0.5) / 64.0;
}

vec2 channel(vec2 uv, vec2 p, float tide) {
	float surface = max(tide, p.y + waterline.y);
	if (surveyed) {
		vec4 site = textureLod(river_bed, survey_uv(uv), 0.0);
		if (site.a > 0.1) {
			float w = smoothstep(0.1, 0.76, site.a);
			float bed = mix(p.x, max(p.x, p.y) + site.r / site.a, w);
			float amount = mix(max(-0.2, surface - p.x), site.g / site.a, w);
			return vec2(bed, bed + amount);
		}
	}
	return vec2(p.x, surface);
}

float elevation(vec2 uv, bool surface) {
	if (underground) {
		vec2 rock = cavern(uv);
		return surface ? rock.y : rock.x;
	}
	vec2 p = channel(uv, profile(uv), waterline.x);
	return surface ? p.y : p.x;
}

vec3 gradient(vec2 uv, bool surface) {
	vec2 low = max(vec2(0.0), uv - 0.01);
	vec2 high = min(vec2(1.0), uv + 0.01);
	vec2 across = (high - low) * (800.0 / 26.0);
	float x = elevation(vec2(low.x, uv.y), surface) - elevation(vec2(high.x, uv.y), surface);
	float z = elevation(vec2(uv.x, low.y), surface) - elevation(vec2(uv.x, high.y), surface);
	return normalize(vec3(x / across.x, 1.0, z / across.y));
}

float noise_at(vec2 m) { return texture(noise, m).r - 0.5; }

// Dynamic impressions and small waves from the contact viewport stay in
// island coordinates even when the camera crosses a chunk boundary.
vec4 impressions(vec2 m) {
	vec2 q = (m * 26.0 - fs_region.xy) / fs_region.zw;
	if (fs_region.z <= 1.0 || any(lessThan(q, vec2(0.0))) || any(greaterThan(q, vec2(1.0)))) {
		return vec4(0.0);
	}
	vec4 mark = texture(fs_contact, q);
	mark.a -= 128.0 / 255.0;
	return mark;
}

// A lookup on the original 32-unit grid, without interpolating biome IDs.
// The outer ten relief samples on every side let the border wander smoothly
// across chunks. Old islands have a single texel for the whole map.
vec4 kinds(vec2 coord) {
	if (textureSize(heights, 0).x == 1) { return vec4(1.0); }
	ivec2 g = ivec2(floor(coord)) * 2;
	return vec4(texelFetch(heights, g, 0).b,
			texelFetch(heights, g + ivec2(2, 0), 0).b,
			texelFetch(heights, g + ivec2(0, 2), 0).b,
			texelFetch(heights, g + ivec2(2, 2), 0).b);
}

vec4 shares(vec2 coord) {
	vec2 f = smoothstep(vec2(0.04), vec2(0.96), fract(coord));
	return vec4(1.0 - f.x, f.x, 1.0 - f.x, f.x) * vec4(1.0 - f.yy, f.yy);
}

float biome(vec4 ids, vec4 w, float b) {
	return dot(w, vec4(equal(ids, vec4(b))));
}

// Convert a height in metres into a shading normal using the actual view-space
// surface derivatives. This also works on near-vertical bands of cliff rock.
vec3 bump(vec3 point, vec3 n, float height) {
	vec3 dx = dFdx(point);
	vec3 dy = dFdy(point);
	vec3 a = cross(dy, n);
	vec3 b = cross(n, dx);
	float area = dot(dx, a);
	vec3 grad = (a * dFdx(height) + b * dFdy(height)) * sign(area) / max(abs(area), 0.0000001);
	return normalize(n - grad / max(length(grad) * 1.45, 1.0));
}
