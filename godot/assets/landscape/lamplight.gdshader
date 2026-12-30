shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// 加色前减掉一部分底光，避免几盏灯、护体和飞行蛊术相遇时向纯白累加。
// 主角躯干接近暗部，保留施法手势的轮廓。光源网格仍由遮挡射线裁切。
uniform vec2 hero_screen;
uniform vec2 extent;
uniform float zoom;
// 与天光共用同一份取色，不再复制屏幕。原画的纹理决定石砖、青瓦和草叶的反射量。
uniform sampler2D world_colors : hint_screen_texture, repeat_disable, filter_nearest;
varying vec4 tone;
void vertex() {
	tone = COLOR;
}
void fragment() {
	vec2 q = (SCREEN_UV*extent-hero_screen)/(vec2(20.,33.)*zoom);
	float clear = mix(.26,1.,smoothstep(.52,1.38,length(q)));
	// 灯芯使用第二段 UV。灯火本体自行发光，照到地上的光才受底色影响。
	if (UV.x>3.5) {
		vec2 p=abs((UV-vec2(4.5,.5))*2.);
		vec3 base=texture(world_colors,SCREEN_UV).rgb;
		float pane=1.-smoothstep(.80,1.,max(p.x,p.y));
		// 亮窗纸透光，深色格栅和柱子仍保持暗色。
		float grain=smoothstep(.25,.76,base.r*.71+base.g*.29);
		float light=pane*grain*tone.a*clear;
		COLOR=vec4(tone.rgb*light,.49*light);
	} else if (UV.x>1.5) {
		float r=length((UV-vec2(2.5,.5))*2.);
		float glow=exp(-4.8*r*r)*(1.-smoothstep(.72,1.,r));
		float power=clamp(glow*tone.a*mix(.70,1.,clear),0.,1.);
		COLOR=vec4(tone.rgb*power,power*.56);
	} else {
		vec3 base=texture(world_colors,SCREEN_UV).rgb;
		vec3 albedo=.14+1.64*base;
		float power=clamp(COLOR.a*clear,0.,.88);
		vec3 bounce=tone.rgb*albedo;
		COLOR=vec4(bounce*power,power*.78);
	}
}
