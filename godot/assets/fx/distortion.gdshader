shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform float strength_px : hint_range(0.0, 8.0) = 3.5;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float band = (r - 0.70) / 0.14;
	float crest = exp(-band * band);
	float mask = smoothstep(0.30, 0.58, r) * (1.0 - smoothstep(0.79, 1.0, r));
	vec2 offset = p / max(r, 0.001) * (band * crest * 2.3 * strength_px * COLOR.a);
	vec2 sample_uv = clamp(SCREEN_UV + offset * SCREEN_PIXEL_SIZE, vec2(0.0), vec2(1.0));
	COLOR = vec4(textureLod(scene, sample_uv, 0.0).rgb, mask * COLOR.a);
}
