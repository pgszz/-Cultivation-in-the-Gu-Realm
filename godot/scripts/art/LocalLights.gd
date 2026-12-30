class_name LocalLights
extends Node2D

## 位于天气之后、探索雾与界面之前。所有灯火只读状态，绝不写入探索或攻击判定。
var game:Node
var _halo:=GradientTexture2D.new()
var _fixed:Dictionary={}
var _revision:=-1
var _room:=""
var _last_layer:=-1
var _last_city:=false
var _used:Dictionary={}
var _moving:Dictionary={}
var _illumination:=ShaderMaterial.new()
var _view:=Transform2D.IDENTITY
static var core_uv:=PackedVector2Array([Vector2(2,0),Vector2(3,0),Vector2(3,1),Vector2(2,1)])
static var window_uv:=PackedVector2Array([Vector2(4,0),Vector2(5,0),Vector2(5,1),Vector2(4,1)])

func _ready() -> void:
	_illumination.shader=preload("res://assets/landscape/lamplight.gdshader")
	material=_illumination
	var grad:=Gradient.new()
	grad.offsets=PackedFloat32Array([0.0,0.09,0.28,0.56,0.81,1.0])
	grad.colors=PackedColorArray([Color("ffffffff"),Color("fffffff2"),Color("ffffffa9"),Color("ffffff4c"),Color("ffffff13"),Color("ffffff00")])
	_halo.gradient=grad
	_halo.fill=GradientTexture2D.FILL_RADIAL
	_halo.fill_from=Vector2(0.5,0.5)
	_halo.fill_to=Vector2(1,0.5)
	_halo.width=192
	_halo.height=192
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	hide()

func refresh() -> void:
	visible=game.started and game.running and not game.player.dead
	if not visible: return
	var hero:Vector2=GroundPose.project(game.world,game.player.position)+Vector2.UP*(20.0+game.player.impact.height)
	_illumination.set_shader_parameter("hero_screen",get_viewport().get_canvas_transform()*hero)
	_illumination.set_shader_parameter("extent",get_viewport_rect().size)
	_illumination.set_shader_parameter("zoom",game.camera.zoom.x)
	var w:World=game.world
	var city:=w.shang!=null and w.shang.active
	if _revision!=w.light_revision or _last_layer!=w.layer or _room!=game.current_house_id or _last_city!=city:
		_fixed.clear()
		_moving.clear()
		_revision=w.light_revision
		_last_layer=w.layer
		_last_city=city
		_room=game.current_house_id
	queue_redraw()

