shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D screen_texture : source_color, filter_linear_mipmap;
uniform float emission_strength : hint_range(0.5, 4.0) = 1.65;
uniform float scanline_density : hint_range(60.0, 480.0) = 210.0;
uniform float scanline_strength : hint_range(0.0, 0.6) = 0.22;
uniform float power_on : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 uv = UV;
	// Subtle CRT barrel edge vignette
	vec2 centered = uv * 2.0 - 1.0;
	float edge = dot(centered * centered, vec2(0.18, 0.22));
	float vignette = clamp(1.0 - edge, 0.32, 1.0);

	// Horizontal phosphor scanlines
	float scan = sin(uv.y * scanline_density * 3.14159265) * 0.5 + 0.5;
	float scan_mul = mix(1.0 - scanline_strength, 1.0 + scanline_strength * 0.25, scan);

	vec3 tex = texture(screen_texture, uv).rgb;
	vec3 phosphor = tex * scan_mul * vignette * power_on;

	ALBEDO = vec3(0.015, 0.032, 0.024) + phosphor * 0.14;
	ROUGHNESS = 0.36;
	METALLIC = 0.02;
	SPECULAR = 0.14;
	EMISSION = phosphor * emission_strength;
}
