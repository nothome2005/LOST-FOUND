shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_test_disabled, depth_draw_never,
		shadows_disabled, ambient_light_disabled;

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D scene_normals : hint_normal_roughness_texture, repeat_disable, filter_nearest;

group_uniforms Style;
uniform float style_mix : hint_range(0.0, 1.0, 0.01) = 1.0;

group_uniforms SurfaceFilter;
uniform bool smooth_enabled = false;
uniform float smooth_strength : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float smooth_radius : hint_range(1.0, 8.0, 0.25) = 4.5;
uniform float detail_retention : hint_range(0.0, 1.0, 0.01) = 0.35;
uniform float edge_detail_guard : hint_range(0.05, 1.0, 0.01) = 0.30;
uniform float smooth_fade_start : hint_range(2.0, 60.0, 0.5) = 16.0;
uniform float smooth_fade_length : hint_range(1.0, 60.0, 0.5) = 22.0;

group_uniforms PainterlyKuwahara;
uniform bool kuwahara_enabled = false;
uniform float kuwahara_strength : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float kuwahara_radius : hint_range(1.0, 9.0, 0.25) = 3.5;
uniform float kuwahara_anisotropy : hint_range(0.0, 1.0, 0.05) = 0.0;
uniform float kuwahara_fade_start : hint_range(2.0, 60.0, 0.5) = 18.0;
uniform float kuwahara_fade_length : hint_range(1.0, 60.0, 0.5) = 26.0;

group_uniforms Sharpen;
uniform bool sharpen_enabled = false;
uniform float sharpen_strength : hint_range(0.0, 1.5, 0.01) = 0.0;
uniform float sharpen_clamp : hint_range(0.02, 0.4, 0.01) = 0.10;

group_uniforms Toon;
uniform bool toon_enabled = false;
uniform int toon_steps : hint_range(2, 12, 1) = 5;
uniform float toon_strength : hint_range(0.0, 1.0, 0.01) = 0.45;
uniform float toon_softness : hint_range(0.05, 1.0, 0.01) = 0.62;
uniform float toon_dark_ev : hint_range(-10.0, -2.0, 0.1) = -5.8;
uniform float toon_bright_ev : hint_range(-1.0, 4.0, 0.1) = 0.6;
uniform float sky_toon_factor : hint_range(0.0, 1.0, 0.01) = 0.04;

group_uniforms CelNormalShading;
uniform bool cel_normal_enabled = false;
uniform vec3 cel_key_dir = vec3(0.848, 0.471, 0.245);
uniform int cel_normal_bands : hint_range(2, 5, 1) = 3;
uniform float cel_normal_strength : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float cel_normal_softness : hint_range(0.01, 0.5, 0.01) = 0.08;
uniform float cel_band_bias : hint_range(-0.4, 0.4, 0.01) = 0.0;
uniform float cel_shadow_gain : hint_range(0.2, 1.0, 0.01) = 0.72;
uniform float cel_lit_gain : hint_range(0.9, 1.6, 0.01) = 1.12;
uniform vec4 cel_shadow_tint : source_color = vec4(0.62, 0.70, 0.98, 1.0);
uniform float cel_shadow_tint_strength : hint_range(0.0, 1.0, 0.01) = 0.45;
uniform vec4 cel_lit_tint : source_color = vec4(1.04, 1.01, 0.94, 1.0);
uniform float cel_lit_boost : hint_range(0.0, 0.5, 0.01) = 0.12;
uniform float cel_shadow_chroma_boost : hint_range(0.0, 0.8, 0.01) = 0.20;
uniform float cel_specular_strength : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float cel_specular_threshold : hint_range(0.5, 0.99, 0.01) = 0.88;
uniform float cel_halftone_strength : hint_range(0.0, 0.5, 0.01) = 0.0;
uniform float cel_halftone_scale : hint_range(3.0, 14.0, 0.5) = 6.0;

