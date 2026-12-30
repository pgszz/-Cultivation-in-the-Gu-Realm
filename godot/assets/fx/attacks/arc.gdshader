// Beider, Transparent lightning (CC0). The tip is locked to the projectile.
// The phase comes from distance travelled so pausing freezes the discharge.
shader_type canvas_item;
render_mode unshaded;

float jitter(float n) {
	return fract(sin(n * 127.1) * 43758.5453) - 0.5;
}

float filament(vec2 p, float phase, float width) {
	float cell = p.x * 8.0;
	float i = floor(cell);
	float y = mix(jitter(i + phase), jitter(i + 1.0 + phase), fract(cell));
	y += jitter(floor(cell * 3.0) + phase) * 0.18;
	float dist = abs(p.y - 0.5 - y * (1.0 - p.x) * 0.82);
	float core = 1.0 - smoothstep(0.0, width, dist);
	return core + 0.35 * exp(-dist * 15.0);
}

void fragment() {
	float phase = floor(COLOR.a * 24.0);
	float energy = filament(UV, phase, 0.095) + filament(UV, phase + 53.0, 0.062) * 0.68;
	vec3 rgb = mix(COLOR.rgb, vec3(1.0), clamp(energy - 0.16, 0.0, 1.0));
	COLOR = vec4(rgb, min(1.0, energy) * smoothstep(0.0, 0.28, UV.x));
}
