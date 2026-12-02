// Debug view (demo only): draws the model's own vertex colour, unlit. On the grass that is the gradient
// the grass shader reads, black at the root to white at the tip.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform bool use_alpha = false;

void fragment() {
	ALBEDO = vec3(COLOR.r);
	if (use_alpha) {
		ALPHA = texture(albedo_tex, UV).a;
		ALPHA_SCISSOR_THRESHOLD = 0.35;
	}
}
