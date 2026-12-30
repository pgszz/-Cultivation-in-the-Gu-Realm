shader_type canvas_item;
render_mode unshaded;

// 足点参与场景的 Y 排序。越接近山尖，观察点移动时的视差越大。
uniform vec2 eye;
uniform vec2 player;
uniform vec3 focus;
uniform vec3 sun;
uniform float power;
uniform sampler2D cuts : filter_linear, repeat_disable;
uniform vec4 cut_area;
varying vec2 scene;
varying vec2 local;
varying float front;
varying float in_front_of_target;
varying vec4 tint;

void vertex() {
	vec2 root = MODEL_MATRIX[3].xy;
	scene = (MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;
	local = scene-root;
	float high = smoothstep(0.,220.,-local.y);
	vec2 tilt = high*clamp((root-eye)*.043,vec2(-18.,-10.),vec2(18.,10.));
	VERTEX.xy += vec2(tilt.x/MODEL_MATRIX[0].x,tilt.y/MODEL_MATRIX[1].y);
	scene += tilt;
	front = smoothstep(-3.,10.,root.y-player.y);
	in_front_of_target = smoothstep(-3.,10.,root.y-focus.y);
	tint = COLOR;
}
void fragment() {
	vec4 rock = texture(TEXTURE,UV)*tint;
	// 东西坡有不同的朝向。岩层局部明暗随太阳过顶，在山脚回到底图颜色。
	vec2 offset = TEXTURE_PIXEL_SIZE*vec2(4.,3.);
	float dx = texture(TEXTURE,UV+vec2(offset.x,0.)).g-texture(TEXTURE,UV-vec2(offset.x,0.)).g;
	float dy = texture(TEXTURE,UV+vec2(0.,offset.y)).g-texture(TEXTURE,UV-vec2(0.,offset.y)).g;
	vec3 normal = normalize(vec3(local.x/59.-dx*1.6,0.42-dy*1.05,.64));
	float warm = dot(sun,normal);
	float light = power*smoothstep(0.,72.,-local.y);
	float slope = smoothstep(-.58,.87,warm);
	rock.rgb *= mix(vec3(1.),mix(vec3(.61,.74,.89),vec3(1.32,1.16,.93),slope),light);
	rock.rgb += light*vec3(.094,.067,.031)*smoothstep(.5,.96,warm);
	// 新开凿的格子和裂纹仍由地形缓存绘制。让出这些格子的投影，不遮通道。
	if (cut_area.z>0.) {
		vec2 uv = (scene-cut_area.xy)/cut_area.zw;
		rock.a *= 1.-smoothstep(.04,.66,texture(cuts,uv).r);
	}
	float d = length((scene-player+vec2(0.,20.))/vec2(37.,51.));
	rock.a *= 1.-front*.94*(1.-smoothstep(.55,1.5,d));
	if (focus.z>0.) {
		vec2 delta=scene-focus.xy+vec2(0.,focus.z*.55);
		float range=length(delta/(vec2(1.18,1.36)*focus.z+vec2(8.)));
		rock.a *= 1.-in_front_of_target*.91*(1.-smoothstep(.58,1.55,range));
	}
	COLOR = rock;
}
