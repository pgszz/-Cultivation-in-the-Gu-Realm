shader_type canvas_item;
render_mode unshaded, blend_add;

// UV.x runs from the rear of the wake to the blade centre. UV.y contains
// distance from the flight axis. The collision-aligned front is painted separately.
uniform float effect_time = 0.0;
uniform bool low_quality = false;

float glint(vec2 p,float w) {
	return exp(-dot(p*vec2(0.23,1.0),p*vec2(0.23,1.0))*w);
}

void fragment() {
	float u = UV.x;
	float y = UV.y*2.0-1.0;
	float age = effect_time;
	float phase = u*9.2-age*9.8;
	float power = COLOR.a;
	float taper = smoothstep(0.0,0.74,u);
	float side = sign(y);
	float width = (0.09+0.30*u)*mix(0.9,1.02,power);
	float wave = 0.12*sin(phase+1.8*side)*(1.0-u);
	float arc = width+wave+0.054*sin(phase*1.6+side)*sin(u*3.14159);
	float d = abs(y)-arc;
	float band = 0.45*exp(-42.0*d*d)+0.53*exp(-640.0*d*d);
	float curl = 0.52*exp(-1900.0*pow(abs(d-0.065-0.056*sin(phase*1.25)),2.0));
	float inner = exp(-650.0*pow(abs(abs(y)-arc*0.62),2.0));
	float sparks = 0.0;
	if (!low_quality) {
		vec2 cells = vec2(u*8.0-age*6.0,y*6.0+0.44*sin(phase));
		vec2 index = floor(cells);
		float h = fract(sin(dot(index,vec2(19.71,43.21)))*2549.13);
		sparks = glint(fract(cells)-0.5,85.0)*step(0.69,h)*smoothstep(0.025,0.26,abs(y));
	}
	float profile = (band+curl*0.7+inner*0.37)*taper+sparks*sqrt(u);
	profile *= (1.0-smoothstep(0.70,1.0,abs(y)))*smoothstep(0.0,0.085,u);
	profile *= 1.0-smoothstep(0.93,1.0,u);
	vec3 ice = mix(vec3(0.10,0.46,0.97),COLOR.rgb,0.47*u+0.22);
	vec3 hue = mix(ice,vec3(1.0,0.86,0.48),power*clamp(inner+sparks,0.0,1.0));
	COLOR = vec4(hue,min(1.0,profile)*(0.63+0.17*power));
}