group_uniforms RimLight;
uniform bool rim_enabled = false;
uniform vec4 rim_color : source_color = vec4(1.0, 0.96, 0.90, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float rim_power : hint_range(1.5, 8.0, 0.1) = 4.2;
uniform float rim_step_threshold : hint_range(0.0, 0.95, 0.01) = 0.45;
uniform float rim_fade_start : hint_range(1.0, 40.0, 0.5) = 9.0;
uniform float rim_fade_length : hint_range(1.0, 40.0, 0.5) = 14.0;

group_uniforms Outline;
uniform bool outline_enabled = false;
uniform vec4 outline_color : source_color = vec4(0.10, 0.08, 0.12, 1.0);
uniform float outline_tint_mix : hint_range(0.0, 1.0, 0.01) = 0.55;
uniform float outline_width : hint_range(0.5, 2.5, 0.1) = 1.0;
uniform float outline_strength : hint_range(0.0, 1.0, 0.01) = 0.72;
uniform float depth_threshold : hint_range(0.001, 0.15, 0.001) = 0.016;
uniform float normal_threshold : hint_range(0.02, 0.8, 0.01) = 0.24;
uniform float crease_strength : hint_range(0.0, 1.0, 0.01) = 0.35;
uniform float outline_fade_start : hint_range(0.0, 80.0, 0.5) = 10.0;
uniform float outline_fade_length : hint_range(0.5, 80.0, 0.5) = 16.0;

group_uniforms Grade;
uniform bool grade_enabled = true;
uniform float grade_exposure : hint_range(-2.0, 2.0, 0.01) = 0.0;
uniform float grade_contrast : hint_range(0.5, 1.6, 0.01) = 1.0;
uniform float grade_saturation : hint_range(0.0, 1.8, 0.01) = 1.0;
uniform float grade_vibrance : hint_range(-0.5, 0.8, 0.01) = 0.0;
uniform float black_lift : hint_range(-0.04, 0.06, 0.002) = 0.0;
uniform float highlight_knee : hint_range(0.4, 2.0, 0.05) = 0.85;
uniform float highlight_rolloff : hint_range(0.0, 2.0, 0.05) = 0.0;
uniform vec4 shadow_tint : source_color = vec4(1.0);
uniform vec4 highlight_tint : source_color = vec4(1.0);
uniform float tint_strength : hint_range(0.0, 1.0, 0.01) = 0.0;

group_uniforms Lens;
uniform bool vignette_enabled = true;
uniform float vignette_strength : hint_range(0.0, 0.8, 0.01) = 0.18;
uniform float vignette_radius : hint_range(0.0, 1.0, 0.01) = 0.55;
uniform float vignette_feather : hint_range(0.05, 1.4, 0.01) = 0.72;
uniform float grain_strength : hint_range(0.0, 0.08, 0.002) = 0.0;
group_uniforms;

const vec3 LUMINANCE = vec3(0.2126, 0.7152, 0.0722);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float view_depth_from_raw(float raw_depth, mat4 inverse_projection) {
	float view_z = inverse_projection[2][2] * raw_depth + inverse_projection[3][2];
	float view_w = inverse_projection[2][3] * raw_depth + inverse_projection[3][3];
	return -view_z / max(view_w, 0.000001);
}

float view_depth(vec2 uv, mat4 inverse_projection) {
	float raw_depth = textureLod(scene_depth, uv, 0.0).r;
	return view_depth_from_raw(raw_depth, inverse_projection);
}

vec3 view_position_from_raw(vec2 uv, float raw_depth, mat4 inverse_projection) {
	vec3 ndc = vec3(uv * 2.0 - 1.0, raw_depth);
	vec4 view = inverse_projection * vec4(ndc, 1.0);
	return view.xyz / max(view.w, 0.000001);
}

vec3 view_normal(vec2 uv) {
	vec3 normal = textureLod(scene_normals, uv, 0.0).xyz * 2.0 - 1.0;
	return normal * inversesqrt(max(dot(normal, normal), 0.0001));
}

// Computes a geometry-aware smoothed color base AND a macro smoothed normal
// (suppressing micro normal-map grit on floors/ceilings so cel bands follow 3D form cleanly).
void geometry_aware_base_and_normal(
	vec2 uv, vec3 center_color, float center_depth, vec3 center_normal,
	vec2 inv_size, mat4 inv_proj, out vec3 out_base, out vec3 out_macro_normal
) {
	float fade = 1.0 - smoothstep(smooth_fade_start, smooth_fade_start + smooth_fade_length, center_depth);
	if (fade <= 0.001) {
		out_base = center_color;
		out_macro_normal = center_normal;
		return;
	}

	float depth_scale = max(center_depth, 0.5);
	vec2 offsets[16] = vec2[](
		vec2(0.45, 0.0), vec2(-0.45, 0.0), vec2(0.0, 0.45), vec2(0.0, -0.45),
		vec2(0.35, 0.35), vec2(-0.35, 0.35), vec2(0.35, -0.35), vec2(-0.35, -0.35),
		vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0),
		vec2(0.75, 0.75), vec2(-0.75, 0.75), vec2(0.75, -0.75), vec2(-0.75, -0.75)
	);

	vec3 accum = center_color;
	vec3 accum_n = center_normal;
	float weight_sum = 1.0;
	float n_weight_sum = 1.0;

	for (int i = 0; i < 16; i++) {
		vec2 sample_uv = uv + offsets[i] * smooth_radius * inv_size;
		float sample_depth = view_depth(sample_uv, inv_proj);
		float rel_depth = abs(sample_depth - center_depth) / depth_scale;
		float w_depth = exp(-rel_depth * rel_depth * 900.0);

		vec3 sample_normal = view_normal(sample_uv);
		float n_dot = max(dot(center_normal, sample_normal), 0.0);
		// Let micro normal-map bump grit smooth cleanly on flat walls/floors while preserving 90-deg corners.
		float w_normal = smoothstep(0.50, 0.88, n_dot);

		float w = w_depth * w_normal;
		accum += textureLod(scene_color, sample_uv, 0.0).rgb * w;
		weight_sum += w;

		// Macro normal averages across continuous depth surfaces to filter out bump-map grit.
		float wn = w_depth * smoothstep(0.45, 0.85, n_dot);
		accum_n += sample_normal * wn;
		n_weight_sum += wn;
	}

	out_base = mix(center_color, accum / max(weight_sum, 0.0001), fade);
	out_macro_normal = normalize(accum_n / max(n_weight_sum, 0.0001));
}

