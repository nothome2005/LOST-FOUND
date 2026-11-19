shader_type spatial;

// World-space triplanar PBR sampler for the hangar shells, which ship without UV maps.
// Albedo keeps the full triplanar blend; macro, ORM and normal detail take the dominant
// projection axis, which halves the texture fetches to six per fragment.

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

varying vec3 surface_position;
varying vec3 surface_normal;

void vertex() {
	if (object_space) {
		surface_position = VERTEX;
		surface_normal = NORMAL;
	} else {
		surface_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		surface_normal = MODEL_NORMAL_MATRIX * NORMAL;
	}
}

// facing (-1 or 1 per axis) mirrors u on opposite sides, so both faces read the same.
vec4 triplanar_sample(sampler2D tex, vec3 pos, vec3 facing, vec3 weights, vec2 scale) {
	vec4 x = texture(tex, vec2(pos.z * facing.x, pos.y) * scale);
	vec4 y = texture(tex, pos.xz * scale);
	vec4 z = texture(tex, vec2(pos.x * facing.z, pos.y) * scale);
	return x * weights.x + y * weights.y + z * weights.z;
}

int dominant_axis(vec3 weights) {
	if (weights.x >= weights.y && weights.x >= weights.z) {
		return 0;
	}
	if (weights.y >= weights.z) {
		return 1;
	}
	return 2;
}

vec2 axis_uv(vec3 pos, vec3 facing, int axis) {
	if (axis == 0) {
		return vec2(pos.z * facing.x, pos.y);
	}
	if (axis == 1) {
		return pos.xz;
	}
	return vec2(pos.x * facing.z, pos.y);
}

vec3 axis_tangent_normal(vec2 uv) {
	// The imported normal maps store only X and Y.
	vec2 xy = texture(normal_texture, uv * tile_scale).rg * 2.0 - 1.0;
	return vec3(xy * normal_strength, sqrt(max(1.0 - dot(xy, xy), 0.0)));
}

vec3 axis_normal_to_world(vec3 tangent_normal, vec3 facing, int axis) {
	if (axis == 0) {
		return vec3(tangent_normal.z * facing.x, tangent_normal.y, tangent_normal.x * facing.x);
	}
	if (axis == 1) {
		return vec3(tangent_normal.x, tangent_normal.z * facing.y, tangent_normal.y);
	}
	return vec3(tangent_normal.x * facing.z, tangent_normal.y, tangent_normal.z * facing.z);
}

void fragment() {
	vec3 pn = normalize(surface_normal);
	vec3 facing = sign(pn);
	vec3 weights = pow(abs(pn), vec3(triplanar_sharpness));
	weights /= weights.x + weights.y + weights.z;
	int axis = dominant_axis(weights);
	vec2 detail_uv = axis_uv(surface_position, facing, axis);

	float macro = texture(albedo_texture, detail_uv * macro_scale).r;
	vec3 albedo = triplanar_sample(albedo_texture, surface_position, facing, weights, tile_scale).rgb;
	vec4 orm = texture(orm_texture, detail_uv * tile_scale);

	ALBEDO = albedo * tint.rgb * mix(1.0 - macro_strength, 1.0 + macro_strength, macro);
	ROUGHNESS = clamp(orm.g * roughness_scale + (macro - 0.5) * macro_roughness * 2.0, 0.02, 1.0);
	METALLIC = clamp(orm.b * metallic_scale, 0.0, 1.0);
	AO = mix(1.0, orm.r, ao_strength);
	// Fragment normals are expressed in view space.
	vec3 surface_tangent_normal = axis_normal_to_world(axis_tangent_normal(detail_uv), facing, axis);
	vec3 view_normal = object_space
			? mat3(VIEW_MATRIX) * (MODEL_NORMAL_MATRIX * surface_tangent_normal)
			: mat3(VIEW_MATRIX) * surface_tangent_normal;
	NORMAL = normalize(view_normal);
}
