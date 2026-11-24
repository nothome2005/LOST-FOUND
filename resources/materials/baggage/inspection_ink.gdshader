shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

instance uniform float uv_exposure = 0.0;
instance uniform vec3 code_digits = vec3(0.0);

const int MASKS[10] = {63, 6, 91, 79, 102, 109, 125, 7, 127, 111};
const vec2 STARTS[7] = {
	vec2(0.23, 0.17), vec2(0.76, 0.21), vec2(0.76, 0.54), vec2(0.23, 0.83),
	vec2(0.23, 0.55), vec2(0.23, 0.22), vec2(0.27, 0.50)
};
const vec2 ENDS[7] = {
	vec2(0.74, 0.17), vec2(0.76, 0.47), vec2(0.76, 0.78), vec2(0.73, 0.83),
	vec2(0.23, 0.78), vec2(0.23, 0.45), vec2(0.70, 0.50)
};

float ink_stroke(vec2 point, vec2 start, vec2 end) {
	vec2 stroke = end - start;
	float progress = clamp(dot(point - start, stroke) / dot(stroke, stroke), 0.0, 1.0);
	return 1.0 - smoothstep(0.042, 0.067, length(point - start - stroke * progress));
}

void fragment() {
	float horizontal = clamp(UV.x * 3.0, 0.0, 2.999);
	int digit = int(code_digits[int(horizontal)]);
	vec2 glyph = vec2(fract(horizontal) + (UV.y - 0.5) * 0.055, UV.y);
	float coverage = 0.0;
	for (int i = 0; i < 7; i++) {
		if ((MASKS[digit] & (1 << i)) != 0) {
			coverage = max(coverage, ink_stroke(glyph, STARTS[i], ENDS[i]));
		}
	}
	ALBEDO = vec3(0.32, 1.0, 0.10);
	ALPHA = coverage * uv_exposure;
}
