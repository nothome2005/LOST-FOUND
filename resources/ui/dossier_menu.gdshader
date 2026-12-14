shader_type canvas_item;

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

// Feather the unprinted paper into the existing fibres at the edges.
float patch(vec2 p, vec2 center, vec2 half_size, float feather) {
	vec2 distance_to_edge = abs(p - center) - half_size;
	return 1.0 - smoothstep(0.0, feather, max(distance_to_edge.x, distance_to_edge.y));
}

// The cut follows the inside edges of the photographed folder.
float edge(vec2 p, vec2 a, vec2 b) {
	vec2 d = normalize(b - a);
	return dot(p - a, vec2(-d.y, d.x));
}

void fragment() {
	vec2 p = UV * vec2(2720.0, 1530.0);
	// Preserve the contact shadows around the papers and clean up the exposed desk.
	float free_space = max(max(130.0 - p.x, p.x - 2591.0), p.y - 1500.0);
	float beyond_title = smoothstep(808.0, 865.0, abs(p.x - 1360.0));
	free_space = max(free_space, mix(66.0, 108.0, beyond_title) - p.y);
	float grain_line = texture(grain, p * vec2(0.00046, 0.011)).r - 0.5;
	float detail = texture(grain, p * vec2(0.0016, 0.075)).r - 0.5;
	float tooth = fract(52.982 * fract(dot(FRAGCOORD.xy, vec2(0.06711, 0.00584)))) - 0.5;
	vec3 wood = mix(vec3(0.71, 0.49, 0.32), vec3(0.54, 0.32, 0.19), UV.x * 0.55 + UV.y * 0.45);
	wood += 0.085 * grain_line + 0.044 * detail + tooth * 0.036;
	COLOR.rgb = mix(COLOR.rgb, wood * tint.rgb, smoothstep(0.0, 13.0, free_space));

	// Clear stray handwriting, residual tab silhouettes and smudges on the stock.
	float fibres = texture(grain, p / 84.0).r - 0.5;
	float paper = fibres * 0.032 + tooth * 0.073;
	float kraft = patch(p, vec2(2244, 1323), vec2(143, 65), 51.0);
	kraft = max(kraft, patch(p, vec2(2180, 846), vec2(175, 338), 55.0));
	vec3 stock = mix(vec3(0.805, 0.664, 0.49), vec3(0.717, 0.564, 0.401), UV.y);
	COLOR.rgb = mix(COLOR.rgb, (stock + paper) * tint.rgb, kraft);
	// Continue the bare stock beneath the moving cards, including their outer edges.
	float under_tab = patch(p, vec2(1774.0, 587.0), vec2(122.0, 35.0), 15.0);
	vec2 backing = vec2(p.x - 82.0, p.y - 72.0);
	COLOR.rgb = mix(COLOR.rgb, texture(TEXTURE, backing * TEXTURE_PIXEL_SIZE).rgb * tint.rgb, under_tab);
	float note_edge = patch(p, vec2(2449.0, 1361.0), vec2(49.0, 51.0), 13.0);
	float wire = patch(p, vec2(2525.0, 1368.0), vec2(14.0, 28.0), 5.0);
	vec3 backing_paper = texture(TEXTURE, vec2(p.x, 1288.0 - (p.y - 1300.0) * 0.63) * TEXTURE_PIXEL_SIZE).rgb;
	COLOR.rgb = mix(COLOR.rgb, backing_paper * tint.rgb, max(note_edge, wire));
	float margin = patch(p, vec2(234, 799), vec2(14, 69), 10.0);
	vec2 source = vec2(p.x, 921.0 + 0.43 * (p.y - 800.0));
	COLOR.rgb = mix(COLOR.rgb, texture(TEXTURE, source * TEXTURE_PIXEL_SIZE).rgb * tint.rgb, margin);
	float header = patch(p, vec2(700, 295), vec2(58, 24), 42.0);
	header = max(header, patch(p, vec2(1852, 105), vec2(132, 17), 17.0));
	vec2 clean = vec2(1260.0 + mod(p.x, 375.0), p.y + 12.0);
	COLOR.rgb = mix(COLOR.rgb, texture(TEXTURE, clean * TEXTURE_PIXEL_SIZE).rgb * tint.rgb, header);

	// Leave the ink frame intact for the live version label.
	vec2 axis = vec2(0.9848, 0.17365);
	vec2 offset = p - vec2(2061.0, 303.0);
	vec2 stamp_local = vec2(dot(offset, axis), dot(offset, vec2(-axis.y, axis.x)));
	float inset = patch(stamp_local, vec2(0.0), vec2(61.0, 30.0), 2.0);
	COLOR.rgb = mix(COLOR.rgb, texture(TEXTURE, clean * TEXTURE_PIXEL_SIZE).rgb * tint.rgb, inset);

	// Leave a strip of unprinted card between the approval stamp and the cut.
	vec2 across = normalize(vec2(1.0, 0.43));
	vec2 along = vec2(-across.y, across.x);
	vec2 local = p - vec2(512.0, 590.0);
	vec2 label = vec2(dot(local, across), dot(local, along));
	float old_stamp = patch(label, vec2(0.0), vec2(40.0, 127.0), 12.0);
	vec2 plain = vec2(368.0 + label.x, 558.0 + label.y);
	COLOR.rgb = mix(COLOR.rgb, texture(TEXTURE, plain * TEXTURE_PIXEL_SIZE).rgb * tint.rgb, old_stamp);
	vec2 stamp = label + vec2(51.0, 0.0);
	vec2 stamp_uv = (p + 51.0 * across) * TEXTURE_PIXEL_SIZE;
	float ink = patch(stamp, vec2(0.0), vec2(34.0, 120.0), 4.0);
	COLOR.rgb = mix(COLOR.rgb, texture(TEXTURE, stamp_uv).rgb * tint.rgb, ink);

	float cut = min(p.y - 383.0, 1450.0 - p.y);
	cut = min(cut, edge(p, vec2(390, 884), vec2(648, 383)));
	cut = min(cut, edge(p, vec2(678, 1376), vec2(390, 884)));
	if (p.x < 1210.0) {
		cut = min(cut, edge(p, vec2(1210, 1413), vec2(678, 1376)));
	} else if (p.x < 1332.0) {
		cut = min(cut, edge(p, vec2(1332, 1450), vec2(1210, 1413)));
	}
	float right = 1651.0 + (p.y - 590.0) * 0.11;
	if (p.y < 590.0) {
		right = mix(1450.0, 1651.0, (p.y - 383.0) / 207.0);
	} else if (p.y > 1226.0) {
		right = mix(1721.0, 1450.0, (p.y - 1226.0) / 224.0);
	}
	cut = min(cut, right - p.x);
	float aa = max(fwidth(p.x) * 0.65, 0.75);
	float opening = smoothstep(-aa, aa, cut);
	COLOR.rgb = mix(COLOR.rgb, vec3(0.19, 0.10, 0.055), opening);
	COLOR.a *= 1.0 - opening * mix(0.42, 1.0, smoothstep(0.0, 35.0, cut));
}
