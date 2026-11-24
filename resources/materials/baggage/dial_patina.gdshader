shader_type spatial;

instance uniform float worn_digit = 0.0;
varying vec2 dial_radius;

void vertex() {
	dial_radius = VERTEX.yz;
}

void fragment() {
	float digit_angle = radians(-40.0) - worn_digit * TAU / 10.0;
	vec2 worn_sector = vec2(cos(digit_angle), sin(digit_angle));
	float wear = smoothstep(0.96, 0.98, dot(normalize(dial_radius), worn_sector));
	ALBEDO = mix(vec3(1.0, 0.88, 0.71), vec3(0.42, 0.23, 0.07), wear);
	ROUGHNESS = mix(0.78, 0.94, wear);
	EMISSION = ALBEDO * mix(0.6, 0.27, wear);
}
