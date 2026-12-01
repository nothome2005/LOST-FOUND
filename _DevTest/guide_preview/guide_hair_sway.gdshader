shader_type canvas_item;

// Subtle hair breeze on outer hair strands of guide_head.png (500 x 320 px),
// keeping face, eyes, mouth, and headset 100% rigid.

uniform float anim_time = 0.0;
uniform float hair_wind_amp : hint_range(0.0, 2.5) = 1.0;

const vec2 HEAD_TEX_SIZE = vec2(500.0, 320.0);

float ellipse_mask(vec2 uv, vec2 center, vec2 radii, float softness) {
	vec2 d = (uv - center) / radii;
	return 1.0 - smoothstep(1.0 - softness, 1.0 + softness, length(d));
}

void fragment() {
	// Face & headset exclusion ellipse in 500x320 head space (center ~ 292, 165)
	float face_protect = ellipse_mask(UV, vec2(0.585, 0.525), vec2(0.215, 0.340), 0.25);
	// Left flowing hair lock (x: 40..220 -> 0.08..0.44, y: 20..300 -> 0.06..0.93)
	float hair_left = ellipse_mask(UV, vec2(0.28, 0.52), vec2(0.22, 0.42), 0.36);
	// Top crown bangs (x: 160..360 -> 0.32..0.72, y: 0..100 -> 0.0..0.31)
	float hair_top = ellipse_mask(UV, vec2(0.52, 0.16), vec2(0.22, 0.16), 0.35);

	float mask = clamp(hair_left + hair_top, 0.0, 1.0) * (1.0 - face_protect);

	float wave_a = sin(anim_time * 2.2 + UV.y * 14.0 + UV.x * 5.0);
	float wave_b = cos(anim_time * 3.5 + UV.y * 9.0 - UV.x * 7.0);
	vec2 sway_px = vec2(
		wave_a * 4.8 + wave_b * 2.1,
		wave_b * 2.2 + wave_a * 1.0
	) * mask * hair_wind_amp;

	vec2 final_uv = UV - sway_px / HEAD_TEX_SIZE;
	if (final_uv.x < 0.0 || final_uv.x > 1.0 || final_uv.y < 0.0 || final_uv.y > 1.0) {
		COLOR = vec4(0.0);
	} else {
		COLOR = texture(TEXTURE, final_uv);
	}
}
