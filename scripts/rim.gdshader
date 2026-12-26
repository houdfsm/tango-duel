shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// A thin edge up close. Far away the whole figure is lifted off the background, so nobody disappears.
uniform vec4 tint : source_color = vec4(1.0, 0.2, 0.1, 1.0);
uniform float strength = 0.6;
void fragment() {
	float f = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float far = smoothstep(14.0, 60.0, -VERTEX.z);
	ALBEDO = tint.rgb;
	ALPHA = clamp(pow(f, mix(2.6, 1.5, far)) * strength + far * 0.11, 0.0, 1.0);
}