// Depth-aware generalized (and optionally tangent-aligned) 4x4-per-quadrant Kuwahara filter:
// transforms PBR surface noise into flowing gouache brushstrokes without grid stipple or depth bleed.
vec3 apply_kuwahara(vec2 uv, vec3 center_color, float center_depth, vec2 inv_size, mat4 inv_proj) {
	float fade = 1.0 - smoothstep(kuwahara_fade_start, kuwahara_fade_start + kuwahara_fade_length, center_depth);
	if (fade <= 0.001) {
		return center_color;
	}

	vec2 u_axis = vec2(1.0, 0.0);
	vec2 v_axis = vec2(0.0, 1.0);
	if (kuwahara_anisotropy > 0.01) {
		vec2 g_step = inv_size * 1.5;
		float ll = dot(textureLod(scene_color, uv - vec2(g_step.x, 0.0), 0.0).rgb, LUMINANCE);
		float lr = dot(textureLod(scene_color, uv + vec2(g_step.x, 0.0), 0.0).rgb, LUMINANCE);
		float lt = dot(textureLod(scene_color, uv - vec2(0.0, g_step.y), 0.0).rgb, LUMINANCE);
		float lb = dot(textureLod(scene_color, uv + vec2(0.0, g_step.y), 0.0).rgb, LUMINANCE);
		vec2 grad = vec2(lr - ll, lb - lt);
		float g_len = length(grad);
		vec2 tangent = (g_len > 0.002) ? vec2(-grad.y, grad.x) / g_len : vec2(1.0, 0.0);
		vec2 normal_dir = vec2(tangent.y, -tangent.x);
		u_axis = normalize(mix(vec2(1.0, 0.0), tangent, kuwahara_anisotropy)) * mix(1.0, 1.45, kuwahara_anisotropy);
		v_axis = normalize(mix(vec2(0.0, 1.0), normal_dir, kuwahara_anisotropy)) * mix(1.0, 0.65, kuwahara_anisotropy);
	}

	float depth_scale = max(center_depth, 0.5);
	float step_px = kuwahara_radius / 3.0;
	vec2 dirs[4] = vec2[](vec2(-1.0, -1.0), vec2(1.0, -1.0), vec2(-1.0, 1.0), vec2(1.0, 1.0));

	vec3 q_means[4];
	float q_vars[4];
	float best_var = 1e9;
	vec3 fallback_mean = center_color;

	for (int q = 0; q < 4; q++) {
		vec3 sum = vec3(0.0);
		vec3 sum_sq = vec3(0.0);
		for (int x = 0; x <= 3; x++) {
			for (int y = 0; y <= 3; y++) {
				vec2 offset_px = (u_axis * (float(x) * dirs[q].x) + v_axis * (float(y) * dirs[q].y)) * step_px;
				vec2 sample_uv = uv + offset_px * inv_size;
				float sample_depth = view_depth(sample_uv, inv_proj);
				float rel_depth = abs(sample_depth - center_depth) / depth_scale;
				vec3 c = (rel_depth > 0.045) ? center_color : textureLod(scene_color, sample_uv, 0.0).rgb;
				vec3 c_comp = c / (vec3(1.0) + max(c, vec3(0.0)));
				sum += c;
				sum_sq += c_comp * c_comp;
			}
		}
		vec3 mean = sum / 16.0;
		vec3 mean_comp = mean / (vec3(1.0) + max(mean, vec3(0.0)));
		vec3 var_vec = max(sum_sq / 16.0 - mean_comp * mean_comp, vec3(0.0));
		float variance = dot(var_vec, LUMINANCE);
		q_means[q] = mean;
		q_vars[q] = variance;
		if (variance < best_var) {
			best_var = variance;
			fallback_mean = mean;
		}
	}

	// Relative exponential variance weighting: blends tied flat quadrants smoothly (zero stipple)
	// while locking razor-sharp onto the cleanest brush stroke near edges.
	float var_scale = max(best_var * 0.7, 0.000025);
	vec3 weighted_mean = vec3(0.0);
	float total_weight = 0.0;
	for (int q = 0; q < 4; q++) {
		float qw = exp(-clamp((q_vars[q] - best_var) / var_scale, 0.0, 20.0) * 2.8);
		weighted_mean += q_means[q] * qw;
		total_weight += qw;
	}

	vec3 painted_mean = (total_weight > 0.0001) ? (weighted_mean / total_weight) : fallback_mean;

	// Preserve fine typography (EXIT, CLAIMS, terminal text)
	vec3 diff = abs(center_color - painted_mean) / max(painted_mean + vec3(0.08), vec3(0.08));
	float text_keep = smoothstep(edge_detail_guard, edge_detail_guard + 0.35, dot(diff, LUMINANCE));
	float eff = kuwahara_strength * fade * (1.0 - 0.65 * text_keep);
	return mix(center_color, painted_mean, eff);
}

