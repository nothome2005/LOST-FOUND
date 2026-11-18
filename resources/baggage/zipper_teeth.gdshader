shader_type spatial;

uniform vec4 tape_color : source_color = vec4(0.15, 0.21, 0.25, 1.0);
uniform vec4 tooth_color : source_color = vec4(0.66, 0.72, 0.74, 1.0);
instance uniform vec3 unzip_offset = vec3(0.0);
instance uniform float unzip_progress : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	// UV.x is distance along the slider route. UV.y anchors the outer edge of the tape.
	float distance = min(UV.x, 0.999);
	float transition = min(0.04, 1.0 - distance);
	float separation = smoothstep(0.0, transition, unzip_progress - distance);
	VERTEX += unzip_offset * (separation * min(2.0 * UV.y, 1.0));
}

void fragment() {
	float tooth = step(0.625, UV.y);
	ALBEDO = mix(tape_color.rgb, tooth_color.rgb, tooth);
	METALLIC = mix(0.0, 0.50, tooth);
	ROUGHNESS = mix(0.82, 0.34, tooth);
}
