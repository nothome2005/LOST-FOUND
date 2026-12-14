shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never;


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
	float fiber = sin(p.x * 820.0 + sin(p.y * 520.0)) * 0.12;
	float phase = (log(r * profile) / growth - (a - t)) / TAU + fiber * 0.008;
	float layer = fract(phase) * 4.0;
	float u = fract(layer);
	float aa = clamp(fwidth(phase) * 4.0, 0.004, 0.35);
	vec3 stock = layer < 1.0 ? paper.rgb : (layer < 2.0 ? kraft.rgb : (layer < 3.0 ? leather.rgb : base.rgb));
	// Recessed shadow and a thin illuminated cut face on each sheet.
	float light = 1.0 - 0.71 * exp(-u * 6.5);
	light += 0.36 * smoothstep(1.0 - aa * 2.0, 1.0, u);
	float tooth = fract(52.982 * fract(dot(FRAGCOORD.xy, vec2(0.06711, 0.00584)))) - 0.5;
	ALBEDO = mix(base.rgb, stock * light * (1.0 + tooth * 0.14), smoothstep(0.001, 0.009, r));
	ALPHA = 1.0;
}
