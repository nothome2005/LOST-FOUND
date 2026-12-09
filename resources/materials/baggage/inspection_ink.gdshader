shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never;

global uniform vec3 uv_beam_pos;
global uniform vec3 uv_beam_dir;
global uniform vec4 uv_beam_params; // x: range, y: cos_inner, z: cos_outer, w: angle_attenuation
global uniform float uv_beam_energy;

instance uniform float uv_exposure = 0.0;
instance uniform vec3 code_digits = vec3(0.0);

varying vec3 v_world_pos;
varying vec3 v_world_normal;

const int MASKS[10] = {63, 6, 91, 79, 102, 109, 125, 7, 127, 111};
const vec2 STARTS[7] = {
	vec2(0.23, 0.17), vec2(0.76, 0.21), vec2(0.76, 0.54), vec2(0.23, 0.83),
	vec2(0.23, 0.55), vec2(0.23, 0.22), vec2(0.27, 0.50)
};
const vec2 ENDS[7] = {
	vec2(0.74, 0.17), vec2(0.76, 0.47), vec2(0.76, 0.78), vec2(0.73, 0.83),
	vec2(0.23, 0.78), vec2(0.23, 0.45), vec2(0.70, 0.50)
};

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float ink_stroke(vec2 point, vec2 start, vec2 end) {
	vec2 stroke = end - start;
	float progress = clamp(dot(point - start, stroke) / dot(stroke, stroke), 0.0, 1.0);
	return 1.0 - smoothstep(0.042, 0.067, length(point - start - stroke * progress));
}

void fragment() {
	float horizontal = clamp(UV.x * 3.0, 0.0, 2.999);
	int idx = int(horizontal);
	int digit = int((idx == 0) ? code_digits.x : ((idx == 1) ? code_digits.y : code_digits.z));
	vec2 glyph = vec2(fract(horizontal) + (UV.y - 0.5) * 0.055, UV.y);
	float coverage = 0.0;
	for (int i = 0; i < 7; i++) {
		if ((MASKS[digit] & (1 << i)) != 0) {
			coverage = max(coverage, ink_stroke(glyph, STARTS[i], ENDS[i]));
		}
	}

	vec3 to_light = uv_beam_pos - v_world_pos;
	float dist = length(to_light);
	vec3 dir_to_light = to_light / max(dist, 0.0001);
	float cos_theta = dot(-dir_to_light, normalize(uv_beam_dir));

	float cone = smoothstep(uv_beam_params.z, uv_beam_params.y, cos_theta);
	cone = pow(cone, max(uv_beam_params.w, 0.01));

	float range_t = clamp(1.0 - dist / max(uv_beam_params.x, 0.001), 0.0, 1.0);
	float dist_atten = pow(range_t, 1.4);

	float ndotl = smoothstep(0.0, 0.45, dot(normalize(v_world_normal), dir_to_light));

	float beam = cone * dist_atten * ndotl * uv_beam_energy;
	float glow = clamp(beam * uv_exposure, 0.0, 1.0);

	ALBEDO = vec3(0.32, 1.0, 0.10) * (0.35 + 0.9 * glow);
	ALPHA = coverage * glow;
}
