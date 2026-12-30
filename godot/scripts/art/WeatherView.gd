class_name WeatherView
extends Control

## 气象层在迷雾、人名和 HUD 下方。所有运动取自青茅历，绘制不结算伤害。
const SKY := preload("res://assets/fx/weather_sky.gdshader")
const PRECIPITATION:=preload("res://assets/fx/weather_particles.gdshader")
const STYLES:=["flurries","snow","blizzard","hail","wind","sandstorm","heat","tsunami"]
# 天色、云量、近地雾、飘落物数量。低画质仅减少绘制。
const LOOK := {
	"clear":[Color("b2e9ed03"),0.0,0.0,0],
	"clouds":[Color("3f688023"),0.47,0.0,0],
	"overcast":[Color("203d5342"),0.9,0.06,0],
	"drizzle":[Color("3356743e"),0.8,0.10,360],
	"rain":[Color("1e456859"),0.9,0.15,1040],
	"storm":[Color("11244275"),1.0,0.21,1650],
	"flurries":[Color("b8d9ee24"),0.4,0.05,185],
	"snow":[Color("b6d5e13c"),0.73,0.13,430],
	"blizzard":[Color("9abecd52"),0.9,0.34,660],
	"hail":[Color("536b8846"),0.85,0.08,270],
	"toxic":[Color("46643644"),0.87,0.14,760],
	"heat":[Color("e5801c26"),0.0,0.07,64],
	"sandstorm":[Color("a9652943"),0.58,0.32,635],
	"tsunami":[Color("0b4a6364"),0.88,0.07,125],
	"fog":[Color("c9dee729"),0.60,0.53,0],
	"wind":[Color("56756515"),0.21,0.0,110],
}
var game:Node
var surface:=WeatherSurface.new()
var _rain_batches:Array=[]
var _previous:=MultiMeshInstance2D.new()
var _incoming:=MultiMeshInstance2D.new()
var sky:=ColorRect.new()
var wash:=ShaderMaterial.new()
var _seeds:Array[Vector4]=[]
var _time:=0.0
var _current:="clear"
var _last:="clear"
var _mix:=1.0
var _low:=false
var _outside:=false
var _focus:=Vector2.ZERO
var lights:=LocalLights.new()
var _flash:=0.0

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	UIStyle.fill(self)
	sky.mouse_filter=MOUSE_FILTER_IGNORE
	# 在战斗扭曲和粒子之后重新取世界颜色。后面的天气、迷雾和界面不进这次取样。
	var base:=BackBufferCopy.new()
	base.copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT
	base.show_behind_parent=true
	add_child(base)
	sky.show_behind_parent=true
	wash.shader=SKY
	sky.material=wash
	add_child(sky)
	UIStyle.fill(sky)
	var rng:=RandomNumberGenerator.new()
	rng.seed=40431
	var limit:=1024
	for spec:Array in LOOK.values(): limit=maxi(limit,spec[3])
	for i in limit:
		_seeds.append(Vector4(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	_setup_particles(_previous)
	_setup_particles(_incoming)
	lights.game=game
	add_child(lights)
	hide()

func refresh(delta:float) -> void:
	visible=game.started
	surface.refresh(delta)
	lights.refresh()
	_rain_batches.clear()
	if not visible: return
	var weather:WeatherSystem=game.weather
	_focus=game.get_viewport().get_canvas_transform()*game.player.position
	_low=game.low_quality
	_outside=weather.shelter.is_empty()
	_time=fposmod(weather.now,3600.0)
	_last=_current if delta>0 and weather.kind!=_current else _last
	if delta<=0 or not _outside:
		_last=weather.kind
		_mix=1.0
	elif weather.kind!=_current:
		_mix=0.0
	_current=weather.kind
	_mix=minf(1.0,_mix+delta/2.2)
	var hour:=MountainJourney.minute_of_day(weather.now)/60.0
	var dawn:=smoothstep(4.5,6.35,hour)*(1.0-smoothstep(6.35,10.5,hour))
	var sunset:=smoothstep(15.5,18.6,hour)*(1.0-smoothstep(18.6,21.0,hour))
	var light:=Color("fff4c1").lerp(Color("ffca71"),dawn).lerp(Color("ff905a"),sunset)
	light.a=0.02+dawn*0.14+sunset*0.21
	light=light.lerp(Color("89c0ff19"),weather.night*(1.0-maxf(dawn,sunset)))
	var start:Array=LOOK[_last]
	var target:Array=LOOK[_current]
	var shade:Color=start[0].lerp(target[0],smoothstep(0.0,0.86,_mix))
	var cloud:=lerpf(start[1],target[1],smoothstep(0.0,0.64,_mix))
	var mist:=lerpf(start[2],target[2],smoothstep(0.16,1.0,_mix))
	var night_color:=Color("0a1940")
	night_color.a=0.43+shade.a*0.30
	shade=shade.lerp(night_color,weather.night)
	if not _outside:
		light.a=0.0
		cloud=0.0
		mist=0.0
		shade=Color(0.025,0.035,0.07,0.12) if weather.shelter in ["地下","洞顶"] else Color(0.04,0.075,0.15,0.12*weather.night)
	_flash=0.0
	if _outside and _current=="storm" and not _low:
		var age:=fposmod(_time,9.0)
		_flash=smoothstep(0.0,0.18,age)*(1.0-smoothstep(0.18,0.92,age))*_mix
	wash.set_shader_parameter("clock",_time)
	wash.set_shader_parameter("extent",size)
	wash.set_shader_parameter("focus",_focus)
	wash.set_shader_parameter("sky",shade)
	wash.set_shader_parameter("light",light)
	wash.set_shader_parameter("light_side",SunShadows.direction(hour).x)
	wash.set_shader_parameter("night",weather.night if _outside else 0.0)
	wash.set_shader_parameter("exterior",_outside)
	wash.set_shader_parameter("horizon",maxf(dawn*0.56,sunset) if _outside else 0.0)
	wash.set_shader_parameter("parallax",game.world.camera_pos*0.00068)
	wash.set_shader_parameter("cover",cloud)
	wash.set_shader_parameter("veil",mist)
	wash.set_shader_parameter("heat",_mix if _outside and _current=="heat" else 0.0)
	wash.set_shader_parameter("flash",_flash*0.18)
	wash.set_shader_parameter("strength",_mix if _current=="tsunami" and weather.at_sea else 0.0)
	wash.set_shader_parameter("wave",WeatherSystem.wave_progress(_time))
	wash.set_shader_parameter("low_detail",_low)
	_particles(_previous,_last,1.0-_mix)
	_particles(_incoming,_current,_mix)
	if _outside:
		if _mix<1: _rain(_last,1.0-smoothstep(0.0,0.74,_mix))
		_rain(_current,smoothstep(0.24,1.0,_mix))
	queue_redraw()

func _draw() -> void:
	if not _outside or size.x<1 or size.y<1: return
	# 点光源由 LocalLights 在同一气象画布内单独叠加。
	if _flash>0.05: _lightning()
	for batch in _rain_batches:
		draw_multiline(batch[0],batch[1],batch[2])

# 落雷与雨幕仍由气象层绘制。

func _lightning() -> void:
	# 每次雷光只有一条固定形状的枝状电光，渐显渐隐，雷声稍后到达。
	var index:=floori(_time/9.0)%390
	var seed:=_seeds[index]
	var sign_x:=1.0 if seed.x<0.5 else -1.0
	var start:=_focus+Vector2(sign_x*(118+seed.y*115),-minf(405,size.y*0.62))
	var end:=_focus+Vector2(sign_x*(64+seed.z*98),-72-seed.w*74)
	var path:=PackedVector2Array([start])
	for i in range(1,21):
		var n:=_seeds[index*2+i]
		var point:=start.lerp(end,i/20.0)+Vector2(n.x*31-15,n.y*14-7)
		path.append(point)
		if i in [8,13,16]:
			var elbow:=point+Vector2(sign_x*31,17)
			draw_polyline(PackedVector2Array([point,elbow,elbow+Vector2(-sign_x*6,14),elbow+Vector2(sign_x*26,44)]),Color(0.81,0.9,1,0.40*_flash),1.1,true)
	draw_polyline(path,Color(0.48,0.75,1.0,0.12*_flash),8,true)
	draw_polyline(path,Color(0.84,0.94,1,0.78*_flash),1.8,true)

# 雨滴需要与脚下地形相交，单独批绘。其余每种天气只提交一批四边形。
# 交界时保留前一批，最多两批同时显示。
func _setup_particles(node:MultiMeshInstance2D) -> void:
	var mesh:=MultiMesh.new()
	mesh.transform_format=MultiMesh.TRANSFORM_2D
	mesh.use_custom_data=true
	mesh.mesh=QuadMesh.new()
	var count:=0
	for id:String in STYLES: count=maxi(count,LOOK[id][3])
	mesh.instance_count=count
	for i in count:
		var s:=_seeds[i]
		mesh.set_instance_transform_2d(i,Transform2D.IDENTITY)
		mesh.set_instance_custom_data(i,Color(s.x,s.y,s.z,s.w))
	node.multimesh=mesh
	var mat:=ShaderMaterial.new()
	mat.shader=PRECIPITATION
	mat.set_shader_parameter("flake",WeatherIcon.FLAKE)
	node.material=mat
	node.hide()
	add_child(node)

func _particles(node:MultiMeshInstance2D,id:String,opacity:float) -> void:
	var style:=STYLES.find(id)
	node.visible=_outside and style>=0 and opacity>0.01 and (id!="tsunami" or game.weather.at_sea)
	if not node.visible: return
	var n:int=LOOK[id][3]
	node.multimesh.visible_instance_count=ceili(n*0.4) if _low else n
	var mat:ShaderMaterial=node.material
	mat.set_shader_parameter("style",style)
	mat.set_shader_parameter("opacity",opacity)
	mat.set_shader_parameter("clock",_time)
	mat.set_shader_parameter("extent",size)
	mat.set_shader_parameter("focus",_focus)
	mat.set_shader_parameter("simple",_low)
	mat.set_shader_parameter("wave",WeatherSystem.wave_progress(_time))

func _rain(id:String,opacity:float) -> void:
	if opacity<0.01 or not WeatherData.TYPES[id].get("rain",false): return
	var storm:=id=="storm"
	var gentle:=id=="drizzle"
	var col:=Color("bcf787") if id=="toxic" else Color("c9e7ff")
	var wind:=(-0.58 if storm else (-0.10 if gentle else -0.23))+sin(_time*1.6)*0.033
	var length:=24.0 if storm else (9.0 if gentle else 17.0)
	var drops:=PackedVector2Array()
	var near:=PackedVector2Array()
	var tips:=PackedVector2Array()
	var view:=get_viewport().get_canvas_transform()
	var zoom:float=game.camera.zoom.x
	var dir:=Vector2(wind,1)
	var span:=Vector2(1408,1664)
	var center:Vector2=game.player.position+dir*160.0
	var radius:float=game.fog.radius_world()+48.0
	var amount:int=LOOK[id][3]
	if _low: amount=ceili(amount*0.44)
	# 一滴雨从上方落向一个固定世界坐标，击中后在原地溅开。只循环镜头附近的落点。
	for i in amount:
		var s:=_seeds[i]
		var cycle:=_time*(1.20+s.z*0.88)*(0.78 if gentle else 1.0)+s.w
		var turn:=floori(cycle)
		var phase:=cycle-turn
		var dest:=(Vector2(s.x,s.y)*span+Vector2(263,409)*float(turn%256)-center).posmodv(span)-span*0.5+center
		if phase>=0.72:
			if opacity>0.2 and not _low: surface.impact(dest,(phase-0.72)/0.28)
			continue
		var pos:=dest-dir*((0.72-phase)*536.0)
		if pos.distance_squared_to(game.player.position)>radius*radius: continue
		var at:Vector2=(view*pos).round()
		var lines:=near if s.z>0.81 else drops
		var tail:=dir*(length*zoom*(0.53+s.z*0.49)*smoothstep(0.0,0.10,phase))
		lines.append(at)
		lines.append((at-tail).round())
		if s.z>0.55:
			tips.append(at)
			tips.append((at-tail*0.29).round())
	if not drops.is_empty(): _rain_batches.append([drops,Color(col,opacity*(0.27 if gentle else 0.38)),1.0])
	if not near.is_empty(): _rain_batches.append([near,Color(col,opacity*0.56),1.45])
	if not tips.is_empty(): _rain_batches.append([tips,Color(col,opacity*0.43),1.35])
