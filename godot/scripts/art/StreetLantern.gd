class_name StreetLantern
extends RefCounted

## 听潮港的四种纸灯。纸、竹篾和提杆按角色当前姿态绘制，光照只读同一盏灯的位置。
const DARK:=Color("53291e")
const BAMBOO:=Color("be8042")
const REED:=Color("ffdb8a")
const RED:=Color("b62f1e")
const SCARLET:=Color("f75625")
const HONEY:=Color("ffb63e")
const WARM:=Color("fff1ae")
const FISH:="摇尾鱼灯"
const SAIL:="归帆船灯"
const HOOK:="低钩引路灯"
const BRIDGE:="遮水桥灯"

static func _silk(p:WorldPerson,at:Vector2,shape:Array,color:Color,rim:Color,scale:Vector2=Vector2.ONE) -> void:
	var points:=PackedVector2Array()
	for i in range(0,shape.size(),2):
		points.append(at+Vector2(shape[i],shape[i+1])*scale)
	p.draw_colored_polygon(points,color)
	points.append(points[0])
	StreetGesture.threads(p,points,rim,0.38)

static func _line(p:WorldPerson,a:Vector2,b:Vector2,c:Color,width:float=0.55) -> void:
	StreetGesture.thread(p,a,b,c,width)

static func _fish(p:WorldPerson,at:Vector2,side:float,wave:float,progress:float) -> void:
	var scale:=Vector2(side,1)
	var tail:=at+Vector2(-side*5.1,0)
	var spread:=smoothstep(0.0,0.48,progress)
	var bend:=1.75*wave
	var cloth:=Color("d7934e").lerp(SCARLET,spread)
	var tip:=tail+Vector2(-5.9*side,bend)
	_silk(p,tail,[1,0,-1,-1.2,-5.8,-4.3+bend,-4.4,bend,-5.6,4.4+bend,-1.3,1.1],cloth,DARK,scale)
	for sign_y in [-1,1]:
		_line(p,tail,tip+Vector2(0,sign_y*3.3),REED,0.55)
		_line(p,tail,tip+Vector2(side,sign_y*1.4),RED,0.44)
	_silk(p,at,[-3,-3,-3.2,-5.8,0,-5.4,2,-3.4],SCARLET,DARK,scale)
	_silk(p,at,[-5.8,-0.1,-4.2,-2.9,-2,-4.2,1.7,-4.3,4.8,-2.8,6.4,-0.7,6.2,0.7,4.2,2.8,1.3,4,-1.5,3.9,-4.1,2.6],RED,DARK,scale)
	_silk(p,at,[-5.2,0,-3.6,-2.4,-1.8,-3.4,1.3,-3.4,4.3,-2.6,5.6,-0.7,5,1.2,2.7,2.6,-0.6,3.5,-3.6,2.0],HONEY,SCARLET,scale)
	StreetGesture.bead(p,at+Vector2(side*0.5,0.5),2.48,WARM)
	if p.scale.x>=2.0:
		p.draw_texture_rect_region(RegionArt.STREET,Rect2(at-Vector2(4.85,3.44),Vector2(9.7,6.88)),Rect2(62,111,60,46),Color(1.,0.92,0.77,0.36))
	for x in [-3.2,-1.05,1.05]:
		var h:=3.7-absf(x)*0.27
		StreetGesture.threads(p,PackedVector2Array([at+Vector2(x*side,-h),at+Vector2((x+0.92)*side,-0.5),at+Vector2(x*side,h)]),Color("cf5726db"),0.44)
	_silk(p,at,[0,1,-2.7,0.4,-3.4,1.5,-1.7,2.4],SCARLET,RED,scale)
	var eye:=at+Vector2(3.5*side,-1.10)
	StreetGesture.bead(p,eye,1.58,Color("652619"))
	StreetGesture.bead(p,eye,1.33,Color("fffad8"))
	StreetGesture.bead(p,eye+Vector2(0.18*side,-0.06),0.94,Color("211d20"))
	StreetGesture.bead(p,eye+Vector2(0.47*side,-0.52),0.31,Color.WHITE)
	_line(p,at+Vector2(6*side,0.28),at+Vector2(5*side,0.42),RED)

