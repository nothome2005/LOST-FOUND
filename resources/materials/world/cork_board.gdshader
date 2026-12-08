shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 cork_light : source_color = vec3(0.56, 0.41, 0.27);
uniform vec3 cork_dark : source_color = vec3(0.35, 0.24, 0.14);
uniform float scale_uv : hint_range(5.0, 60.0) = 26.0;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void fragment() {
	vec2 uv = UV * scale_uv;
	float n1 = noise2d(uv * 2.2);
	float n2 = noise2d(uv * 6.5);
	float pores = smoothstep(0.62, 0.85, noise2d(uv * 11.0));
	float pattern = n1 * 0.55 + n2 * 0.45;

	vec3 col = mix(cork_dark, cork_light, pattern);
	col = mix(col, cork_dark * 0.72, pores * 0.45);

	ALBEDO = col;
	ROUGHNESS = clamp(0.86 + pores * 0.1, 0.72, 0.98);
	METALLIC = 0.0;
	SPECULAR = 0.25;

	float nx = noise2d((uv + vec2(0.05, 0.0)) * 6.5) - n2;
	float ny = noise2d((uv + vec2(0.0, 0.05)) * 6.5) - n2;
	NORMAL_MAP = normalize(vec3(-nx * 1.4, -ny * 1.4, 1.0)) * 0.5 + 0.5;
}
