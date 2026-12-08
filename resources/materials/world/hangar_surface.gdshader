shader_type spatial;

// World-space triplanar PBR sampler for the hangar shells, which ship without UV maps.

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 tile_scale = vec2(2.0, 2.0);
uniform vec2 macro_scale = vec2(0.05, 0.05);
uniform float macro_strength : hint_range(0.0, 0.8) = 0.3;
uniform float macro_roughness : hint_range(0.0, 0.5) = 0.08;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.8;
uniform float roughness_scale : hint_range(0.2, 2.0) = 1.0;
uniform float metallic_scale : hint_range(0.0, 4.0) = 1.0;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.8;
uniform float triplanar_sharpness : hint_range(1.0, 12.0) = 6.0;
// Moving parts (the door leaf) must keep their texture locked to the mesh.
uniform bool object_space = false;

group_uniforms Stylization;
uniform vec4 macro_warm_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 macro_cool_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float macro_color_mix : hint_range(0.0, 1.0) = 0.0;
uniform float base_grime_strength : hint_range(0.0, 1.0) = 0.0;
uniform float base_grime_height : hint_range(0.05, 2.5) = 0.55;
uniform vec4 base_grime_color : source_color = vec4(0.18, 0.16, 0.14, 1.0);
uniform float upper_shade_strength : hint_range(0.0, 1.0) = 0.0;
uniform float upper_shade_start : hint_range(1.5, 5.0) = 3.2;
uniform float upper_shade_end : hint_range(2.0, 6.0) = 4.6;
uniform vec4 upper_shade_color : source_color = vec4(0.32, 0.28, 0.24, 1.0);
uniform vec4 cavity_tint : source_color = vec4(0.22, 0.25, 0.30, 1.0);
uniform float cavity_tint_strength : hint_range(0.0, 1.0) = 0.0;
group_uniforms;

varying vec3 surface_position;
varying vec3 surface_normal;
varying float world_height;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_height = world_pos.y;
	if (object_space) {
		surface_position = VERTEX;
		surface_normal = NORMAL;
	} else {
		surface_position = world_pos;
		surface_normal = MODEL_NORMAL_MATRIX * NORMAL;
	}
}

// facing (-1 or 1 per axis) mirrors u on opposite sides, so both faces read the same.
vec4 triplanar_sample(sampler2D tex, vec3 pos, vec3 ddx_pos, vec3 ddy_pos, vec3 facing, vec3 weights, vec2 scale) {
	vec4 result = vec4(0.0);
	if (weights.x > 0.0) {
		result += textureGrad(tex, vec2(pos.z * facing.x, pos.y) * scale,
				vec2(ddx_pos.z * facing.x, ddx_pos.y) * scale,
				vec2(ddy_pos.z * facing.x, ddy_pos.y) * scale) * weights.x;
	}
	if (weights.y > 0.0) {
		result += textureGrad(tex, pos.xz * scale, ddx_pos.xz * scale, ddy_pos.xz * scale) * weights.y;
	}
	if (weights.z > 0.0) {
		result += textureGrad(tex, vec2(pos.x * facing.z, pos.y) * scale,
				vec2(ddx_pos.x * facing.z, ddx_pos.y) * scale,
				vec2(ddy_pos.x * facing.z, ddy_pos.y) * scale) * weights.z;
	}
	return result;
}

vec3 sample_surface_normal(vec2 uv, vec2 ddx_uv, vec2 ddy_uv) {
	// The imported normal maps store only X and Y.
	vec2 xy = textureGrad(normal_texture, uv * tile_scale, ddx_uv * tile_scale, ddy_uv * tile_scale).rg * 2.0 - 1.0;
	return vec3(xy * normal_strength, sqrt(max(1.0 - dot(xy, xy), 0.0)));
}