func _draw() -> void:
	if not visible: return
	_used.clear()
	var w:World=game.world
	var weather:WeatherSystem=game.weather
	var player:Player=game.player
	var t:=fposmod(weather.now,3600.0)
	var night:float=weather.night
	var radius:float=game.fog.radius_world()
	var city:=w.shang!=null and w.shang.active
	var outdoor:=w.on_surface() and weather.shelter.is_empty()
	var intensity:=0.10+night*0.90
	_view=get_viewport().get_canvas_transform()
	draw_set_transform_matrix(_view)
	if (outdoor or city) and night>0.01:
		var houses:Array=w.shang.props if city else w.houses
		for house:WorldProp in houses:
			if house.kind!="house" or house.broken or house.position.distance_squared_to(player.position)>radius*radius: continue
			var opacity:=house.opacity*night
			var porch:=house.position+Vector2(0,12)
			if house.structure==null or house.structure.hp[1]>0:
				_pool(house.object_id,porch,144.0,Color("ff9842"),opacity*0.46)
			WindowLights.paint(self,house,t,opacity,game.low_quality)
			var post:=LandscapeArt.lamp_foot(house)
			if not LandscapeArt.bay_stands(house,post.x): continue
			var base:=house.position+post
			if not game.fog.can_see(base): continue
			var wick:=base+Vector2(5,-39)*(LandscapeArt.lamp_width(house)/32.0)
			if house.material!=null:
				wick+=((house.position-w.camera_pos-w.view_size*0.5)*0.023).clamp(Vector2(-10,-6),Vector2(10,6))*0.23
			var flicker:=(0.95+sin(t*5.3+wick.x)*0.05)*opacity
			_pool("lamp:"+house.object_id,base,121.0,Color("ffa03c"),flicker*0.69)
			_lantern(wick,6.9,flicker)
			if not game.low_quality: _motes(wick,t,flicker)
	if outdoor:
		if night>0.01:
			StreetLantern.illuminate(self,game,night)
			for tower in w.walls.towers:
				if not game.fog.can_see(tower.position): continue
				var high:=tower.position+Vector2(0,-64)
				high+=((tower.position-w.camera_pos-w.view_size*0.5)*0.023).clamp(Vector2(-10,-6),Vector2(10,6))*0.39
				_core(high,21,Color("ff8b29"),night*0.51)
				_core(high,6,Color("ffce73"),night*0.83)
			for street:Array in w.street_props.values():
				for mark:StreetScenery in street:
					if not game.fog.can_see(mark.position): continue
					if mark.frame==RegionArt.BUN_STALL:
						var glow:=night*(0.95+0.05*sin(t*4.71))
						var lamp:=mark.position+mark.box.position+mark.box.size*Vector2(0.50,0.425)
						lamp+=((mark.position-w.camera_pos-w.view_size*0.5)*0.023).clamp(Vector2(-10,-6),Vector2(10,6))*0.27
						for side in [-1,1]: _lantern(lamp+Vector2(side*mark.box.size.x*0.43,0),4.2,glow)
						_pool("stall:"+str(mark.position),mark.position,91,Color("ff982f"),0.34*glow)
						continue
					if mark.frame==12:
						var top:=mark.position+mark.box.position+mark.box.size*Vector2(0.50,0.395)
						top+=((mark.position-w.camera_pos-w.view_size*0.5)*0.023).clamp(Vector2(-10,-6),Vector2(10,6))*0.58
						for side in [-1,1]:
							_lantern(top+Vector2(side*mark.box.size.x*0.36,0),4.75,night)
						continue
					if mark.frame!=36: continue
					var light:=mark.position-Vector2(0,mark.box.size.y*0.56)
					var power:=night*(0.92+0.08*sin(t*6.1+mark.position.x))
					_pool("street:"+str(mark.position),mark.position,122,Color("ff9734"),0.45*power)
					for side in [-1,1]:
						var wick:=light+Vector2(side*mark.box.size.x*0.19,0)
						_core(wick,24,Color("ff8625"),0.52*power)
						_core(wick,7,Color("ffe78f"),0.85*power)
		for id in ["bonfire","furnace"]:
			var point:=GameData.BONFIRE if id=="bonfire" else GameData.FURNACE
			if point.distance_to(player.position)>radius or w.destruction.broken(id) or not weather.flame_lit(w,point): continue
			var pulse:=intensity*(0.81+0.07*sin(t*8.0)+0.08*cos(t*13.9))
			_pool(id,point,158.0,Color("ffab45"),pulse*0.70)
			var tip:=point+Vector2(0,-10 if id=="bonfire" else -26)
			_core(tip,49,Color("ff7928"),pulse*0.55)
			_core(tip,16,Color("ffdc73"),pulse*0.95)
			_core(tip,7,Color("fff6bf"),pulse)
	# 随手中小光蛊、飞行月刃及喷流落点移动；洞穴、室内也使用当层的遮挡。
	if game.active_light_gu()!=null:
		var palm:=Vector2(14 if cos(player.dir)>=0 else -14,-19)
		_pool("palm",player.position,185.0,Color("ffdc83"),0.14+0.42*night+0.022*sin(t*4),true)
		var wick:=GroundPose.project(w,player.position)+palm
		_core(wick,24,Color("fff7be"),0.46)
		_core(wick,7,Color("fff6b4"),0.92)
	if not game.low_quality:
		var k:=0
		for pr in game.projectiles:
			if k>=3: break
			if not game.fog.can_see(pr.pos): continue
			var id:String=pr.get("gu_id","")
			if id=="": continue
			var tint:=GuVfx.tint(id) if id.begins_with("moon_") else Color(pr.color)
			_pool("flight"+str(k),pr.pos,85 if id=="moon_glow" else 69,tint,0.22+night*0.23,true)
			k+=1
		var channel:StreamCombat=game.streams
		if channel.gu!=null:
			var hot:=channel.gu.template_id!="stream_gu"
			var high:=channel.gu.template_id=="sun_ember_scarab"
			var tone:=Color("ff7930") if hot else Color("69dff8")
			var power:=smoothstep(0.02,ElementJet.HOLD,channel.age)
			_pool("source",player.position,144.0 if high else 92.0,tone,power*(0.22+0.39*night),true)
			var jet:ElementJet=channel.hero
			if jet!=null and game.fog.can_see(jet.tip):
				_pool("jet",jet.tip,128.0 if high else 98.0,tone,0.26+0.31*night+0.04*sin(game.fx.gu.clock*14),true)
				if jet.start.distance_squared_to(jet.tip)>126.*126.:
					_pool("reflected",jet.start.lerp(jet.tip,0.53),110.0 if high else 82.0,tone,0.16+night*0.23,true)
	draw_set_transform(Vector2.ZERO)
	for bank:Dictionary in [_fixed,_moving]:
		for key in bank.keys():
			if not _used.has(key): bank.erase(key)

