shader_type spatial;

// Exterior plastered precast concrete wall with panel expansion joints and rainwater drip weathering.
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec4 tint : source_color = vec4(0.95, 0.92, 0.85, 1.0);
uniform vec2 tile_scale = vec2(0.58, 0.58);
uniform vec2 macro_scale = vec2(0.11, 0.11);
uniform float macro_strength : hint_range(0.0, 0.8) = 0.18;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.70;
uniform float roughness_scale : hint_range(0.1, 2.0) = 1.02;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.88;

uniform float panel_width : hint_range(0.5, 4.0) = 2.4;
uniform float panel_phase : hint_range(-4.0, 4.0) = -0.25;
uniform float joint_strength : hint_range(0.0, 1.0) = 0.72;
uniform float sill_drip_strength : hint_range(0.0, 1.5) = 0.0;
uniform float sill_height : hint_range(0.5, 4.0) = 2.04;
uniform float eave_drip_strength : hint_range(0.0, 1.0) = 0.36;
uniform float plinth_height : hint_range(0.2, 2.0) = 1.04;
uniform float base_grime_strength : hint_range(0.0, 1.0) = 0.34;

varying vec3 world_pos;
varying vec3 world_normal;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float noise1d(float x) {
	float i = floor(x);
	float f = fract(x);
	float u = f * f * (3.0 - 2.0 * f);
	return mix(hash11(i), hash11(i + 1.0), u);
}

float drip_column(float x) {
	float a = noise1d(x * 2.1 + 3.7);
	float b = noise1d(x * 5.8 + 11.3);
	float c = noise1d(x * 13.5 + 27.1);
	float d = noise1d(x * 26.0 + 41.9);
	// Mix broad stain bands with sharp dark vertical rainwater rivulets.
	float broad = smoothstep(0.42, 0.78, a * 0.65 + b * 0.35);
	float narrow = smoothstep(0.56, 0.82, b * 0.35 + c * 0.45 + d * 0.20);
	return clamp(broad * 0.52 + narrow * 0.85, 0.0, 1.0);
}

vec3 triplanar_sample(sampler2D tex, vec3 pos, vec3 ddx_pos, vec3 ddy_pos, vec3 weights, vec2 uv_scale, vec2 offset) {
	vec3 total = vec3(0.0);
	if (weights.x > 0.001) {
		vec2 uv = pos.zy * uv_scale + offset;
		total += textureGrad(tex, uv, ddx_pos.zy * uv_scale, ddy_pos.zy * uv_scale).rgb * weights.x;
	}
	if (weights.y > 0.001) {
		vec2 uv = pos.xz * uv_scale + offset;
		total += textureGrad(tex, uv, ddx_pos.xz * uv_scale, ddy_pos.xz * uv_scale).rgb * weights.y;
	}
	if (weights.z > 0.001) {
		vec2 uv = pos.xy * uv_scale + offset;
		total += textureGrad(tex, uv, ddx_pos.xy * uv_scale, ddy_pos.xy * uv_scale).rgb * weights.z;
	}
	return total;
}

