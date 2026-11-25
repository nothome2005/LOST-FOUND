shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

instance uniform int tag_index : hint_range(0, 7) = 0;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float roughness : hint_range(0.0, 1.0) = 0.55;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float specular : hint_range(0.0, 1.0) = 0.3;

void fragment() {
	int idx = clamp(tag_index, 0, 7);
	float col = float(idx % 4);
	float row = float(idx / 4);
	vec2 cell_uv = clamp(UV, vec2(0.004), vec2(0.996));
	vec2 uv = (cell_uv + vec2(col, row)) * vec2(0.25, 0.5);
	vec4 tex = texture(atlas, uv);
	ALBEDO = tex.rgb;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.3;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	SPECULAR = specular;
}
