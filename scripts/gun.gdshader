shader_type spatial;
// Weapon skins: the painted maps plus a fine layer of grain, scratches and bare metal that stays sharp up close.
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap_anisotropic;
uniform sampler2D det : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dnrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool mapped = true;
uniform float gain = 1.0;
uniform float metal_k = 1.0;
uniform float fine = 9.0;

void fragment() {
	vec3 c = texture(skin, UV).rgb;
	vec3 o = mapped ? texture(orm, UV).rgb : vec3(1.0, 0.6, 0.1);
	vec3 d = texture(det, UV * fine).rgb;
	// lift the darkest paint so its shape stays readable, leave bright wood and metal alone
	float l = dot(c, vec3(0.3, 0.6, 0.1));
	c *= mix(gain, 1.0, smoothstep(0.05, 0.4, l));
	float m = o.b * metal_k;
	float scratch = clamp(d.b * 0.5 + smoothstep(0.62, 0.8, d.g) * 0.18, 0.0, 1.0) * smoothstep(0.05, 0.6, o.b);
	ALBEDO = mix(c * (0.84 + 0.32 * d.r), vec3(0.42, 0.41, 0.4), scratch * 0.55);
	METALLIC = clamp(m + scratch * 0.3, 0.0, 1.0);
	ROUGHNESS = clamp(o.g + (d.r - 0.5) * 0.28 - scratch * 0.15, 0.16, 1.0);
	SPECULAR = 0.55;
	AO = mix(1.0, o.r, 0.85);
	AO_LIGHT_AFFECT = 0.35;
	vec3 n = mapped ? texture(nrm, UV).rgb : vec3(0.5, 0.5, 1.0);
	vec2 k = (texture(dnrm, UV * fine).rg - 0.5) * 0.35;
	NORMAL_MAP = vec3(n.rg + k, n.b);
}
