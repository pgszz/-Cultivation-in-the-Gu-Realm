class_name WolfSigns
extends Node2D

## 狼潮地表痕迹。脚步跟随真实位移，反击由巡卫命中事件触发，统一按纪事时钟消退。
const SOIL := Color("281d19")
const DUST := Color("e6c58b")
const AMBER := Color("ffc674")
const VERMILION := Color("ee6546")
const JADE := Color("8de3ce")
const PRINT_LIFE := 2.25
const STRIKE_LIFE := 0.34
const TOES := [Vector2(1.4,-4.4),Vector2(4.6,-1.65),Vector2(4.6,1.65),Vector2(1.4,4.4)]

var game:Node
var _tracks:Dictionary={}
var _prints:Array[Dictionary]=[]
var _strikes:Array[Dictionary]=[]
var _time:=-INF
var _low:=false
var _view:=Rect2()
var _eye:=Vector2.ZERO
var _sight_squared:=0.0
var _post:=Vector2.ZERO
var _warn:=false
var _nearest:=INF
var _direction:=0.0

func setup(main:Node) -> void:
	game=main
	name="WolfSigns"
	z_index=-1
	visible=false
	game.add_child(self)

func clear() -> void:
	visible=false
	_time=-INF
	_warn=false
	_tracks.clear()
	_prints.clear()
	_strikes.clear()

func strike_guard(from:Vector2,to:Vector2) -> void:
	if game==null or not game.running or game.paused or game.player.dead or not game.world.on_surface(): return
	if not game.fog.can_see(from) or not game.fog.can_see(to): return
	_strikes.append({"start":from,"end":to,"born":game.timeline.clock})
	while _strikes.size()>(3 if game.low_quality else 8): _strikes.pop_front()

func _process(_delta:float) -> void:
	if game==null or not game.running or not game.world.on_surface() or game.player.dead or not game.timeline.tide.running():
		if _time!=-INF or not _strikes.is_empty(): clear()
		return
	var now:float=game.timeline.clock
	if now<_time: clear()
	if game.paused or now==_time: return
	_time=now
	_low=game.low_quality
	_view=(get_global_transform_with_canvas().affine_inverse()*get_viewport_rect()).grow(54)
	_eye=game.player.position
	var sight:float=game.fog.radius_world()
	_sight_squared=sight*sight
	_post=game.timeline.tide.post
	_warn=_seen(_post)
	_nearest=INF
	var actors:Dictionary=game.timeline.tide.actors
	for id in _tracks.keys():
		if not actors.has(id): _tracks.erase(id)
	for id in actors:
		var wolf=actors[id]
		if not is_instance_valid(wolf) or wolf.dead or not _seen(wolf.position):
			_tracks.erase(id)
			continue
		var point:Vector2=wolf.position
		if _warn and point.distance_squared_to(_post)<_nearest:
			_nearest=point.distance_squared_to(_post)
			_direction=(point-_post).angle()
		_step(id,wolf.get_instance_id(),point,wolf.radius)
	while not _prints.is_empty() and (_time-_prints[0].born>=PRINT_LIFE or _prints.size()>(14 if _low else 44)):
		_prints.pop_front()
	while not _strikes.is_empty() and _time-_strikes[0].born>=STRIKE_LIFE: _strikes.pop_front()
	visible=_warn or not _prints.is_empty() or not _strikes.is_empty()
	if visible: queue_redraw()

func _seen(point:Vector2) -> bool:
	return _view.has_point(point) and point.distance_squared_to(_eye)<_sight_squared

func _step(id:String,instance:int,point:Vector2,radius:float) -> void:
	# 离开视野、同名新狼或瞬移时重起一步，不在两地间补画脚印。
	var last:Dictionary=_tracks.get(id,{})
	if last.is_empty() or last.instance!=instance or point.distance_squared_to(last.point)>72*72:
		_tracks[id]={"point":point,"instance":instance,"side":1.0}
		return
	var move:Vector2=point-last.point
	if move.length()<maxf(15.0,radius)*(1.95 if _low else 1.12): return
	var dir:=move.normalized()
	var foot:Vector2=point+Vector2(0,radius*0.77)-dir*radius*0.58+dir.orthogonal()*radius*0.29*last.side
	_prints.append({"point":foot,"dir":dir,"scale":clampf(radius/16.0,0.8,1.3),"born":_time})
	last.point=point
	last.side=-last.side

