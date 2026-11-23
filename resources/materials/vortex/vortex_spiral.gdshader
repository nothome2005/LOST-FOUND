shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never;

uniform sampler2D flow_texture : filter_linear_mipmap, repeat_enable;
uniform vec4 umber : source_color = vec4(0.31, 0.20, 0.16, 1.0);
uniform vec4 ochre : source_color = vec4(0.68, 0.47, 0.29, 1.0);
uniform float angular_speed : hint_range(0.0, 1.0) = 0.15;
uniform float growth : hint_range(0.10, 0.35) = 0.175;
uniform int sides : hint_range(5, 12) = 7;

vec2 turn(vec2 point, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return vec2(c * point.x - s * point.y, s * point.x + c * point.y);
}

void fragment() {
	vec2 point = turn((UV - 0.5) * 4.0, TIME * angular_speed + 0.55);
	float radius = length(point);
	float angle = atan(point.y, point.x);
	float side_angle = TAU / float(sides);
	float side_index = floor(angle / side_angle);
	float local_angle = angle - side_index * side_angle;

	// Intersect the current ray with a straight edge between successive spiral vertices.
	float next_radius = exp(growth * side_angle);
	float edge_radius = next_radius * sin(side_angle) /
		(next_radius * sin(side_angle - local_angle) + sin(local_angle));
	float winding = log(max(radius, 0.001) / edge_radius) / growth - side_index * side_angle;

	// Let the brush grain roughen the paint boundary without breaking up either band.
	float paint = texture(flow_texture, point * vec2(2.0, 2.65) + 0.5).r;
	float strokes = texture(flow_texture, point * vec2(4.8, 11.0) + 0.27).r;
	float band_angle = winding + 0.62;
	float bands = cos(band_angle);
	float boundary = bands + (paint - 0.5) * 0.06;
	float antialias = max(fwidth(bands) * 0.8, 0.004);
	float ochre_band = smoothstep(-antialias, antialias, boundary);
	ochre_band = mix(1.0, ochre_band, smoothstep(0.027, 0.092, radius));

	// A short shadow and a dry brush edge give each winding the depth of painted scenery.
	float across_band = fract(band_angle / PI + 0.5);
	float brush_edge = smoothstep(0.66, 0.96, across_band);
	float ledge = 1.0 - smoothstep(0.03, 0.26, across_band);
	float brush_light = 1.0 + 0.16 * brush_edge * (0.45 + paint) - 0.24 * ledge;
	brush_light = mix(1.0, brush_light, smoothstep(0.043, 0.11, radius));
	float falloff = 1.23 + 0.22 * exp(-radius * 7.0) - 0.62 * smoothstep(0.10, 1.37, radius);
	float pigment = 1.0 + 0.18 * (paint - 0.5) + 0.10 * (strokes - 0.5);
	ALBEDO = mix(umber.rgb, ochre.rgb, ochre_band) * falloff * brush_light * pigment;
	// Draw behind the props in the transparent pass, after the warehouse post-process.
	ALPHA = 1.0;
}
