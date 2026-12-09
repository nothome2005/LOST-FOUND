shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_front,
		shadows_disabled, fog_disabled, ambient_light_disabled;

uniform vec4 shaft_color : source_color = vec4(1.0, 0.86, 0.64, 1.0);
uniform float shaft_energy : hint_range(0.0, 0.6, 0.01) = 0.28;
uniform float near_fade : hint_range(0.3, 4.0, 0.1) = 1.8;

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;

// These bounds and the light slope match the pane geometry in hangar_sunshaft.py.
const float WINDOW_X = 3.84;
const vec2 SLOPE = vec2(-0.555130, -0.288417);
const vec2 PANE_HALF_SIZE = vec2(0.443, 0.214);

varying vec3 model_position;
varying flat vec3 view_origin;
varying flat vec3 view_backward;
varying flat vec2 pane_center;
varying flat float shaft_run;
varying flat float inverse_shaft_run;

void vertex() {
	model_position = VERTEX;
	mat4 view_to_model = inverse(MODELVIEW_MATRIX);
	view_origin = view_to_model[3].xyz;
	view_backward = view_to_model[2].xyz;
	pane_center = UV;
	shaft_run = UV2.x;
	inverse_shaft_run = 1.0 / max(shaft_run, 0.0001);
}

float density_at(vec3 point, float distance_to_camera) {
	vec2 edge = 1.0 - smoothstep(vec2(0.30), vec2(1.0), abs(point.yz) / PANE_HALF_SIZE);
	float along = smoothstep(0.0, 0.24, point.x)
			* (1.0 - smoothstep(0.22, 1.0, point.x * inverse_shaft_run));
	return edge.x * edge.y * along * smoothstep(0.28, near_fade, distance_to_camera);
}

void fragment() {
	// The back faces cover each beam even when the camera is inside its volume.
	// Depth below limits integration to air in front of the nearest solid surface.
	float exit_view_depth = -VERTEX.z;
	vec3 origin = view_origin;
	if (PROJECTION_MATRIX[3].w > 0.5) {
		origin = model_position + view_backward * exit_view_depth;
	}
	vec3 ray = model_position - origin;

	// Undo the light slope to intersect a straight box in window coordinates.
	float origin_run = WINDOW_X - origin.x;
	vec3 beam_origin = vec3(origin_run, origin.yz - pane_center - SLOPE * origin_run);
	vec3 beam_ray = vec3(-ray.x, ray.yz + SLOPE * ray.x);
	vec3 reciprocal = mix(vec3(-1.0), vec3(1.0), step(vec3(0.0), beam_ray))
			/ max(abs(beam_ray), vec3(0.00001));
	vec3 t0 = (vec3(0.0, -PANE_HALF_SIZE) - beam_origin) * reciprocal;
	vec3 t1 = (vec3(shaft_run, PANE_HALF_SIZE) - beam_origin) * reciprocal;
	vec3 entry = min(t0, t1);
	float start_fraction = max(0.0, max(entry.x, max(entry.y, entry.z)));

	float depth = texture(scene_depth, SCREEN_UV).r;
	vec2 scene_view = INV_PROJECTION_MATRIX[2].zw * depth + INV_PROJECTION_MATRIX[3].zw;
	float scene_view_depth = -scene_view.x / max(scene_view.y, 0.000001);
	float end_fraction = min(1.0, scene_view_depth / max(exit_view_depth, 0.0001));
	float visible_fraction = end_fraction - start_fraction;
	if (visible_fraction <= 0.0) {
		discard;
	}

	// Two Gaussian quadrature samples approximate the density across the visible segment.
	float exit_distance = length(ray);
	float first = start_fraction + visible_fraction * 0.211325;
	float second = start_fraction + visible_fraction * 0.788675;
	float density = (density_at(beam_origin + beam_ray * first, first * exit_distance)
			+ density_at(beam_origin + beam_ray * second, second * exit_distance)) * 0.5;
	float opacity = 1.0 - exp2(-3.0 * density * visible_fraction * exit_distance);
	vec3 light_direction = normalize(vec3(-1.0, SLOPE));
	float alignment = abs(dot(ray, light_direction)) / max(exit_distance, 0.0001);
	float view_weight = 1.0 - 0.65 * smoothstep(0.65, 1.0, alignment);

	ALBEDO = shaft_color.rgb;
	ALPHA = shaft_energy * opacity * view_weight;
}
