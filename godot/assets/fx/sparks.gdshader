shader_type canvas_item;
render_mode unshaded, blend_add;

// COLOR.a is remaining lifetime. Use the same ballistic arc on every paused frame.
uniform float intensity : hint_range(0.0, 2.0) = 1.0;
uniform int count : hint_range(1, 12) = 10;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float t = 1.0 - COLOR.a;
	float travel = 1.0 - COLOR.a * COLOR.a;
	float light = 0.0;
	for (int i = 0; i < count; i++) {
		float k = float(i);
		float angle = k * 2.39996 + 0.47;
		vec2 axis = vec2(cos(angle), sin(angle));
		float speed = 0.36 + 0.40 * fract(k * 0.734 + 0.324);
		vec2 center = axis * (0.09 + travel * speed) + vec2(0.0, 0.21 * t * t - 0.12 * t);
		vec2 delta = p - center;
		float across = dot(delta, vec2(-axis.y, axis.x));
		float along = dot(delta, axis) / (0.035 + 0.12 * COLOR.a);
		float line = (1.0 - smoothstep(0.0, 1.0, abs(along)));
		light += line * (exp(-1900.0 * across * across) + 0.23 * exp(-300.0 * across * across));
	}
	float edge = 1.0 - smoothstep(0.85, 1.0, dot(p, p));
	vec3 hot = mix(COLOR.rgb, vec3(1.0), min(0.65, light * 0.53));
	COLOR = vec4(hot, min(1.0, light * intensity) * COLOR.a * edge);
}
