shader_type canvas_item;
render_mode unshaded;

// Alpha encodes normalized time for each independent collision.
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float age = COLOR.a;
	float radius = 0.11 + 0.76 * (1.0 - pow(1.0 - age, 3.0));
	float a = atan(p.y, p.x + 0.0001);
	float r = length(p);
	float d = r - radius + 0.03 * sin(a * 6.0 - 12.0 * age);
	float band = exp(-abs(d) * 55.0);
	float crest = exp(-abs(d + 0.08) * 85.0) * (0.55 + 0.45 * cos(a * 10.0 + 18.0 * age));
	float glow = exp(-abs(d) * 12.0);
	float rays = pow(abs(sin(a * 9.0 + sin(a * 5.0))), 18.0);
	float pulse = rays * (1.0 - smoothstep(0.0, radius, r)) * (1.0 - age);
	vec3 rgb = mix(COLOR.rgb, vec3(1.0), band * 0.85);
	float alpha = band + crest * 0.76 + glow * 0.28 + pulse;
	COLOR = vec4(rgb, min(1.0, alpha) * (1.0 - smoothstep(0.2, 1.0, age)));
}
