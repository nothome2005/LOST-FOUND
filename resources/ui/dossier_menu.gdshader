shader_type canvas_item;

// A light paper tooth at screen resolution, independent of the SVG scale.
void fragment() {
	float grain = fract(52.982 * fract(dot(FRAGCOORD.xy, vec2(0.06711, 0.00584))));
	COLOR.rgb += (grain - 0.5) * 0.045;
}
