shader_type canvas_item;
render_mode unshaded;

// INSTANCE_CUSTOM carries one fixed seed per quad. All motion follows the playable clock.
uniform float clock;
uniform vec2 extent;
uniform vec2 focus;
uniform int style;
uniform bool simple;
uniform float opacity;
uniform float wave;
uniform sampler2D flake : filter_nearest, repeat_disable;
varying vec4 paint;
varying float shape;

vec2 drift(vec2 seed,vec2 motion) {
	return mod(seed*(extent+80.)+motion,extent+80.)-40.;
}

void vertex() {
	vec4 s=INSTANCE_CUSTOM;
	vec2 pos=s.xy*extent;
	vec2 span=vec2(1.);
	float angle=0.;
	paint=vec4(1.);
	shape=0.;
	if (style<=2) {
		// Snow has a slow lateral swing. Small blizzard flakes stretch along the wind.
		bool gust=style==2;
		float t=clock*(.62+s.z*.76);
		float roll=s.w*TAU+t*1.7;
		pos=drift(s.xy,vec2(t*(gust ? -480. : -32.)+sin(roll)*19.,t*(gust ? 180. : 75.)+cos(roll)*9.));
		paint=vec4(.92,.98,1.,.36+s.w*.60);
		span=vec2(floor(1.8+3.8*s.z));
		shape=1.;
		if (gust && s.z<.6) {
			shape=0.;
			span=vec2(10.+s.w*13.,1.6);
			angle=-.34;
			paint=vec4(.84,.94,1.,.46);
		} else if (s.z>.89 && !simple) {
			shape=2.;
			span=vec2(12.);
			angle=roll*.37;
		}
	} else if (style==3) {
		// Accelerate, hit, rebound. A darker ice rim stays visible on pale stone.
		float t=fract(clock*(.91+s.w*.44)+s.z*9.);
		float bounced=(t-.72)/.28;
		if (t<.72) pos+=vec2(116.,-680.)*(1.-pow(t/.72,2.));
		else pos+=vec2(-17.*bounced,-sin(PI*bounced)*18.);
		span=vec2(4.+s.w*4.);
		shape=t<.72 && !simple ? 4. : 3.;
		if (shape>3.5) {
			pos.y-=span.y*.75;
			span.y*=2.5;
		}
	} else if (style<=6) {
		bool sand=style==5;
		float t=clock*(.68+s.z*.76);
		paint=vec4(sand || style==6 ? vec3(1.,.82,.54) : vec3(.90,.97,.86),.35+s.w*.48);
		if (style==6) {
			pos=drift(s.xy,vec2(sin(t*2.+s.z*15.)*16.,-t*67.));
			shape=1.;
			span=vec2(2.+s.w*3.6);
			paint.a=.28+.22*sin(t*3.);
		} else {
			pos=drift(s.xy,vec2(-t*(sand ? 675. : 360.),sin(t*3.+s.w*13.)*18.+48.*t));
			if (s.z<.23) {
				angle=-.55*sin(t*4.);
				span=vec2(3.6,2.4);
			} else {
				span=vec2((14.+s.z*42.)*(sand ? .5 : 1.),1.2);
				angle=atan(-3.5+3.*sin(t*3.+s.w),span.x);
				paint.a=sand ? .34 : .26;
			}
		}
	} else {
		float y=(s.y-.5)*extent.y;
		float x=720.*((.5-wave)*2.3-.044*sin(11.*y/720.+clock*2.));
		float t=fract(s.z*8.+clock*2.);
		pos=focus+vec2(x+s.x*89.*t,y-42.*sin(t*PI)*s.w);
		paint=vec4(.91,1.,1.,1.-t);
		span=vec2(3.4+6.*s.w);
		shape=1.;
	}
	float a=cos(angle);
	float b=sin(angle);
	VERTEX=floor(pos)+mat2(vec2(a,b),vec2(-b,a))*((UV-.5)*span);
}

void fragment() {
	vec2 p=UV*2.-1.;
	vec4 pixel=paint;
	if (shape>3.5) {
		p.y=(p.y-.6)*2.5;
	}
	if (shape>2.5) {
		float inside=1.-step(1.,dot(p,p));
		float trail=shape>3.5 ? (1.-smoothstep(.06,.26,abs(p.x+.13*p.y)))*smoothstep(-4.,-1.,p.y)*.62 : .0;
		vec2 cap=p+vec2(.13,.23);
		pixel=vec4(mix(vec3(.56,.81,.97),vec3(.97,1.,1.),1.-step(.40,dot(cap,cap))),max(inside,trail));
	} else if (shape>1.5) {
		pixel.a*=texture(flake,UV).a;
	} else if (shape>.5) {
		pixel.a*=1.-smoothstep(.65,1.,dot(p,p));
	}
	COLOR=vec4(pixel.rgb,pixel.a*opacity);
}
