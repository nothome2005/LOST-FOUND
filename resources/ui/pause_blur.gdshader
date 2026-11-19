shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float blur_amount : hint_range(0.0, 5.0) = 2.4;
uniform vec4 tint_color : source_color = vec4(0.05, 0.07, 0.08, 0.82);
uniform float vignette_intensity : hint_range(0.0, 2.0) = 0.55;
uniform float vignette_opacity : hint_range(0.0, 1.0) = 0.7;

void fragment() {
	vec4 screen_col = textureLod(screen_texture, SCREEN_UV, blur_amount);
	vec2 uv = SCREEN_UV - vec2(0.5);
	float dist = length(uv);
	float vignette = smoothstep(0.2, 0.85, dist * vignette_intensity * 1.8);
	vec4 tinted = mix(screen_col, tint_color, tint_color.a);
	COLOR = mix(tinted, vec4(0.015, 0.02, 0.025, 1.0), vignette * vignette_opacity);
}
