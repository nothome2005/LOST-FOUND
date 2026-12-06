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
	vec2 diagonal = abs(fract(vec2(p.x + p.y, p.x - p.y)) - 0.5);
	float wire = 1.0 - smoothstep(wire_width - 0.015, wire_width, min(diagonal.x, diagonal.y));
	float grime = hash(floor(mesh_uv * 48.0)) * rust_amount;
	ALBEDO = mix(wire_color.rgb, vec3(0.36, 0.26, 0.18), grime);
	METALLIC = metallic_amount;
	ROUGHNESS = clamp(roughness_value + grime * 0.3, 0.0, 1.0);
	ALPHA = wire;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
}
