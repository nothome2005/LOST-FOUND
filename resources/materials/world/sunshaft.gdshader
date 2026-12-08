shader_type spatial;
// Additive stylized beam volume: soft across the pane, fading along its length
// and against scene geometry so the shaft melts into the floor and clutter.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled,
		shadows_disabled, fog_disabled, ambient_light_disabled;

uniform vec4 shaft_color : source_color = vec4(1.0, 0.86, 0.64, 1.0);
uniform float shaft_energy : hint_range(0.0, 2.0, 0.01) = 0.34;
uniform float edge_softness : hint_range(0.01, 0.5, 0.01) = 0.22;
uniform float length_falloff : hint_range(0.2, 4.0, 0.05) = 1.35;
uniform float start_fade : hint_range(0.01, 0.4, 0.01) = 0.08;
uniform float depth_fade : hint_range(0.1, 3.0, 0.1) = 0.9;
uniform float shimmer_strength : hint_range(0.0, 0.4, 0.01) = 0.07;

uniform sampler2D shaft_profile : hint_default_white, repeat_disable, filter_linear;
uniform sampler2D scene_depth : hint_depth_texture, filter_linear_mipmap;

void fragment() {
	float across = smoothstep(0.0, edge_softness, UV.x)
			* (1.0 - smoothstep(1.0 - edge_softness, 1.0, UV.x));
	float along = smoothstep(0.0, start_fade, UV.y)
			* pow(1.0 - UV.y, length_falloff);
	float shimmer = 1.0 + shimmer_strength
			* sin(UV.x * 21.0 + UV.y * 47.0 + TIME * 1.6);

	vec4 scene_view = INV_PROJECTION_MATRIX
			* vec4(SCREEN_UV * 2.0 - 1.0, texture(scene_depth, SCREEN_UV).r, 1.0);
	float scene_depth_value = -scene_view.z / scene_view.w;
	float soft = clamp((scene_depth_value + VERTEX.z) / depth_fade, 0.0, 1.0);

	ALBEDO = shaft_color.rgb;
	float profile = texture(shaft_profile, UV).a;
	ALPHA = clamp(shaft_energy * profile * across * along * shimmer * soft, 0.0, 1.0);
}
