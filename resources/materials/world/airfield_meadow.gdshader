shader_type spatial;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec2 field_position;

void vertex() {
	field_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float hash_cell(vec2 cell) {
	return fract(sin(dot(cell, vec2(27.19, 76.37))) * 13841.943);
}

float meadow_pattern(vec2 pos) {
	vec2 cell = floor(pos);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(pos));
	return mix(mix(hash_cell(cell), hash_cell(cell + vec2(1.0, 0.0)), blend.x),
		mix(hash_cell(cell + vec2(0.0, 1.0)), hash_cell(cell + vec2(1.0)), blend.x), blend.y);
}

void fragment() {
	vec2 uv = field_position * 0.28;
	vec3 meadow = texture(albedo_texture, uv).rgb;
	vec3 orm = texture(orm_texture, uv).rgb;
	float macro = meadow_pattern(field_position * 0.017);
	float patches = meadow_pattern(field_position * 0.067 + vec2(2.37, 5.08));
	float field_mix = smoothstep(0.19, 0.80, 0.73 * macro + 0.27 * patches);
	vec3 field_tint = mix(vec3(0.72, 0.88, 0.65), vec3(1.05, 0.96, 0.70), field_mix);

	// Faint mowing passes in the airside strip.
	float runway_verge = smoothstep(82.0, 98.0, field_position.x)
		* (1.0 - smoothstep(170.0, 198.0, field_position.x))
		* (1.0 - smoothstep(327.0, 370.0, abs(field_position.y)));
	float mowing = 0.5 + 0.5 * sin(field_position.x * 0.52 + (patches - 0.5) * 0.32);
	float tint_variation = mix(0.91, 1.08, patches) * mix(1.0, 0.88 + 0.13 * mowing, runway_verge);
	vec3 softened = mix(meadow, vec3(dot(meadow, vec3(0.27, 0.60, 0.13))), 0.09);
	ALBEDO = softened * field_tint * tint_variation;
	ROUGHNESS = clamp(orm.g, 0.69, 1.0);
	AO = mix(1.0, orm.r, 0.57);
	NORMAL_MAP = texture(normal_texture, uv).rgb;
	NORMAL_MAP_DEPTH = 0.42;
}
