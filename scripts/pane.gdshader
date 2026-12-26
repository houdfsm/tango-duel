shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Clear glass of the open sights, with a coloured coating that shows from the side.
uniform vec3 tint : source_color = vec3(0.5, 0.2, 0.3);

void fragment() {
	float f = pow(1.0 - clamp(abs(dot(normalize(VIEW), NORMAL)), 0.0, 1.0), 2.0);
	ALBEDO = tint;
	ALPHA = clamp(0.05 + f * 0.75, 0.0, 0.7);
	METALLIC = 0.6;
	SPECULAR = 0.9;
	ROUGHNESS = 0.04;
}
