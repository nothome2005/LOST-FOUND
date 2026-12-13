shader_type spatial;
// Sunlit opaque emission when viewed from inside the hangar, translucent dusty reflective glass from outside.
render_mode world_vertex_coords, cull_back;

uniform vec4 daylight : source_color = vec4(0.68, 0.78, 0.8, 1.0);
uniform vec4 exterior_tint : source_color = vec4(0.08, 0.11, 0.13, 1.0);
uniform vec4 reflection_tint : source_color = vec4(0.38, 0.46, 0.52, 1.0);
uniform vec4 dust_tint : source_color = vec4(0.28, 0.27, 0.24, 1.0);
uniform float exterior_alpha : hint_range(0.05, 0.8) = 0.13;
uniform float fresnel_alpha : hint_range(0.05, 0.9) = 0.28;

varying vec3 glass_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	glass_world_pos = VERTEX;
}

void fragment() {
	bool cam_inside = abs(CAMERA_POSITION_WORLD.x) < 3.96
			&& abs(CAMERA_POSITION_WORLD.z) < 5.96
			&& CAMERA_POSITION_WORLD.y < 4.65;

	if (cam_inside) {
		float sheen = 0.94 + 0.06 * sin(glass_world_pos.z * 1.7 + glass_world_pos.y * 1.1);
		ALBEDO = vec3(0.0);
		EMISSION = daylight.rgb * sheen * 1.05;
		ROUGHNESS = 1.0;
		METALLIC = 0.0;
		SPECULAR = 0.0;
		ALPHA = 1.0;
	} else {
		float along = abs(glass_world_pos.x) > 3.5 ? glass_world_pos.z : glass_world_pos.x;
		vec2 pane_uv = vec2(along, glass_world_pos.y);

		// Edge grime accumulating along window sash mullions and lower sill.
		float mx = abs(fract((along + 2.0) / 0.945 + 0.5) - 0.5) * 0.945;
		float my = min(abs(glass_world_pos.y - 3.11), min(abs(glass_world_pos.y - 2.16), abs(glass_world_pos.y - 4.06)));
		float edge_grime = max(1.0 - smoothstep(0.0, 0.16, mx), 1.0 - smoothstep(0.0, 0.22, my));
		float sill_dirt = 1.0 - smoothstep(2.14, 2.55, glass_world_pos.y);

		float cloud = value_noise(pane_uv * 2.4) * 0.65 + value_noise(pane_uv * 7.5) * 0.35;
		float streaks = value_noise(vec2(pane_uv.x * 9.0, pane_uv.y * 1.2));
		float dust = clamp(cloud * 0.34 + edge_grime * (0.28 + 0.25 * streaks) + sill_dirt * 0.22, 0.0, 1.0);

		float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
		float fresnel = pow(1.0 - ndotv, 2.8);

		vec3 glass_col = mix(exterior_tint.rgb, reflection_tint.rgb, fresnel * 0.85);
		glass_col = mix(glass_col, dust_tint.rgb, dust * 0.42);

		ALBEDO = glass_col;
		EMISSION = reflection_tint.rgb * fresnel * 0.14;
		ROUGHNESS = mix(0.05, 0.44, dust);
		METALLIC = 0.08;
		SPECULAR = 0.92;
		ALPHA = clamp(exterior_alpha + fresnel * fresnel_alpha + dust * 0.16, 0.12, 0.72);
	}
}
