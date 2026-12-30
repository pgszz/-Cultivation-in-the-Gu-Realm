shader_type canvas_item;
render_mode unshaded;

// 视野外的云纹只取坐标和青茅历。不采样世界颜色，不揭示远处设施。
uniform vec2 player_screen;
uniform vec2 screen_size;
uniform float radius = 430.0;
uniform vec2 world_origin;
uniform vec2 world_span;
uniform vec2 map_extent;
uniform sampler2D explored_mask : filter_linear, repeat_disable;
uniform bool indoors = false;
uniform bool surface = true;
uniform bool low_detail = false;
uniform float clock;
uniform float night;
uniform float evening;

float grain(vec2 pos) {
	vec3 p = fract(pos.xyx*vec3(.1031,.0973,.1099));
	p += dot(p, p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}

float bank(vec2 pos) {
	vec2 k=floor(pos);
	vec2 f=fract(pos);
	f=f*f*(3.-2.*f);
	return mix(mix(grain(k),grain(k+vec2(1.,0.)),f.x),
		mix(grain(k+vec2(0.,1.)),grain(k+vec2(1.)),f.x),f.y);
}

void fragment() {
	vec2 world = world_origin + UV * world_span;
	vec2 p = world / map_extent;
	float unknown = texture(explored_mask,clamp(p,vec2(0.),vec2(1.))).a;
	float range_d = length(UV*screen_size-player_screen)/max(radius,1.);
	float rim = smoothstep(.46,1.,range_d);
	float fog = smoothstep(.66,1.,range_d);
	// 软边只向内展开。圆外未探索区域保持完全不透明。
	float curtain = indoors ? .96 : mix(.68,1.,smoothstep(.025,.44,unknown));
	vec3 tint = vec3(.015,.032,.038);
	float haze = 0.;
	if (surface && !indoors && range_d>.46) {
		vec2 distant = world*vec2(.0035,.0066);
		vec2 track = vec2(clock*.028,clock*.0052);
		float broad = bank(distant+track);
		float cloud = broad;
		float curl = .5;
		if (!low_detail) {
			vec2 s = world*vec2(.0084,.0185)-track*1.28;
			s.y += .23*sin(s.x*.71)+broad*1.37;
			curl = .68*bank(s)+.23*bank(s*2.51+track)+.09*bank(s*6.67);
			cloud = mix(broad,curl,.58);
		}
		float sky = clamp(.71-.47*UV.y+.22*cloud,0.,1.);
		vec3 near_ink = mix(vec3(.020,.065,.079),vec3(.010,.023,.052),night);
		vec3 far_ink = mix(vec3(.122,.245,.255),vec3(.090,.144,.220),night);
		far_ink += evening*vec3(.130,.048,.012);
		float depth = smoothstep(.21,.84,cloud*.84+sky*.16);
		vec3 wash = mix(near_ink,far_ink,depth*(.48+.46*sky));
		float silver = smoothstep(.58,.96,curl)*(.34+.66*sky);
		wash += vec3(.08,.105,.098)*silver;
		vec3 vapor = mix(vec3(.18,.31,.32),vec3(.085,.143,.23),night)+evening*vec3(.19,.047,0.);
		tint = mix(vapor,wash,smoothstep(.61,1.07,range_d));
		haze = rim*(1.-fog)*(.05+.19*smoothstep(.23,.79,cloud));
	} else if (!indoors) {
		tint = mix(vec3(.062,.115,.125),tint,fog);
	}
	COLOR=vec4(tint,clamp(fog*curtain+haze,0.,1.));
}
