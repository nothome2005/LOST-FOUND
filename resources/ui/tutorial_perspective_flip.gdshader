shader_type canvas_item;

// True 2D-to-3D perspective flip shader around either the top or bottom hinge edge.
// At flip_angle = 0.0 this is a pixel-exact identity pass-through.

uniform float flip_angle : hint_range(0.0, 1.565) = 0.0;
uniform bool hinge_at_bottom = false;
uniform float camera_distance : hint_range(1.6, 8.0) = 3.2;
uniform float shade_strength : hint_range(0.0, 0.7) = 0.36;
uniform float crease_shadow : hint_range(0.0, 0.5) = 0.14;

void fragment() {
	if (flip_angle <= 0.0005) {
		vec4 base_col = texture(TEXTURE, UV);
		// Subtle static crease shadow near the spiral hinge when open
		float v_open = hinge_at_bottom ? (1.0 - UV.y) : UV.y;
		float crease = 1.0 - crease_shadow * exp(-v_open * 22.0);
		COLOR = vec4(base_col.rgb * crease, base_col.a);
	} else {
		float ca = cos(flip_angle);
		float sa = sin(flip_angle);
		float y_screen = hinge_at_bottom ? (1.0 - UV.y) : UV.y;
		float u_screen = UV.x - 0.5;

		float denom = ca * camera_distance + y_screen * sa;
		if (denom <= 0.0001) {
			COLOR = vec4(0.0);
		} else {
			float v_src = (y_screen * camera_distance) / denom;
			float persp_inv = 1.0 - (v_src * sa) / camera_distance;
			float u_src = u_screen * persp_inv;

			vec2 src_uv = vec2(u_src + 0.5, hinge_at_bottom ? (1.0 - v_src) : v_src);

			if (src_uv.x < 0.0 || src_uv.x > 1.0 || src_uv.y < 0.0 || src_uv.y > 1.0) {
				COLOR = vec4(0.0);
			} else {
				vec4 tex = texture(TEXTURE, src_uv);
				// Soft anti-aliased clipping at the swinging free edge
				float edge_aa = smoothstep(1.0, 0.992, v_src) * smoothstep(0.0, 0.004, v_src);
				// Directional lighting as the page tilts away from flat
				float tilt_shade = 1.0 - shade_strength * sa * (0.4 + 0.6 * v_src);
				// Crease darkening near the spiral binding
				float crease = 1.0 - (crease_shadow + 0.18 * sa) * exp(-v_src * 18.0);
				COLOR = vec4(tex.rgb * tilt_shade * crease, tex.a * edge_aa);
			}
		}
	}
}
