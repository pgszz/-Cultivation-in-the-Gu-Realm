shader_type canvas_item;
render_mode unshaded;

// Use the calendar passed from the game. TIME would keep clouds moving in paused menus.
uniform float clock;
uniform vec2 extent = vec2(1280.,720.);
uniform vec2 focus = vec2(640.,360.);
uniform vec4 sky : source_color;
uniform vec4 light : source_color;
uniform float light_side;
uniform float horizon;
uniform vec2 parallax;
uniform float cover;
uniform float veil;
uniform float heat;
uniform float flash;
uniform float wave;
uniform float strength;
uniform bool low_detail;
uniform sampler2D world_colors : hint_screen_texture, repeat_disable, filter_nearest;
uniform float night;
uniform bool exterior;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx + 33.33);
	return fract((q.x+q.y)*q.z);
}

float mist(vec2 p) {
	vec2 cell = floor(p);
	vec2 t = fract(p);
	t = t*t*(3.0-2.0*t);
	return mix(mix(hash21(cell),hash21(cell+vec2(1.,0.)),t.x),
		mix(hash21(cell+vec2(0.,1.)),hash21(cell+vec2(1.)),t.x),t.y);
}

void fragment() {
	vec2 p = (UV*extent-focus)/720.0;
	float radius = length(p);
	float away = smoothstep(.04,.57,radius);
	vec2 flow = vec2(UV.x*extent.x/720.0,UV.y)+parallax;
	float clouds = .5;
	if (!low_detail) {
		vec2 q = flow*vec2(3.8,6.2)+vec2(clock*.052,clock*.014);
		clouds = .62*mist(q)+.27*mist(q*2.3-vec2(0.,clock*.06))+.11*mist(q*5.3);
	}
	float shaft = flow.x*.46-flow.y*light_side;
	float edge = clamp(.53+(.5-UV.x)*light_side+(.48-UV.y)*.57,0.,1.);
	float streak = low_detail ? .5 : .22+.44*mist(vec2(shaft*19.,clock*.08))+.34*mist(vec2(shaft*45.,1.+clock*.1));
	float shine = light.a * (edge*.60 + streak*.64) * (1.-cover*.74);
	float shade = sky.a*(.77+away*.29+cover*(clouds-.45)*.7);
	vec3 tint = sky.rgb;
	// 云隙暖光随天色贴着地面移动。背光处保留冷色与屋檐暗部。
	float warm = horizon*(1.-cover*.82);
	float beams = smoothstep(.29,.75,streak*.63+clouds*.37);
	// 保留原画明暗。光带增强向阳面及轮廓，背光处偏蓝紫，暗部不整片发白。
	vec3 source = texture(world_colors,SCREEN_UV).rgb;
	float luma = dot(source,vec3(.243,.667,.09));
	float highlights = smoothstep(.19,.67,luma);
	if (exterior) {
		float facing = .28+.72*edge;
		float shafts = smoothstep(.43,.76,streak)*edge;
		float sun = facing*(.49+.59*beams)+.18*shafts;
		vec3 lit = source*vec3(1.52,1.095,.68)+vec3(.15,.068,.031)*highlights;
		vec3 cool = source*vec3(.86,.72,.91)+vec3(.023,.017,.041);
		vec3 dusk = mix(cool,lit,clamp(sun*(.16+highlights*1.24),0.,1.));
		source=mix(source,dusk,warm);
		shine *= 1.-warm*.83;
		shine += warm*shafts*.067;
		// 夜色保留亮瓦和白衣的明度差，灯笼、火焰及技能发光随后独立叠加。
		vec3 moon = source*vec3(.39,.64,.81)+vec3(.005,.043,.071);
		moon += vec3(.063,.087,.11)*smoothstep(.57,.95,luma);
		source=mix(source,moon,night*(1.-.50*warm));
		shade *= 1.-.77*night;
		shine *= 1.-.82*night;
		float line = 1.0+(.074+.078*warm)*(1.-cover);
		source=(source-vec3(.325))*line+vec3(.325);
		source*=1.-away*(.043+.082*night);
	}
	if (veil>0.) {
		float bank = smoothstep(.15,.85,clouds+.12*away);
		float weight = veil*(.16+away*.57+bank*.52);
		shade += weight*(1.-shade);
		tint = mix(tint,sky.rgb*1.15,bank*.55);
	}
	if (heat>0. && !low_detail) {
		float ripple = sin(flow.y*120.+clouds*40.+clock*3.);
		shine += heat*max(0.,ripple)*.055;
	}
	// A soft roll of thunder. No repeated white strobe.
	shine += flash*(.3+.7*clouds);
	vec3 glow = mix(light.rgb,vec3(.72,.83,1.),min(flash*7.,1.));
	vec4 result = vec4(mix(tint,glow,shine/max(.0001,shade+shine)),clamp(shade+shine,0.,.64));
	if (strength>0.) {
		float foam = clouds-.5;
		float line = (p.x+.044*sin(11.*p.y+clock*2.)+.16*foam)-(0.5-wave)*2.3;
		float spray = low_detail ? .5 : mist(vec2(line*64.-clock*1.7,p.y*92.+clock*2.6));
		float swell = line+.025*(spray-.5);
		float wall = (1.-smoothstep(.0,.23,abs(line-.043)))*.73;
		float crest = (1.-smoothstep(.0,.059,abs(swell)))*(.62+.38*spray);
		float wake = smoothstep(.0,.04,line)*(1.-smoothstep(.04,.45,line));
		float wash = wake*(.5+.5*sin(swell*104.+foam*31.+clock*2.));
		float froth = wake*smoothstep(.38,.87,spray+.24*wash);
		float surge = max(max(crest,wall),max(froth*.7,wash*.52))*strength;
		result.rgb = mix(result.rgb,mix(vec3(.04,.38,.52),vec3(.86,1.,.99),max(crest,max(froth,wash*.57))),surge);
		result.a = max(result.a,surge*.82);
	}
	COLOR = vec4(mix(source,result.rgb,result.a),1.);
}
