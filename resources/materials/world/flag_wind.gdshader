shader_type spatial;

// Wind-driven cloth for the yard flag. The hoist edge (UV.x = 0) stays pinned
// to the pole while the fly edge whips through layered travelling waves.

render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 flag_size = vec2(3.6, 1.8);
uniform float wind_strength : hint_range(0.0, 2.0) = 1.15;
uniform float wave_speed : hint_range(0.0, 3.0) = 1.45;
uniform float wave_amplitude : hint_range(0.0, 2.0) = 1.05;
uniform float ripple_amount : hint_range(0.0, 1.0) = 0.55;
uniform float fabric_roughness : hint_range(0.0, 1.0) = 0.84;
uniform float backlight_amount : hint_range(0.0, 1.0) = 0.22;

// Cloth offset in metres. x is the hoist-to-fly axis, y points down the flag.
vec3 flag_offset(vec2 uv, float time) {
	float reach = pow(clamp(uv.x, 0.0, 1.0), 1.25);
	float gust = 0.82 + 0.18 * sin(time * 0.85 + 1.7)
			+ 0.10 * sin(uv.x * 3.4 - time * 1.9);
	float slow = sin(uv.x * 4.6 - time * 6.6 + uv.y * 1.8) * 0.60;
	float mid = sin(uv.x * 8.4 - time * 9.8 - uv.y * 2.8 + 0.7) * 0.25;
	float fast = sin(uv.x * 16.0 - time * 14.0 + uv.y * 5.2) * 0.12 * ripple_amount;
	float lift = sin(uv.x * 3.4 - time * 5.0 + uv.y * 2.2) * 0.22
			+ sin(uv.x * 7.2 - time * 8.4 - uv.y * 1.4) * 0.10;
	float amount = reach * gust * wave_amplitude * wind_strength;
	return vec3(0.0, amount * lift - reach * 0.06, amount * (slow + mid + fast));
}

void vertex() {
	float time = TIME * wave_speed;
	vec2 uv = UV;
	float step_uv = 0.012;
	vec3 base = flag_offset(uv, time);
	vec3 along = flag_offset(uv + vec2(step_uv, 0.0), time);
	vec3 down = flag_offset(uv + vec2(0.0, step_uv), time);
	vec3 tangent_x = vec3(flag_size.x, 0.0, 0.0) + (along - base) / step_uv;
	vec3 tangent_y = vec3(0.0, -flag_size.y, 0.0) + (down - base) / step_uv;
	NORMAL = normalize(cross(tangent_y, tangent_x));
	VERTEX += base;
}

void fragment() {
	vec3 albedo = texture(albedo_texture, UV).rgb;
	ALBEDO = albedo;
	ROUGHNESS = fabric_roughness;
	METALLIC = 0.0;
	SPECULAR = 0.18;
	BACKLIGHT = albedo * backlight_amount;
	NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);
}
