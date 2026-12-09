shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform sampler2D mask_tex : hint_default_black, filter_linear, repeat_disable;

uniform vec4 outline_color : source_color = vec4(0.72, 0.98, 0.38, 0.95);
uniform float outline_width : hint_range(1.0, 8.0, 0.5) = 2.5;
uniform float glow_width : hint_range(0.0, 10.0, 0.5) = 3.0;
uniform float glow_strength : hint_range(0.0, 1.0, 0.05) = 0.28;
uniform float pulse_speed : hint_range(0.0, 8.0, 0.1) = 2.4;
uniform float pulse_amount : hint_range(0.0, 0.4, 0.01) = 0.08;

const vec2 RING_DIRS[8] = vec2[8](
	vec2(1.0, 0.0),
	vec2(-1.0, 0.0),
	vec2(0.0, 1.0),
	vec2(0.0, -1.0),
	vec2(0.70710678, 0.70710678),
	vec2(-0.70710678, 0.70710678),
	vec2(0.70710678, -0.70710678),
	vec2(-0.70710678, -0.70710678)
);

void fragment() {
	float center = textureLod(mask_tex, UV, 0.0).a;
	// Discard interior pixels immediately so only the outer contour is shaded.
	if (center > 0.98) {
		discard;
	}

	vec2 px = SCREEN_PIXEL_SIZE;
	float max_core = 0.0;

	// Inner 4 cardinal taps prevent thin parts (handles, straps) from being skipped.
	vec2 inner_step = px * (outline_width * 0.5);
	max_core = max(max_core, textureLod(mask_tex, UV + vec2(inner_step.x, 0.0), 0.0).a);
	max_core = max(max_core, textureLod(mask_tex, UV - vec2(inner_step.x, 0.0), 0.0).a);
	max_core = max(max_core, textureLod(mask_tex, UV + vec2(0.0, inner_step.y), 0.0).a);
	max_core = max(max_core, textureLod(mask_tex, UV - vec2(0.0, inner_step.y), 0.0).a);

	// Outer 8-direction ring for smooth, rounded outer silhouette corners.
	vec2 outer_step = px * outline_width;
	for (int i = 0; i < 8; i++) {
		max_core = max(max_core, textureLod(mask_tex, UV + RING_DIRS[i] * outer_step, 0.0).a);
	}

	float glow = 0.0;
	if (glow_width > 0.0 && glow_strength > 0.0) {
		vec2 glow_step = px * (outline_width + glow_width * 0.65);
		float glow_acc = 0.0;
		glow_acc += textureLod(mask_tex, UV + RING_DIRS[4] * glow_step, 0.0).a;
		glow_acc += textureLod(mask_tex, UV + RING_DIRS[5] * glow_step, 0.0).a;
		glow_acc += textureLod(mask_tex, UV + RING_DIRS[6] * glow_step, 0.0).a;
		glow_acc += textureLod(mask_tex, UV + RING_DIRS[7] * glow_step, 0.0).a;
		glow = smoothstep(0.0, 0.9, glow_acc * 0.5) * glow_strength;
	}

	float outside_mask = 1.0 - center;
	float core = smoothstep(0.15, 0.65, max_core);
	float alpha = max(core, glow) * outside_mask;
	if (alpha <= 0.002) {
		discard;
	}

	float pulse = 1.0 - pulse_amount * (0.5 - 0.5 * cos(TIME * pulse_speed));
	COLOR = vec4(outline_color.rgb, outline_color.a * alpha * pulse);
}
