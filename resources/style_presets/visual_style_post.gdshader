shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_test_disabled, depth_draw_never,
		shadows_disabled, ambient_light_disabled;

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D scene_normals : hint_normal_roughness_texture, repeat_disable, filter_nearest;

group_uniforms Style;
uniform float style_mix : hint_range(0.0, 1.0, 0.01) = 1.0;

group_uniforms SurfaceSmooth;
uniform bool smooth_enabled = false;
uniform float smooth_strength : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float smooth_radius : hint_range(1.0, 4.0, 0.25) = 2.0;
uniform float smooth_color_sigma : hint_range(0.02, 0.6, 0.01) = 0.16;
uniform float smooth_fade_start : hint_range(2.0, 60.0, 0.5) = 14.0;
uniform float smooth_fade_length : hint_range(1.0, 60.0, 0.5) = 18.0;

group_uniforms Sharpen;
uniform bool sharpen_enabled = false;
uniform float sharpen_strength : hint_range(0.0, 1.5, 0.01) = 0.0;
uniform float sharpen_clamp : hint_range(0.02, 0.4, 0.01) = 0.12;

group_uniforms Toon;
uniform bool toon_enabled = false;
uniform int toon_steps : hint_range(2, 12, 1) = 4;
uniform float toon_strength : hint_range(0.0, 1.0, 0.01) = 0.85;
uniform float toon_softness : hint_range(0.01, 1.0, 0.01) = 0.10;
uniform float toon_dark_ev : hint_range(-10.0, -2.0, 0.1) = -5.5;
uniform float toon_bright_ev : hint_range(-1.0, 4.0, 0.1) = 0.8;
uniform vec4 cel_shadow_tint : source_color = vec4(0.62, 0.68, 0.98, 1.0);
uniform float cel_shadow_tint_strength : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float cel_shadow_chroma_boost : hint_range(0.0, 0.8, 0.01) = 0.0;
uniform float cel_highlight_pop : hint_range(0.0, 0.6, 0.01) = 0.0;
uniform float sky_toon_factor : hint_range(0.0, 1.0, 0.01) = 0.15;

