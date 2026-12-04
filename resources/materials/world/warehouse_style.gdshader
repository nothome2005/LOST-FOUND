shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_test_disabled, depth_draw_never,
		shadows_disabled, ambient_light_disabled;

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D scene_normals : hint_normal_roughness_texture, repeat_disable, filter_nearest;

group_uniforms Style;
uniform float style_mix : hint_range(0.0, 1.0, 0.01) = 1.0;

group_uniforms Outline;
uniform bool outline_enabled = true;
uniform vec4 outline_color : source_color = vec4(0.14, 0.09, 0.06, 1.0);
uniform float outline_tint_mix : hint_range(0.0, 1.0, 0.01) = 0.55;
uniform int outline_width : hint_range(1, 4, 1) = 1;
uniform float outline_strength : hint_range(0.0, 1.0, 0.01) = 0.75;
uniform float depth_threshold : hint_range(0.001, 0.15, 0.001) = 0.016;
uniform float normal_threshold : hint_range(0.02, 0.8, 0.01) = 0.17;
uniform float crease_strength : hint_range(0.0, 1.0, 0.01) = 0.55;
uniform float outline_fade_start : hint_range(0.0, 80.0, 0.5) = 9.0;
uniform float outline_fade_length : hint_range(0.5, 80.0, 0.5) = 15.0;

group_uniforms Toon;
uniform bool toon_enabled = true;
uniform int toon_steps : hint_range(2, 12, 1) = 6;
uniform float toon_strength : hint_range(0.0, 1.0, 0.01) = 0.52;
uniform float toon_softness : hint_range(0.02, 1.0, 0.01) = 0.42;
uniform float toon_dark_ev : hint_range(-10.0, -2.0, 0.1) = -6.0;
uniform float toon_bright_ev : hint_range(-1.0, 4.0, 0.1) = 0.5;

group_uniforms Grade;
uniform bool grade_enabled = true;
uniform float grade_exposure : hint_range(-2.0, 2.0, 0.01) = 0.0;
uniform float grade_contrast : hint_range(0.5, 1.6, 0.01) = 1.0;
uniform float grade_saturation : hint_range(0.0, 1.8, 0.01) = 1.0;
uniform vec4 shadow_tint : source_color = vec4(1.0);
uniform vec4 highlight_tint : source_color = vec4(1.0);
uniform float tint_strength : hint_range(0.0, 1.0, 0.01) = 0.0;

group_uniforms Vignette;
uniform bool vignette_enabled = true;
uniform float vignette_strength : hint_range(0.0, 0.8, 0.01) = 0.22;
uniform float vignette_radius : hint_range(0.0, 1.0, 0.01) = 0.55;
uniform float vignette_feather : hint_range(0.05, 1.4, 0.01) = 0.72;
group_uniforms;

const vec3 LUMINANCE = vec3(0.2126, 0.7152, 0.0722);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float view_depth(vec2 uv, mat4 inverse_projection) {
	// In Godot's reversed-Z Forward+ buffer, zero is the far plane.
	// Rows 2 and 3 of inverse_projection have zero X/Y terms for both
	// perspective (including frustum-shifted) and orthographic cameras.
	float depth = textureLod(scene_depth, uv, 0.0).r;
	float view_z = inverse_projection[2][2] * depth + inverse_projection[3][2];
	float view_w = inverse_projection[2][3] * depth + inverse_projection[3][3];
	return -view_z / max(view_w, 0.000001);
}

float depth_break(float center, float first, float second) {
	// Subtract the local slope to keep ink off continuous surfaces at grazing angles.
	float jump = max(max(first, second) - center, 0.0);
	float slope = max(center - min(first, second), 0.0);
	return max(jump - 1.25 * slope, 0.0);
}

vec3 view_normal(vec2 uv) {
	vec3 normal = textureLod(scene_normals, uv, 0.0).xyz * 2.0 - 1.0;
	return normal * inversesqrt(max(dot(normal, normal), 0.0001));
}

