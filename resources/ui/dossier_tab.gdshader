shader_type canvas_item;

// The node includes padding for the index tab and the projected shadow.
uniform sampler2D kraft : source_color, repeat_enable, filter_linear_mipmap;
uniform vec2 sheet_size = vec2(340.0, 90.0);
uniform vec4 stock : source_color = vec4(0.8, 0.62, 0.4, 1.0);
uniform vec4 ink : source_color = vec4(0.32, 0.17, 0.08, 1.0);
uniform float corner_radius : hint_range(0.0, 16.0) = 5.0;
uniform float grain_offset = 0.0;
uniform bool brass_eyelet = false;
uniform bool index_tab = false;
uniform bool note = false;

float box(vec2 p, vec2 half_size, float radius) {
	vec2 q = abs(p) - half_size + radius;
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
}

float fill(float distance_px, float aa) {
	return 1.0 - smoothstep(-aa, aa, distance_px);
}

void fragment() {
	vec2 p = (UV * vec2(1.16, 1.65) - vec2(0.58, 0.94)) * sheet_size;
	vec2 half_size = sheet_size * 0.5;
	float aa = max(fwidth(p.x) * 0.79, 0.22);
	vec2 fibre_uv = (p + grain_offset) / 310.0;
	float pulp = texture(kraft, fibre_uv).g - 0.66;
	float fine = texture(kraft, fibre_uv * 0.53).r - 0.78;
	float fibre = fract(52.982 * fract(dot(FRAGCOORD.xy, vec2(0.06711, 0.00584)))) - 0.5;
	float edge = box(p, half_size, corner_radius) + pulp * 0.42;
	float cast = box(p - vec2(3.5, 7.0), half_size, corner_radius);
	float shadow = 0.38 * fill(cast, 10.0) + 0.25 * fill(cast + 2.8, 4.5);
	vec3 color = vec3(0.135, 0.065, 0.027);
	float alpha = shadow;

	// A folded file tab with a separate paper insert behind the face.
	if (index_tab) {
		vec2 q = p - vec2(half_size.x - 81.0, -half_size.y + 3.0);
		float tab = box(q, vec2(64.0 - max(-q.y, 0.0) * 0.28, 29.0), 6.0);
		float slip = box(q, vec2(48.0, 23.5), 3.0);
		vec3 back = mix(stock.rgb * 0.92, vec3(0.97, 0.878, 0.712), fill(slip, aa));
		back *= 1.0 - 0.38 * fill(max(abs(q.x)-39.0, abs(q.y+11.0)-0.55), aa);
		back *= 0.72 + 0.28 * smoothstep(0.0, 11.0, edge);
		color = mix(color, back + pulp, fill(tab, aa));
		alpha = max(alpha, fill(tab, aa));
	}

	// Compressed layers and a fine light-catching bevel on the cut.
	float thickness = box(p - vec2(0.7, 2.4), half_size, corner_radius);
	color = mix(color, stock.rgb * 0.59 + fine, fill(thickness, aa));
	alpha = max(alpha, fill(thickness, aa));
	vec3 paper = stock.rgb * (0.97 - 0.105 * p.y / sheet_size.y - 0.045 * p.x / sheet_size.x);
	paper += pulp * 0.59 + fine * 0.32 + fibre * 0.046;
	paper += 0.086 * fill(-edge - 1.15, aa) - 0.055 * fill(-edge - 0.4, aa);

	if (brass_eyelet) {
		float frame = box(p, vec2(half_size.x * 0.59, half_size.y * 0.65), 6.0);
		float lines = max(fill(abs(frame) - 1.55, aa), fill(abs(frame + 5.0) - 0.78, aa));
		paper = mix(paper, ink.rgb, lines * clamp(0.78 + 0.31 * fibre, 0.42, 0.96));
		vec2 g = p + vec2(half_size.x - 26.0, 0.0);
		float r = length(g);
		float sheen = dot(g / max(0.01, r), vec2(-0.56, -0.83));
		vec3 brass = mix(vec3(0.34, 0.19, 0.075), vec3(1.0, 0.91, 0.61), 0.5 + 0.5 * sheen * sin((r - 8.0) * 1.6));
		paper *= 1.0 - 0.5 * fill(length(g - vec2(0.6, 1.4)) - 11.0, 1.4);
		paper = mix(paper, brass, fill(r - 10.6, aa));
		paper = mix(paper, vec3(0.18, 0.095, 0.046), fill(r - 6.9, aa));
	} else if (note) {
		float rule = max(abs(p.x) - half_size.x * 0.87, abs(abs(p.y) - half_size.y + 6.0) - 0.55);
		paper = mix(paper, ink.rgb, fill(rule, aa) * 0.51);
	} else {
		vec2 g = p + vec2(half_size.x - 15.0, 0.0);
		float staple = box(g, vec2(1.35, 16.0), 1.25);
		paper *= 1.0 - 0.55 * fill(box(g - vec2(0.5, 1.0), vec2(1.9, 17.0), 1.7), 1.0);
		paper = mix(paper, vec3(0.73, 0.69, 0.62) - 0.25 * g.x, fill(staple, aa));
	}
	color = mix(color, paper, fill(edge, aa));
	COLOR *= vec4(color, max(alpha, fill(edge, aa)));
}
