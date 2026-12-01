shader_type canvas_item;

// Subtle 2D breathing, shoulder/chest volume, neck-pivoted head motion, and hair breeze.
// Texture dimensions: 768 x 1024 px.

uniform float anim_time = 0.0;
uniform float breath_cycle = 0.0; // 0..1 smooth inhale factor
uniform float breath_amp : hint_range(0.0, 2.5) = 1.0;
uniform float hair_wind_amp : hint_range(0.0, 2.5) = 1.0;
uniform vec2 head_offset_px = vec2(0.0, 0.0);
uniform float head_angle = 0.0; // radians around NECK_PIVOT

const vec2 TEX_SIZE = vec2(768.0, 1024.0);
const vec2 NECK_PIVOT = vec2(368.0, 152.0);

float ellipse_mask(vec2 uv, vec2 center, vec2 radii, float softness) {
	vec2 d = (uv - center) / radii;
	float dist = length(d);
	return 1.0 - smoothstep(1.0 - softness, 1.0 + softness, dist);
}

void fragment() {
	vec2 px_pos = UV * TEX_SIZE;
	vec2 px_disp = vec2(0.0);

	// 1. Chest & upper torso breathing (clearly readable vertical lift + subtle chest expansion)
	float chest_core = ellipse_mask(UV, vec2(0.465, 0.245), vec2(0.115, 0.078), 0.45);
	float torso_upper = ellipse_mask(UV, vec2(0.47, 0.23), vec2(0.195, 0.110), 0.42);
	float breath = breath_cycle * breath_amp;

	px_disp.y -= (torso_upper * 3.4 + chest_core * 2.4) * breath;
	vec2 from_chest = UV - vec2(0.465, 0.245);
	px_disp += vec2(from_chest.x * 26.0, from_chest.y * 12.0) * chest_core * breath;

	// 2. Rigid head/neck bob + neck-pivoted tilt synced with FaceRoot
	float head_rigidity = 1.0 - smoothstep(0.136, 0.172, UV.y);
	vec2 rel = px_pos - NECK_PIVOT;
	float c = cos(-head_angle);
	float s = sin(-head_angle);
	vec2 rot_rel = vec2(rel.x * c - rel.y * s, rel.x * s + rel.y * c);
	// Inverse mapping: subtract rotated delta + offset
	vec2 head_rot_disp = (rel - rot_rel) + head_offset_px;
	px_disp += head_rot_disp * head_rigidity;

	// 3. Organic hair strand sway (strictly masked away from face oval and headset)
	float face_protect = ellipse_mask(UV, vec2(0.488, 0.086), vec2(0.068, 0.052), 0.28);
	float hair_left = ellipse_mask(UV, vec2(0.392, 0.082), vec2(0.070, 0.066), 0.35);
	float hair_top = ellipse_mask(UV, vec2(0.465, 0.025), vec2(0.068, 0.028), 0.35);
	float hair_right_tip = ellipse_mask(UV, vec2(0.525, 0.125), vec2(0.032, 0.024), 0.35);

	float hair_mask = clamp(hair_left + hair_top + hair_right_tip, 0.0, 1.0) * (1.0 - face_protect);

	float wave_a = sin(anim_time * 2.1 + UV.y * 42.0 + UV.x * 12.0);
	float wave_b = cos(anim_time * 3.4 + UV.y * 28.0 - UV.x * 18.0);
	vec2 hair_sway = vec2(
		(wave_a * 2.6 + wave_b * 1.1),
		(wave_b * 1.2 + wave_a * 0.55)
	) * hair_mask * hair_wind_amp;

	px_disp += hair_sway;

	vec2 final_uv = UV - px_disp / TEX_SIZE;
	if (final_uv.x < 0.0 || final_uv.x > 1.0 || final_uv.y < 0.0 || final_uv.y > 1.0) {
		COLOR = vec4(0.0);
	} else {
		COLOR = texture(TEXTURE, final_uv);
	}
}
