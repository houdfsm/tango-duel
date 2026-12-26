shader_type spatial;
// Searchlight beam: dust in the light, soft at the edges and fading with distance.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

void fragment() {
	float side = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
	ALBEDO = vec3(0.75, 0.88, 1.0);
	ALPHA = side * pow(1.0 - UV.y * 2.0 > 0.0 ? 1.0 - UV.y * 2.0 : 0.0, 1.6) * 0.16;
}
