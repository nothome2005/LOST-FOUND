shader_type spatial;
render_mode unshaded, blend_add, depth_test_default, depth_draw_never, cull_disabled,
		shadows_disabled, fog_disabled, ambient_light_disabled;
stencil_mode write, compare_always, 1;

void fragment() {
	// Zero additive color leaves the underlying PBR surface untouched while tagging visible luggage in stencil.
	ALBEDO = vec3(0.0);
	ALPHA = 1.0;
}