vec3 apply_sharpen(vec2 uv, vec3 center_color, float center_depth, vec2 inv_size, mat4 inv_proj) {
	vec2 h = vec2(inv_size.x, 0.0);
	vec2 v = vec2(0.0, inv_size.y);
	float depth_scale = max(center_depth, 0.5);

	float dl = abs(view_depth(uv - h, inv_proj) - center_depth) / depth_scale;
	float dr = abs(view_depth(uv + h, inv_proj) - center_depth) / depth_scale;
	float dt = abs(view_depth(uv - v, inv_proj) - center_depth) / depth_scale;
	float db = abs(view_depth(uv + v, inv_proj) - center_depth) / depth_scale;
	float edge_guard = 1.0 - smoothstep(0.008, 0.03, max(max(dl, dr), max(dt, db)));

	vec3 cl = textureLod(scene_color, uv - h, 0.0).rgb;
	vec3 cr = textureLod(scene_color, uv + h, 0.0).rgb;
	vec3 ct = textureLod(scene_color, uv - v, 0.0).rgb;
	vec3 cb = textureLod(scene_color, uv + v, 0.0).rgb;

	vec3 avg = 0.25 * (cl + cr + ct + cb);
	vec3 detail = center_color - avg;
	float lum = max(dot(center_color, LUMINANCE), 0.02);
	float max_delta = sharpen_clamp * max(lum, 0.15);
	detail = clamp(detail, vec3(-max_delta), vec3(max_delta));

	return max(center_color + detail * sharpen_strength * edge_guard, vec3(0.0));
}

