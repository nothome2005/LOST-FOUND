shader_type sky;

group_uniforms Moon;
uniform int moon_image : hint_enum("Full Moon", "Shaded Moon") = 0;
uniform float moon_diameter_degrees : hint_range(0.5, 12.0, 0.1) = 4.6;
uniform float moon_intensity : hint_range(0.5, 3.0, 0.05) = 1.35;
uniform sampler2D moon_full : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D moon_gibbous : source_color, filter_linear_mipmap, repeat_disable;
// Frames store the center and diameter of each disc inside its transparent margin.
uniform vec4 full_frame = vec4(0.496, 0.500, 0.902, 0.914);
uniform vec4 shaded_frame = vec4(0.497, 0.493, 0.825, 0.838);

group_uniforms Sky;
uniform vec4 zenith : source_color = vec4(0.026, 0.045, 0.112, 1.0);
uniform vec4 horizon : source_color = vec4(0.106, 0.165, 0.276, 1.0);
uniform vec4 nadir : source_color = vec4(0.015, 0.028, 0.051, 1.0);

group_uniforms Clouds;
uniform bool clouds_enabled = false;
uniform sampler2D cloud_cover : source_color, filter_linear, repeat_enable, hint_default_transparent;
uniform vec4 cloud_tint : source_color = vec4(0.54, 0.68, 0.9, 0.28);
group_uniforms;

vec3 night_gradient(vec3 direction) {
	float height = abs(direction.y);
	if (direction.y >= 0.0) {
		return mix(horizon.rgb, zenith.rgb, pow(height, 0.34));
	}
	return mix(horizon.rgb, nadir.rgb, pow(height, 0.18));
}

vec3 draw_moon(vec3 background, vec3 view_direction, vec3 moon_direction) {
	float facing = dot(view_direction, moon_direction);
	if (facing <= 0.0) {
		return background;
	}

	vec3 reference_up = abs(moon_direction.y) < 0.99 ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0);
	vec3 right = normalize(cross(moon_direction, reference_up));
	vec3 up = cross(right, moon_direction);
	float radius = tan(radians(moon_diameter_degrees) * 0.5);
	vec2 disc = vec2(dot(view_direction, right), -dot(view_direction, up)) / (facing * radius);
	float distance_to_center = length(disc);
	float edge_width = max(fwidth(distance_to_center) * 0.5, 0.002);

	if (distance_to_center > 1.0 + edge_width) {
		return background;
	}
	vec4 image;
	if (moon_image == 1) {
		image = texture(moon_gibbous, shaded_frame.xy + disc * shaded_frame.zw * 0.5);
	} else {
		image = texture(moon_full, full_frame.xy + disc * full_frame.zw * 0.5);
	}
	float coverage = 1.0 - smoothstep(1.0 - edge_width, 1.0 + edge_width, distance_to_center);
	return mix(background, image.rgb * moon_intensity, image.a * coverage);
}

void sky() {
	COLOR = night_gradient(EYEDIR);
	// Keep the cloud layer and visible moon disc out of the radiance cubemap.
	if (!AT_CUBEMAP_PASS) {
		if (clouds_enabled && EYEDIR.y > 0.0) {
			vec4 clouds = texture(cloud_cover, SKY_COORDS);
			COLOR += clouds.rgb * cloud_tint.rgb * clouds.a * cloud_tint.a;
		}
		if (LIGHT0_ENABLED) {
			COLOR = draw_moon(COLOR, EYEDIR, normalize(LIGHT0_DIRECTION));
		}
	}
}
