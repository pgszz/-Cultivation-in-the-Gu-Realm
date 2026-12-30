shader_type canvas_item;
render_mode unshaded;

// Project an ellipsoid in player-local coordinates. The field never samples the HUD.
uniform float effect_time = 0.0;
uniform float opened = 1.0;
uniform float impact_age = 1.0;
uniform vec2 incoming = vec2(1.0,0.0);
uniform int skin = 0;
uniform bool low_quality = false;

void fragment() {
	vec2 p = (UV*2.0-1.0)*1.19;
	float t = effect_time;
	float edge = length(p);
	float aa = clamp(fwidth(edge),0.004,0.11);
	float shell = 1.0-smoothstep(1.0-aa,1.0+aa,edge);
	float z = sqrt(max(0.0,1.0-dot(p,p)));
	vec3 n = vec3(p,z);
	vec3 light = normalize(vec3(-0.56,-0.63,0.56));
	float diffuse = max(dot(n,light),0.0);
	float rim = pow(1.0-z,2.2);
	float silhouette = 1.0-smoothstep(0.0,aa*1.3+0.017,abs(edge-0.99));
	float highlight = pow(diffuse,22.0);
	float fresnel = 0.1+0.65*rim+0.23*diffuse;
	float theta = atan(p.y,p.x+0.0001);
	float glint = pow(0.5+0.5*cos(3.0*theta-t*1.6),5.0);
	float front = smoothstep(0.09,0.85,edge);
	float pattern = 0.0;
	if (!low_quality) {
		// Differentiate the jade scales, bronze ribs, stone facets, fur and lunar silk.
		vec2 curved = vec2(atan(p.x,z+0.001),asin(clamp(p.y,-1.0,1.0)));
		vec2 flow = curved*vec2(3.8,2.7)+vec2(t*0.35,sin(t)*0.22);
		vec2 lattice = vec2(flow.x+flow.y,flow.x-flow.y);
		vec2 diamond = abs(fract(lattice)-0.5);
		float line = 1.0-smoothstep(0.015,0.084,min(diamond.x,diamond.y));
		if (skin==1) {
			float bend = curved.y-0.16*sin(curved.x*2.0+t*1.6);
			pattern = pow(max(0.0,cos(bend*13.0-t*0.4)),12.0);
		} else if (skin==2) {
			vec2 grid = abs(fract(flow*vec2(1.18,1.6))-0.5);
			pattern = 1.0-smoothstep(0.025,0.10,min(grid.x,grid.y));
		} else if (skin==3) {
			float crest = abs(fract(flow.x+0.55*sin(flow.y*2.0))-0.5);
			pattern = (1.0-smoothstep(0.02,0.12,crest))*smoothstep(-0.2,0.65,sin(3.7*flow.y));
		} else {
			pattern = line;
		}
		pattern *= smoothstep(0.42,0.85,edge)*smoothstep(0.0,0.25,z);
	}
	// A travelling highlight propagates from the impact on the surface.
	vec3 contact = normalize(vec3(incoming*0.87,0.50));
	float span = length(n-contact);
	float hit = (1.0-impact_age)*(1.0-impact_age);
	float wave = exp(-95.0*pow(abs(span-1.92*impact_age),2.0))*hit;
	float flash = exp(-8.0*span*span)*hit;
	float wake = 1.0-opened;
	float flare = flash+0.86*wave;
	float aura = exp(-abs(1.0-edge)*18.0);
	float intensity = shell*(0.025+front*fresnel*0.38+pattern*(0.16+0.24*wake)+highlight*0.44+flare*0.8);
	intensity += silhouette*(0.38+glint*0.28+wake*0.24)+aura*0.19;
	vec3 reflected = mix(COLOR.rgb*vec3(0.18,0.38,0.46),COLOR.rgb,clamp(fresnel+pattern*0.4+silhouette*0.82,0.0,1.0));
	reflected = mix(reflected,vec3(1.0,0.99,0.91),clamp(highlight+glint*silhouette+flare,0.0,1.0));
	COLOR = vec4(reflected,clamp(intensity,0.0,0.92)*COLOR.a);
}