group_uniforms RimLight;
uniform bool rim_enabled = false;
uniform vec4 rim_color : source_color = vec4(1.0, 0.96, 0.88, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform float rim_power : hint_range(1.5, 8.0, 0.1) = 3.5;
uniform float rim_step_threshold : hint_range(0.0, 0.95, 0.01) = 0.45;
uniform float rim_fade_start : hint_range(1.0, 40.0, 0.5) = 8.0;
uniform float rim_fade_length : hint_range(1.0, 40.0, 0.5) = 12.0;

group_uniforms Hatching;
uniform bool hatch_enabled = false;
uniform float hatch_strength : hint_range(0.0, 0.8, 0.01) = 0.0;
uniform float hatch_density : hint_range(2.0, 12.0, 0.5) = 5.0;
uniform float hatch_threshold : hint_range(0.02, 0.35, 0.01) = 0.12;
uniform vec4 hatch_color : source_color = vec4(0.10, 0.07, 0.08, 1.0);

group_uniforms Outline;
uniform bool outline_enabled = false;
uniform vec4 outline_color : source_color = vec4(0.10, 0.07, 0.06, 1.0);
uniform float outline_tint_mix : hint_range(0.0, 1.0, 0.01) = 0.55;
uniform float outline_width : hint_range(0.5, 3.5, 0.25) = 1.0;
uniform float outline_strength : hint_range(0.0, 1.0, 0.01) = 0.75;
uniform float depth_threshold : hint_range(0.001, 0.15, 0.001) = 0.016;
uniform float normal_threshold : hint_range(0.02, 0.8, 0.01) = 0.17;
uniform float crease_strength : hint_range(0.0, 1.0, 0.01) = 0.55;
uniform float outline_fade_start : hint_range(0.0, 80.0, 0.5) = 9.0;
uniform float outline_fade_length : hint_range(0.5, 80.0, 0.5) = 15.0;

group_uniforms Grade;
uniform bool grade_enabled = true;
uniform float grade_exposure : hint_range(-2.0, 2.0, 0.01) = 0.0;
uniform float grade_contrast : hint_range(0.5, 1.6, 0.01) = 1.0;
uniform float grade_saturation : hint_range(0.0, 1.8, 0.01) = 1.0;
uniform float grade_vibrance : hint_range(-0.5, 0.8, 0.01) = 0.0;
uniform float black_lift : hint_range(-0.04, 0.06, 0.002) = 0.0;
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

vec3 compress_color(vec3 color) {
	return color / (vec3(1.0) + max(color, vec3(0.0)));
}

vec3 bilateral_smooth(vec2 uv, vec3 center_color, float center_depth, vec3 center_normal, vec2 inv_size, mat4 inv_proj) {
	float fade = 1.0 - smoothstep(smooth_fade_start, smooth_fade_start + smooth_fade_length, center_depth);
	if (fade <= 0.001) {
		return center_color;
	}

	vec3 center_comp = compress_color(center_color);
	float inv_sigma2 = 1.0 / max(2.0 * smooth_color_sigma * smooth_color_sigma, 0.0002);
	float depth_scale = max(center_depth, 0.5);

	vec2 offsets[12] = vec2[](
		vec2(0.5, 0.0), vec2(-0.5, 0.0), vec2(0.0, 0.5), vec2(0.0, -0.5),
		vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0),
		vec2(0.707, 0.707), vec2(-0.707, 0.707), vec2(0.707, -0.707), vec2(-0.707, -0.707)
	);

	vec3 accum = center_color;
	float weight_sum = 1.0;

	for (int i = 0; i < 12; i++) {
		vec2 sample_uv = uv + offsets[i] * smooth_radius * inv_size;
		float sample_depth = view_depth(sample_uv, inv_proj);
		float rel_depth = abs(sample_depth - center_depth) / depth_scale;
		float w_depth = exp(-rel_depth * rel_depth * 600.0);

		vec3 sample_normal = view_normal(sample_uv);
		float n_dot = max(dot(center_normal, sample_normal), 0.0);
		float w_normal = pow(n_dot, 5.0);

		vec3 sample_color = textureLod(scene_color, sample_uv, 0.0).rgb;
		vec3 diff = compress_color(sample_color) - center_comp;
		float w_color = exp(-dot(diff, diff) * inv_sigma2);

		float w = w_depth * w_normal * w_color;
		accum += sample_color * w;
		weight_sum += w;
	}

	return mix(center_color, accum / max(weight_sum, 0.0001), smooth_strength * fade);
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

vec3 toon_color(vec3 color, float is_sky) {
	float eff_strength = toon_strength * mix(1.0, sky_toon_factor, is_sky);
	if (eff_strength <= 0.001) {
		return color;
	}

	float light = max(dot(color, LUMINANCE), 0.00001);
	float light_ev = log2(light);
	float band_width = (toon_bright_ev - toon_dark_ev) / float(toon_steps - 1);
	float band = clamp((light_ev - toon_dark_ev) / band_width, 0.0, float(toon_steps - 1));
	float half_softness = min(0.5, max(0.5 * toon_softness, fwidth(band)));
	float soft_step = smoothstep(0.5 - half_softness, 0.5 + half_softness, fract(band));
	float stepped_ev = toon_dark_ev + (floor(band) + soft_step) * band_width;

	float clipped_ev = clamp(light_ev, toon_dark_ev, toon_bright_ev);
	vec3 result = color * exp2((stepped_ev - clipped_ev) * eff_strength);

	if (is_sky < 0.5) {
		float band_norm = clamp((stepped_ev - toon_dark_ev) / max(toon_bright_ev - toon_dark_ev, 0.001), 0.0, 1.0);
		float shadow_factor = 1.0 - smoothstep(0.05, 0.52, band_norm);

		if (cel_shadow_chroma_boost > 0.0) {
			float res_lum = dot(result, LUMINANCE);
			result = max(mix(vec3(res_lum), result, 1.0 + cel_shadow_chroma_boost * shadow_factor), vec3(0.0));
		}
		if (cel_shadow_tint_strength > 0.0) {
			result *= mix(vec3(1.0), cel_shadow_tint.rgb, shadow_factor * cel_shadow_tint_strength);
		}
		if (cel_highlight_pop > 0.0) {
			float hi_factor = smoothstep(0.78, 0.94, band_norm);
			result *= 1.0 + hi_factor * cel_highlight_pop;
		}
	}

	return result;
}

vec3 apply_rim_light(vec3 color, vec2 uv, float raw_depth, float center_depth, vec3 center_normal, mat4 inv_proj, mat4 inv_view) {
	float fade = 1.0 - smoothstep(rim_fade_start, rim_fade_start + rim_fade_length, center_depth);
	if (fade <= 0.001) {
		return color;
	}

	vec3 view_pos = view_position_from_raw(uv, raw_depth, inv_proj);
	vec3 view_dir = normalize(-view_pos);
	float ndotv = clamp(dot(center_normal, view_dir), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, rim_power);

	vec3 world_normal = normalize((inv_view * vec4(center_normal, 0.0)).xyz);
	float up_bias = mix(0.35, 1.0, clamp(world_normal.y * 0.5 + 0.5, 0.0, 1.0));
	float lum = dot(color, LUMINANCE);
	float lit_gate = smoothstep(0.015, 0.16, lum);

	float rim = fresnel * up_bias * lit_gate;
	if (rim_step_threshold > 0.01) {
		rim = smoothstep(rim_step_threshold - 0.06, rim_step_threshold + 0.06, rim);
	}

	return color + rim_color.rgb * (rim * rim_strength * fade * 0.45);
}

vec3 apply_hatching(vec3 color, vec2 frag_coord, float center_depth) {
	float fade = 1.0 - smoothstep(outline_fade_start, outline_fade_start + outline_fade_length, center_depth);
	if (fade <= 0.001) {
		return color;
	}

	float lum = dot(color, LUMINANCE);
	float shadow_mask = 1.0 - smoothstep(hatch_threshold * 0.25, hatch_threshold, lum);
	if (shadow_mask <= 0.001) {
		return color;
	}

	float diag1 = abs(fract((frag_coord.x + frag_coord.y) / hatch_density) - 0.5);
	float line1 = 1.0 - smoothstep(0.08, 0.18, diag1);

	float deep_mask = 1.0 - smoothstep(hatch_threshold * 0.08, hatch_threshold * 0.42, lum);
	float diag2 = abs(fract((frag_coord.x - frag_coord.y) / hatch_density) - 0.5);
	float line2 = (1.0 - smoothstep(0.08, 0.18, diag2)) * deep_mask * 0.7;

	float hatch = clamp(max(line1, line2), 0.0, 1.0) * shadow_mask * fade * hatch_strength;
	return mix(color, hatch_color.rgb, hatch);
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
		crease = smoothstep(normal_threshold, normal_threshold + 0.18, max(horizontal_edge, vertical_edge));
	}
	return max(silhouette, crease * crease_strength) * fade;
}

