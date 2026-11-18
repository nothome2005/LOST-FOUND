shader_type spatial;
// The transparent pass lets the frames shape the sunlight.
render_mode unshaded, depth_draw_always, world_vertex_coords;

uniform vec4 daylight : source_color = vec4(0.68, 0.78, 0.8, 1.0);

varying vec2 glass_position;

void vertex() {
	glass_position = VERTEX.zy;
}

void fragment() {
	float sheen = 0.94 + 0.06 * sin(glass_position.y * 1.7);
	ALBEDO = daylight.rgb * sheen * 1.05;
	ALPHA = 1.0;
}
