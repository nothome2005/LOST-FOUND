shader_type sky;

// High-altitude golden-hour sky with Rayleigh/Mie atmospheric scattering,
// drifting upper cirrus streaks, and a true 3D raymarched volumetric cumulus cloud sea below.

uniform vec3 zenith_color : source_color = vec3(0.06, 0.18, 0.46);
uniform vec3 mid_sky_color : source_color = vec3(0.22, 0.47, 0.78);
uniform vec3 horizon_color : source_color = vec3(0.98, 0.71, 0.45);
uniform vec3 sun_tint : source_color = vec3(1.0, 0.88, 0.68);

uniform vec3 cloud_sun_color : source_color = vec3(1.0, 0.90, 0.76);
uniform vec3 cloud_ambient_top : source_color = vec3(0.58, 0.68, 0.86);
uniform vec3 cloud_ambient_base : source_color = vec3(0.22, 0.28, 0.46);

uniform float flight_speed = 68.0;
uniform float cloud_top_alt = -24.0;
uniform float cloud_bottom_alt = -155.0;
uniform float cloud_scale = 0.0042;
uniform float cloud_coverage = 0.62;
uniform float cloud_density_mult = 0.055;
uniform int march_steps = 44;

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	return mix(
		mix(mix(n000, n100, u.x), mix(n010, n110, u.x), u.y),
		mix(mix(n001, n101, u.x), mix(n011, n111, u.x), u.y),
		u.z
	);
}

float fbm2(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 r = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 5; i++) {
		v += a * noise2(p);
		p = r * p * 2.04 + vec2(13.7, 29.3);
		a *= 0.5;
	}
	return v;
}

float fbm3(vec3 p) {
	float v = 0.0;
	float a = 0.52;
	for (int i = 0; i < 4; i++) {
		v += a * noise3(p);
		p = p * 2.06 + vec3(11.3, 7.1, 19.7);
		a *= 0.48;
	}
	return v;
}

float hg_phase(float cos_theta, float g) {
	float g2 = g * g;
	return (1.0 - g2) / (4.0 * PI * pow(max(1.0 + g2 - 2.0 * g * cos_theta, 0.001), 1.5));
}

float sample_cloud_density(vec3 world_p, out float height_frac) {
	float slab_h = max(cloud_top_alt - cloud_bottom_alt, 1.0);
	height_frac = clamp((world_p.y - cloud_bottom_alt) / slab_h, 0.0, 1.0);
	if (height_frac <= 0.001 || height_frac >= 0.999) {
		return 0.0;
	}

	// Scroll clouds backward along -Z as the aircraft flies toward +Z
	vec3 sp = (world_p + vec3(0.0, 0.0, TIME * flight_speed)) * cloud_scale;

	// Large cumulus towers + finer billowy erosion
	float base_shape = fbm3(sp);
	float billow_detail = noise3(sp * 3.1 + vec3(4.2, -1.7, 8.3));
	float shape = base_shape * 0.78 + billow_detail * 0.22;

	// Classic cumulus vertical profile: flat dense base, billowing rounded cauliflower tops
	float bottom_round = smoothstep(0.0, 0.18, height_frac);
	float top_round = smoothstep(1.0, 0.32, height_frac);
	float height_envelope = bottom_round * top_round;

	// Make cloud tops break into distinct puffy towers while lower deck stays fuller
	float threshold = mix(1.0 - cloud_coverage, 0.72, pow(height_frac, 1.3));
	float density = smoothstep(threshold, threshold + 0.34, shape) * height_envelope;

	// Carve fluffy cauliflower pockets near cloud edges
	density = max(0.0, density - (1.0 - billow_detail) * 0.16 * smoothstep(0.3, 0.95, height_frac));
	return density;
}

