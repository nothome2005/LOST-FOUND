shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// Camera-facing soft procedural FBM vapor puff for jet contrails, wingtip vortices, and cloud mist.

uniform vec3 sunlit_color : source_color = vec3(1.0, 0.95, 0.88);
uniform vec3 shadow_color : source_color = vec3(0.68, 0.74, 0.86);
uniform float opacity = 0.65;
uniform float softness = 0.45;

void vertex() {
	// Full spherical billboard while preserving particle scale from INSTANCE_CUSTOM / MODEL_MATRIX
	vec3 scale = vec3(
		length(MODEL_MATRIX[0].xyz),
		length(MODEL_MATRIX[1].xyz),
		length(MODEL_MATRIX[2].xyz)
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(INV_VIEW_MATRIX[0].xyz * scale.x, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz * scale.y, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz * scale.z, 0.0),
		MODEL_MATRIX[3]
	);
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.12);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float n = vnoise(UV * 3.8 + vec2(TIME * 0.25, -TIME * 0.15)) * 0.6 + vnoise(UV * 7.5) * 0.4;
	float mask = smoothstep(1.0, 0.08, r + (n - 0.5) * softness);
	float shade = smoothstep(-0.7, 0.7, -c.y + (n - 0.5) * 0.35);
	ALBEDO = mix(shadow_color, sunlit_color, shade) * COLOR.rgb;
	ALPHA = mask * mask * opacity * COLOR.a;
}
