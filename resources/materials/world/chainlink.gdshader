shader_type spatial;

// Procedural chain-link mesh for the yard fence planes (no texture needed).

render_mode cull_disabled;

uniform vec4 wire_color : source_color = vec4(0.47, 0.50, 0.48, 1.0);
uniform vec2 cell_count = vec2(52.0, 34.0);
uniform float wire_width : hint_range(0.01, 0.2) = 0.075;
uniform float metallic_amount : hint_range(0.0, 1.0) = 0.65;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.48;
uniform float rust_amount : hint_range(0.0, 1.0) = 0.25;

varying vec2 mesh_uv;

void vertex() {
	mesh_uv = UV;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = mesh_uv * cell_count;
	vec2 d = vec2(p.x + p.y, p.x - p.y);
	vec2 fw = max(fwidth(d), vec2(0.015));
	float band = 2.0 * wire_width;
	vec2 w = clamp(fw, vec2(0.001), vec2(1.0));
	vec2 a = d + 0.5 * w;
	vec2 b = d - 0.5 * w;
	vec2 ia = floor(a) * band + clamp(fract(a) - (0.5 - wire_width), 0.0, band);
	vec2 ib = floor(b) * band + clamp(fract(b) - (0.5 - wire_width), 0.0, band);
	vec2 coverage = clamp((ia - ib) / w, vec2(0.0), vec2(1.0));
	vec2 wire_axis = mix(coverage, vec2(band), smoothstep(0.5, 1.0, fw));
	float wire = clamp(wire_axis.x + wire_axis.y - wire_axis.x * wire_axis.y, 0.0, 1.0);
	float grime = hash(floor(mesh_uv * 48.0)) * rust_amount;
	ALBEDO = mix(wire_color.rgb, vec3(0.36, 0.26, 0.18), grime);
	METALLIC = metallic_amount;
	ROUGHNESS = clamp(roughness_value + grime * 0.3, 0.0, 1.0);
	ALPHA = wire;
}
