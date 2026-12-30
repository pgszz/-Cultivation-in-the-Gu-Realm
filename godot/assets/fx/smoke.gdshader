shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform float density : hint_range(0.0, 1.0) = 0.82;

float hash_cell(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031, 0.0973, 0.1099));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float value_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(hash_cell(cell), hash_cell(cell + vec2(1.0, 0.0)), f.x);
	float b = mix(hash_cell(cell + vec2(0.0, 1.0)), hash_cell(cell + vec2(1.0)), f.x);
	return mix(a, b, f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float t = 1.0 - COLOR.a;
	vec2 drift = vec2(-0.65, 1.6) * t;
	float cloud = value_noise(p * 3.0 + drift);
	cloud = 0.65 * cloud + 0.35 * value_noise(p * 7.0 + drift.yx + cloud);
	float r = length(p * vec2(1.0, 1.18));
	float body = 1.0 - smoothstep(0.18, 0.92, r + 0.72 * (0.5 - cloud) + t * 0.16);
	float fade = (1.0 - smoothstep(0.75, 1.0, r)) * (1.0 - t * t);
	COLOR = vec4(COLOR.rgb * (0.64 + 0.64 * cloud - 0.16 * p.y), body * fade * density);
}
