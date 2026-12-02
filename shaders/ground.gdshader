// The ground plane (finished look only). Same PlaneMesh as the default scene.
//  1. Two greens broken up by the kit's terrain noise at two scales, so the ground isn't one flat colour.
//  2. Worn dirt where people walk (around the lane, the square and the doorsteps) and darker,
//     shaded ground under trees, both from a mask painted by tools/build.gd from the layout.
//  3. Ragged edges: the mask is pushed around by noise so the dirt never follows a straight line.
shader_type spatial;

uniform sampler2D mask_tex : filter_linear, repeat_disable; // R worn dirt, G under-tree shade
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float mask_extent = 64.0;
uniform vec3 grass_a : source_color = vec3(0.3, 0.44, 0.13);
uniform vec3 grass_b : source_color = vec3(0.44, 0.5, 0.18);
uniform vec3 dirt : source_color = vec3(0.46, 0.37, 0.26);
uniform vec3 dirt_dark : source_color = vec3(0.33, 0.26, 0.18);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 muv = wpos.xz / (2.0 * mask_extent) + 0.5;
	vec4 m = texture(mask_tex, muv);
	float n1 = texture(noise_tex, wpos.xz * 0.03).r;
	float n2 = texture(noise_tex, wpos.xz * 0.19 + 0.37).r;
	float n3 = texture(noise_tex, wpos.xz * 0.9 + 0.71).r;
	vec3 g = mix(grass_a, grass_b, smoothstep(0.3, 0.75, n1));
	g *= mix(0.82, 1.12, n2) * mix(0.92, 1.06, n3);
	float worn = smoothstep(0.35, 0.7, m.r + (n2 - 0.5) * 0.7 + (n3 - 0.5) * 0.25);
	vec3 d = mix(dirt_dark, dirt, n3) * mix(0.9, 1.08, n2);
	vec3 col = mix(g, d, worn);
	col *= mix(1.0, 0.62, m.g * (0.8 + 0.4 * n2));
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.3;
}