// Smooth surface flattening + gentle luminance S-curve shaping without slicing grime into blotches.
vec3 apply_surface_and_toon(vec3 detail_color, vec3 base_color, float is_sky) {
	vec3 work_color = detail_color;
	if (smooth_enabled && smooth_strength > 0.0 && is_sky < 0.5) {
		vec3 detail_ratio = clamp(detail_color / max(base_color, vec3(0.004)), vec3(0.25), vec3(2.5));
		float contrast_mag = length(detail_ratio - vec3(1.0));
		float keep = mix(detail_retention, 1.0, smoothstep(edge_detail_guard, edge_detail_guard + 0.35, contrast_mag));
		vec3 flattened = base_color * mix(vec3(1.0), detail_ratio, keep);
		work_color = mix(detail_color, flattened, smooth_strength);
	}

	if (!toon_enabled || toon_strength <= 0.001) {
		return work_color;
	}

	float eff_strength = toon_strength * mix(1.0, sky_toon_factor, is_sky);
	if (eff_strength <= 0.001) {
		return work_color;
	}

	float ref_lum = (smooth_enabled && smooth_strength > 0.0 && is_sky < 0.5)
			? mix(max(dot(work_color, LUMINANCE), 0.00001), max(dot(base_color, LUMINANCE), 0.00001), smooth_strength)
			: max(dot(work_color, LUMINANCE), 0.00001);

	float light_ev = log2(ref_lum);
	float band_width = (toon_bright_ev - toon_dark_ev) / float(toon_steps - 1);
	float band = clamp((light_ev - toon_dark_ev) / band_width, 0.0, float(toon_steps - 1));
	float half_softness = min(0.5, max(0.5 * toon_softness, fwidth(band)));
	float soft_step = smoothstep(0.5 - half_softness, 0.5 + half_softness, fract(band));
	float stepped_ev = toon_dark_ev + (floor(band) + soft_step) * band_width;

	float clipped_ev = clamp(light_ev, toon_dark_ev, toon_bright_ev);
	return work_color * exp2((stepped_ev - clipped_ev) * eff_strength);
}

