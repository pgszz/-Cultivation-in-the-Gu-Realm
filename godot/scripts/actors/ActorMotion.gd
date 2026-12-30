class_name ActorMotion
extends RefCounted

## Visual motion only. The physics body stays on its actual path.
static func npc_manner(id: String) -> int:
	var d:=CharacterLibrary.parts(id)
	if not d.is_empty(): return d.manner
	if id in ["brown_guard","stone_apron","jade_guard","navy_escort","grey_elder"]: return 1
	if id in ["plum_traveler","plum_merchant","herbalist","ice_patrol","coral_braid"]: return 2
	return 0

# Fast preparation, decisive extension, then a longer eased return to the foot anchor.
static func transform(action: String, p: float, angle: float, manner: int, beat: int, form: String, style: String = "") -> Transform2D:
	var dir:=Vector2.from_angle(angle)
	var sign_x:float=1.0 if dir.x>=0 else -1.0
	var load:=sin(PI*smoothstep(0.0,0.27,p))
	var push:=smoothstep(0.10,0.33,p)*(1.0-smoothstep(0.40,1.0,p))
	var pulse:=sin(p*PI)
	var offset:=Vector2.ZERO
	var twist:=0.0
	var squash:=0.0
	if action=="strike":
		var force:float=[1.12,0.83,0.97][manner]
		offset=dir*(push*7.0-load*3.2)*force
		squash=load*0.09-push*0.025
		twist=(push*0.075-load*0.10)*sign_x
		if beat==1:
			twist*=-1.2
			offset+=dir.orthogonal()*sin(TAU*p)*1.5
		elif beat==2:
			offset.y+=push*1.5-load*2
			squash+=push*0.09-load*0.12
		elif beat==3:
			var rising:=smoothstep(0.18,0.45,p)*(1.0-smoothstep(0.5,0.82,p))
			offset=dir*(push*4.0-load*2.0)+Vector2.DOWN*(load*3.0-rising*6.2)
			twist=sign_x*(load*0.12-rising*0.09)
		elif beat==4:
			var low:=smoothstep(0.14,0.38,p)*(1.0-smoothstep(0.57,0.92,p))
			offset=dir*(low*6-load*2)+Vector2.DOWN*low*1.5
			twist=sign_x*(low*0.1-load*0.1)
			squash=low*0.12
		elif beat==5:
			var lunge:=smoothstep(0.16,0.36,p)*(1.0-smoothstep(0.47,0.94,p))
			offset=dir*(lunge*10.0-load*4.0)-Vector2.DOWN*load*2.0
			twist=sign_x*(lunge*0.14-load*0.08)
		if manner==1: squash+=pulse*0.06
		if manner==2: offset.x+=dir.x*pulse*2.0
	else:
		match form:
			"crescent","thrust","weave":
				offset=dir*(push*5-load*2)
				twist=sign_x*(push*0.13-load*0.1)
				if form=="crescent": twist+=sign_x*sin(p*TAU)*0.13
				if form=="weave": offset+=dir.orthogonal()*sin(TAU*p)*4
			"step":
				offset=dir*(push*4-3*pulse)+Vector2.UP*pulse*8
				twist=sign_x*pulse*0.2
			"guard","power":
				squash=pulse*(0.11 if form=="guard" else 0.16)
				offset=-dir*load*3
			"work":
				twist=sign_x*(push*0.23-load*0.2)
				offset.y=push*3-load*4
			"sense": twist=-sign_x*pulse*0.12
			"heal": offset.y=-3*pulse
			_: squash=0.09*load-0.06*pulse
		# Each ranged family has its own weight transfer, including on custom atlases.
		match style:
			"water": twist=sign_x*0.09*sin(TAU*p)
			"ice": offset+=dir*push*3.0
			"metal": twist+=sign_x*0.10*sin(TAU*p)
			"fire":
				offset=dir*push*3+Vector2.UP*(push*5-load*2)
				twist=-sign_x*push*0.06
			"earth":
				offset=dir*push*3+Vector2.DOWN*pulse
				squash=0.08*pulse
				twist=0.0
			"wind": offset=dir*pulse*7+Vector2.UP*push*4
			"vine": squash=load*0.12
			"venom":
				offset=Vector2.UP*pulse*2
				twist=sign_x*sin(TAU*p)*0.035
			"thunder": twist+=sign_x*0.065*sin(TAU*p*2)*pulse
	return Transform2D(twist,Vector2(1+squash*0.55,1-squash),0,offset)

