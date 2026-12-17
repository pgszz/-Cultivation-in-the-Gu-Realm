class_name MountainSigns
extends Node2D

## 山道木魅与东街血幕，只读取纪事时钟和人物位置。永久树迹复用遗体的存档坐标。
const WOOD := Color("59422b")
const JADE := Color("69c692")
const TIP := Color("c3ed96")
const FROST := Color("c8f5ff")
const RED := Color("cf3144")
const EMBER := Color("ff936a")
const DOME := Vector2(425,270)
var game:Node
var foreground:=false
var _tree:=false
var _duel:=false
var _veil:=false
var _root:=Vector2.ZERO
var _rival:=Vector2.ZERO
var _time:=-INF
var _low:=false

func _process(_delta:float) -> void:
	if game==null or not game.running or not game.world.on_surface():
		visible=false
		return
	var t:MountainJourney=game.timeline
	if t.stage<4 or (t.stage!=4 and t.duel!="clash" and t.stage not in [6,7]):
		visible=false
		return
	var view:=get_global_transform_with_canvas().affine_inverse()*get_viewport_rect()
	var veil:=t.stage in [6,7] and view.grow(460.0).has_point(MountainJourney.EAST)
	var shu:WorldPerson=game.population.actors.get(MountainJourney.SHU)
	var duel:=false
	var tree:=false
	var foot:=Vector2.ZERO
	var rival:=Vector2.ZERO
	if is_instance_valid(shu) and view.grow(220).has_point(shu.position):
		foot=shu.position
		tree=not foreground and t.duel=="clash" and shu.dead
		if t.stage==4 and not shu.dead and not t.choices.has(MountainJourney.SHU) and t.alive(MountainJourney.BAI):
			rival=game.population.actors[MountainJourney.BAI].position
			duel=foot.distance_squared_to(rival)<180.0*180.0
	if not (duel or tree or veil):
		visible=false
		return
	# 树迹静止后不重绘。目击位置、分支或画质改变时刷新，两层各自剔除。
	var time:=t.clock if duel or veil else 0.0
	if visible and _time==time and _low==game.low_quality and _root==foot and _rival==rival and _tree==tree and _duel==duel and _veil==veil: return
	visible=true
	_tree=tree
	_duel=duel
	_veil=veil
	_root=foot
	_rival=rival
	_time=time
	_low=game.low_quality
	queue_redraw()

func _draw() -> void:
	if game==null or not visible: return
	var t:MountainJourney=game.timeline
	if _veil:
		var strength:=smoothstep(0.0,2.5,_time-t.due(6))*smoothstep(0.0,1.0,t.due(8)-_time)
		if strength>0.005: _curtain(MountainJourney.EAST,_time-t.due(6),strength)
	if _tree: _wood(1.0,0.0,true)
	if _duel:
		var elapsed:=maxf(0.0,_time-t.due(4))
		if not foreground: _wood(0.15+0.85*smoothstep(0.0,t.due(5)-t.due(4),elapsed),elapsed,false)
		_clash(elapsed)

func _leaf(p:Vector2,dir:Vector2,color:Color) -> void:
	var n:=dir.orthogonal()*0.35
	draw_colored_polygon(PackedVector2Array([p-dir,p+n,p+dir,p-n]),color)
	if not _low: draw_line(p-dir,p+dir,Color(TIP,color.a*0.8),0.8,true)

func _wood(growth:float,t:float,remnant:bool) -> void:
	var foot:=_root+Vector2(-8,3)
	draw_set_transform(foot,0.0,Vector2(1,0.36))
	draw_circle(Vector2.ZERO,54*growth,Color("10272585"))
	draw_set_transform(Vector2.ZERO)
	for i in (5 if _low else 9):
		var dir:=Vector2.from_angle(i*2.4)*Vector2(54,21)*growth
		var root:=PackedVector2Array([foot,foot+dir*0.54+Vector2(0,-7),foot+dir*0.82,foot+dir*1.14+Vector2(3,-4)])
		draw_polyline(root,Color("382d20"),4.2*growth,true)
		draw_polyline(root,Color("a08648") if remnant else JADE,1.4,true)
	var base:=foot+Vector2(-9,-46)*growth
	var crown:=foot+Vector2(6,-100)*growth
	var trunk:=PackedVector2Array([foot,base,foot+Vector2(9,-77)*growth,crown])
	draw_polyline(trunk,Color("302b22"),20*growth,true)
	draw_polyline(trunk,WOOD,15*growth,true)
	for i in (2 if _low else 4):
		var path:=PackedVector2Array()
		for j in 13:
			var f:=j/12.0
			path.append(foot+Vector2(sin(i*1.9+f*6.8+t*0.65)*9.0-7.0*sin(f*TAU),-104.0*f)*growth)
		draw_polyline(path,Color("a9864f") if remnant else JADE,1.75,true)
	for i in 8:
		var side:=1.0 if i%2==0 else -1.0
		var origin:=base.lerp(crown,i/8.0)
		var elbow:=origin+Vector2(side*(20+3*i),-16-i*1.6)*growth
		var tip:=elbow+Vector2(side*(23+15*sin(i)),-28+13*cos(i))*growth
		var fork:=elbow+Vector2(side*9.0,-38+sin(i*7.0)*12.0)*growth
		draw_polyline(PackedVector2Array([origin,elbow,tip]),WOOD,5.6*growth,true)
		draw_line(elbow,fork,WOOD,3.3*growth,true)
		draw_line(elbow,tip,Color("c2a567") if remnant else JADE,1.5,true)
		for j in (3 if _low else 6):
			var dir:=Vector2.from_angle(i*7+j*2.4+0.24*sin(t*2+i+j))
			var point:Vector2=(tip if j%2==0 else fork)+dir*growth*(5.0+j)
			var leaf:=Color("91a960") if remnant else (TIP if j%3==0 else JADE)
			_leaf(point,dir*(6.0+2.0*sin(i+j))*growth,leaf)