float normal_break(vec3 center, vec2 uv, float relative_depth_gap) {
	float same_surface = 1.0 - smoothstep(depth_threshold, 3.0 * depth_threshold, relative_depth_gap);
	return (1.0 - dot(center, view_normal(uv))) * same_surface;
}

float outline_mask(vec2 uv, vec2 pixel, mat4 inverse_projection) {
	float center = view_depth(uv, inverse_projection);
	float fade = 1.0 - smoothstep(outline_fade_start, outline_fade_start + outline_fade_length, center);
	if (fade <= 0.0) {
		return 0.0;
	}

	vec2 horizontal = vec2(pixel.x, 0.0);
	vec2 vertical = vec2(0.0, pixel.y);
	float left = view_depth(uv - horizontal, inverse_projection);
	float right = view_depth(uv + horizontal, inverse_projection);
	float top = view_depth(uv - vertical, inverse_projection);
	float bottom = view_depth(uv + vertical, inverse_projection);
	float depth_scale = max(center, 0.5);
	float depth_edge = max(depth_break(center, left, right), depth_break(center, top, bottom));
	float silhouette = smoothstep(depth_threshold, 2.5 * depth_threshold, depth_edge / depth_scale);

	float crease = 0.0;
	if (crease_strength > 0.0 && silhouette < 1.0) {
		vec3 normal = view_normal(uv);
		float horizontal_edge = max(
			normal_break(normal, uv - horizontal, abs(center - left) / depth_scale),
			normal_break(normal, uv + horizontal, abs(center - right) / depth_scale)
		);
		float vertical_edge = max(
			normal_break(normal, uv - vertical, abs(center - top) / depth_scale),
			normal_break(normal, uv + vertical, abs(center - bottom) / depth_scale)
		);
		crease = smoothstep(normal_threshold, normal_threshold + 0.18, max(horizontal_edge, vertical_edge));
	}
	return max(silhouette, crease * crease_strength) * fade;
}

vec3 toon_color(vec3 color) {
	float light = max(dot(color, LUMINANCE), 0.00001);
	float light_ev = log2(light);
	float band_width = (toon_bright_ev - toon_dark_ev) / float(toon_steps - 1);
	float band = clamp((light_ev - toon_dark_ev) / band_width, 0.0, float(toon_steps - 1));
	float half_softness = min(0.5, max(0.5 * toon_softness, fwidth(band)));
	float soft_step = smoothstep(0.5 - half_softness, 0.5 + half_softness, fract(band));
	float stepped_ev = toon_dark_ev + (floor(band) + soft_step) * band_width;
	// Keep HDR detail above and below the banded range.
	float clipped_ev = clamp(light_ev, toon_dark_ev, toon_bright_ev);
	return color * exp2((stepped_ev - clipped_ev) * toon_strength);
}

vec3 grade_color(vec3 color) {
	float light = dot(color, LUMINANCE);
	vec3 saturated = max(mix(vec3(light), color, grade_saturation), vec3(0.0));
	float gain = pow(max(light, 0.0001) / 0.18, grade_contrast - 1.0) * exp2(grade_exposure);
	vec3 tint = mix(shadow_tint.rgb, highlight_tint.rgb, smoothstep(0.035, 0.48, light));
	return saturated * gain * mix(vec3(1.0), tint, tint_strength);
}

void fragment() {
	if (style_mix <= 0.0 || !(outline_enabled || toon_enabled || grade_enabled || vignette_enabled)) {
		discard;
	}

	vec3 original = textureLod(scene_color, SCREEN_UV, 0.0).rgb;
	vec3 styled = original;
	if (toon_enabled && toon_strength > 0.0) {
		styled = toon_color(styled);
	}
	if (grade_enabled) {
		styled = grade_color(styled);
	}
	if (outline_enabled && outline_strength > 0.0) {
		vec2 pixel = float(outline_width) / VIEWPORT_SIZE;
		float ink = outline_mask(SCREEN_UV, pixel, INV_PROJECTION_MATRIX);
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

	ALBEDO = mix(original, styled, style_mix);
	ALPHA = 1.0;
}
