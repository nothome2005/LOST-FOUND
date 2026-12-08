shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 chip_light : source_color = vec3(0.58, 0.45, 0.29);
uniform vec3 chip_mid : source_color = vec3(0.42, 0.31, 0.19);
uniform vec3 chip_dark : source_color = vec3(0.24, 0.16, 0.09);
uniform vec3 sawdust_fleck : source_color = vec3(0.68, 0.55, 0.36);

varying vec3 v_local_pos;
varying vec3 v_local_nrm;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

// Voronoi-based pressed wood-chip pattern for ДСП (particleboard)
vec2 chip_voronoi(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	float md = 8.0;
	float cell_id = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < md) {
				md = d;
				cell_id = hash21(n + g);
			}
		}
	}
	return vec2(sqrt(md), cell_id);
}

void vertex() {
	v_local_pos = VERTEX;
	v_local_nrm = NORMAL;
}

float chip_height(vec2 p) {
	vec2 c1 = chip_voronoi(p * 34.0);
	vec2 c2 = chip_voronoi(p * 78.0 + vec2(13.7, 7.1));
	float fine = hash21(floor(p * 260.0));
	return c1.y * 0.50 + c2.y * 0.32 + fine * 0.18;
}

void fragment() {
	// Project using object-space coordinates so it works cleanly regardless of mesh UVs
	vec3 an = abs(v_local_nrm);
	vec2 p = v_local_pos.xy;
	if (an.x > an.y && an.x > an.z) {
		p = v_local_pos.zy;
	} else if (an.y > an.z) {
		p = v_local_pos.xz;
	}

	vec2 big_chip = chip_voronoi(p * 34.0);
	vec2 small_chip = chip_voronoi(p * 78.0 + vec2(13.7, 7.1));
	float fine_dust = hash21(floor(p * 260.0));

	vec3 col = mix(chip_dark, chip_mid, smoothstep(0.18, 0.72, big_chip.y));
	col = mix(col, chip_light, smoothstep(0.45, 0.92, small_chip.y) * 0.72);

	// Bright sawdust flecks & dark resin pockets
	float bright_fleck = step(0.86, fine_dust);
	float dark_pocket = step(0.88, 1.0 - small_chip.y) * smoothstep(0.15, 0.55, small_chip.x);
	col = mix(col, sawdust_fleck, bright_fleck * 0.55);
	col = mix(col, chip_dark * 0.65, dark_pocket * 0.6);

	ALBEDO = col;
	ROUGHNESS = clamp(0.76 + (1.0 - big_chip.y) * 0.20, 0.64, 0.96);
	METALLIC = 0.0;
	SPECULAR = 0.25;

	// Crisp bump normal from wood chips
	float eps = 0.0025;
	float h0 = chip_height(p);
	float hx = chip_height(p + vec2(eps, 0.0));
	float hy = chip_height(p + vec2(0.0, eps));
	vec3 bump = normalize(vec3((h0 - hx) * 6.5, (h0 - hy) * 6.5, 1.0));
	NORMAL_MAP = bump * 0.5 + 0.5;
}
