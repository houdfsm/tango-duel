shader_type canvas_item;
// Darker corners and a little film grain.
uniform float strength = 0.55;
void fragment() {
	vec2 p = UV - 0.5;
	float v = smoothstep(0.32, 0.86, length(p * vec2(1.05, 1.15)));
	float n = fract(sin(dot(FRAGCOORD.xy + fract(TIME) * 91.7, vec2(12.9898, 78.233))) * 43758.5453);
	COLOR = vec4(vec3(0.0), clamp(v * strength + (n - 0.5) * 0.035, 0.0, 1.0));
}
