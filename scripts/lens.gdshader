shader_type spatial;
// Coated glass with a tube behind it: the picture inside shifts as you look from the side.
uniform vec3 inner : source_color = vec3(0.1, 0.05, 0.3);
uniform vec3 outer : source_color = vec3(0.1, 0.4, 0.3);

void fragment() {
	vec3 v = normalize(VIEW);
	vec2 t = vec2(dot(v, TANGENT), dot(v, BINORMAL)) / max(dot(v, NORMAL), 0.25);
	float f = pow(1.0 - clamp(dot(v, NORMAL), 0.0, 1.0), 3.0);
	float a = length(UV + t * 0.25);
	float b = length(UV - t * 0.55);
	float c = length(UV - t * 1.1);
	vec3 col = mix(inner, outer, smoothstep(0.15, 1.05, a)) * (0.35 + 0.65 * f);
	col *= 1.0 - 0.7 * smoothstep(0.78, 0.84, b);                       // the wall of the tube
	col += outer * 0.5 * smoothstep(0.05, 0.0, abs(c - 0.62)) * (1.0 - smoothstep(0.7, 0.8, b));   // a second glass further in
	col *= 1.0 - 0.8 * (1.0 - smoothstep(0.2, 0.24, length(UV - t * 1.7)));
	ALBEDO = col;
	METALLIC = 0.85;
	SPECULAR = 0.9;
	ROUGHNESS = 0.035;
}