static func _boat(p:WorldPerson,at:Vector2,side:float,wave:float,progress:float) -> void:
	var scale:=Vector2(side,1)
	_line(p,at+Vector2(0,0.5),at+Vector2(0,-8.3),DARK,0.95)
	var extension:=0.6+smoothstep(0.0,0.77,progress)*0.4
	_silk(p,at,[0,-7.4,3.4,-6,5.1+wave*0.35,-3,5.7,-0.75,0,-0.75],WARM,BAMBOO,scale*Vector2(extension,1))
	_silk(p,at,[-0.8,-5,-4.6,-1.1,-0.8,-1.1],HONEY,DARK,scale)
	for y in [-2,-4,-6]:
		_line(p,at+Vector2(0,y),at+Vector2(side*(5.8+y*0.43)*extension,y-0.17),BAMBOO)
	_silk(p,at,[-8.7,-1,-5.5,0.26,4,0.26,8.8,-1.2,5.9,2.5,3,3.9,-4.7,3.9],RED,DARK,scale)
	_silk(p,at,[-6,0.65,6.4,0.65,3.6,2.45,-4,2.45],HONEY,SCARLET,scale)
	_line(p,at+Vector2(-7,0),at+Vector2(7,0),REED,0.7)

static func _round(p:WorldPerson,at:Vector2,shade:bool,progress:float) -> void:
	StreetGesture.bead(p,at,5.9,DARK)
	StreetGesture.bead(p,at,5.55,SCARLET)
	StreetGesture.bead(p,at,5.0,HONEY)
	StreetGesture.bead(p,at,4.4,WARM)
	if p.scale.x>=2.0:
		p.draw_texture_rect_region(RegionArt.STREET,Rect2(at-Vector2(5.62,5.10),Vector2(11.24,10.2)),Rect2(62,110,60,48),Color(1.,0.92,0.77,0.58))
	for x in [-2.4,0,2.4]:
		StreetGesture.threads(p,PackedVector2Array([at+Vector2(x,-5),at+Vector2(x*1.52,0),at+Vector2(x,5)]),Color("b64520c5"),0.52)
	for y in [-5,5]:
		_line(p,at+Vector2(-3.9,y),at+Vector2(3.9,y),DARK,1.55)
		_line(p,at+Vector2(-3.5,y),at+Vector2(3.5,y),REED,0.65)
	if shade:
		_silk(p,at,[-7,4,7,4,4,6,-4,6],BAMBOO,DARK,Vector2(0.7+0.3*progress,1))
	else:
		StreetGesture.curve(p,at+Vector2(0,-5.9),2.25,PI-0.34,TAU+0.40,BAMBOO,0.95)
		StreetGesture.curve(p,at+Vector2(0,-6.1),2.25,PI,TAU,REED,0.26)

static func _paper(p:WorldPerson,item:String,at:Vector2,side:float,wave:float,progress:float) -> void:
	match item:
		FISH: _fish(p,at,side,wave,progress)
		SAIL: _boat(p,at,side,wave,progress)
		_: _round(p,at,item==BRIDGE,progress)
	if progress>0.66:
		var top:=at+Vector2(0,5.7 if item==HOOK or item==BRIDGE else 3.8)
		var end:=top+Vector2(-wave*1.3,5.5*smoothstep(0.66,1.,progress))
		_line(p,top,end,DARK,1.55)
		for dx in [-0.84,0,0.84]:
			_line(p,top,end+Vector2(dx,0),SCARLET if dx!=0 else HONEY,0.69)
		StreetGesture.bead(p,top+Vector2(0,1.15),1.0,RED)
		StreetGesture.bead(p,top+Vector2(0,1.15),0.55,REED)

## 双手持物时暂停显示长柄。工位只读实际方案，画师另画一尾留白的小鱼。
static func craft(p:WorldPerson,base:Vector2,phase:float) -> Array[Vector2]:
	var plans:Keepsakes=p.game.population.streets.keepsakes
	var stroke:=sin(phase)
	var lift:=cos(phase)
	var item:=FISH
	var progress:=0.24
	if plans.working(p):
		item=plans.design_for(p)[1]
		progress=clampf(float(plans.plans[p.resident_id].progress)/Keepsakes.SECONDS,0.,1.)
	elif p.neighbor.job=="卖灯人":
		item=HOOK
	var at:=base+Vector2(-0.7,0.05*stroke)
	var left:=at+Vector2(-4.2,-0.35+0.41*lift)
	var right:=at+Vector2(5.1+stroke*0.7,0.13-1.4*lift)
	if item==SAIL: right=at+Vector2(3.8+stroke*1.5,-3.5+lift*2.0)
	if item==FISH: at.x-=1.0
	_paper(p,item,at,-1,0.36*lift,progress)
	if item==FISH:
		_line(p,right,at+Vector2(9.4,-4.8),BAMBOO,0.92)
		_line(p,right,at+Vector2(9.4,-4.8),REED,0.4)
	return [left,right]

static func _sway(p:WorldPerson) -> float:
	if p.animation.moving: return sin(p.animation.walk_distance*TAU/64.0-0.47)
	return sin(p.animation.clock*1.7)*0.35

