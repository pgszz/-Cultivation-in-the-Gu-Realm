shader_type canvas_item;
render_mode unshaded;

uniform float age;
uniform float strength;
uniform float emerge;
uniform bool gold;
uniform vec2 up;
uniform vec2 limits;
varying vec2 pigment;
varying vec2 surface;
varying float panel;
varying float shade;
varying float intensity;

void vertex() {
	panel = floor(COLOR.r * 3.0 + 0.5);
	float side = COLOR.g * 2.0 - 1.0;
	float t = age;
	float beat = t * (gold ? 10.8 : 16.8);
	float roll = 0.16 * sin(beat * 0.43);
	float u = UV.x;
	float v = UV.y;
	surface = UV;
	vec3 p = vec3(0.);
	vec4 box = vec4(0.);
	shade = 1.;
	intensity = 1.;
	if (panel < 0.5) {
		box = gold ? vec4(33.,12.,245.,283.) : vec4(105.,332.,107.,296.);
		vec2 size = gold ? vec2(59.,51.) : vec2(72.,26.);
		p.xy = vec2(0.5-v, u-0.5) * size;
		vec2 radial = (UV - 0.5)*2.0;
		float dome = sqrt(max(0.,1.-dot(radial,radial)));
		p.z = 5. + dome * (gold ? 13. : 6.);
		p.y *= 1. + sin(beat+v*3.8)*0.04*smoothstep(0.14,0.47,abs(u-0.5));
		if (!gold) p.y += 5.5*v*v*sin(v*4.7-beat*0.66);
		shade = 0.85 + dome * 0.18 + 0.15 * sin(t*6.2+u*3.);
	} else if (panel < 2.5) {
		// The spar rotates in 3D around the thorax, with delayed torsion at the tip.
		box = gold ? vec4(341.,9.,287.,297.) : vec4(332.,330.,292.,284.);
		bool hind = panel>1.5;
		float s = clamp(0.5*(u+1.-v),0.,1.);
		float chord = (1.-v-u);
		float flex = beat - s*1.42 - (hind ? 1.14 : 0.);
		float angle = 0.51+0.48*sin(flex)+roll*side+0.21*chord*cos(flex);
		float sweep = mix(0.98, hind ? 0.83 : 0.43,emerge) + 0.087*cos(flex);
		float radius = s * (hind ? 78. : 100.);
		float axial = chord * (hind ? 37. : 49.);
		float width = radius*cos(sweep) + axial*sin(sweep);
		p.x = (hind ? -8. : 8.) - radius*sin(sweep) + axial*cos(sweep);
		p.y = side*(6.+width*cos(angle));
		p.z = 5. + width*sin(angle) + chord*chord*8.;
		shade = 0.78+0.24*cos(angle-0.42)+0.25*s*cos(beat*1.2-s*5.);
		intensity = (hind ? 0.64 : 0.96) * (0.64+0.36*emerge);
	} else {
		box = gold ? vec4(646.,92.,306.,126.) : vec4(645.,382.,307.,162.);
		float curl = u*6.7 - t*7.7 + side*0.55;
		p.x = (u-0.74)*139.;
		p.y = side*(10.+(0.5-v)*45.+8.*sin(curl))*(1.05-0.28*u);
		p.z = cos(curl)*10.;
		intensity = 0.40+0.32*smoothstep(0.,1.,u);
	}
	float tilt = 0.116*sin(beat*0.46);
	p.yz = mat2(vec2(cos(tilt),sin(tilt)),vec2(-sin(tilt),cos(tilt))) * p.yz;
	p.z += 3.6*sin(beat*0.54)-4.;
	vec2 screen = p.xy*(380./(380.-p.z*0.65)) + up*p.z*0.37;
	// Fade out near both ends, keeping even the outer brushstrokes off the far side of a wall.
	intensity *= smoothstep(limits.x+2.,limits.x+22.,screen.x)*(1.-smoothstep(limits.y-22.,limits.y-2.,screen.x));
	screen.x=clamp(screen.x,limits.x,limits.y);
	VERTEX = screen;
	pigment = (box.xy+UV*box.zw)/vec2(960.,640.);
}

void fragment() {
	vec4 ink = texture(TEXTURE,pigment);
	vec3 glow = gold ? vec3(1.,0.41,0.035) : vec3(0.10,0.81,1.);
	vec3 hot = gold ? vec3(1.,0.93,0.53) : vec3(0.73,0.97,1.);
	float run = panel<0.5 ? surface.y : 0.5*(surface.x+1.-surface.y);
	float streak = pow(max(0.,cos(run*13.6-age*10.5)),9.);
	float light = 0.32*streak + 0.08*(1.+sin(age*8.1-run*4.));
	vec3 tone = ink.rgb*shade+glow*(0.084+light*0.45);
	tone += hot*light*(gold ? ink.g : ink.b);
	if (panel<0.5) {
		float rim = smoothstep(0.18,0.50,abs(surface.x-0.5));
		tone += glow*(rim*0.29+0.086);
	}
	COLOR = vec4(tone, ink.a*intensity*strength);
}
