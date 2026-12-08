shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D sheet_texture : source_color, filter_linear, repeat_disable;
uniform sampler2D paper_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D paper_orm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D paper_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec3 print_color = texture(sheet_texture, UV).rgb;
	vec3 paper_color = texture(paper_albedo, UV).rgb;
	ALBEDO = print_color * paper_color;
	ROUGHNESS = texture(paper_orm, UV).g;
	SPECULAR = 0.24;
	NORMAL_MAP = texture(paper_normal, UV).rgb;
	NORMAL_MAP_DEPTH = 0.3;
}
