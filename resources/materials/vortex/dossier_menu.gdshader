shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never;


uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float angular_speed : hint_range(0.0, 1.0) = 0.15;
uniform vec4 paper : source_color = vec4(0.81, 0.68, 0.52, 1.0);
uniform vec4 kraft : source_color = vec4(0.69, 0.49, 0.32, 1.0);
uniform vec4 leather : source_color = vec4(0.46, 0.30, 0.22, 1.0);
uniform vec4 base : source_color = vec4(0.29, 0.185, 0.15, 1.0);

void fragment() {
	float turn = TIME * angular_speed;
	vec2 p = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * (UV - 0.5);
	float r = max(length(p), 0.0001);
	float a = atan(p.y, p.x);
	// Straight segments between vertices of a logarithmic spiral.
	float step_angle = TAU / 7.0;
	float growth = 0.205;
	float t = mod(a, step_angle);
	float profile = (sin(step_angle - t) + sin(t) * exp(-growth * step_angle)) / sin(step_angle);
	float fiber = texture(grain, p * 12.0).r - 0.5;
	float phase = (log(r * profile) / growth - (a - t)) / TAU + fiber * 0.0013;
	float layer = fract(phase) * 4.0;
	float u = fract(layer);
	float aa = clamp(length(fwidth(p)) / (TAU * growth * r) * 2.0, 0.001, 0.3);
	vec3 stock = layer < 1.0 ? paper.rgb : (layer < 2.0 ? kraft.rgb : (layer < 3.0 ? leather.rgb : base.rgb));
	// Recessed shadow and a thin illuminated cut face on each sheet.
	float light = 1.0 - 0.71 * exp(-u * 6.5);
	light += 0.36 * smoothstep(1.0 - aa * 2.0, 1.0, u);
	// Integrate the two neighbouring sheets where a cut crosses a screen pixel.
	vec3 previous = layer < 1.0 ? base.rgb : (layer < 2.0 ? paper.rgb : (layer < 3.0 ? kraft.rgb : leather.rgb));
	vec3 next_sheet = layer < 1.0 ? kraft.rgb : (layer < 2.0 ? leather.rgb : (layer < 3.0 ? base.rgb : paper.rgb));
	vec3 shaded = mix(previous * 1.26, stock * light, smoothstep(-aa, aa, u));
	shaded = mix(shaded, next_sheet * 0.29, smoothstep(1.0 - aa, 1.0 + aa, u));
	float tooth = texture(grain, p * vec2(42.0, 55.0)).r - 0.5;
	ALBEDO = mix(base.rgb, shaded * (1.0 + fiber * 0.12 + tooth * 0.24), smoothstep(0.001, 0.009, r));
	ALPHA = 1.0;
}