// True 3D geometric normal cel-shading + roughness-gated anime/comic specular + optional comic halftone:
// gives suitcases, props, vehicles, and walls crisp stylized form shading, completely immune to texture noise.
vec3 apply_normal_cel_shading(
	vec3 color, vec2 uv, float raw_depth, float center_depth, vec3 macro_view_normal,
	vec2 frag_xy, mat4 inv_proj, mat4 inv_view
) {
	vec3 world_n = normalize((inv_view * vec4(macro_view_normal, 0.0)).xyz);
	vec3 key_dir = normalize(cel_key_dir);
	float ndotl = clamp(dot(world_n, key_dir) * 0.5 + 0.5 + cel_band_bias, 0.0, 1.0);

	float bands = float(cel_normal_bands - 1);
	float scaled = ndotl * bands;
	float step_val = smoothstep(0.5 - cel_normal_softness, 0.5 + cel_normal_softness, fract(scaled));
	float cel = (floor(scaled) + step_val) / bands;

	float shadow_mask = 1.0 - smoothstep(0.15, 0.65, cel);
	float lit_mask = smoothstep(0.55, 0.92, cel);

	float lum = dot(color, LUMINANCE);
	float headroom = 1.0 - smoothstep(0.45, 1.15, lum);
	// Avoid crushing already-dark interior ceilings/alcoves to pitch black under strong cel shadow gain.
	float dark_guard = smoothstep(0.015, 0.14, lum);

	vec3 tinted = color;
	if (cel_shadow_chroma_boost > 0.0) {
		tinted = max(mix(vec3(lum), tinted, 1.0 + cel_shadow_chroma_boost * shadow_mask), vec3(0.0));
	}

	vec3 shadow_mul = mix(vec3(1.0), cel_shadow_tint.rgb, shadow_mask * cel_shadow_tint_strength);
	vec3 lit_mul = mix(vec3(1.0), cel_lit_tint.rgb * (1.0 + cel_lit_boost * headroom), lit_mask);
	float eff_shadow_gain = mix(0.86, cel_shadow_gain, dark_guard);
	float shade_gain = mix(eff_shadow_gain, mix(1.0, cel_lit_gain, headroom * 0.80 + 0.20), cel);

	vec3 cel_result = tinted * shadow_mul * lit_mul * shade_gain;

	if (cel_specular_strength > 0.001) {
		float roughness = textureLod(scene_normals, uv, 0.0).a;
		float gloss_mask = 1.0 - smoothstep(0.28, 0.64, roughness);
		if (gloss_mask > 0.001) {
			vec3 view_pos = view_position_from_raw(uv, raw_depth, inv_proj);
			vec3 world_view_dir = normalize((inv_view * vec4(-view_pos, 0.0)).xyz);
			vec3 half_dir = normalize(key_dir + world_view_dir);
			float ndoth = clamp(dot(world_n, half_dir), 0.0, 1.0);
			float spec_step = smoothstep(cel_specular_threshold - 0.02, cel_specular_threshold + 0.02, ndoth);
			float spec = spec_step * lit_mask * gloss_mask * headroom * cel_specular_strength;
			cel_result += mix(vec3(1.0), cel_lit_tint.rgb, 0.45) * (spec * 0.48);
		}
	}

	if (cel_halftone_strength > 0.001 && shadow_mask > 0.05) {
		float ht_fade = 1.0 - smoothstep(9.0, 16.0, center_depth);
		if (ht_fade > 0.001) {
			float s = 0.70710678;
			vec2 rot_px = vec2(frag_xy.x * s - frag_xy.y * s, frag_xy.x * s + frag_xy.y * s);
			vec2 cell = fract(rot_px / cel_halftone_scale) - 0.5;
			float dot_mask = 1.0 - smoothstep(0.19, 0.34, length(cell));
			cel_result *= 1.0 - dot_mask * shadow_mask * cel_halftone_strength * ht_fade;
		}
	}

	return mix(color, cel_result, cel_normal_strength);
}

