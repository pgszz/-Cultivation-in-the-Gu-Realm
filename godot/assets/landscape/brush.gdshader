shader_type canvas_item;
render_mode unshaded;
uniform float phase = 0.0;
uniform float gust = 1.0;
uniform vec2 focus;
void vertex() {
	vec2 local = fract(UV*vec2(3.0,2.0));
	// Only upper vertices lean. Short shadows stay anchored to the soil.
	float standing = smoothstep(0.32,0.55,COLOR.a);
	float sway = sin(dot(VERTEX,vec2(0.014,0.007))+phase*1.8);
	float gusts = 0.46*sin(dot(VERTEX,vec2(0.006,-0.015))-phase*3.5);
	VERTEX.x += (1.0-local.y)*gust*standing*(sway+gusts);
	vec2 d = VERTEX-focus;
	float field = smoothstep(12.0,42.0,length(d));
	VERTEX.x += (1.0-local.y)*(1.0-field)*clamp(d.x,-6.0,6.0)*standing;
}