vec3 render_sky_background(vec3 dir, vec3 sun_dir) {
	float up = clamp(dir.y, 0.0, 1.0);
	// Smooth Rayleigh-like gradient: horizon -> mid azure -> deep cobalt zenith
	vec3 sky = mix(horizon_color, mid_sky_color, smoothstep(0.0, 0.26, pow(up, 0.72)));
	sky = mix(sky, zenith_color, smoothstep(0.20, 0.85, up));

	// Warm sunset glow band around the sun azimuth near the horizon
	float sun_dot = clamp(dot(dir, sun_dir), 0.0, 1.0);
	float horizon_glow = pow(1.0 - abs(dir.y), 5.0) * (0.35 + 0.65 * pow(sun_dot, 2.0));
	sky += sun_tint * horizon_glow * 0.42;

	// Mie forward halo + crisp solar disc
	float mie = pow(sun_dot, 9.0) * 0.48 + pow(sun_dot, 64.0) * 1.1;
	float sun_disc = smoothstep(0.9985, 0.9994, sun_dot) * 4.5;
	sky += sun_tint * (mie + sun_disc);

	// High-altitude wispy cirrus streaks in upper sky
	if (dir.y > 0.025) {
		vec2 cirrus_uv = dir.xz / (dir.y + 0.16) * 0.55 + vec2(0.0, TIME * 0.008);
		float warp = fbm2(cirrus_uv * 1.4);
		float streaks = fbm2(cirrus_uv * vec2(1.1, 3.2) + vec2(warp * 0.85, -warp * 0.4));
		float cirrus_mask = smoothstep(0.56, 0.82, streaks) * smoothstep(0.025, 0.18, dir.y) * smoothstep(0.88, 0.25, dir.y);
		vec3 cirrus_col = mix(vec3(0.96, 0.94, 0.96), vec3(1.0, 0.84, 0.66), pow(sun_dot, 2.0) * 0.85 + (1.0 - up) * 0.35);
		sky = mix(sky, cirrus_col, cirrus_mask * 0.45);
	}

	return sky;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 sun_dir = LIGHT0_ENABLED ? normalize(LIGHT0_DIRECTION) : normalize(vec3(-0.55, 0.22, 0.80));
	vec3 bg_sky = render_sky_background(dir, sun_dir);

	// Raymarch volumetric cumulus cloud sea for rays below or skimming the horizon
	if (dir.y < 0.02) {
		// Slight virtual Earth curvature lift so distant clouds curve gracefully into the horizon
		float ray_y = min(dir.y, -0.008);
		float t_start = cloud_top_alt / ray_y;
		float t_end = cloud_bottom_alt / ray_y;
		t_start = clamp(t_start, 20.0, 2600.0);
		t_end = clamp(t_end, t_start + 40.0, min(t_start + 900.0, 3400.0));

		int steps = clamp(march_steps, 16, 64);
		float dt = (t_end - t_start) / float(steps);

		// Interleaved noise jitter removes step banding completely
		float jitter = hash21(FRAGCOORD.xy + fract(TIME) * 17.0);
		float t = t_start + dt * jitter;

		float cos_theta = dot(dir, sun_dir);
		float phase = mix(hg_phase(cos_theta, 0.68), hg_phase(cos_theta, -0.22), 0.35);
		float phase_boost = 0.65 + phase * 3.2;

		vec3 scattered = vec3(0.0);
		float transmittance = 1.0;

		for (int i = 0; i < 64; i++) {
			if (i >= steps || transmittance < 0.015) {
				break;
			}
			vec3 p = dir * t;
			// Curve cloud deck gently down with distance to simulate Earth's curvature
			float dist_sq = dot(p.xz, p.xz);
			p.y += dist_sq * 0.000018;

			float h_frac = 0.0;
			float dens = sample_cloud_density(p, h_frac);
			if (dens > 0.002) {
				// 3-tap directional sun shadow march
				float sun_od = 0.0;
				float h_tmp = 0.0;
				sun_od += sample_cloud_density(p + sun_dir * 18.0, h_tmp) * 18.0;
				sun_od += sample_cloud_density(p + sun_dir * 48.0, h_tmp) * 30.0;
				sun_od += sample_cloud_density(p + sun_dir * 96.0, h_tmp) * 48.0;

				float beer = exp(-sun_od * cloud_density_mult * 1.45);
				float powder = 1.0 - exp(-dens * dt * cloud_density_mult * 2.2);
				float sun_energy = mix(beer, beer * (0.45 + 0.9 * powder), 0.55) * phase_boost;

				// Ambient sky illumination: bright sky-blue on tops, deep atmospheric indigo under bases
				vec3 amb = mix(cloud_ambient_base, cloud_ambient_top, smoothstep(0.05, 0.85, h_frac));
				vec3 step_light = cloud_sun_color * sun_energy * 1.45 + amb * 0.72;

				// Aerial perspective blends distant cloud billows seamlessly into golden horizon haze
				float aerial = smoothstep(180.0, 1150.0, t);
				step_light = mix(step_light, horizon_color * 1.03, aerial * 0.94);

				float step_ext = dens * dt * cloud_density_mult;
				float step_trans = exp(-step_ext);
				scattered += transmittance * step_light * (1.0 - step_trans);
				transmittance *= step_trans;
			}
			t += dt;
		}

		// Warm luminous cloud-deck underglow so distant horizon never shows a dark band
		vec3 under_deck = mix(cloud_ambient_top * 0.85, horizon_color * 0.98, smoothstep(120.0, 680.0, t_start));
		vec3 cloud_final = scattered + under_deck * transmittance;

		// Feather smoothly into the golden horizon sky
		float horizon_blend = smoothstep(-0.085, 0.012, dir.y);
		COLOR = mix(cloud_final, bg_sky, horizon_blend);
	} else {
		COLOR = bg_sky;
	}
}
