shader_type spatial;

// Concrete Floor Worn 001 and Concrete Wall 007, Poly Haven (CC0).
// The meshes carry only lightmap UVs. Project the scans in metres.
uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float scan_width : hint_range(0.5, 6.0) = 3.0;
uniform vec3 color_gain = vec3(1.0);
uniform float relief : hint_range(0.0, 4.0) = 1.0;
uniform float roughness_gain : hint_range(0.5, 1.5) = 1.0;
uniform float soil_strength : hint_range(0.0, 1.5) = 1.0;
uniform bool wall_panel = false;
uniform bool lane_paint = false;
uniform vec3 lane_color : source_color = vec3(0.95, 0.72, 0.22);
varying vec3 position_m;
varying vec3 normal_world;

void vertex() {
	position_m = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_world = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 n = normalize(normal_world);
	vec3 u;
	vec3 v;
	vec2 offset;
	if (abs(n.y) > 0.7) {
		// Turn the scan only at the physical 4 m expansion joints.
		vec2 slab = floor((position_m.xz + vec2(0.0, 2.0)) / 4.0);
		vec2 axis = mod(slab.x + slab.y, 2.0) < 1.0 ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
		u = vec3(axis.x, 0.0, axis.y) * (mod(slab.y, 2.0) < 1.0 ? 1.0 : -1.0);
		v = cross(u, vec3(0.0, sign(n.y), 0.0));
		offset = slab * vec2(0.367, 0.623);
	} else {
		u = abs(n.z) > abs(n.x) ? vec3(sign(n.z), 0.0, 0.0) : vec3(0.0, 0.0, -sign(n.x));
		v = vec3(0.0, -1.0, 0.0);
		// Stagger the scan between wall panels, behind the steel uprights.
		offset = vec2(0.17, 0.87) + MODEL_MATRIX[3].xz * mat2(vec2(.21, .14), vec2(.08, .19));
	}
	vec2 uv = vec2(dot(position_m, u), dot(position_m, v)) / scan_width + offset;
	// Derivatives of world position avoid filtering across rotated panels.
	vec3 px = dFdx(position_m);
	vec3 py = dFdy(position_m);
	vec2 dx = vec2(dot(px, u), dot(px, v)) / scan_width;
	vec2 dy = vec2(dot(py, u), dot(py, v)) / scan_width;
	vec3 paint = textureGrad(color_map, uv, dx, dy).rgb;
	vec3 arm = textureGrad(arm_map, uv, dx, dy).rgb;
	vec2 slope = textureGrad(normal_gl, uv, dx, dy).rg * 2.0 - 1.0;
	// OpenGL normal maps point up along negative image V.
	vec3 detail = u * slope.x - v * slope.y;
	vec3 bumped = normalize(n + relief * (detail - n * dot(n, detail)));
	NORMAL = mat3(VIEW_MATRIX) * bumped;

	// Use the photographed wear and occluded pores as the deposit mask.
	float luminance = dot(paint, vec3(0.2126, 0.7152, 0.0722));
	float wear = wall_panel ? 1.0 - smoothstep(0.125, 0.235, luminance)
							: 1.0 - smoothstep(0.057, 0.096, luminance);
	float pits = 1.0 - smoothstep(0.85, 0.975, arm.r);
	float trapped;
	if (wall_panel) {
		trapped = 1.0 - smoothstep(0.01, 0.25 + wear * 0.31, position_m.y);
	} else {
		vec2 joint = abs(fract((position_m.xz + vec2(0.0, 2.0)) / 4.0 + 0.5) - 0.5) * 4.0;
		trapped = 1.0 - smoothstep(0.003, 0.045 + wear * 0.095, min(joint.x, joint.y));
	}
	float buildup = clamp(soil_strength * (0.46 * wear + 0.14 * pits
			+ trapped * (0.24 + 0.37 * wear + 0.15 * pits)), 0.0, 0.88);
	ALBEDO = paint * color_gain * mix(vec3(1.0), vec3(0.44, 0.27, 0.15), buildup);
	ROUGHNESS = mix(clamp(arm.g * roughness_gain, 0.1, 1.0), 0.94, buildup);
	if (lane_paint) {
		// Thin enamel follows the slab grain and chips away at deep scratches.
		float chips = smoothstep(0.56, 0.95, wear + 0.43 * pits);
		float coverage = (1.0 - chips) * (0.98 - 0.38 * buildup);
		vec3 enamel = lane_color * clamp(0.72 + 3.0 * luminance, 0.78, 1.1);
		ALBEDO = mix(ALBEDO, enamel, coverage);
		ROUGHNESS = mix(ROUGHNESS, 0.54 + 0.12 * wear, coverage);
	}
	AO = arm.r;
	METALLIC = 0.0;
}
