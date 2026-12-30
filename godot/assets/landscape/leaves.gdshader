shader_type canvas_item;
render_mode unshaded;

uniform float breeze;
uniform float gust;
uniform vec2 eye;
uniform vec2 player;
varying vec2 local_player;
varying float ahead;
uniform float noon;
uniform float side;
varying float height;
varying float seed;
varying vec4 ink;

// The root follows the collision cell. At crown height there is a slight
// perspective shift about the optical centre, independent of wind.
void vertex() {
	vec2 root = MODEL_MATRIX[3].xy;
	seed = dot(root, vec2(.021,.013));
	height = max(0.,-VERTEX.y) / 128.;
	float wind = sin(breeze*1.64 + root.x*.009 + root.y*.006) + .46*sin(seed+breeze*2.72);
	VERTEX.x += height*gust*(2.15*wind+.56*sin(breeze*3.3+seed));
	VERTEX.xy += clamp((root-eye)*.016,vec2(-7.,-4.),vec2(7.,4.))*height;
	local_player = root + VERTEX - player + vec2(0.,22.);
	ahead = smoothstep(-3.,5.,root.y-player.y);
	ink = COLOR;
}

void fragment() {
	vec2 p = UV * vec2(3.,2.);
	vec2 cell = floor(p);
	vec2 uv = fract(p);
	float leaf = smoothstep(.16,.57,height);
	float rustle = sin(uv.y*18.+seed+breeze*3.7)+.52*cos(uv.x*27.+breeze*4.8);
	uv += vec2(.0029*rustle,.0018*sin(uv.x*23.+breeze*2.85+seed))*gust*leaf;
	vec4 texel = texture(TEXTURE,(cell+clamp(uv,vec2(.006),vec2(.994)))/vec2(3.,2.));
	float distance_to_actor=length(local_player/vec2(28.,40.));
	texel.a *= mix(1.,.10+.90*smoothstep(.58,1.5,distance_to_actor),ahead);
	float key = clamp(.89 + .19*leaf + .045*rustle*leaf*noon,.77,1.22);
	vec3 shade = mix(vec3(.78,.86,.91),vec3(1.0,.99,.91),smoothstep(.12,.83,height));
	float sunward = (.50-uv.x)*side*noon*leaf;
	shade *= vec3(1.)+vec3(.54,.34,.14)*sunward;
	COLOR = texel * ink * vec4(shade*key,1.);
}
