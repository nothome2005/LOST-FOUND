shader_type spatial;
render_mode cull_disabled, depth_draw_always;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

uniform vec4 liquid_color : source_color = vec4(0.14, 0.035, 0.015, 1.0);
uniform vec4 rim_color : source_color = vec4(0.68, 0.20, 0.04, 1.0);
uniform vec4 surface_color : source_color = vec4(0.45, 0.17, 0.05, 1.0);
uniform vec4 foam_color : source_color = vec4(0.88, 0.68, 0.44, 1.0);

uniform float center_y_local : hint_range(0.0, 0.3) = 0.092;
uniform float fill_offset : hint_range(-0.10, 0.10) = 0.024;
uniform vec2 wobble = vec2(0.0, 0.0);
uniform float idle_ripple : hint_range(0.0, 0.01) = 0.0018;
uniform float bubble_density : hint_range(0.0, 2.0) = 1.0;
uniform float bubble_speed : hint_range(0.0, 3.0) = 1.0;
uniform float clarity : hint_range(0.0, 0.85) = 0.15;
uniform float roughness_val : hint_range(0.02, 0.6) = 0.08;

varying vec3 v_rel_world;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 obj_origin = (MODEL_MATRIX * vec4(0.0, center_y_local, 0.0, 1.0)).xyz;
	v_rel_world = world_pos - obj_origin;
}

void fragment() {
	float t = TIME;
	float wave = sin(v_rel_world.x * 78.0 + t * 3.8) * cos(v_rel_world.z * 78.0 - t * 3.1) * idle_ripple;
	float slosh_wave = sin(v_rel_world.x * 48.0 + v_rel_world.z * 48.0 + t * 7.5) * length(wobble) * 0.007;
	float surface_y = fill_offset + v_rel_world.x * wobble.x + v_rel_world.z * wobble.y + wave + slosh_wave;
	float dist_to_surface = v_rel_world.y - surface_y;
	if (dist_to_surface > 0.0) {
		discard;
	}

	// Rising 3D effervescent fizz bubbles traveling upward against world gravity (+Y)
	vec3 bp1 = v_rel_world * 175.0 - vec3(0.0, t * 4.2 * bubble_speed, 0.0);
	float b1 = sin(bp1.x * 1.7 + sin(bp1.z * 2.1)) * sin(bp1.y * 1.35 + cos(bp1.x * 1.9)) * sin(bp1.z * 1.65);
	vec3 bp2 = v_rel_world * 255.0 - vec3(0.0, t * 6.0 * bubble_speed, 0.0);
	float b2 = sin(bp2.x * 2.1 - bp2.z * 1.45) * sin(bp2.y * 1.6) * sin(bp2.z * 2.3 + bp2.x);
	float bubbles = clamp((smoothstep(0.66, 0.92, b1) + smoothstep(0.72, 0.94, b2) * 0.85) * bubble_density, 0.0, 1.0);

	// Keep the resting meniscus translucent in color, with more froth during motion.
	float meniscus = smoothstep(-0.0035, 0.0, dist_to_surface);
	float agitation = smoothstep(0.0, 0.24, length(wobble));

	if (FRONT_FACING) {
		float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
		float fresnel = pow(1.0 - ndotv, 2.0);

		vec3 base_col = mix(liquid_color.rgb, rim_color.rgb, fresnel * 0.78 + 0.14);

		// Subtle clear-soda screen refraction (guarded by alpha so transparent viewports stay bright)
		if (clarity > 0.01) {
			vec2 refract_uv = clamp(SCREEN_UV + NORMAL.xy * 0.007, vec2(0.001), vec2(0.999));
			vec4 bg = texture(screen_tex, refract_uv);
			float bg_valid = smoothstep(0.05, 0.35, bg.a);
			vec3 refracted = mix(rim_color.rgb * 1.05, bg.rgb * mix(vec3(1.0), liquid_color.rgb * 1.2, 0.48), bg_valid);
			base_col = mix(base_col, refracted, clarity * (1.0 - fresnel * 0.45));
		}

		vec3 col = mix(base_col, foam_color.rgb, meniscus * mix(0.18, 0.45, agitation));
		col = mix(col, foam_color.rgb * 1.15, bubbles * 0.72);

		ALBEDO = col;
		EMISSION = rim_color.rgb * (fresnel * 0.22 + bubbles * 0.18 + meniscus * 0.10);
		ROUGHNESS = mix(roughness_val, 0.32, meniscus * 0.6);
		SPECULAR = 0.75;
		METALLIC = 0.0;
	} else {
		// Visible top surface of the sloshing liquid when viewed from above or tilted
		vec3 up_view = normalize((VIEW_MATRIX * vec4(-wobble.x, 1.0, -wobble.y, 0.0)).xyz);
		NORMAL = up_view;
		float edge_foam = meniscus * mix(0.25, 0.65, agitation);
		float ripple_glint = 0.5 + 0.5 * sin(v_rel_world.x * 130.0 + v_rel_world.z * 110.0 + t * 5.0);
		vec3 top_col = mix(mix(liquid_color.rgb, surface_color.rgb, 0.68), foam_color.rgb, edge_foam + bubbles * 0.3);
		top_col += foam_color.rgb * ripple_glint * 0.035;

		// Leave room for direct light on pale sodas without darkening cola.
		float peak = max(top_col.r, max(top_col.g, top_col.b));
		ALBEDO = top_col / (1.0 + 1.25 * peak);
		EMISSION = surface_color.rgb * 0.06 + foam_color.rgb * (edge_foam * 0.12);
		ROUGHNESS = 0.16;
		SPECULAR = 0.85;
		METALLIC = 0.0;
	}
	ALPHA = 1.0;
}
