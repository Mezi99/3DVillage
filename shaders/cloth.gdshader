// Banner cloth (finished look only): a travelling wave that grows away from the pole.
// Same texture and material values as the imported StandardMaterial3D, copied in by look.gd.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic;
uniform bool has_normal = false;
uniform bool has_orm = false;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform vec3 pole_axis = vec3(0.0, 1.0, 0.0); // object space
uniform vec3 pole_point = vec3(0.0); // object space
uniform vec3 flap_dir = vec3(0.0, 0.0, 1.0); // object space, sideways from the cloth
uniform float strength = 0.08;
uniform float speed = 2.4;
uniform float wavelength = 1.4;

void vertex() {
	vec3 rel = VERTEX - pole_point;
	float d = length(rel - pole_axis * dot(rel, pole_axis));
	float w = sin(d / wavelength * 6.2832 - TIME * speed) + 0.4 * sin(d * 7.0 - TIME * speed * 1.7);
	VERTEX += flap_dir * w * strength * d;
}

void fragment() {
	ALBEDO = texture(albedo_tex, UV).rgb * albedo_color.rgb;
	if (has_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
	}
	if (has_orm) {
		vec3 orm = texture(orm_tex, UV).rgb;
		AO = orm.r;
		ROUGHNESS = orm.g;
		METALLIC = orm.b;
	} else {
		ROUGHNESS = 0.9;
	}
}