static func footfall(c: CanvasItem, angle: float, distance: float, pace: float) -> void:
	var t:=fposmod(distance,32.0)/32.0
	if t>0.80: return
	var side:=1 if fposmod(distance,64.0)<32 else -1
	var at:=Vector2(0,8)+Vector2.from_angle(angle).orthogonal()*side*3.0-Vector2.from_angle(angle)*t*23.0
	for i in 3:
		var dot:=at+Vector2((i-1)*(1+t*5),-t*(3+i))
		c.draw_circle(dot,0.8+t*(1.3+i*0.24),Color(0.94,0.82,0.59,(0.8-t)*pace*0.37))

static func strike_center(angle: float, beat: int) -> Vector2:
	# Side views project the fist at shoulder height. Forward/back blows foreshorten vertically.
	var height:float=[33.0,34.0,29.0,22.0,22.0,35.0][beat]
	return Vector2(0,-lerpf(22.0,height,absf(cos(angle))))

static func strike_marks(c: CanvasItem, angle: float, beat: int, t: float) -> void:
	var d:=Vector2.from_angle(angle)
	var center:=strike_center(angle,beat)
	var tint:=Color("ffe0a9",1.0-smoothstep(0.62,1.0,t))
	match beat:
		0:
			AttackArt.stamp(c,AttackArt.THRUST,center+d*22,Vector2(61,46),2+t*44,angle,tint)
		1:
			AttackArt.stamp(c,AttackArt.SLASH,center+d*5,Vector2(73,73),2+t*45,angle,tint)
		2:
			AttackArt.stamp(c,AttackArt.DASH,center+d*9,Vector2(57,57),3+t*44,angle,tint)
		3:
			var up:=smoothstep(0.0,0.52,t)
			var pivot:=center+d*4+Vector2.UP*(13*up*absf(d.x))
			AttackArt.stamp(c,AttackArt.SLASH,pivot,Vector2(75,80),3+t*43,angle-d.x*(0.24+0.76*up),tint)
		4:
			AttackArt.stamp(c,AttackArt.SWEEP,Vector2(0,1)+d*10,Vector2(91,48),3+t*41,angle,tint)
		5:
			AttackArt.stamp(c,AttackArt.WIND,center+d*(20+t*19),Vector2(61,59),t*42,angle,tint)

