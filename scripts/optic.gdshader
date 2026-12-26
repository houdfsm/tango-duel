shader_type spatial;
// Coated metal and rubber of the sights. COLOR.r: how open the spot is, COLOR.g: an edge that wears down to bare metal.
uniform sampler2D det : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 coat : source_color = vec3(0.2);
uniform float rough = 0.5;
uniform float metal = 0.35;
uniform float wear = 1.0;
uniform float bump = 0.5;

void fragment() {
	vec3 d = texture(det, UV).rgb;
	float w = smoothstep(0.46, 0.6, COLOR.g * 0.62 + (d.g - 0.5) * 1.2) * wear;
	w = clamp(w + d.b * 0.35 * wear, 0.0, 1.0);
	ALBEDO = mix(coat * (0.7 + 0.6 * d.r), vec3(0.36, 0.35, 0.34), w * 0.85) * mix(0.35, 1.0, COLOR.r);
	METALLIC = mix(metal, 1.0, w);
	ROUGHNESS = clamp(mix(rough + (d.r - 0.5) * 0.45, 0.33, w), 0.08, 1.0);
	SPECULAR = 0.5 * COLOR.r;
	NORMAL_MAP = texture(nrm, UV).rgb;
	NORMAL_MAP_DEPTH = bump;
	AO = COLOR.r;
	AO_LIGHT_AFFECT = 0.5;
}
