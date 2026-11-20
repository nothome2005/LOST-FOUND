shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

instance uniform vec4 bag_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

uniform float roughness : hint_range(0.0, 1.0) = 0.38;
uniform float metallic : hint_range(0.0, 1.0) = 0.55;
uniform float specular : hint_range(0.0, 1.0) = 0.50;

varying vec4 custom_color;

void vertex() {
	custom_color = INSTANCE_CUSTOM;
}

void fragment() {
	// COLOR is vertex color from the baked pile mesh.
	// COLOR.a == 1.0 marks the paintable shell (tints with bag_color / custom_color).
	// COLOR.a == 0.0 marks unpainted trim/hardware/lining (keeps original vertex color).
	vec4 tint = (custom_color.a > 0.0) ? custom_color : bag_color;
	vec3 shell_col = COLOR.rgb * tint.rgb;
	ALBEDO = mix(COLOR.rgb, shell_col, COLOR.a);
	ROUGHNESS = roughness;
	METALLIC = metallic;
	SPECULAR = specular;
}