static func cast_marks(c: CanvasItem, form: String, id: String, angle: float, p: float, low: bool, style: String, extra: bool) -> void:
	if p<=0.001 or p>=0.999: return
	var data:Dictionary=GameData.GU.get(id,{})
	var tint:Color=data.get("skill",{}).get("color",data.get("color",GuVfx.tint(id)))
	var col:=Color(tint,sin(PI*p)*0.9)
	var dir:=Vector2.from_angle(angle)
	var center:=Vector2(0,-23)
	if form in ["thrust","weave","crescent"]: center.y-=absf(dir.x)*9
	var radius:=7+p*18
	var hand:=center+dir*(10+19*smoothstep(0.0,0.37,p))
	if style=="earth":
		var ground:=Vector2(0,5)+dir*18*Vector2(1,0.34)
		for i in (3 if low else 6):
			var rock:=ground+Vector2((i-2.5)*5,-sin(p*PI)*(5+4*(i%3)))
			GuVfx._plate(c,rock,Vector2(2,3)*sin(PI*p),col,1)
		GuSpellArt.sweep(c,ground,Vector2(9+20*p,4+6*p),angle+PI*p,4.7,3.5,col)
		return
	if style=="venom":
		var seal:=center+dir*(10 if extra else 17)
		for i in (3 if low else 6):
			var mote:=seal+Vector2.from_angle(i*TAU/6.0+5*p)*(6+6*p)
			c.draw_circle(mote,1.1+i%3,col)
			c.draw_arc(mote,2+i%3,0,TAU,9,Color(col,col.a*0.55),0.8,true)
		return
	if style=="fire" and extra and p>=0.17:
		var fist:=Vector2(cos(angle)*7,-53)
		for i in (3 if low else 5):
			var flame:=fist+Vector2((i-2)*3,sin(i*2+p*14)*3)
			GuSpellArt.shard(c,flame,Vector2(sin(i+p*8)*2,-6+i%3),2.0,col)
		return
	if style=="wind":
		for i in (1 if low else 2):
			GuSpellArt.sweep(c,center,Vector2(26+5*i,15+5*i),angle-2+p*2,2.2,3,col)
		return
	if not low and form in ["thrust","weave","crescent"]:
		var kind:=GuSpellArt.motif(id)
		for i in 3:
			var axis:=Vector2.from_angle(i*TAU/3+p*3)
			if kind=="thunder": GuSpellArt.bolt(c,hand+axis*12,hand,p*10+i,col)
			elif kind in ["fire","ice","earth","metal"]: GuSpellArt.shard(c,hand+axis*(12-7*p),axis*4,1.6,col)
			else: GuSpellArt.sweep(c,hand,Vector2.ONE*(5+6*p),axis.angle(),1.5,2,col)
	match form:
		"crescent":
			var swing:=smoothstep(0.0,0.63,p)
			var a:=angle-1.17+1.15*swing
			GuSpellArt.sweep(c,center+dir*9,Vector2.ONE*(12+12*swing),a,1.42,2.2,col)
		"thrust":
			for i in [-1,0,1]:
				var at:Vector2=hand+dir.orthogonal()*i*4
				GuSpellArt.shard(c,at+dir*(p*9),dir*(6-abs(i)*2),0.85,col)
		"guard":
			for i in 6: GuVfx._plate(c,center+Vector2.from_angle(i*PI/3+p*0.4)*(14+p*3),Vector2(4,7)*sin(PI*p),col,1)
		"sense":
			for i in 3: c.draw_arc(Vector2(0,-37),radius+i*4,angle-0.65,angle+0.65,18,col,1.4,true)
		"step":
			for i in 3:
				var at:Vector2=Vector2(0,-5-i*6)+dir*(p*10)
				c.draw_line(at-dir*(19-i*3),at,col,1.5,true)
		"heal":
			for i in 2: GuSpellArt.sweep(c,center,Vector2(17,21),p*4+PI*i,1.85,2.4,col)
			for i in 5:
				var at:Vector2=center+Vector2(sin(i*4+p*3)*13,18-p*29-i*3)
				GuVfx._star(c,at,2.8,col,p*2)
		"power":
			for i in 2:
				GuSpellArt.sweep(c,Vector2(0,6-i*14*p),Vector2(14+radius*0.48,5+i*2),i*PI+p*3,4.4,3,col)
		"work":
			for i in 7:
				var at:Vector2=Vector2((i-3)*6,2)
				c.draw_line(at,at+Vector2((i-3)*3,-radius*(0.35+0.4*(i%2))),col,1.8,true)
		"weave":
			for i in [-1,1]:
				var line:=PackedVector2Array()
				for j in 15: line.append(hand+dir*(j*1.5-8)+dir.orthogonal()*sin(j*0.55-p*6)*i*5)
				c.draw_polyline(line,col,1.3,true)
		_:
			for i in 6: GuVfx._star(c,center+Vector2.from_angle(i*TAU/6+p*3)*(24-radius*0.8),2.4,col,p)
