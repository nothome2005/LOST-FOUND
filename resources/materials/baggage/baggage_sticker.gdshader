shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

instance uniform int sticker_index : hint_range(0, 7) = 0;
instance uniform float sticker_visible : hint_range(0.0, 1.0) = 1.0;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float roughness : hint_range(0.0, 1.0) = 0.45;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float specular : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	if (sticker_visible < 0.5) {
		discard;
	}
	int idx = clamp(sticker_index, 0, 7);
	float col = float(idx % 4);
	float row = float(idx / 4);
	vec2 uv = (UV + vec2(col, row)) * vec2(0.25, 0.5);
	vec4 tex = texture(atlas, uv);
	if (tex.a < 0.2) {
		discard;
	}
	ALBEDO = tex.rgb;
	ALPHA = tex.a;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	SPECULAR = specular;
}