func _clash(t:float) -> void:
	# 三秒一轮。枝蔓和寒锋先逼近，再在两人身侧相撞，落叶随冲击散开。
	var phase:=fposmod(t,3.0)/3.0
	var surge:=smoothstep(0.04,0.48,phase)*(1.0-smoothstep(0.68,1.0,phase))
	var hit:=_root.lerp(_rival,0.5)+Vector2(8*sin(t*1.7),-65+6*cos(t*2.1))
	if not foreground:
		for i in (2 if _low else 4):
			var strand:=PackedVector2Array()
			var start:=_root+Vector2(-7,-3)
			for j in 17:
				var f:=j/16.0*surge
				var bend:=Vector2(sin(8*f+i*2+t*2.0)*22.0,-24.0+11*i)*sin(PI*f)
				strand.append(start.lerp(hit,f)+bend)
			if surge>0.02:
				draw_polyline(strand,Color("244929"),5.2,true)
				draw_polyline(strand,JADE,2.4,true)
				_leaf(strand[10],Vector2.from_angle(t+i*2.0)*6,TIP)
				var cold:=_rival+Vector2(6*i-8,-16)
				var tip:=cold.lerp(hit,surge)
				draw_line(cold,tip,Color("5ab6dd"),5,true)
				draw_line(cold,tip,FROST,1.6,true)
		return
	var scatter:=clampf((phase-0.46)/0.52,0.0,1.0)
	var power:=sin(PI*scatter)
	if power>0.01:
		for i in (7 if _low else 15):
			var d:=Vector2.from_angle(i*2.4+t*0.34)
			var p:=hit+d*scatter*(34+27*sin(i))+Vector2(0,scatter*scatter*18)
			draw_line(p,p+d*(4+6*power),Color(FROST if i%2 else TIP,power*0.94),1.5,true)
	for i in (9 if _low else 23):
		var f:=fposmod(t*(0.23+0.032*(i%4))+i*0.618,1.0)
		var p:=_root+Vector2(56*sin(i*6.72)+sin(t*2.4+i)*12+f*25,133*f-121)
		if absf(p.x-_root.x)<18 and p.y>_root.y-52: continue
		_leaf(p,Vector2.from_angle(t*2.4+i)*4.8,Color(TIP,sin(f*PI)*0.86))

func _curtain(center:Vector2,t:float,strength:float) -> void:
	# 远半面在地物层，近半面只绘很薄的绯色纱。中心留空，保留交互目标的轮廓。
	if not foreground:
		draw_set_transform(center,0.0,DOME/DOME.x)
		draw_circle(Vector2.ZERO,DOME.x,Color(RED,0.13*strength))
		draw_circle(Vector2.ZERO,DOME.x*0.92,Color(RED,0.055*strength))
		draw_set_transform(Vector2.ZERO)
	var rim:=PackedVector2Array()
	var upper:=PackedVector2Array()
	var steps:=38 if _low else 74
	for i in range(steps+1):
		var angle:=PI*i/steps+(0.0 if foreground else PI)
		var normal:=Vector2.from_angle(angle)
		var p:=center+normal*DOME
		# 上下沿共用横坐标，弧面两端的帷幕不会随起伏交叉。
		var q:=p+Vector2(0,-145.0-26.0*absf(normal.y)+12.0*sin(angle*7+t*0.9))
		rim.append(p)
		upper.append(q)
		if i==0: continue
		var fold:=0.5+0.5*sin(angle*17+t*0.8)
		var alpha:=strength*(0.105 if foreground else 0.24)*(0.42+fold)
		var bottom:=Color(RED,alpha*1.6)
		var top:=Color(EMBER,alpha*0.09)
		draw_polygon(PackedVector2Array([rim[i-1],p,q,upper[i-1]]),PackedColorArray([bottom,bottom,top,top]))
		if i%3==1:
			var stream:=p.lerp(q,0.54)+Vector2(7*sin(angle+t),0)
			draw_polyline_colors(PackedVector2Array([p,stream,q]),PackedColorArray([Color(EMBER,alpha*2.3),Color(RED,alpha),top]),1.6,true)
	draw_polyline(rim,Color(RED,0.23*strength),9.0,true)
	draw_polyline(rim,Color(EMBER,0.67*strength),1.65,true)
	if not foreground:
		draw_polyline(upper,Color(RED,0.30*strength),1.2,true)
	for i in (20 if _low else 48):
		var f:=fposmod(i*0.618+t*(0.13+0.02*(i%4)),1.0)
		var angle:=fposmod(i*2.4,PI)+(0.0 if foreground else PI)
		var p:=center+Vector2.from_angle(angle)*DOME+Vector2(7*sin(i+t),-149*f)
		draw_circle(p,1.0+0.5*(i%3),Color(EMBER,strength*sin(f*PI)*0.67))
