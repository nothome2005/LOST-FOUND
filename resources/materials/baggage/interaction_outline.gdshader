shader_type spatial;
render_mode unshaded, blend_mix, cull_front, depth_draw_never, shadows_disabled,
		ambient_light_disabled, fog_disabled;

uniform vec4 outline_color : source_color = vec4(0.70, 0.96, 0.36, 1.0);
uniform float outline_width : hint_range(0.0, 0.05, 0.001) = 0.014;

void vertex() {
	VERTEX += NORMAL * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
	ALPHA = outline_color.a;
}
