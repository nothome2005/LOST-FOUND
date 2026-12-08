shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_test_disabled, depth_draw_never,
		shadows_disabled, ambient_light_disabled;

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;

group_uniforms Exposure;
uniform float style_mix : hint_range(0.0, 1.0, 0.01) = 1.0;
uniform float exposure : hint_range(-1.5, 1.5, 0.01) = 0.22;

group_uniforms Inks;
uniform vec4 deep_ink : source_color = vec4(0.045, 0.074, 0.23, 1.0);
uniform vec4 blue_ink : source_color = vec4(0.19, 0.43, 0.71, 1.0);
uniform vec4 paper : source_color = vec4(0.90, 0.955, 0.97, 1.0);
uniform float safety_color : hint_range(0.0, 1.0, 0.01) = 0.65;

group_uniforms Contour;
uniform float outline_strength : hint_range(0.0, 1.0, 0.01) = 0.42;
uniform float outline_width : hint_range(0.5, 2.5, 0.1) = 1.2;

group_uniforms Print;
uniform float halftone_strength : hint_range(0.0, 0.5, 0.01) = 0.14;
uniform float halftone_spacing : hint_range(3.0, 12.0, 0.5) = 5.5;
uniform float print_grain : hint_range(0.0, 0.1, 0.002) = 0.022;
group_uniforms;

const vec3 LUMINANCE = vec3(0.2126, 0.7152, 0.0722);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float silhouette(vec2 uv, vec2 pixel) {
	float center = textureLod(scene_depth, uv, 0.0).r;
	float left = textureLod(scene_depth, uv - vec2(pixel.x, 0.0), 0.0).r;
	float right = textureLod(scene_depth, uv + vec2(pixel.x, 0.0), 0.0).r;
	float up = textureLod(scene_depth, uv - vec2(0.0, pixel.y), 0.0).r;
	float down = textureLod(scene_depth, uv + vec2(0.0, pixel.y), 0.0).r;

	// With reverse Z, the closer surface owns the outline. The second difference
	// suppresses depth changes along a continuous sloping surface.
	float edge = max(2.0 * center - left - right, 2.0 * center - up - down);
	return smoothstep(0.025, 0.095, edge / max(center, 0.0002));
}

float halftone_dots(vec2 point, float tone) {
	// Rotate the print grid so its rows break up long horizontal surfaces.
	vec2 plate = vec2(point.x * 0.8 + point.y * 0.6, point.y * 0.8 - point.x * 0.6);
	float distance_to_dot = length(fract(plate / halftone_spacing) - 0.5);
	float radius = mix(0.31, 0.14, tone);
	float softness = max(fwidth(distance_to_dot) * 0.65, 0.03);
	return 1.0 - smoothstep(radius - softness, radius + softness, distance_to_dot);
}

float grain(vec2 point) {
	vec3 pixel = fract(vec3(point.xyx) * 0.1031);
	pixel += dot(pixel, pixel.yzx + 33.33);
	return fract((pixel.x + pixel.y) * pixel.z) - 0.5;
}

float safety_mask(vec3 color, float light) {
	float red_ink = (color.r - max(color.g * 1.23, color.b * 1.45)) / max(color.r, 0.01);
	float green_ink = (color.g - max(color.r * 1.20, color.b * 1.23)) / max(color.g, 0.01);
	return smoothstep(0.16, 0.42, max(red_ink, green_ink)) * smoothstep(0.012, 0.07, light);
}

void fragment() {
	if (style_mix <= 0.0) {
		discard;
	}

	vec3 original = max(textureLod(scene_color, SCREEN_UV, 0.0).rgb, vec3(0.0));
	float light = dot(original, LUMINANCE);
	float tone = pow(1.0 - exp(-light * 1.8 * exp2(exposure)), 0.74);
	vec3 print_color = mix(deep_ink.rgb, blue_ink.rgb, smoothstep(0.0, 0.62, tone));
	print_color = mix(print_color, paper.rgb, smoothstep(0.39, 0.96, tone));

	float print_band = smoothstep(0.04, 0.21, tone) * (1.0 - smoothstep(0.46, 0.74, tone));
	float dots = halftone_dots(FRAGCOORD.xy, tone) * print_band;
	print_color = mix(print_color, deep_ink.rgb, dots * halftone_strength);
	print_color *= 1.0 + grain(floor(FRAGCOORD.xy)) * print_grain;

	float edge = silhouette(SCREEN_UV, vec2(outline_width) / VIEWPORT_SIZE);
	print_color = mix(print_color, paper.rgb, edge * outline_strength * (1.0 - tone * 0.6));
	print_color = mix(print_color, original, safety_mask(original, light) * safety_color);

	ALBEDO = mix(original, print_color, style_mix);
	ALPHA = 1.0;
}