vec3 triplanar_world_normal(sampler2D tex, vec3 pos, vec3 ddx_pos, vec3 ddy_pos, vec3 n, vec3 weights, vec2 uv_scale, vec2 offset, float strength) {
	vec3 accumulated = vec3(0.0);
	if (weights.x > 0.001) {
		vec2 uv = pos.zy * uv_scale + offset;
		vec2 slope = (textureGrad(tex, uv, ddx_pos.zy * uv_scale, ddy_pos.zy * uv_scale).xy * 2.0 - 1.0) * strength;
		accumulated += vec3(n.x, n.y + slope.y, n.z + slope.x) * weights.x;
	}
	if (weights.y > 0.001) {
		vec2 uv = pos.xz * uv_scale + offset;
		vec2 slope = (textureGrad(tex, uv, ddx_pos.xz * uv_scale, ddy_pos.xz * uv_scale).xy * 2.0 - 1.0) * strength;
		accumulated += vec3(n.x + slope.x, n.y, n.z + slope.y) * weights.y;
	}
	if (weights.z > 0.001) {
		vec2 uv = pos.xy * uv_scale + offset;
		vec2 slope = (textureGrad(tex, uv, ddx_pos.xy * uv_scale, ddy_pos.xy * uv_scale).xy * 2.0 - 1.0) * strength;
		accumulated += vec3(n.x + slope.x, n.y + slope.y, n.z) * weights.z;
	}
	return normalize(mix(n, accumulated, clamp(strength, 0.0, 1.0)));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 weights = pow(abs(n), vec3(6.0));
	weights /= max(weights.x + weights.y + weights.z, 0.0001);

	vec3 ddx_pos = dFdx(world_pos);
	vec3 ddy_pos = dFdy(world_pos);

	float along = abs(n.x) > abs(n.z) ? world_pos.z : world_pos.x;
	float shifted_along = along + panel_phase;
	float panel_index = floor(shifted_along / panel_width);
	float panel_hash = hash11(panel_index * 17.3 + 4.1);
	vec2 panel_offset = vec2(panel_hash * 0.63, panel_hash * 0.37);

	vec3 albedo_tex = triplanar_sample(albedo_texture, world_pos, ddx_pos, ddy_pos, weights, tile_scale, panel_offset);
	vec3 orm_tex = triplanar_sample(orm_texture, world_pos, ddx_pos, ddy_pos, weights, tile_scale, panel_offset);
	vec3 macro_tex = triplanar_sample(albedo_texture, world_pos + vec3(4.3, 1.7, 2.9), ddx_pos, ddy_pos, weights, macro_scale, vec2(0.0));
	vec3 macro_orm = triplanar_sample(orm_texture, world_pos + vec3(2.1, 0.8, 5.7), ddx_pos, ddy_pos, weights, macro_scale * 1.4, vec2(0.0));

	float macro_factor = (dot(macro_tex, vec3(0.3333)) - 0.5) * 2.0 * macro_strength;
	float panel_var = mix(0.96, 1.035, panel_hash);
	vec3 color = albedo_tex * tint.rgb * panel_var * (1.0 + macro_factor);

	// Vertical precast concrete expansion joints.
	float vertical_wall = 1.0 - smoothstep(0.45, 0.8, abs(n.y));
	float joint_coord = abs(fract(shifted_along / panel_width + 0.5) - 0.5) * panel_width;
	float joint_groove = (1.0 - smoothstep(0.004, 0.018, joint_coord)) * vertical_wall * joint_strength;
	float joint_halo = (1.0 - smoothstep(0.012, 0.065, joint_coord)) * vertical_wall * joint_strength;
	color = mix(color, vec3(0.055, 0.048, 0.040), joint_groove * 0.78);
	color = mix(color, color * vec3(0.76, 0.72, 0.66), joint_halo * 0.38);

	// Variable length vertical rainwater streaks beneath the window sill and eaves.
	float column_stain = drip_column(along + noise1d(world_pos.y * 4.5 + along) * 0.05);
	float streak_len = mix(0.45, 1.30, noise1d(along * 3.1 + 9.4));

	float below_sill = clamp(sill_height - world_pos.y, 0.0, 1.35);
	float under_sill_band = step(world_pos.y, sill_height + 0.01) * vertical_wall;
	float sill_lip_shadow = exp(-below_sill * 16.0) * under_sill_band * sill_drip_strength;
	float sill_streaks = column_stain * exp(-below_sill / streak_len) * under_sill_band * sill_drip_strength;
	float total_sill_stain = clamp(sill_lip_shadow * 0.62 + sill_streaks * 0.64, 0.0, 0.78);
	color = mix(color, vec3(0.08, 0.07, 0.055), total_sill_stain);

	float below_eave = clamp(4.10 - world_pos.y, 0.0, 0.95);
	float under_eave_band = step(world_pos.y, 4.10) * vertical_wall;
	float eave_stain = (exp(-below_eave * 11.0) * 0.42 + column_stain * exp(-below_eave * 2.2) * 0.48) * under_eave_band * eave_drip_strength;
	color = mix(color, vec3(0.08, 0.07, 0.055), clamp(eave_stain, 0.0, 0.58));

	// Moisture shadow right above the lower concrete plinth shelf and at ground level.
	float above_plinth = clamp(world_pos.y - plinth_height, 0.0, 0.24);
	float plinth_band = step(plinth_height - 0.01, world_pos.y) * exp(-above_plinth * 13.0) * vertical_wall;
	float ground_splash = (1.0 - smoothstep(0.0, 0.32, world_pos.y)) * vertical_wall;
	float moisture = clamp((plinth_band * 0.46 + ground_splash * 0.65) * base_grime_strength * (0.65 + 0.35 * macro_orm.g), 0.0, 0.75);
	color = mix(color, vec3(0.06, 0.052, 0.042), moisture);

	vec3 bumped_world_n = triplanar_world_normal(normal_texture, world_pos, ddx_pos, ddy_pos, n, weights, tile_scale, panel_offset, normal_strength);
	float joint_side = sign(fract(shifted_along / panel_width + 0.5) - 0.5);
	vec3 along_axis = abs(n.x) > abs(n.z) ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	bumped_world_n = normalize(bumped_world_n + along_axis * joint_side * joint_groove * 0.40);

	ALBEDO = color;
	ROUGHNESS = clamp(orm_tex.g * roughness_scale + (total_sill_stain + moisture) * 0.12, 0.28, 0.98);
	METALLIC = 0.0;
	AO = clamp(mix(1.0, orm_tex.r, ao_strength) * (1.0 - joint_groove * 0.6 - sill_lip_shadow * 0.28), 0.0, 1.0);
	NORMAL = mat3(VIEW_MATRIX) * bumped_world_n;
}
