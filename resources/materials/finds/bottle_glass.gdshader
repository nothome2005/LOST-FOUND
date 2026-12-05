shader_type spatial;
render_mode cull_back, depth_draw_never;

uniform vec4 glass_tint : source_color = vec4(0.88, 0.96, 0.95, 1.0);
uniform vec4 edge_tint : source_color = vec4(0.65, 0.86, 0.84, 1.0);
uniform float center_alpha : hint_range(0.02, 0.5) = 0.10;
uniform float edge_alpha : hint_range(0.2, 0.95) = 0.72;
uniform float fresnel_power : hint_range(1.0, 6.0) = 2.6;
uniform float roughness_val : hint_range(0.02, 0.3) = 0.05;

void fragment() {
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, fresnel_power);

	ALBEDO = mix(glass_tint.rgb, edge_tint.rgb, fresnel);
	ALPHA = mix(center_alpha, edge_alpha, fresnel);
	ROUGHNESS = roughness_val;
	METALLIC = 0.08;
	SPECULAR = 0.92;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.04;
	EMISSION = edge_tint.rgb * fresnel * 0.14;
}
