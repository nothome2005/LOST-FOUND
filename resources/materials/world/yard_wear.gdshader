shader_type spatial;
render_mode depth_draw_never, specular_disabled;

uniform sampler2D grain_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tone : source_color = vec4(0.19, 0.17, 0.14, 0.56);
uniform bool tire_tracks = false;

void fragment() {
	vec2 local = UV * 2.0 - 1.0;
	float grain = texture(grain_texture, UV * vec2(4.3, 5.8)).r;
	float breakup = smoothstep(0.15, 0.56, grain);
	float coverage;

	if (tire_tracks) {
		float bend = 0.14 * local.y * local.y - 0.09 * local.y;
		float lane = abs(abs(local.x - bend) - 0.63);
		float track = 1.0 - smoothstep(0.065, 0.22, lane + 0.14 * grain);
		float tread = 0.8 + 0.2 * sin(130.0 * local.y + 19.0 * local.x);
		coverage = track * tread * (1.0 - smoothstep(0.55, 1.0, abs(local.y)));
	} else {
		float distance_from_center = length(local * vec2(0.92, 1.04));
		coverage = 1.0 - smoothstep(0.19, 0.83, distance_from_center + 0.30 * grain);
	}

	ALBEDO = tone.rgb * mix(0.58, 1.0, breakup);
	ROUGHNESS = 0.89;
	ALPHA = tone.a * coverage * breakup;
}
