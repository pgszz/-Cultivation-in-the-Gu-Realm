class_name WeatherIcon
extends Control

## Pixelarticons 2.4.2 · Gerrit Halfmann · MIT，原始 SVG 和授权在 assets/ui/weather。
## 只取透明度作为笔画。24 格图案在 HUD、预报和详情中以整数倍居中。
const SUN:=preload("res://assets/ui/weather/sun_solid.svg")
const MOON:=preload("res://assets/ui/weather/moon.svg")
const CLOUD:=preload("res://assets/ui/weather/cloud.svg")
const DAY_CLOUD:=preload("res://assets/ui/weather/cloud_sun.svg")
const NIGHT_CLOUD:=preload("res://assets/ui/weather/cloud_moon.svg")
const BOLT:=preload("res://assets/ui/weather/zap.svg")
const FLAKE:=preload("res://assets/ui/weather/snowflake_solid.svg")
const WIND:=preload("res://assets/ui/weather/wind.svg")
const WAVES:=preload("res://assets/ui/weather/waves.svg")
const GOLD:=Color("ffd283")
const ICE:=Color("c2efff")
const BLUE:=Color("68d7f2")
const GREEN:=Color("bcea84")
static var _ink:ShaderMaterial
var kind:="clear"
var moon:=false

func _init(width:float=24.0) -> void:
	custom_minimum_size=Vector2.ONE*width
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=TEXTURE_FILTER_NEAREST
	if _ink==null:
		_ink=ShaderMaterial.new()
		_ink.shader=Shader.new()
		_ink.shader.code="""
shader_type canvas_item;
varying vec4 ink;
void vertex() { ink = COLOR; }
void fragment() { COLOR = vec4(ink.rgb,ink.a*texture(TEXTURE,UV).a); }
"""
	material=_ink

func set_sky(id:String,is_night:bool) -> void:
	if id==kind and moon==is_night: return
	kind=id
	moon=is_night
	queue_redraw()

func _draw() -> void:
	var scale_by:=maxf(1.0,floorf(minf(size.x,size.y)/24.0))
	draw_set_transform(((size-Vector2.ONE*24.0*scale_by)*0.5).floor(),0,Vector2.ONE*scale_by)
	match kind:
		"clear","heat":
			draw_texture(MOON if moon else SUN,Vector2.ZERO,Color("ff9959") if kind=="heat" else (ICE if moon else GOLD))
			if kind=="heat":
				for x in [5,11,17]: draw_rect(Rect2(x,0,2,4),GOLD)
			elif moon:
				draw_rect(Rect2(16,4,6,2),GOLD)
				draw_rect(Rect2(18,2,2,6),GOLD)
		"clouds":
			draw_texture(NIGHT_CLOUD if moon else DAY_CLOUD,Vector2.ZERO,ICE if moon else GOLD)
			draw_texture_rect_region(NIGHT_CLOUD if moon else DAY_CLOUD,Rect2(0,12,16,12),Rect2(0,12,16,12),Color("ddf4f2"))
		"overcast": draw_texture(CLOUD,Vector2.ZERO,Color("afc6d6"))
		"wind","sandstorm","blizzard":
			draw_texture(WIND,Vector2(0,1),Color("efae68") if kind=="sandstorm" else ICE)
			if kind=="blizzard": draw_texture_rect(FLAKE,Rect2(14,13,10,10),false,Color.WHITE)
			elif kind=="sandstorm":
				for p in [Vector2(1,3),Vector2(18,15),Vector2(21,19),Vector2(2,20)]: draw_rect(Rect2(p,Vector2(3,3)),GOLD)
		"tsunami": draw_texture(WAVES,Vector2.ZERO,BLUE)
		"fog":
			for i in 4: draw_rect(Rect2(1+i%2*4,4+i*5,18,2),ICE if i%2==0 else Color("9ab3c2"))
		"storm":
			draw_texture(BOLT,Vector2.ZERO,GOLD)
			for x in [2,20]: draw_rect(Rect2(x,18 if x==2 else 2,2,5),BLUE)
		"snow": draw_texture(FLAKE,Vector2.ZERO,ICE)
		_:
			draw_texture(CLOUD,Vector2(0,-4),GREEN if kind=="toxic" else Color("c9dfe9"))
			if kind=="flurries":
				for x in [5,15]:
					draw_rect(Rect2(x-1,19,6,2),ICE)
					draw_rect(Rect2(x+1,17,2,6),ICE)
				return
			var n:=2 if kind=="drizzle" else 3
			for i in n:
				var x:=6+i*10 if n==2 else 3+i*7
				var y:=17+i%2
				if kind=="hail":
					draw_rect(Rect2(x-1,y,4,4),ICE)
				else:
					var color:=GREEN if kind=="toxic" else BLUE
					draw_rect(Rect2(x+1,y,2,3),color)
					draw_rect(Rect2(x,y+3,2,2 if n==2 else 3),color)
