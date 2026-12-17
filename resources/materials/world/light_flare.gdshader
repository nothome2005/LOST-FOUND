shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Crisp optical aviation beacon & strobe lens flare with hot core and subtle anamorphic streak.

uniform vec3 flare_color : source_color = vec3(1.0, 0.14, 0.08);
uniform float intensity = 2.4;

void vertex() {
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

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float hot_core = exp(-r * r * 52.0);
	float inner_glow = exp(-r * r * 12.0) * 0.65;
	float outer_halo = exp(-r * 4.8) * 0.22;
	float anamorphic = exp(-abs(c.y) * 38.0) * exp(-abs(c.x) * 3.8) * 0.65;
	float edge = smoothstep(1.0, 0.65, r);
	vec3 col = mix(flare_color, vec3(1.0, 0.92, 0.88), clamp(hot_core * 1.4, 0.0, 1.0));
	float glow = (hot_core * 1.5 + inner_glow + outer_halo + anamorphic) * edge;
	ALBEDO = col * intensity * glow;
	ALPHA = clamp(glow, 0.0, 1.0);
}
