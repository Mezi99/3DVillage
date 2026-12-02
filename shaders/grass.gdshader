// Grass, flowers and small plants (finished look only). Same texture as the imported material.
//  1. Wind: blades bend from the root; gusts roll across the field (a noise texture scrolling in
//     world space), so neighbouring clumps move together instead of each on its own beat.
//  2. Root-to-tip shading from the model's own vertex colour (0 at the root, 1 at the tip): dark
//     at the base, where blades shade each other, brighter at the tips.
//  3. Up-facing normals: the clump is lit like the ground it grows out of, not like a pile of cards,
//     so it blends into the ground instead of sparkling.
//  4. Patchy colour across the field, from the same terrain noise the ground uses.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform bool use_alpha = false;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.35;
uniform bool tip_from_vertex_color = true;
uniform float plant_height = 1.0; // object-space height, for plants without the vertex gradient
uniform vec3 root_tint : source_color = vec3(0.42, 0.5, 0.32);
uniform vec3 tip_tint : source_color = vec3(1.05, 1.03, 0.9);
uniform vec3 dry_tint : source_color = vec3(1.25, 1.1, 0.7);
uniform float up_normal : hint_range(0.0, 1.0) = 0.75;
uniform vec2 wind_dir = vec2(1.0, 0.35);
uniform float wind_strength = 0.22;
uniform float wind_speed = 1.6;
uniform float backlight_amount : hint_range(0.0, 2.0) = 0.5;
// Demo only (the "wrong way" beat): 1.0 moves every vertex like the tips, so the whole clump slides.
uniform float slide_all : hint_range(0.0, 1.0) = 0.0;

varying float tip;
varying vec3 wpos;

void vertex() {
	tip = tip_from_vertex_color ? COLOR.r : clamp(VERTEX.y / max(plant_height, 0.01), 0.0, 1.0);
	float bend = mix(tip, 1.0, slide_all);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 wd = normalize(wind_dir);
	float gust = texture(noise_tex, wpos.xz * 0.025 - TIME * 0.06 * wd).r;
	float sway = sin(TIME * wind_speed + dot(wpos.xz, vec2(0.55, 0.35))) * 0.5 + 0.5;
	vec3 offs = vec3(wd.x, -0.15, wd.y) * (sway * 0.5 + gust * 1.2) * wind_strength * bend * bend;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * offs;
	vec3 up_obj = normalize(inverse(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0));
	NORMAL = normalize(mix(NORMAL, up_obj, up_normal));
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	float patch = texture(noise_tex, wpos.xz * 0.045).r;
	vec3 tint = mix(root_tint, mix(tip_tint, dry_tint, smoothstep(0.55, 0.8, patch)), smoothstep(0.0, 0.85, tip));
	ALBEDO = tex.rgb * tint;
	if (use_alpha) {
		ALPHA = tex.a;
		ALPHA_SCISSOR_THRESHOLD = alpha_cut;
		ALPHA_ANTIALIASING_EDGE = 0.3;
		ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(albedo_tex, 0));
	}
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	AO = mix(0.35, 1.0, smoothstep(0.0, 0.7, tip));
	AO_LIGHT_AFFECT = 0.5;
	BACKLIGHT = ALBEDO * backlight_amount * tip;
}
