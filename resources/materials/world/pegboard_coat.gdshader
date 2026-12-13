shader_type spatial;

uniform sampler2D surface_orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 enamel : source_color = vec3(0.22, 0.36, 0.39);

void fragment() {
	vec2 coord = UV * vec2(1.64, 0.934);
	vec3 finish = texture(surface_orm, coord).rgb;
	float shade = COLOR.r;
	float edge = min(min(coord.x, 1.64-coord.x), min(coord.y, 0.934-coord.y));
	float rub = (1.0-smoothstep(0.01, 0.045, edge)) * finish.g;
	ALBEDO = mix(enamel, vec3(0.18, 0.21, 0.22), rub * 0.45)
		* (0.84 + 0.28*finish.g) * shade;
	AO = finish.r * shade;
	ROUGHNESS = clamp(0.37 + finish.g*0.45 - rub*0.12, 0.3, 0.86);
	METALLIC = 0.16 + 0.35* rub;
	NORMAL_MAP = texture(surface_normal, coord).rgb;
	NORMAL_MAP_DEPTH = 0.42;
}
