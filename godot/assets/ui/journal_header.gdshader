shader_type canvas_item;

uniform float aspect = 30.0;

// 月谷图上缘的山脊。遮罩自两侧和上下收淡，文字由上层控件绘制。
void fragment() {
	float span = aspect * TEXTURE_PIXEL_SIZE.x / TEXTURE_PIXEL_SIZE.y;
	vec2 p = vec2(0.67, 0.156) + (UV - vec2(0.5)) * vec2(span, 1.0) * 0.18;
	vec3 landscape = texture(TEXTURE, p).rgb;
	float fade = smoothstep(0.0, 0.45, p.x) * (1.0 - smoothstep(0.78, 1.0, p.x));
	fade *= smoothstep(0.0, 0.22, UV.y) * (1.0 - smoothstep(0.75, 1.0, UV.y));
	COLOR = vec4(landscape, fade * 0.50);
}
