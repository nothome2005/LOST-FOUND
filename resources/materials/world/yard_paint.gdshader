shader_type spatial;
render_mode specular_disabled;

uniform vec4 paint_color : source_color = vec4(0.71, 0.52, 0.22, 1.0);
uniform sampler2D wear_texture : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec2 ground_position;

void vertex() {
	ground_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float flecks = texture(wear_texture, ground_position * 1.16).r;
	float patches = texture(wear_texture, ground_position * 0.25).r;
	float chip = flecks * 0.8 + patches * 0.2;
	float footprint = length(fwidth(ground_position));
	float threshold = mix(0.26, 0.11, smoothstep(0.02, 0.085, footprint));
	if (chip < threshold) {
		discard;
	}
	ALBEDO = paint_color.rgb * mix(0.66, 1.04, smoothstep(0.18, 0.57, chip));
	ROUGHNESS = 0.92;
}
