shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, ambient_light_disabled;

// Marching dashed rectangular contour highlight for interactive doors.

uniform vec4 line_color : source_color = vec4(0.72, 0.98, 0.38, 1.0);
uniform float intensity : hint_range(0.5, 5.0, 0.1) = 2.2;
uniform vec2 quad_size = vec2(1.44, 2.40);
uniform vec2 contour_size = vec2(1.36, 2.24);
uniform float line_width : hint_range(0.005, 0.12, 0.002) = 0.032;
uniform float glow_width : hint_range(0.0, 0.2, 0.005) = 0.075;
uniform float glow_strength : hint_range(0.0, 1.0, 0.05) = 0.35;
uniform float dash_period : hint_range(0.05, 1.0, 0.01) = 0.26;
uniform float dash_duty : hint_range(0.1, 0.95, 0.02) = 0.56;
uniform float march_speed : hint_range(-4.0, 4.0, 0.05) = 0.85;
uniform float pulse_speed : hint_range(0.0, 8.0, 0.1) = 2.6;
uniform float pulse_amount : hint_range(0.0, 0.5, 0.02) = 0.14;

void fragment() {
	vec2 p = (UV - 0.5) * quad_size;
	vec2 half_size = contour_size * 0.5;
	vec2 d = abs(p) - half_size;
	float sdf = length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0);
	float dist = abs(sdf);

	float aa = max(fwidth(dist), 0.0015);
	float line_mask = 1.0 - smoothstep(line_width * 0.5 - aa, line_width * 0.5 + aa, dist);
	float glow_mask = 0.0;
	if (glow_width > 0.001 && glow_strength > 0.001) {
		glow_mask = exp(-(dist * dist) / max(glow_width * glow_width * 0.25, 0.0001)) * glow_strength;
	}

	float shape = max(line_mask, glow_mask);
	if (shape <= 0.002) {
		discard;
	}

	// Continuous perimeter arc-length so dashes march seamlessly around all 4 corners.
	float hx = half_size.x;
	float hy = half_size.y;
	float perim_len = 4.0 * (hx + hy);
	float s = 0.0;
	if (abs(p.x) - hx > abs(p.y) - hy) {
		if (p.x >= 0.0) {
			s = 2.0 * hx + clamp(hy - p.y, 0.0, 2.0 * hy);
		} else {
			s = 4.0 * hx + 2.0 * hy + clamp(p.y + hy, 0.0, 2.0 * hy);
		}
	} else {
		if (p.y >= 0.0) {
			s = clamp(p.x + hx, 0.0, 2.0 * hx);
		} else {
			s = 2.0 * hx + 2.0 * hy + clamp(hx - p.x, 0.0, 2.0 * hx);
		}
	}

	float dash_count = max(round(perim_len / max(dash_period, 0.05)), 4.0);
	float actual_period = perim_len / dash_count;
	float phase = fract((s - TIME * march_speed) / actual_period);
	float dash_aa = clamp(fwidth(s) / actual_period, 0.015, 0.15);
	float dash = 1.0 - smoothstep(dash_duty * 0.5 - dash_aa, dash_duty * 0.5 + dash_aa, abs(phase - 0.5));

	float pulse = 1.0 - pulse_amount * (0.5 - 0.5 * cos(TIME * pulse_speed));
	float alpha = shape * dash * line_color.a * pulse;
	if (alpha <= 0.002) {
		discard;
	}

	ALBEDO = line_color.rgb * intensity;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