func _draw() -> void:
	if not visible: return
	for step in _prints:
		if _seen(step.point): _paw(step)
	if _warn: _alarm()
	for hit in _strikes:
		if _seen(hit.end) and game.fog.can_see(hit.start): _counter(hit)

func _paw(step:Dictionary) -> void:
	var age:float=_time-step.born
	var alpha:=1.0-smoothstep(0.25,PRINT_LIFE,age)
	var ink:=Color(SOIL,0.77*alpha)
	var dir:Vector2=step.dir
	draw_set_transform(step.point,dir.angle(),Vector2.ONE*step.scale)
	if not _low: draw_circle(Vector2(-1,0),6.7,Color(DUST,0.16*alpha))
	draw_circle(Vector2(-2,0),3.0,ink)
	for toe:Vector2 in TOES:
		draw_circle(toe,1.45,ink)
		if not _low: draw_line(toe+Vector2(1.9,0),toe+Vector2(3.45,0),ink,0.95,true)
	draw_set_transform(Vector2.ZERO)
	if _low or age>=0.43: return
	var f:=age/0.43
	for i in 3:
		var drift:=dir.orthogonal()*(i-1)*11-dir*(9+4*i)
		var dust:Vector2=step.point+drift*f+Vector2.UP*(3+3*i)*sin(PI*f)
		draw_circle(dust,2.0+5.0*f,Color(DUST,0.37*(1-f)))

func _alarm() -> void:
	# 防线中心的四段朱印始终可辨，缺口旁仅标记视野内最近的狼。
	var danger:=1.0-smoothstep(55.0,290.0,sqrt(_nearest))
	var pulse:=0.5+0.5*sin(_time*4.4)
	var tint:=AMBER.lerp(VERMILION,danger)
	var radius:=35.0+2.0*pulse
	draw_set_transform(_post,0.0,Vector2(1,0.68))
	for i in 4:
		var a:=i*PI/2
		draw_arc(Vector2.ZERO,radius,a+0.13,a+1.44,12,Color(SOIL,0.68),4.0,true)
		draw_arc(Vector2.ZERO,radius,a+0.13,a+1.44,12,Color(tint,0.67+0.25*pulse),1.75,true)
		if not _low:
			var axis:=Vector2.from_angle(a)
			draw_line(axis*(radius-4),axis*(radius+5),tint,2.5,true)
	draw_set_transform(Vector2.ZERO)
	if _nearest==INF: return
	var dir:=Vector2.from_angle(_direction)
	var p:=_post+dir*(47+3*pulse)
	for i in range(-1,2):
		var base:=p+dir.orthogonal()*i*6.2
		var tip:=base+dir*(10-absi(i)*3)+dir.orthogonal()*3
		draw_line(base,tip,Color(SOIL,0.86),4,true)
		draw_line(base,tip,tint,2.2,true)

func _counter(hit:Dictionary) -> void:
	var f:float=clampf((_time-hit.born)/STRIKE_LIFE,0,1)
	var alpha:=1.0-f
	var origin:Vector2=hit.start+Vector2(0,-25)
	var target:Vector2=hit.end+Vector2(0,-6)
	var axis:=origin.direction_to(target)
	var spark:=Color("fff4d3",alpha)
	if axis!=Vector2.ZERO:
		var start:=origin.lerp(target,f*f)
		var bend:=start.lerp(target,0.55)+axis.orthogonal()*(11*alpha)
		var trail:=PackedVector2Array([start,bend,target])
		draw_polyline(trail,Color(JADE,0.37*alpha),7.0*alpha+1.0,true)
		draw_polyline(trail,spark,1.9,true)
	for i in (4 if _low else 9):
		var d:=Vector2.from_angle(axis.angle()+i*2.4)
		var p:=target+d*(17+f*(20+3*(i%3)))+Vector2.DOWN*(f*f*9)
		draw_line(p,p+d*(3+alpha*11),Color(JADE if i%2 else AMBER,alpha),2.1,true)