vec3 apply_rim_light(vec3 color, vec2 uv, float raw_depth, float center_depth, vec3 center_normal, mat4 inv_proj, mat4 inv_view) {
	float fade = 1.0 - smoothstep(rim_fade_start, rim_fade_start + rim_fade_length, center_depth);
	if (fade <= 0.001) {
		return color;
	}

	float lum = dot(color, LUMINANCE);
	float headroom = 1.0 - smoothstep(0.32, 0.78, lum);
	float lit_gate = smoothstep(0.02, 0.14, lum);
	if (headroom * lit_gate <= 0.001) {
		return color;
	}

	vec3 view_pos = view_position_from_raw(uv, raw_depth, inv_proj);
	vec3 view_dir = normalize(-view_pos);
	float ndotv = clamp(dot(center_normal, view_dir), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, rim_power);

	vec3 world_normal = normalize((inv_view * vec4(center_normal, 0.0)).xyz);
	float up_bias = mix(0.25, 1.0, clamp(world_normal.y * 0.5 + 0.5, 0.0, 1.0));

	float rim = fresnel * up_bias * lit_gate * headroom;
	if (rim_step_threshold > 0.01) {
		rim = smoothstep(rim_step_threshold - 0.08, rim_step_threshold + 0.08, rim);
	}

	return color + rim_color.rgb * (rim * rim_strength * fade * 0.24);
}

float depth_break(float center, float first, float second) {
	float jump = max(max(first, second) - center, 0.0);
	float slope = max(center - min(first, second), 0.0);
	return max(jump - 1.25 * slope, 0.0);
}

float normal_break(vec3 center, vec2 uv, float relative_depth_gap) {
	float same_surface = 1.0 - smoothstep(depth_threshold, 3.0 * depth_threshold, relative_depth_gap);
	return (1.0 - dot(center, view_normal(uv))) * same_surface;
}

float outline_mask(vec2 uv, float center_depth, vec3 center_normal, vec2 pixel, mat4 inverse_projection) {
	float fade = 1.0 - smoothstep(outline_fade_start, outline_fade_start + outline_fade_length, center_depth);
	if (fade <= 0.0) {
		return 0.0;
	}

	vec2 horizontal = vec2(pixel.x, 0.0);
	vec2 vertical = vec2(0.0, pixel.y);
	float left = view_depth(uv - horizontal, inverse_projection);
	float right = view_depth(uv + horizontal, inverse_projection);
	float top = view_depth(uv - vertical, inverse_projection);
	float bottom = view_depth(uv + vertical, inverse_projection);
	float depth_scale = max(center_depth, 0.5);
	float depth_edge = max(depth_break(center_depth, left, right), depth_break(center_depth, top, bottom));

	if (outline_width > 1.35) {
		vec2 diag_a = pixel * 0.707;
		vec2 diag_b = vec2(pixel.x, -pixel.y) * 0.707;
		float d1 = view_depth(uv - diag_a, inverse_projection);
		float d2 = view_depth(uv + diag_a, inverse_projection);
		float d3 = view_depth(uv - diag_b, inverse_projection);
		float d4 = view_depth(uv + diag_b, inverse_projection);
		depth_edge = max(depth_edge, max(depth_break(center_depth, d1, d2), depth_break(center_depth, d3, d4)));
	}

	float silhouette = smoothstep(depth_threshold, 2.5 * depth_threshold, depth_edge / depth_scale);

	float crease = 0.0;
	if (crease_strength > 0.0 && silhouette < 1.0) {
		float horizontal_edge = max(
			normal_break(center_normal, uv - horizontal, abs(center_depth - left) / depth_scale),
			normal_break(center_normal, uv + horizontal, abs(center_depth - right) / depth_scale)
		);
		float vertical_edge = max(
			normal_break(center_normal, uv - vertical, abs(center_depth - top) / depth_scale),
			normal_break(center_normal, uv + vertical, abs(center_depth - bottom) / depth_scale)
		);
		crease = smoothstep(normal_threshold, normal_threshold + 0.20, max(horizontal_edge, vertical_edge));
	}
	return max(silhouette, crease * crease_strength) * fade;
}

