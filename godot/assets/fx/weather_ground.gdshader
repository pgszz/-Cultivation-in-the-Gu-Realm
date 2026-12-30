shader_type canvas_item;
render_mode unshaded;

// Each sample is fixed to a world pixel. The same basin height is read for footsteps.
uniform sampler2D basins : repeat_enable, filter_nearest;
uniform sampler2D exposed : repeat_disable, filter_linear;
uniform vec2 origin;
uniform vec2 span;
uniform vec2 cover;
uniform float clock;
uniform float night;
uniform bool simple;
varying vec2 world;
varying vec4 pigment;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;
	pigment = COLOR;
}

void fragment() {
	vec2 pos = floor(world);
	vec2 uv = (pos-origin)/span;
	vec2 center = (floor((pos-origin)/32.)+.5)*32./span;
	vec2 levels = texture(exposed,uv).rg*step(.01,texture(exposed,center).g);
	float depth = texture(basins,(floor(pos/vec2(3.,2.))+.5)/256.).r;
	float water = cover.x*levels.r;
	float level = depth+water*.40-.94;
	float pool = smoothstep(-.012,.026,level)*smoothstep(.01,.32,water);
	float surface = pool*(1.-smoothstep(.02,.07,level));
	float drift = sin(pos.y*.64+clock*2.3+depth*12.) + sin(pos.y*.15-pos.x*.03+clock);
	float glitter = simple ? .0 : smoothstep(1.42,2.,drift);
	if (pigment.r > .5) {
		vec3 lake = mix(vec3(.19,.34,.41),vec3(.10,.18,.28),night);
		vec3 trim = mix(vec3(.55,.75,.80),vec3(.84,.94,1.),glitter);
		vec3 tint = mix(vec3(.065,.14,.18),lake,pool);
		tint = mix(tint,trim,clamp(surface*.66+pool*glitter*.39,0.,1.));
		float alpha = water*.14+pool*.29+surface*.08;
		float snow = cover.y*levels.g;
	float dust = smoothstep(.86-snow*.77,1.09-snow*.77,depth);
		float ice = snow*(.13+.53*dust);
		COLOR = vec4(mix(tint,mix(vec3(.72,.83,.91),vec3(.98,1.,1.),depth),ice/max(.001,alpha+ice)),min(.76,alpha+ice));
	} else {
		// Reflected building sprite. Clip it to the same low patches as the water.
		vec4 house = texture(TEXTURE,UV+vec2(drift*1.8,glitter)*TEXTURE_PIXEL_SIZE);
		vec3 tint = mix(house.rgb,vec3(.25,.39,.47),.24);
		COLOR = vec4(tint,house.a*pigment.a*pool*(1.-glitter*.67));
	}
}
