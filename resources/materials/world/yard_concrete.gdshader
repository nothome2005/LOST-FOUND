shader_type spatial;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 joint_spacing = vec2(4.5, 4.0);

varying vec2 ground_position;

void vertex() {
	ground_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 uv = ground_position * 0.25;
	vec3 concrete = texture(albedo_texture, uv).rgb;
	vec3 orm = texture(orm_texture, uv).rgb;
	vec3 normal_sample = texture(normal_texture, uv).rgb;

	// Offset alternate rows so the slab joints run across the apron seams.
	vec2 slab = (ground_position + vec2(1.17, 0.8)) / joint_spacing;
	slab.x += mod(floor(slab.y), 2.0) * 0.5;
	vec2 distance_to_edge = (0.5 - abs(fract(slab) - 0.5)) * joint_spacing;
	float grain = texture(albedo_texture, ground_position * 0.67).r;
	float edge = min(distance_to_edge.x, distance_to_edge.y) + (grain - 0.4) * 0.032;
	float pixel_width = max(length(fwidth(ground_position)), 0.006);
	float joint = (1.0 - smoothstep(0.014, 0.019 + pixel_width, edge))
		* (1.0 - smoothstep(0.09, 0.26, pixel_width));
	float joint_shoulder = 1.0 - smoothstep(0.024, 0.056, edge);
	float slab_tone = fract(sin(dot(floor(slab), vec2(17.31, 43.23))) * 15927.31);
	float weather = smoothstep(0.12, 0.49, texture(albedo_texture, ground_position * 0.064).r);
	float tone = mix(0.88, 1.10, slab_tone) * mix(0.84, 1.10, weather);

	ALBEDO = concrete * vec3(0.99, 0.98, 0.96) * tone
		* (1.0 - 0.10 * joint_shoulder - 0.39 * joint);
	ROUGHNESS = clamp(orm.g + (0.5 - weather) * 0.12, 0.45, 1.0);
	AO = mix(1.0, orm.r, 0.84);
	NORMAL_MAP = normal_sample;
	NORMAL_MAP_DEPTH = 0.57;
}