vec3 grade_color(vec3 color) {
	float light = dot(color, LUMINANCE);
	if (highlight_rolloff > 0.0 && light > highlight_knee) {
		float compressed = highlight_knee + (light - highlight_knee) / (1.0 + (light - highlight_knee) * highlight_rolloff);
		color *= compressed / max(light, 0.0001);
		light = compressed;
	}

	float max_c = max(color.r, max(color.g, color.b));
	float min_c = min(color.r, min(color.g, color.b));
	float chroma = (max_c - min_c) / max(max_c, 0.0001);
	float sat = grade_saturation + grade_vibrance * (1.0 - chroma);
	vec3 saturated = max(mix(vec3(light), color, max(sat, 0.0)), vec3(0.0));
	float gain = pow(max(light, 0.0001) / 0.18, grade_contrast - 1.0) * exp2(grade_exposure);
	vec3 tint = mix(shadow_tint.rgb, highlight_tint.rgb, smoothstep(0.035, 0.48, light));
	vec3 graded = saturated * gain * mix(vec3(1.0), tint, tint_strength);
	return max(graded + vec3(black_lift), vec3(0.0));
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	if (style_mix <= 0.0) {
		discard;
	}

	vec3 original = textureLod(scene_color, SCREEN_UV, 0.0).rgb;
	float raw_depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	float is_sky = step(raw_depth, 0.000005);
	float center_depth = view_depth_from_raw(raw_depth, INV_PROJECTION_MATRIX);
	vec3 center_normal = view_normal(SCREEN_UV);
	vec2 inv_size = 1.0 / VIEWPORT_SIZE;

	vec3 styled = original;

	if (kuwahara_enabled && kuwahara_strength > 0.0 && is_sky < 0.5) {
		styled = apply_kuwahara(SCREEN_UV, styled, center_depth, inv_size, INV_PROJECTION_MATRIX);
	}

	vec3 base_field = styled;
	vec3 macro_normal = center_normal;
	if ((smooth_enabled || cel_normal_enabled) && is_sky < 0.5) {
		geometry_aware_base_and_normal(
			SCREEN_UV, styled, center_depth, center_normal, inv_size, INV_PROJECTION_MATRIX,
			base_field, macro_normal
		);
	}

	if (sharpen_enabled && sharpen_strength > 0.0 && is_sky < 0.5) {
		styled = apply_sharpen(SCREEN_UV, styled, center_depth, inv_size, INV_PROJECTION_MATRIX);
	}

	styled = apply_surface_and_toon(styled, base_field, is_sky);

	if (cel_normal_enabled && cel_normal_strength > 0.0 && is_sky < 0.5) {
		styled = apply_normal_cel_shading(
			styled, SCREEN_UV, raw_depth, center_depth, macro_normal,
			FRAGCOORD.xy, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX
		);
	}
	if (grade_enabled) {
		styled = grade_color(styled);
	}
	if (rim_enabled && rim_strength > 0.0 && is_sky < 0.5) {
		styled = apply_rim_light(styled, SCREEN_UV, raw_depth, center_depth, macro_normal, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	}
	if (outline_enabled && outline_strength > 0.0 && is_sky < 0.5) {
		vec2 pixel = outline_width * inv_size;
		float ink = outline_mask(SCREEN_UV, center_depth, center_normal, pixel, INV_PROJECTION_MATRIX);
		vec3 surface_ink = clamp(styled, vec3(0.0), vec3(1.0)) * 0.12;
		vec3 base_ink = mix(outline_color.rgb, surface_ink, outline_tint_mix);
		vec3 ink_color = base_ink * smoothstep(0.0, 0.07, dot(styled, LUMINANCE));
		styled = mix(styled, ink_color, ink * outline_strength * outline_color.a);
	}
	if (vignette_enabled && vignette_strength > 0.0) {
		float radius = length(SCREEN_UV * 2.0 - 1.0);
		float edge = smoothstep(vignette_radius, vignette_radius + vignette_feather, radius);
		styled *= 1.0 - edge * vignette_strength;
	}
	if (grain_strength > 0.0) {
		float n = hash12(FRAGCOORD.xy + fract(TIME * 17.3) * 100.0) - 0.5;
		styled = max(styled + vec3(n * grain_strength), vec3(0.0));
	}

	ALBEDO = mix(original, styled, style_mix);
	ALPHA = 1.0;
}
