shader_type canvas_item;

uniform bool is_discovered = false;
uniform vec4 silhouette_color : source_color = vec4(0.03, 0.025, 0.02, 0.94);
uniform vec4 outline_color : source_color = vec4(0.01, 0.008, 0.006, 0.98);
uniform float outline_width : hint_range(0.5, 6.0, 0.25) = 2.5;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE * outline_width;

	float neighbor_a = 0.0;
	neighbor_a = max(neighbor_a, texture(TEXTURE, UV + vec2(px.x, 0.0)).a);
	neighbor_a = max(neighbor_a, texture(TEXTURE, UV + vec2(-px.x, 0.0)).a);
	neighbor_a = max(neighbor_a, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
	neighbor_a = max(neighbor_a, texture(TEXTURE, UV + vec2(0.0, -px.y)).a);
	neighbor_a = max(neighbor_a, texture(TEXTURE, UV + vec2(px.x, px.y) * 0.7071).a);
	neighbor_a = max(neighbor_a, texture(TEXTURE, UV + vec2(-px.x, px.y) * 0.7071).a);
	neighbor_a = max(neighbor_a, texture(TEXTURE, UV + vec2(px.x, -px.y) * 0.7071).a);
	neighbor_a = max(neighbor_a, texture(TEXTURE, UV + vec2(-px.x, -px.y) * 0.7071).a);

	float fill_mask = smoothstep(0.15, 0.55, tex.a);
	float outer_mask = smoothstep(0.08, 0.45, max(tex.a, neighbor_a));

	if (is_discovered) {
		vec3 rgb = mix(outline_color.rgb, tex.rgb, fill_mask);
		float a = max(tex.a, outer_mask * outline_color.a);
		COLOR = vec4(rgb, a) * COLOR;
	} else {
		vec4 outline_col = vec4(outline_color.rgb, outline_color.a * outer_mask);
		vec4 fill_col = vec4(silhouette_color.rgb, silhouette_color.a);
		COLOR = mix(outline_col, fill_col, fill_mask) * COLOR;
	}
}
