shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float intensity : hint_range(0.0, 2.0) = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r2 = dot(p, p);
	float core = exp(-26.0 * r2);
	float halo = exp(-4.3 * r2) * (1.0 - smoothstep(0.55, 1.0, r2));
	vec3 tint = mix(COLOR.rgb, vec3(1.0), core * 0.38);
	COLOR = vec4(tint, COLOR.a * intensity * (0.53 * halo + 0.45 * core));
}
