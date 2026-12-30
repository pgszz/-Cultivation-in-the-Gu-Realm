shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float effect_time = 0.0;
uniform float intensity : hint_range(0.0, 2.0) = 1.0;

void fragment() {
	float u = UV.x;
	float y = UV.y * 2.0 - 1.0;
	float phase = u * 13.0 - effect_time * 12.0;
	float wave = sin(phase) * (1.0 - u);
	float width = 0.16 + 0.72 * u;
	float d = (y - wave * 0.25) / width;
	float filament = (y + wave * 0.55 - 0.16) / width;
	float ribbon = 0.62 * exp(-3.6 * d * d) + 0.36 * exp(-80.0 * filament * filament);
	float edge = 1.0 - smoothstep(0.78, 1.0, abs(y));
	float alpha = ribbon * edge * smoothstep(0.0, 0.95, u) * COLOR.a * intensity;
	COLOR = vec4(mix(COLOR.rgb, vec3(1.0), u * u * 0.26), alpha);
}
