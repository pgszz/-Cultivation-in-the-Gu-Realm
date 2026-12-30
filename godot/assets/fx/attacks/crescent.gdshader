// Adapted from REEBOO Labs fx2d_slash (MIT, REEBOO-LICENSE.txt).
// The leading rim stays at the collision radius throughout flight.
shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * 1.6;
	float r = length(p);
	float a = atan(p.y, p.x + 0.00001);
	float u = clamp(0.5 + a * 0.32, 0.0, 1.0);
	float profile = sin(3.141593 * u);
	float thick = mix(0.46, 0.58, COLOR.a);
	float width = thick * profile;
	float d = max(r - 1.0, 1.0 - width - r);
	float aa = max(fwidth(r), 0.002);
	float coverage = (1.0 - smoothstep(-aa * 0.55, aa * 0.55, d)) * smoothstep(0.0, 0.10, profile);
	float inner = clamp((1.0 - r) / max(width, 0.001), 0.0, 1.0);
	float rim = 1.0 - smoothstep(0.22, 0.68, inner);
	float halo = exp(-abs(r - 0.91) * 5.6) * profile;
	float echo = exp(-abs(r - 0.43) * 19.0) * profile * COLOR.a;
	vec3 body = mix(COLOR.rgb * vec3(0.34, 0.52, 0.76), vec3(0.92, 1.0, 1.0), rim);
	vec3 rgb = mix(COLOR.rgb, body, coverage);
	rgb = mix(rgb, vec3(1.0, 0.92, 0.62), echo);
	COLOR = vec4(rgb, clamp(coverage + halo * 0.62 + echo, 0.0, 1.0));
}
