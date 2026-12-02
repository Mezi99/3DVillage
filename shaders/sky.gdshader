// Finished sky (replaces the ProceduralSkyMaterial when the sky trick is on).
//  - Zenith-to-horizon gradient that warms toward the sun's side of the sky.
//  - Sun disc and a wide glow, driven by the scene's DirectionalLight3D.
//  - Drifting clouds on a flat cloud layer, lit from the sun's side, with a bright rim near the sun.
//  - Two ranges of distant mountains painted into the horizon, hazed into the sky colour.
// Everything here also lights the scene: the sky is the ambient light and reflection source.
shader_type sky;
render_mode use_debanding;

uniform vec3 zenith_color : source_color = vec3(0.22, 0.4, 0.72);
uniform vec3 horizon_color : source_color = vec3(0.78, 0.8, 0.82);
uniform vec3 sun_side_horizon : source_color = vec3(1.0, 0.78, 0.55);
uniform vec3 ground_color : source_color = vec3(0.16, 0.15, 0.13);
uniform float sky_energy = 1.0;
uniform float sun_disc_size = 0.022;
uniform float sun_glow_power = 6.0;
uniform float sun_glow_strength = 0.55;

uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.46;
uniform float cloud_softness : hint_range(0.01, 0.5) = 0.16;
uniform float cloud_scale = 0.32;
uniform vec2 cloud_wind = vec2(0.004, 0.0015);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.95, 0.88);
uniform vec3 cloud_shade : source_color = vec3(0.56, 0.6, 0.7);

uniform vec3 mountain_near : source_color = vec3(0.3, 0.38, 0.38);
uniform vec3 mountain_far : source_color = vec3(0.46, 0.54, 0.6);

float cloud_density(vec2 uv) {
	float n = texture(cloud_noise, uv).r * 0.6;
	n += texture(cloud_noise, uv * 2.3 + vec2(0.37, 0.11)).r * 0.28;
	n += texture(cloud_noise, uv * 5.1 + vec2(0.71, 0.53)).r * 0.12;
	return n;
}

float ridge(float az, float freq, float seed) {
	float r = 0.0;
	float amp = 1.0;
	float f = freq;
	for (int i = 0; i < 4; i++) {
		r += amp * (0.5 + 0.5 * sin(az * f + seed * float(i + 1) * 1.7) * cos(az * f * 0.53 + seed * 2.3));
		amp *= 0.5;
		f *= 2.1;
	}
	return r / 1.875;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 L = LIGHT0_ENABLED ? normalize(LIGHT0_DIRECTION) : vec3(0.0, 1.0, 0.0);
	float mu = dot(d, L);
	float sun_side = clamp(dot(normalize(vec2(d.x, d.z) + 1e-4), normalize(vec2(L.x, L.z) + 1e-4)) * 0.5 + 0.5, 0.0, 1.0);
	float h = d.y;

	vec3 hz = mix(horizon_color, sun_side_horizon, pow(sun_side, 3.0));
	vec3 col = mix(hz, zenith_color, pow(clamp(h, 0.0, 1.0), 0.45));
	if (h < 0.0) {
		col = mix(hz, ground_color, clamp(-h * 6.0, 0.0, 1.0));
	}

	// Sun glow and disc.
	vec3 sun_col = LIGHT0_ENABLED ? LIGHT0_COLOR : vec3(1.0);
	col += sun_col * pow(max(mu, 0.0), sun_glow_power) * sun_glow_strength;
	col += sun_col * pow(max(mu, 0.0), 220.0) * 1.5;
	if (!AT_CUBEMAP_PASS) {
		col += sun_col * 18.0 * smoothstep(cos(sun_disc_size), cos(sun_disc_size * 0.7), mu);
	}

	// Clouds on a flat layer above the village.
	if (h > 0.0) {
		vec2 uv = d.xz / (h + 0.12) * cloud_scale + TIME * cloud_wind;
		float n = cloud_density(uv);
		float a = smoothstep(cloud_coverage, cloud_coverage + cloud_softness, n);
		a *= smoothstep(0.0, 0.16, h);
		// Light: brighter where the cloud layer thins toward the sun, darker in thick cores.
		float thick = smoothstep(cloud_coverage, cloud_coverage + 0.35, n);
		vec3 c = mix(cloud_lit, cloud_shade, thick * 0.75) * (0.85 + 0.35 * sun_side);
		c += sun_col * pow(max(mu, 0.0), 12.0) * (1.0 - thick) * 1.2;
		col = mix(col, c * (0.9 + 0.2 * h), a * 0.92);
	}

	// Distant mountains: two hazy ridgelines just above the horizon.
	float az = atan(d.x, d.z);
	float far_h = 0.02 + 0.11 * pow(ridge(az, 3.0, 1.3), 1.6);
	float near_h = 0.01 + 0.07 * pow(ridge(az + 1.1, 5.0, 4.1), 1.4);
	if (h < far_h && h > -0.02) {
		col = mix(col, mix(mountain_far, hz, 0.35), 0.85);
	}
	if (h < near_h && h > -0.02) {
		col = mix(col, mix(mountain_near, hz, 0.2), 0.9);
	}

	COLOR = col * sky_energy;
}
