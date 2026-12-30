shader_type canvas_item;
render_mode unshaded;

uniform float clock;
uniform bool storm;
varying vec2 world;
void vertex() {
	world = VERTEX;
}

float rand(vec2 p) {
	vec3 a=fract(p.xyx*vec3(.163,.182,.119));
	a+=dot(a,a.yzx+19.41);
	return fract((a.x+a.y)*a.z);
}

float ripple(vec2 p, float phase) {
	vec2 q=floor(p);
	float r=rand(q);
	vec2 local=fract(p)-.5;
	float drift=sin(r*38.+phase);
	float gap=abs(local.y+.048*sin(local.x*11.+r*3.)+.084*local.x+.18*drift);
	float rim=(1.-smoothstep(.009,.056,gap))*(1.-smoothstep(.095,.38,abs(local.x)));
	return rim*smoothstep(.44,.94,r)*(.68+.32*drift);
}
void fragment() {
	vec2 p=world*.015625;
	float t=clock*(storm ? 1.92 : 1.13);
	float v=sin(p.y*4.+.7*sin(p.x*1.5+t*.56)+t*.77);
	float swell=sin(p.x*2.6+p.y*7.8+t+v);
	float r=ripple(p*vec2(1.4,3.8),t)+.7*ripple(p*vec2(.85,2.4)+.28,-t*.72);
	vec3 shade=mix(vec3(.02,.31,.38),vec3(.69,1.,.94),.48+.30*v+.19*swell);
	COLOR=vec4(mix(shade,vec3(.89,1.,.96),min(r*2.,1.)),.043+.036*v*swell+.57*r);
}