vec3 grade_color(vec3 color) {
	float light = dot(color, LUMINANCE);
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

	if (smooth_enabled && smooth_strength > 0.0 && is_sky < 0.5) {
		styled = bilateral_smooth(SCREEN_UV, styled, center_depth, center_normal, inv_size, INV_PROJECTION_MATRIX);
	}
	if (sharpen_enabled && sharpen_strength > 0.0 && is_sky < 0.5) {
		styled = apply_sharpen(SCREEN_UV, styled, center_depth, inv_size, INV_PROJECTION_MATRIX);
	}
	if (toon_enabled && toon_strength > 0.0) {
		styled = toon_color(styled, is_sky);
	}
	if (grade_enabled) {
		styled = grade_color(styled);
	}
	if (rim_enabled && rim_strength > 0.0 && is_sky < 0.5) {
		styled = apply_rim_light(styled, SCREEN_UV, raw_depth, center_depth, center_normal, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	}
	if (hatch_enabled && hatch_strength > 0.0 && is_sky < 0.5) {
		styled = apply_hatching(styled, FRAGCOORD.xy, center_depth);
	}
	if (outline_enabled && outline_strength > 0.0 && is_sky < 0.5) {
		vec2 pixel = outline_width * inv_size;
		float ink = outline_mask(SCREEN_UV, center_depth, center_normal, pixel, INV_PROJECTION_MATRIX);
		vec3 surface_ink = clamp(styled, vec3(0.0), vec3(1.0)) * 0.10;
		vec3 base_ink = mix(outline_color.rgb, surface_ink, outline_tint_mix);
		vec3 ink_color = base_ink * smoothstep(0.0, 0.08, dot(styled, LUMINANCE));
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