## xy 表示纸灯中心，zw 表示握柄的手。四向各取站姿和迈步格的衣带坐标。
static func mount(p:WorldPerson,row:int,frame:int,handing:float=-1.) -> Vector4:
	var outfit:=CharacterLibrary.parts(p.get_appearance())
	var pose:=LayeredActor.pose(outfit.costume,row,frame)
	var waist:=Vector2(pose.waist)*64.0/LayeredActor.RAW-Vector2(32,52)
	var side:float=[-1.0,-1.0,1.0,1.0][row]
	var wide:bool=outfit.costume in [3,6,8]
	var reach:float=([0.7,3.6,7.0,3.6] if wide else [8.4,1.3,8.4,1.3])[row]
	var hand:=waist+Vector2(side*reach,6.5 if wide and row==0 else (5.4 if not wide else 2.8))
	var wave:=_sway(p)
	var at:=Vector2(waist.x+side*18.4+wave*1.34,hand.y+6.8+wave*0.56)
	if p.route_index==2 and not p.animation.moving and row in [1,3]:
		# 见面时收短提杆，避开对方的脸。灯挂在两人之间，即使从不同方向走到桌边也能看清。
		var friend:WorldPerson=p.game.population.streets.friend_of(p)
		var holder:WorldPerson=p.game.population.actors.get(p.resident_id,p)
		if friend!=null and holder.position.distance_to(friend.position)<58.0:
			at.x=side*clampf(absf(friend.position.x-holder.position.x)*0.49,13.3,18.6)+wave*0.6
			at.y+=1.35
	if handing>=0.:
		# 同一个灯柄从制作者的手移到收灯人的手。纸灯先悬在两人之间，再随手腕上提。
		var maker:=p.game.population.streets.friend_of(p) as WorldPerson
		var other_row:=3 if maker.position.x<p.position.x else 1
		var start:=mount(maker,other_row,0)
		var other_scale:=StreetGesture.build(maker)
		var rest:=(maker.visual_position()-p.visual_position()+Vector2(start.x,start.y)*other_scale)/StreetGesture.build(p)
		hand=StreetOffering.object_position(p,handing,hand,Vector2(absf(start.z),start.w))
		var mid:=StreetOffering.contact(p)+Vector2(0.68*wave,9.7)
		at=rest.lerp(mid,StreetOffering.extend(handing,true)) if handing<0.5 else at.lerp(mid,StreetOffering.extend(handing,false))
	return Vector4(at.x,at.y,hand.x,hand.y)

static func carry(p:WorldPerson,item:String,row:int,frame:int,handing:float=-1.) -> void:
	var pos:=mount(p,row,frame,handing)
	var hand:=Vector2(pos.z,pos.w)
	var at:=Vector2(pos.x,pos.y)
	var wave:=_sway(p)
	var side:=(-1. if row in [0,1] else 1.) if handing>=0. else signf(at.x-hand.x)
	var tip:=at-Vector2(wave*1.37,10.8)
	_line(p,hand,tip,DARK,1.22)
	_line(p,hand-Vector2(0,0.24),tip-Vector2(0,0.24),REED,0.52)
	_line(p,tip,at,DARK,0.68)
	_line(p,tip-Vector2(1.3*side,0.45),tip+Vector2(0,0.85),SCARLET,0.83)
	_paper(p,item,at,side,wave,1.)

## 四人共两份方案，每份同一时刻只有一名持灯者。不揭开迷雾，也不改变人物的感知。
static func illuminate(layer:Node2D,game:Node,night:float) -> void:
	var gifts:Keepsakes=game.population.streets.keepsakes
	if gifts.plans.is_empty(): return
	for i:int in [0,2]:
		var id:=StreetFolk.key("e_lantern",i)
		if not gifts.plans.has(id): continue
		var who:=i+(1 if gifts.plans[id].day>=0 else 0)
		var p:WorldPerson=game.population.actors.get(StreetFolk.key("e_lantern",who))
		if p==null or not p.visible or not game.fog.can_see(p.position) or gifts.carried(p)=="" or StreetGesture.active(p): continue
		var pos:=mount(p,p.animation.facing_row(),p.animation.frame(false),StreetOffering.progress(p))
		var wick:=GroundPose.project(game.world,p.position)+Vector2(pos.x,pos.y)*StreetGesture.build(p)
		var warm:float=night*(0.94+0.06*sin(p.animation.clock*5.7))
		var foot:=p.position+Vector2(pos.x*0.82,1.5)
		if not game.low_quality: layer._pool("paper:"+id,foot,76.0,Color("ff9a46"),0.45*warm,true)
		layer._core(wick,27.0,Color("ff6f1d"),0.41*warm)
		layer._core(wick,9.5,Color("ffab34"),0.58*warm)
		layer._core(wick,4.7,Color("fff5af"),0.76*warm)
