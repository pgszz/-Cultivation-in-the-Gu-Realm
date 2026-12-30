shader_type canvas_item;
render_mode unshaded;

// A palm-sized rotating sphere. Red = fire, green = sun ember, blue = pressure.
// Time comes from the spell clock, so the surface does not move in a paused game.
uniform float effect_time = 0.0;
uniform bool low_quality = false;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx)*vec3(0.1031,0.11369,0.13787));
	p3 += dot(p3,p3.yzx+19.19);
	return fract((p3.x+p3.y)*p3.z);
}

float fleck(vec2 p) {
	vec2 f = fract(p);
	vec2 i = floor(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1.0,0.0)),f.x),
		mix(hash21(i+vec2(0.0,1.0)),hash21(i+1.0),f.x),f.y);
}

vec2 turn(vec2 p,float a) {
	float s = sin(a);
	float c = cos(a);
	return vec2(p.x*c-p.y*s,p.x*s+p.y*c);
}

void fragment() {
	vec2 p = UV*2.0-1.0;
	float fire = COLOR.r;
	float sun = COLOR.g;
	float strength = COLOR.b;
	float t = effect_time;
	float r = length(p);
	float a = atan(p.y,p.x+0.00001);
	float size = 0.43+0.08*strength+0.016*sin(t*12.0);
	float z = sqrt(max(0.0,1.0-dot(p,p)/(size*size)));
	vec2 q = turn(p,6.4*r-2.96*t+0.6*sin(3.0*a+5.0*r+t));
	float warp = fleck(q*4.0+vec2(t*0.8,-t*1.2));
	float flow = fleck(q*(7.0-2.0*z)+warp+vec2(t*0.46,0.0));
	if (!low_quality) {
		flow += 0.26*(fleck(q*18.0+t+warp)-0.5);
		flow += 0.15*(fleck(q*33.0+flow*2.0)-0.5);
	}
	float ring = r/size+(warp-0.5)*0.22+(flow-0.5)*0.24;
	float body = 1.0-smoothstep(0.86,1.07,ring);
	float corona = exp(-abs(ring-1.02)*5.4);
	float spiral = sin(a*3.0-r*24.0+t*5.1+warp*3.0);
	float whorl = pow(max(0.0,spiral),4.0)*smoothstep(0.05,0.48,r);
	float tongues = smoothstep(0.44,0.82,flow*0.8+whorl*0.4+warp*0.32)*(1.0-smoothstep(0.39,0.97,r));
	float sparks = 0.0;
	if (!low_quality) {
		vec2 cells = turn(p,-t*0.65)*9.0;
		vec2 part = fract(cells)-0.5;
		sparks = exp(-dot(part,part)*42.0)*smoothstep(0.86,0.98,hash21(floor(cells)))*smoothstep(0.5,0.77,r);
	}
	float rim = pow(1.0-z,2.0)*body;
	float gleam = exp(-abs(ring-0.96)*23.0);
	float pupil = exp(-pow(r*5.8,2.0));
	float energy = 0.2+0.45*flow+0.55*whorl+0.38*rim+0.72*gleam+0.8*pupil;
	vec3 cold = mix(vec3(0.015,0.145,0.32),vec3(0.1,0.81,0.92),smoothstep(0.23,0.83,energy));
	cold = mix(cold,vec3(0.89,1.0,1.0),smoothstep(0.78,1.18,energy));
	// Dark lava between hot filaments. Rotate the fire on the near hemisphere, not a flat disc.
	float crust=sin(11.0*flow+5.0*z+2.0*warp+t*2.1)*.5+.5;
	energy+=sun*(.07+.19*smoothstep(.63,.98,crust))*body;
	vec3 hot = mix(vec3(0.42,0.065,0.016),vec3(0.22,0.025,0.043),sun);
	hot = mix(hot,vec3(0.97,0.094+0.14*(1.0-sun),0.014),smoothstep(0.31+sun*0.08,0.85,energy));
	hot = mix(hot,vec3(1.0,0.75,0.2),smoothstep(0.76,1.12,energy));
	hot = mix(hot,vec3(1.0,0.98,0.8),smoothstep(1.12,1.40,energy));
	vec3 outer = mix(vec3(0.23,0.83,1.0),vec3(1.0,0.43,0.08),fire);
	vec3 rgb = mix(outer,mix(cold,hot,fire),max(body,0.52*tongues));
	rgb = mix(rgb,vec3(1.0,0.98,0.84),clamp(sparks+gleam*0.32,0.0,1.0));
	float alpha = body+corona*0.65+sparks+tongues*0.85+(1.0-r)*0.21+whorl*0.42;
	COLOR = vec4(rgb,clamp(alpha,0.0,1.0)*(1.0-smoothstep(0.78,1.0,r))*COLOR.a);
}
