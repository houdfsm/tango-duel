shader_type canvas_item;
// Looking through a rifle scope: curved glass with coloured edges, the dark ring that moves with
// your eye, an etched reticle, and the blurred world around the tube.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float aspect = 1.78;
uniform float power = 8.0;       // 4 or 8
uniform vec2 eye = vec2(0.0);    // how far your eye is off the middle
uniform float open = 1.0;        // 0 = just raised, 1 = settled
uniform float px = 0.0028;

float line(float d, float w) { return 1.0 - smoothstep(w, w + px, abs(d)); }
float inside(float v, float a, float b) { return step(a, v) * step(v, b); }

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0) * 2.0;
	float r = length(p);
	const float R = 0.87;
	vec3 col;
	if (r < R) {
		vec2 q = p / R;
		float e = dot(q, q);
		float bend = 1.0 + 0.055 * e * e;
		vec2 k = vec2(1.0 / aspect, 1.0) * 0.5 * p;
		float ca = 0.0075 * e * e;
		col.r = textureLod(screen, 0.5 + k * (bend + ca), 0.0).r;
		col.g = textureLod(screen, 0.5 + k * bend, 0.0).g;
		col.b = textureLod(screen, 0.5 + k * (bend - ca), 0.0).b;
		col = mix(vec3(dot(col, vec3(0.3, 0.59, 0.11))), col, 0.92) * vec3(0.96, 1.02, 0.99);
		// etched reticle
		float ink = 0.0;
		float red = 0.0;
		if (power > 6.0) {
			ink = max(line(p.x, 0.0010) * step(0.012, abs(p.y)), line(p.y, 0.0010) * step(0.012, abs(p.x)));
			ink = max(ink, line(p.x, 0.0068) * step(0.46, abs(p.y)) * step(-0.46, p.y));
			ink = max(ink, line(p.y, 0.0068) * step(0.46, abs(p.x)));
			for (int i = 1; i <= 5; i++) {
				float m = float(i) * 0.083;
				float t = (i == 5) ? 0.026 : 0.015;
				ink = max(ink, line(abs(p.x) - m, 0.0010) * step(abs(p.y), t));
				ink = max(ink, line(abs(p.y) - m, 0.0010) * step(abs(p.x), t));
				ink = max(ink, line(abs(p.x) - m + 0.0415, 0.0008) * step(abs(p.y), 0.008));
				ink = max(ink, line(abs(p.y) - m + 0.0415, 0.0008) * step(abs(p.x), 0.008));
			}
			red = 1.0 - smoothstep(0.0042, 0.0042 + px, r);
		} else {
			// chevron on the target, marks for longer shots below it
			float c = p.y - abs(p.x) * 1.15;
			red = line(c - 0.004, 0.0042) * step(abs(p.x), 0.034) * step(0.0, p.y);
			ink = line(p.x, 0.0013) * inside(p.y, 0.075, 0.42);
			for (int i = 1; i <= 4; i++) {
				float y = 0.03 + float(i) * 0.082;
				ink = max(ink, line(p.y - y - 0.03, 0.0013) * step(abs(p.x), 0.05 - float(i) * 0.008));
			}
			ink = max(ink, line(p.y, 0.0013) * inside(abs(p.x), 0.14, 0.42));
			ink = max(ink, line(p.y, 0.0060) * inside(abs(p.x), 0.42, 0.84));
			for (int i = 0; i < 4; i++) {
				ink = max(ink, line(abs(p.x) - 0.14 - float(i) * 0.09, 0.0012) * step(abs(p.y), 0.012));
			}
		}
		// black lines by day; in the dark the etching is lit from inside
		float lit = 1.0 - smoothstep(0.03, 0.16, dot(textureLod(screen, vec2(0.5), 6.0).rgb, vec3(0.33)));
		col = mix(col, mix(vec3(0.008), vec3(0.62, 0.07, 0.035), lit), ink * 0.94);
		col = mix(col, vec3(1.0, 0.11, 0.05), red);
		col += vec3(0.35, 0.02, 0.0) * exp(-r * r * 2600.0) * 0.5;
		// the shadow of the tube slides in when your eye is not centred
		float s = length(q + eye) + (1.0 - open) * 0.9;
		col *= 1.0 - smoothstep(0.80, 0.985, s);
		col *= 1.0 - 0.22 * e;
		// a faint coated-glass reflection near the rim
		col += vec3(0.10, 0.16, 0.24) * smoothstep(0.75, 1.0, e) * smoothstep(0.2, 0.9, -q.y - q.x * 0.5) * 0.35;
	} else {
		// inside of the tube, then the housing, then everything you are not looking at
		float d = r - R;
		float up = 0.5 - 0.5 * p.y / r;
		vec3 far = textureLod(screen, UV, 5.0).rgb * 0.16;
		vec3 metal = vec3(0.02) + vec3(0.13, 0.135, 0.145) * pow(up, 3.0) * smoothstep(0.0, 0.02, d);
		metal += vec3(0.22) * line(d - 0.012, 0.0016) * (0.25 + up);
		metal += vec3(0.14) * line(d - 0.064, 0.0022) * up;
		col = mix(metal, far, smoothstep(0.070, 0.100, d));
	}
	COLOR = vec4(col, 1.0);
}
