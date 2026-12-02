// Screen pass over the finished 3D image. Godot's Environment has none of these.
//  grade_amount   (tonemap trick) a film-style grade: cool shadows, warm highlights, a gentle S-curve.
//  finish_amount  (polish trick)  a soft vignette and a whisper of animated film grain.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float grade_amount : hint_range(0.0, 1.0) = 1.0;
uniform float finish_amount : hint_range(0.0, 1.0) = 1.0;
uniform vec3 shadow_tint : source_color = vec3(0.42, 0.5, 0.62);
uniform vec3 highlight_tint : source_color = vec3(1.0, 0.86, 0.68);
uniform float tint_strength : hint_range(0.0, 0.3) = 0.07;
uniform float contrast : hint_range(0.5, 1.5) = 1.08;
uniform float saturation : hint_range(0.0, 2.0) = 1.06;
uniform float vignette : hint_range(0.0, 1.0) = 0.3;
uniform float grain : hint_range(0.0, 0.1) = 0.014;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 src = texture(screen_tex, SCREEN_UV).rgb;
	vec3 c = src;
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	// Split tone: push shadows toward cool, highlights toward warm, around a neutral midtone.
	vec3 tone = mix(shadow_tint, highlight_tint, smoothstep(0.05, 0.75, l));
	c = mix(c, c * tone * 1.6, tint_strength * 4.0 * (1.0 - abs(l - 0.45)));
	// S-curve around mid grey, then saturation.
	c = clamp((c - 0.45) * contrast + 0.45, 0.0, 1.0);
	c = mix(c * c * (3.0 - 2.0 * c), c, 0.65);
	float l2 = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(vec3(l2), c, saturation);
	c = mix(src, c, grade_amount);

	vec2 uv = SCREEN_UV - 0.5;
	uv.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float v = smoothstep(0.95, 0.25, length(uv) * 1.2);
	c *= mix(1.0, mix(1.0 - vignette, 1.0, v), finish_amount);
	float n = hash(FRAGCOORD.xy + fract(TIME) * 61.0) - 0.5;
	c += n * grain * finish_amount;
	COLOR = vec4(c, 1.0);
}
