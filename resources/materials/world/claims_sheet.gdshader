shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D sheet_texture : source_color, filter_linear_mipmap_anisotropic;
uniform float grain_strength : hint_range(0.0, 0.15) = 0.045;
uniform float normal_strength : hint_range(0.0, 1.0) = 0.18;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec4 tex = texture(sheet_texture, UV);
	float fine = value_noise(UV * vec2(160.0, 220.0));
	float fiber = value_noise(UV * vec2(42.0, 180.0));
	float grain = (fine * 0.65 + fiber * 0.35) - 0.5;

	// Subtle paper edge aging vignette
	vec2 edge_d = abs(UV - 0.5) * 2.0;
	float edge_v = smoothstep(0.78, 1.0, max(edge_d.x, edge_d.y));

	vec3 col = tex.rgb * (1.0 + grain * grain_strength);
	col = mix(col, col * vec3(0.86, 0.81, 0.74), edge_v * 0.32);

	ALBEDO = col;
	ROUGHNESS = clamp(0.84 + grain * 0.10, 0.65, 0.96);
	METALLIC = 0.0;
	SPECULAR = 0.32;

	// Micro-bump from paper fiber
	float gx = value_noise((UV + vec2(0.002, 0.0)) * vec2(160.0, 220.0)) - fine;
	float gy = value_noise((UV + vec2(0.0, 0.002)) * vec2(160.0, 220.0)) - fine;
	NORMAL_MAP = normalize(vec3(-gx * normal_strength * 4.0, -gy * normal_strength * 4.0, 1.0)) * 0.5 + 0.5;
}