func _core(at:Vector2,r:float,tone:Color,weight:float) -> void:
	var a:=Vector2(r,r)
	var b:=Vector2(r,-r)
	draw_primitive(PackedVector2Array([at-a,at+b,at+a,at-b]),PackedColorArray([Color(tone,weight)]),core_uv)

func _window(at:Vector2,size:Vector2,weight:float) -> void:
	var a:=size*0.5
	var b:=Vector2(a.x,-a.y)
	draw_primitive(PackedVector2Array([at-a,at+b,at+a,at-b]),PackedColorArray([Color(1.,0.68,0.27,weight)]),window_uv)

func _lantern(at:Vector2,r:float,power:float) -> void:
	_core(at,r*6.55,Color("ff6614"),power*0.52)
	_core(at,r*2.4,Color("ff9e2c"),power*0.89)
	_core(at,r*1.01,Color("fff4ae"),power*0.98)

func _motes(at:Vector2,t:float,power:float) -> void:
	for i in 3:
		var phase:=i*7.36+at.x*0.28+at.y*0.15
		var alpha:=smoothstep(-0.22,0.92,sin(t*2.06+phase))
		if alpha<0.07: continue
		var drift:=Vector2(sin(t*1.72+phase)*16.+cos(t*3.72+phase)*4.,cos(t*1.21+phase)*16.+sin(t*3.1+phase)*6.)
		_core(at+drift,2.6,Color("ffe992"),power*alpha*0.87)

func _pool(key:String,at:Vector2,r:float,tone:Color,weight:float,mobile:bool=false) -> void:
	var bank:=_moving if mobile else _fixed
	_used[key]=true
	if not bank.has(key) or bank[key].point!=at or bank[key].reach!=r:
		var cone:=LightVisibility.new(at,r)
		cone.collect(game)
		bank[key]={"shape":cone.mesh(),"point":at,"reach":r,"cone":cone}
	bank[key].energy=weight
	# 变换也用于 CanvasItem 的可见性裁切。远离原点且本帧没有画灯芯时，不能让光斑按原点剔除。
	draw_set_transform_matrix(_view*Transform2D(0.,at))
	draw_mesh(bank[key].shape,_halo,Transform2D.IDENTITY,Color(tone,weight))
	draw_set_transform_matrix(_view)

# 复用光斑的遮挡边。相邻灯火相互补光，合成一个连续变化的投影方向，
# 避免行人走过两灯中线时影子突然翻转。z 为投影浓度。
func shadow_at(foot:Vector2) -> Vector3:
	if not visible or game.low_quality or game.weather.night<=0.12: return Vector3.ZERO
	var direction:=Vector2.ZERO
	var power:=0.
	for bank in [_fixed,_moving]:
		for light:Dictionary in bank.values():
			var away:Vector2=foot-light.point
			var distance:=away.length()
			var reach:float=light.reach
			if distance<=12. or distance>reach*0.9: continue
			var brightness:float=light.energy*(1.-smoothstep(0.,reach,distance))*smoothstep(12.,34.,distance)
			if brightness<0.04: continue
			var dir:=away/distance
			if light.cone.reach_along(dir)<distance-1.0: continue
			var length:=minf(0.45+distance*0.009,(reach-distance)/52.)
			direction+=dir*(length*brightness)
			power+=brightness
	if power<0.05: return Vector3.ZERO
	direction/=power
	var weight:float=minf(0.52,power*1.06)*smoothstep(0.,0.56,direction.length())*game.weather.night
	return Vector3(direction.x,direction.y*0.71,weight)
