shader_type canvas_item;
render_mode unshaded;

// 屋脊朝视线外微倾，基座与真实落脚点保持一致。只把遮住主角的局部淡出。
uniform vec2 eye;
uniform vec2 player;
varying vec2 relative;
varying float ahead;
void vertex() {
	vec2 foot = MODEL_MATRIX[3].xy;
	float lift = clamp(-VERTEX.y/166.,0.,1.);
	VERTEX.xy += lift*clamp((foot-eye)*.023,vec2(-10.,-6.),vec2(10.,6.));
	relative = foot+VERTEX-player+vec2(0.,20.);
	ahead = smoothstep(-3.,6.,foot.y-player.y);
}
void fragment() {
	float d = length(relative/vec2(31.,46.));
	COLOR.a *= 1.-.87*ahead*(1.-smoothstep(.53,1.39,d));
}
