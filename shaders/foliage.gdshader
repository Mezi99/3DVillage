// Tree and bush leaves (finished look only). Same texture as the imported material; what changes:
//  1. Wind: the canopy sways as a whole (stronger higher up) and each leaf card flutters.
//  2. Soft canopy normals: every leaf card's normal points out from the canopy's centre, so the
//     tree shades like one soft ball of leaves instead of hundreds of flat cards facing every way.
//  3. Light through the leaves (BACKLIGHT) and darker leaves deep inside the canopy.
//  4. A little colour variation per tree so copies of one model don't read as copies.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.35;
uniform vec3 tint_inner : source_color = vec3(0.55, 0.62, 0.45);
uniform vec3 tint_outer : source_color = vec3(1.08, 1.04, 0.86);
uniform float backlight_amount : hint_range(0.0, 2.0) = 0.55;
uniform float normal_soften : hint_range(0.0, 1.0) = 0.85;
uniform vec3 wind_dir = vec3(1.0, 0.0, 0.35);
uniform float wind_strength = 0.12;
uniform float wind_speed = 1.1;
uniform float flutter = 0.035;

// Set per tree by look.gd from the leaf surface's bounds (object space).
instance uniform vec3 canopy_center = vec3(0.0, 4.0, 0.0);
instance uniform float canopy_radius = 2.5;
instance uniform float canopy_base = 0.0;
instance uniform float hue_seed = 0.0;

varying vec3 sphere_n_view;
varying float depth_in_canopy;

void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp((VERTEX.y - canopy_base) / max(canopy_center.y * 2.0 - canopy_base, 0.01), 0.0, 1.2);
	float t = TIME * wind_speed;
	float phase = dot(MODEL_MATRIX[3].xyz, vec3(0.13, 0.0, 0.07));
	float sway = sin(t + phase) * 0.6 + sin(t * 2.31 + phase * 1.7) * 0.25;
	vec3 offs = normalize(wind_dir) * sway * wind_strength * h * h;
	offs += vec3(0.0, 1.0, 0.0) * sin(t * 6.3 + dot(wpos, vec3(1.9, 2.7, 1.3))) * flutter * h;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * offs;

	vec3 from_c = VERTEX - canopy_center;
	vec3 sn = normalize(from_c + vec3(0.0, 0.25 * canopy_radius, 0.0));
	vec3 n = normalize(mix(NORMAL, sn, normal_soften));
	NORMAL = n;
	sphere_n_view = normalize((MODELVIEW_MATRIX * vec4(n, 0.0)).xyz);
	depth_in_canopy = clamp(length(from_c) / max(canopy_radius, 0.01), 0.0, 1.0);
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	vec3 tint = mix(tint_inner, tint_outer, smoothstep(0.35, 1.0, depth_in_canopy));
	vec3 vary = vec3(1.0 + 0.08 * sin(hue_seed * 12.9), 1.0 + 0.06 * sin(hue_seed * 7.3 + 1.0), 1.0 - 0.05 * sin(hue_seed * 5.1));
	ALBEDO = tex.rgb * tint * vary;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(albedo_tex, 0));
	// Both faces of a card get the canopy normal (otherwise back faces are flipped and go dark).
	NORMAL = sphere_n_view;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	AO = mix(0.45, 1.0, smoothstep(0.2, 0.9, depth_in_canopy));
	AO_LIGHT_AFFECT = 0.35;
	BACKLIGHT = ALBEDO * backlight_amount;
}
