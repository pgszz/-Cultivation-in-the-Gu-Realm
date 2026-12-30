shader_type canvas_item;
render_mode unshaded;

// 法线来自地层网格。山脚平滑过渡到世界底色，寒暖分界跟着太阳移动。
uniform vec3 sun;
uniform float power;
varying vec4 face;
void vertex() {
	face=COLOR;
}
void fragment() {
	vec3 normal=normalize(vec3(2.*face.xy-1.,face.z));
	float incidence=dot(normal,sun);
	float crest=smoothstep(.0,.30,face.a);
	float cold=1.-smoothstep(-.49,.41,incidence);
	float warm=smoothstep(.32,.96,incidence);
	float falloff=1.-sun.z*.75;
	float amount=power*crest*falloff;
	vec3 paint=mix(vec3(.035,.118,.165),vec3(1.,.815,.484),warm);
	COLOR=vec4(paint,(cold*.52+warm*.30)*amount);
}
