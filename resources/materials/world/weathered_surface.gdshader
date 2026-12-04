shader_type spatial;

uniform sampler2D wear_noise : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 surface_color : source_color = vec4(0.58, 0.53, 0.46, 1.0);
uniform vec4 worn_color : source_color = vec4(0.43, 0.39, 0.32, 1.0);
uniform vec2 patch_scale = vec2(0.2);
uniform vec2 grain_scale = vec2(2.2);
uniform float roughness : hint_range(0.0, 1.0) = 0.62;
uniform float worn_roughness : hint_range(0.0, 1.0) = 0.88;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float grain_relief : hint_range(0.0, 0.005, 0.0001) = 0.0008;
uniform bool world_projection = false;

varying vec3 surface_position;
varying vec3 projection_normal;

void vertex() {
	// World projection keeps the wear continuous across adjacent floor and wall modules.
	surface_position = world_projection ? (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz : VERTEX;
	projection_normal = world_projection ? MODEL_NORMAL_MATRIX * NORMAL : NORMAL;
}

float triplanar_wear(vec3 pos, vec3 ddx_pos, vec3 ddy_pos, vec3 weights, vec2 frequency) {
	float total = 0.0;
	if (weights.x > 0.0) {
		total += textureGrad(wear_noise, pos.zy * frequency, ddx_pos.zy * frequency, ddy_pos.zy * frequency).r * weights.x;
	}
	if (weights.y > 0.0) {
		total += textureGrad(wear_noise, pos.xz * frequency, ddx_pos.xz * frequency, ddy_pos.xz * frequency).r * weights.y;
	}
	if (weights.z > 0.0) {
		total += textureGrad(wear_noise, pos.xy * frequency, ddx_pos.xy * frequency, ddy_pos.xy * frequency).r * weights.z;
	}
	return total;
}

void fragment() {
	vec3 weights = pow(abs(normalize(projection_normal)), vec3(6.0));
	weights /= weights.x + weights.y + weights.z;
	weights *= step(vec3(0.01), weights);
	weights /= max(weights.x + weights.y + weights.z, 0.0001);
	vec3 ddx_pos = dFdx(surface_position);
	vec3 ddy_pos = dFdy(surface_position);
	float patches = triplanar_wear(surface_position, ddx_pos, ddy_pos, weights, patch_scale);
	float grain = triplanar_wear(surface_position + vec3(1.7, 0.4, 2.1), ddx_pos, ddy_pos, weights, grain_scale);
	float wear = smoothstep(0.42, 0.73, patches * 0.7 + grain * 0.3);
	ALBEDO = mix(surface_color.rgb, worn_color.rgb, wear) * mix(0.91, 1.07, grain);
	ROUGHNESS = mix(roughness, worn_roughness, wear);
	METALLIC = metallic * (1.0 - wear * 0.4);

	// Convert the grain height gradient to a view-space normal, independent of mesh UVs.
	float height = (grain + patches * 0.16) * grain_relief;
	vec3 tangent = cross(dFdy(VERTEX), NORMAL);
	vec3 bitangent = cross(NORMAL, dFdx(VERTEX));
	float determinant = dot(dFdx(VERTEX), tangent);
	vec3 gradient = dFdx(height) * tangent + dFdy(height) * bitangent;
	NORMAL = normalize(NORMAL - gradient * sign(determinant) / max(abs(determinant), 0.00000001));
}
