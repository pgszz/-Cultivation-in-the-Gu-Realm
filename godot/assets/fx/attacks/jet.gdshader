shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform float effect_time;
uniform bool low_quality;

float hash(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x+a.y)*a.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}

void fragment() {
	bool fire = COLOR.r > 0.5;
	float coupled = COLOR.g;
	float x = UV.x;
	float y = 2.0*UV.y-1.0;
	float t = effect_time;
	// The large curls travel more slowly than the bright central filaments.
	float travel = x * (2.0 + COLOR.b*5.0);
	float ripple = noise(vec2(travel*1.4-t*4.6, y*3.0+t*1.6))-0.5;
	float plume = smoothstep(0.0,0.9,x);
	float width = mix(0.12,fire ? 0.56 : 0.31, sqrt(x));
	width += coupled*0.22*smoothstep(0.83,1.0,x);
	float bend = smoothstep(0.0,0.12,x)*(0.09 + plume*0.37)*ripple + plume*0.045*sin(travel*3.9-t*9.0);
	float undulation = sin(travel*5.0-t*17.0+3.0*ripple);
	width *= 1.0+(fire ? 0.32 : 0.12)*plume*undulation;
	float q = (y-bend)/width;
	vec2 flow = vec2(travel-t*5.7, q*2.2+t*0.65);
	float grain = noise(flow+vec2(ripple,0.82*ripple));
	float stria = noise(flow*vec2(2.4,3.4)+vec2(-t*1.7,grain*1.7));
	float eddy = grain*0.56+stria*0.44;
	if (!low_quality) {
		eddy += 0.18*(noise(flow*vec2(6.4,9.6)-t*3.0)-0.5);
	}
	float rim = abs(q) + (0.52-eddy)*(fire ? 1.58 : 0.8);
	float taper = (1.0-coupled)*smoothstep(0.73,1.0,x);
	rim += taper*(fire ? 1.18 : 0.89);
	float core = (1.0-smoothstep(0.02,0.44,abs(q)))*(1.0-taper);
	float aura = (1.0-smoothstep(0.15,1.0,abs(y)))*smoothstep(0.0,0.18,x)*(1.0-0.8*taper);
	float body = 1.0-smoothstep(0.72,1.08,rim);
	vec3 rgb;
	if (fire) {
		rgb = mix(vec3(0.83,0.095,0.012),vec3(1.0,0.37,0.018),body);
		rgb = mix(rgb,vec3(1.0,0.81,0.13),1.0-smoothstep(0.18,0.71,rim));
		rgb = mix(rgb,vec3(1.0,1.0,0.84),clamp(0.86*core+0.27-1.35*rim,0.0,1.0));
	} else {
		float foam = smoothstep(0.63,0.81,eddy+0.16*abs(q));
		float ribbon = sin(4.2*q+travel*2.4-t*10.0+1.7*grain);
		rgb = mix(vec3(0.02,0.29,0.69),vec3(0.12,0.83,1.0),body*(0.65+0.35*ribbon));
		rgb = mix(rgb,vec3(0.86,1.0,1.0),clamp(foam+core*0.85+0.28*stria,0.0,1.0));
	}
	float speck = smoothstep(0.79,0.93,eddy)*smoothstep(0.1,0.58,x);
	rgb = mix(rgb,fire ? vec3(1.0,0.78,0.16) : vec3(0.89,1.0,1.0),speck);
	float alpha = max(max(body,core),0.34*aura)+speck;
	if (!low_quality) {
		vec2 uv = vec2(travel*1.8-t*7.0,(y-bend)*9.0);
		vec2 cell = floor(uv);
		float seed = hash(cell);
		vec2 uv2 = fract(uv)-0.5;
		float dash = length(uv2*vec2(1.05,2.6));
		float glint = (1.0-smoothstep(0.03,0.34,dash))*step(0.72,seed)*smoothstep(0.0,0.64,x);
		alpha += glint;
		rgb = mix(rgb,fire ? vec3(1.0,0.76,0.25) : vec3(0.7,0.97,1.0),glint);
	}
	COLOR = vec4(rgb,clamp(alpha,0.0,1.0)*smoothstep(0.0,0.03,x)*(1.0-smoothstep(0.85,1.0,abs(y))));
}
