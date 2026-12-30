shader_type canvas_item;
render_mode unshaded;

uniform float clock;
uniform float surge;
varying vec2 plane;
varying vec4 wet;
varying vec4 deck;
varying vec3 river;

vec4 corners(float code) {
	return mod(floor(code/vec4(1.,2.,4.,8.)),2.);
}

void vertex() {
	plane=VERTEX;
	float code=floor(COLOR.a*255.+.5);
	wet=corners(code);
	deck=corners(floor(code/16.));
	river=COLOR.rgb;
}

float field(vec4 values, vec2 t) {
	return mix(mix(values.x,values.y,t.x),mix(values.z,values.w,t.x),t.y);
}

float hash(vec2 p) {
	vec3 a=fract(p.xyx*vec3(.1093,.1081,.1139));
	a+=dot(a,a.yzx+21.74);
	return fract((a.x+a.y)*a.z);
}

float grain(vec2 p) {
	vec2 a=floor(p);
	vec2 f=fract(p);
	return field(vec4(hash(a),hash(a+vec2(1.,0.)),hash(a+vec2(0.,1.)),hash(a+1.)),f*f*(3.-2.*f));
}

void fragment() {
	float covered=field(deck,step(vec2(.5),UV));
	float w=field(wet,UV);
	// 直岸、转角和对角相接的浅滩都沿同一等值线起伏，桥板保持原有边界。
	if (covered>.5 || w<.095 || w>.925) discard;
	vec2 p=plane;
	float stones=grain(p*.29);
	float silt=grain(p*.083);
	float fine=hash(floor(p));
	float slip=.067*(grain(p*.033)-.5)+.096*(silt-.5)+.044*(stones-.5)+.015*(fine-.5);
	float drift=sin(p.x*.065+p.y*.077+clock*(1.4+surge));
	float ripple=sin(p.y*.55+clock*1.41+sin(p.x*.21+clock*.46));
	float flow=w+slip;
	float surf=flow+(.012+.009*surge)*drift+.006*ripple;
	float alpha=smoothstep(.095,.238,w)*(1.-smoothstep(.762,.925,w));
	vec3 gravel=mix(vec3(.37,.30,.18),vec3(.81,.74,.51),.56*stones+.26*silt+.18*fine);
	gravel*=1.-.29*smoothstep(.285,.49,flow);
	float lip=smoothstep(.428,.465,flow)*(1.-smoothstep(.465,.54,flow));
	gravel=mix(gravel,vec3(.17,.156,.099),lip*.69);
	vec3 shallows=mix(river,vec3(.68,.81,.70),.34+stones*.15+.062*ripple);
	shallows=mix(shallows,river,smoothstep(.49,.91,flow));
	shallows*=.94+.09*silt+.09*drift;
	vec3 ink=mix(gravel,shallows,smoothstep(.463,.524,surf));
	float wash=1.-smoothstep(.006,.042+surge*.008,abs(surf-.53));
	float crest=(1.-smoothstep(.0,.024,abs(surf-.655+.029*drift)))*smoothstep(.46,.73,silt);
	ink=mix(ink,vec3(1.,.975,.82),(.24+.51*stones)*wash+crest*.47);
	COLOR=vec4(ink,alpha);
}
