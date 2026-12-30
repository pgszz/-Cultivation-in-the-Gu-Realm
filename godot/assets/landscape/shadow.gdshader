shader_type canvas_item;
render_mode unshaded;

varying float amount;
void vertex() {
	amount = COLOR.a;
}
void fragment() {
	vec2 d = TEXTURE_PIXEL_SIZE*1.55;
	float blur = texture(TEXTURE,UV).a*.32;
	blur += .17*(texture(TEXTURE,UV+d).a+texture(TEXTURE,UV-d).a+
		texture(TEXTURE,UV+vec2(d.x,-d.y)).a+texture(TEXTURE,UV+vec2(-d.x,d.y)).a);
	COLOR = vec4(.036,.091,.108,amount*blur);
}