vec3 triplanar_normal(vec3 pos, vec3 ddx_pos, vec3 ddy_pos, vec3 facing, vec3 weights) {
	vec3 result = vec3(0.0);
	if (weights.x > 0.0) {
		vec3 x = sample_surface_normal(vec2(pos.z * facing.x, pos.y),
				vec2(ddx_pos.z * facing.x, ddx_pos.y),
				vec2(ddy_pos.z * facing.x, ddy_pos.y));
		result += vec3(x.z * facing.x, x.y, x.x * facing.x) * weights.x;
	}
	if (weights.y > 0.0) {
		vec3 y = sample_surface_normal(pos.xz, ddx_pos.xz, ddy_pos.xz);
		result += vec3(y.x, y.z * facing.y, y.y) * weights.y;
	}
	if (weights.z > 0.0) {
		vec3 z = sample_surface_normal(vec2(pos.x * facing.z, pos.y),
				vec2(ddx_pos.x * facing.z, ddx_pos.y),
				vec2(ddy_pos.x * facing.z, ddy_pos.y));
		result += vec3(z.x * facing.z, z.y, z.z * facing.z) * weights.z;
	}
	return normalize(result);
}

void fragment() {
	vec3 pn = normalize(surface_normal);
	vec3 facing = sign(pn);
	vec3 weights = pow(abs(pn), vec3(triplanar_sharpness));
	weights /= weights.x + weights.y + weights.z;
	weights *= step(vec3(0.01), weights);
	weights /= max(weights.x + weights.y + weights.z, 0.0001);

	vec3 ddx_pos = dFdx(surface_position);
	vec3 ddy_pos = dFdy(surface_position);

	float macro = triplanar_sample(albedo_texture, surface_position, ddx_pos, ddy_pos, facing, weights, macro_scale).r;
	vec3 albedo = triplanar_sample(albedo_texture, surface_position, ddx_pos, ddy_pos, facing, weights, tile_scale).rgb;
	vec4 orm = triplanar_sample(orm_texture, surface_position, ddx_pos, ddy_pos, facing, weights, tile_scale);

	vec3 macro_tint = mix(vec3(1.0), mix(macro_cool_tint.rgb, macro_warm_tint.rgb, macro), macro_color_mix);
	vec3 base_color = albedo * tint.rgb * macro_tint * mix(1.0 - macro_strength, 1.0 + macro_strength, macro);

	if (cavity_tint_strength > 0.0) {
		float cavity = clamp((1.0 - orm.r) * cavity_tint_strength, 0.0, 1.0);
		base_color = mix(base_color, base_color * cavity_tint.rgb, cavity);
	}

	float vertical_surface = 1.0 - abs(pn.y);
	if (base_grime_strength > 0.0) {
		float grime_band = 1.0 - smoothstep(0.0, base_grime_height, max(world_height, 0.0));
		float grime_mask = grime_band * grime_band * vertical_surface * base_grime_strength * mix(0.65, 1.25, 1.0 - macro);
		base_color = mix(base_color, base_grime_color.rgb, clamp(grime_mask, 0.0, 0.78));
	}

	if (upper_shade_strength > 0.0) {
		float upper_band = smoothstep(upper_shade_start, upper_shade_end, world_height);
		float upper_mask = upper_band * vertical_surface * upper_shade_strength;
		base_color = mix(base_color, base_color * upper_shade_color.rgb, clamp(upper_mask, 0.0, 0.65));
	}

	ALBEDO = base_color;
	ROUGHNESS = clamp(orm.g * roughness_scale + (macro - 0.5) * macro_roughness * 2.0, 0.02, 1.0);
	METALLIC = clamp(orm.b * metallic_scale, 0.0, 1.0);
	AO = mix(1.0, orm.r, ao_strength);
	// Fragment normals are expressed in view space.
	vec3 surface_tangent_normal = triplanar_normal(surface_position, ddx_pos, ddy_pos, facing, weights);
	vec3 view_normal = object_space
			? mat3(VIEW_MATRIX) * (MODEL_NORMAL_MATRIX * surface_tangent_normal)
			: mat3(VIEW_MATRIX) * surface_tangent_normal;
	NORMAL = normalize(view_normal);
}
