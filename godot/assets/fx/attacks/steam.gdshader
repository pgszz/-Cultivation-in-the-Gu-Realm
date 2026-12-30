shader_type canvas_item;
render_mode unshaded, blend_mix;
uniform float effect_time;
uniform bool low_quality;

void fragment() {
	vec2 p = UV*2.0-1.0;
	float t = effect_time;
	float r = length(p);
	float angle = atan(p.y,p.x+0.00001);
	float flicker = 0.5+0.5*sin(t*24.0);
	float halo = 1.0-smoothstep(0.04,0.51,r);
	float rays = pow(abs(sin(angle*6.0+sin(angle*9.0+t*3.0)+t*1.7)),14.0);
	float jet = (1.0-smoothstep(0.07,0.38+0.41*rays,r));
	float light = max(halo,jet*(0.63+0.26*flicker));
	float mist = 0.0;
	if (!low_quality) {
		for (int k=0;k<12;k++) {
			float i = float(k);
			float u = fract(0.318*i+t*(0.84+0.11*sin(i)));
			float radius = 0.065+0.13*u;
			vec2 pos = vec2(sin(i*5.8+u*1.8)*u*0.43,-u*0.85);
			float d = length(p-pos)/radius;
			mist += (1.0-smoothstep(0.25,1.0,d))*sin(3.14159*u)*0.43;
			float a = i*2.4+floor(0.318*i+t*(0.84+0.11*sin(i)))*2.9;
			vec2 axis = vec2(cos(a),sin(a));
			vec2 spark = p-axis*(0.1+0.8*u);
			float streak = length(vec2(dot(spark,axis),dot(spark,vec2(-axis.y,axis.x))*5.0));
			light += (1.0-smoothstep(0.025,0.09,streak))*(1.0-u);
		}
	}
	vec3 tint = mix(vec3(0.66,0.88,0.98),vec3(1.0,0.83,0.45),0.5+0.5*sin(angle*4.0+t*3.0));
	float core = 1.0-smoothstep(0.06,0.23+0.06*flicker,r);
	vec3 col = mix(mix(vec3(0.84,0.93,0.97),tint,min(1.0,light)),vec3(1.0),core);
	COLOR = vec4(col,clamp(light+mist+core,0.0,1.0));
}
