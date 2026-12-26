shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Electricity: thin arcs that crawl over a surface. Used for the blast of a paralyze grenade and on whoever it caught.
uniform float power = 1.0;
uniform float fine = 7.0;
uniform float rim = 0.5;
varying vec3 spot;

// whole numbers only: the usual sine trick gives neighbouring cells different values on some graphics cards
float hash(vec3 p) {
	uvec3 q = uvec3(ivec3(p)) * uvec3(1597334673u, 3812015801u, 2798796415u);
	uint n = (q.x ^ q.y ^ q.z) * 1597334673u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	return float(n >> 8u) / 16777215.0;
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() { spot = VERTEX; }

// a thin bright line where the noise crosses its middle, equally thin everywhere
float bolt(vec3 p, float wide) {
	float n = noise(p) * 0.6 + noise(p * 2.3 + 7.1) * 0.27 + noise(p * 5.1 - 3.7) * 0.13;
	float slope = length(vec2(dFdx(n), dFdy(n))) + 0.0006;
	float d = abs(n - 0.5);
	return smoothstep(wide * 1.9, 0.0, d / slope) * smoothstep(0.16, 0.03, slope) + 0.22 * smoothstep(0.03, 0.0, d);
}

void fragment() {
	float t = floor(TIME * 20.0) * 0.37;
	// only pieces of the net are lit at the same moment, so it reads as separate flashes
	float lit = smoothstep(0.42, 0.62, noise(spot * fine * 0.45 + vec3(-t * 1.7, t, t * 0.6)));
	float arc = bolt(spot * fine + vec3(t, -t * 0.7, t * 0.4), 1.5) * lit;
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0) * rim;
	ALBEDO = mix(vec3(0.08, 0.42, 1.0), vec3(0.7, 0.93, 1.0), clamp(arc, 0.0, 1.0)) * (1.0 + arc * 1.5);
	ALPHA = clamp((arc + edge) * power, 0.0, 1.0);
}
