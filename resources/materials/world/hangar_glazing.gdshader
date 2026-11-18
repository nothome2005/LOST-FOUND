shader_type spatial;
// The transparent pass lets the frames shape the sunlight.
render_mode unshaded, depth_draw_always, world_vertex_coords;

uniform vec4 daylight : source_color = vec4(1.0, 0.92, 0.77, 1.0);

varying vec2 glass_position;

float glass_noise(vec2 position) {
	vec2 cell = floor(position);
	vec2 weight = smoothstep(vec2(0.0), vec2(1.0), fract(position));
	vec4 seeds = dot(cell, vec2(127.1, 311.7)) + vec4(0.0, 127.1, 311.7, 438.8);
	vec4 corners = fract(sin(seeds) * 43758.5453);
	return mix(mix(corners.x, corners.y, weight.x), mix(corners.z, corners.w, weight.x), weight.y);
}

void vertex() {
	glass_position = VERTEX.zy;
}

void fragment() {
	float mottling = glass_noise(glass_position * 4.0);
	float streaks = glass_noise(glass_position * vec2(32.0, 1.5));
	float grime = smoothstep(0.28, 0.78, mottling * 0.78 + streaks * 0.22);
	ALBEDO = daylight.rgb * mix(3.1, 1.6, grime);
	ALPHA = 1.0;
}
