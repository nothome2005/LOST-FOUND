shader_type canvas_item;

uniform float scanline_count : hint_range(120.0, 900.0) = 420.0;
uniform float scanline_alpha : hint_range(0.0, 0.3) = 0.075;
uniform float grille_alpha : hint_range(0.0, 0.2) = 0.03;
uniform float vignette_strength : hint_range(0.0, 0.6) = 0.24;

void fragment() {
	vec2 uv = UV;
	float scan = sin(uv.y * scanline_count * 3.14159265) * 0.5 + 0.5;
	float grille = sin(uv.x * 960.0 * 3.14159265) * 0.5 + 0.5;

	vec2 d = (uv - vec2(0.5)) * vec2(1.0, 1.12);
	float vig = smoothstep(0.32, 0.86, dot(d, d) * 2.0) * vignette_strength;

	float dark = (1.0 - scan) * scanline_alpha + (1.0 - grille) * grille_alpha + vig;
	COLOR = vec4(0.01, 0.03, 0.02, clamp(dark, 0.0, 0.45));
}
