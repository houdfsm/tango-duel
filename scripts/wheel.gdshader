shader_type canvas_item;
// The ring behind the emotes: dark glass cut into pieces. The one you point at lights up and grows outwards.
uniform int count = 9;
uniform float grow[16];
uniform float open = 1.0;
uniform float side = 560.0;
uniform vec2 at = vec2(0.0);
uniform vec3 tint : source_color = vec3(0.62, 0.40, 1.0);
const float IN = 88.0;
const float OUT = 212.0;

void fragment() {
	vec2 q = (UV - 0.5) * side / mix(0.84, 1.0, open);
	float r = length(q);
	float px = max(fwidth(r), 0.0001);
	float n = float(count);
	float a = atan(q.x, -q.y);
	float f = a / TAU * n;
	float c = floor(f + 0.5);
	float g = grow[int(mod(c + n, n))];
	float edge = (0.5 - abs(f - c)) * TAU / n * r;          // how far it is to the next piece
	float outer = OUT + 9.0 * g;
	float body = smoothstep(IN - px, IN + px, r) * (1.0 - smoothstep(outer - px, outer + px, r)) * smoothstep(1.3 - px, 1.3 + px, edge);
	float up = clamp((r - IN) / (outer - IN), 0.0, 1.0);
	vec3 col = mix(vec3(0.020, 0.026, 0.038), vec3(0.055, 0.068, 0.090), up);
	col = mix(col, tint * mix(0.16, 0.62, up * up), g);
	float al = body * mix(0.80, 0.93, g);
	// light along the edges of the glass
	float rim = (1.0 - smoothstep(1.0, 2.2 + px, abs(r - outer + 2.0))) * body;
	col += rim * mix(vec3(0.16, 0.18, 0.22), tint * 1.25 + 0.25, g);
	float foot = (1.0 - smoothstep(0.8, 1.8 + px, abs(r - IN - 1.5))) * body;
	col += foot * mix(vec3(0.05), tint * 0.5, g);
	// the middle, with a light that shows where you point
	float mid = 1.0 - smoothstep(IN - 8.0 - px, IN - 8.0 + px, r);
	vec2 to = at / max(length(at), 0.001);
	float far = length(at);
	float glow = exp(-pow(acos(clamp(dot(q / max(r, 0.001), to), -1.0, 1.0)) * r / 24.0, 2.0)) * smoothstep(0.12, 0.6, far);
	float line = 1.0 - smoothstep(0.9, 1.9 + px, abs(r - IN + 9.0));
	vec3 m = mix(vec3(0.016, 0.020, 0.030), tint * 0.30, glow * smoothstep(20.0, IN, r) * 0.8);
	m = mix(m, mix(vec3(0.22, 0.25, 0.30), tint * 1.2 + 0.25, glow), line);
	col = mix(col, m, max(mid, line));
	al = max(al, max(mid * 0.86, line * 0.9));
	// the game behind it gets a little darker
	float dark = 0.42 * (1.0 - smoothstep(outer, side * 0.5, r));
	float all = al + dark * (1.0 - al);
	COLOR = vec4(col * al / max(all, 0.001), all * open);
}
