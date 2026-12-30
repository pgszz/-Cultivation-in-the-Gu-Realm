class_name CombatDepth
extends RefCounted

# 受击、护体和催蛊的空间笔触。只使用技能给出的画面时钟，暂停时不抽取随机数。
const MOON:=Color("84ddff")
const PEARL:=Color("e8fcff")
const HONEY:=Color("ffdc87")

static func formation(c:CanvasItem,stream:StreamCombat,clock:float,low:bool) -> void:
	var id:=stream.gu.template_id
	var sun:=id=="sun_ember_scarab"
	var water:=id=="stream_gu"
	var level:=smoothstep(0.025,ElementJet.HOLD,stream.age)
	if level<=0.01: return
	var tone:=Color("72ecff") if water else (Color("ff9146") if sun else Color("ffcd65"))
	var dark:=Color("093957") if water else Color("541522")
	var r:=lerpf(16.0,64.0 if sun else 37.0,level)
	var phase:=clock*(0.66 if water else -0.84)
	var axis:=Vector2(1.0,0.42)
	var center:=Vector2.DOWN*6
	c.draw_set_transform(center,0,axis)
	c.draw_circle(Vector2.ZERO,r,Color(dark,level*0.16),true,-1,true)
	c.draw_arc(Vector2.ZERO,r,0,TAU,56,Color(dark,level*0.81),3.0,true)
	c.draw_arc(Vector2.ZERO,r,0,TAU,56,Color(tone,level*0.89),1.45,true)
	if not low:
		for i in (12 if sun else 6):
			var a:float=phase+i*TAU/(12 if sun else 6)
			var v:=Vector2.from_angle(a)
			c.draw_arc(Vector2.ZERO,r-4,a+0.05,a+0.36,7,Color(tone,0.75*level),1.2,true)
			GuSpellArt.shard(c,v*(r-6.5),v*4.5,1.9,Color(tone,level*0.9))
	c.draw_set_transform(Vector2.ZERO)
	if low: return
	for i in (16 if sun else 6):
		var f:=fposmod(clock*1.5+i*0.236,1.0)
		var a:=i*2.4+phase-f*0.62
		var at:=center+Vector2.from_angle(a)*axis*(r*(1.0-f*0.43))-Vector2.DOWN*f*f*43.0
		GuSpellArt.shard(c,at,Vector2(sin(a)*2,-1.0-2.8*f),0.8,Color(tone,sin(f*PI)*level*0.96))

static func guard_orbit(c:CanvasItem,col:Color,clock:float,front:bool,low:bool) -> void:
	var center:=Vector2(0,5.5)
	if not front:
		c.draw_set_transform(center,0,Vector2(1,0.32))
		c.draw_circle(Vector2.ZERO,30,Color(col,0.083),true,-1,true)
		c.draw_arc(Vector2.ZERO,25.0,0,TAU,40,Color(col,0.32),1.7,true)
		c.draw_set_transform(Vector2.ZERO)
	if low: return
	var phase:=clock*1.18
	for i in 2:
		var a:=phase+i*PI
		var near:=sin(a)>0.0
		if near!=front: continue
		# 一条倾斜环绕的轨迹分成背面、正面两笔，遮挡顺序跟随深度。
		var ribbon:=PackedVector2Array()
		var colors:=PackedColorArray()
		for j in 14:
			var f:=j/13.0
			var angle:=a-0.97*(1.0-f)
			if (sin(angle)>0)!=front: continue
			var pos:=Vector2(cos(angle)*31.0,sin(angle)*9.0-17+cos(angle)*8.0)
			ribbon.append(pos)
			colors.append(Color(col.lightened(f*0.42),f*0.64))
		if ribbon.size()>1: c.draw_polyline_colors(ribbon,colors,1.2,true)
		var tip:=Vector2(cos(a)*31,sin(a)*9-17+cos(a)*8)
		c.draw_circle(tip,2.7,Color(col,0.2),true,-1,true)
		c.draw_circle(tip,1.1,col.lightened(0.65),true,-1,true)

static func opening(c:CanvasItem,base:Vector2,col:Color,t:float,low:bool) -> void:
	var fade:=1.0-smoothstep(0.35,1.0,t)
	for i in (3 if low else 8):
		var a:=i*2.4+t*3.9
		var radius:=34.0-15.0*t
		var pt:=base+Vector2(cos(a)*radius,5.0+sin(a)*radius*0.37-t*(43+i%4*4))
		GuSpellArt.shard(c,pt,Vector2(-sin(a)*3.6,-5.4),1.3,Color(col,fade*0.8))
	if not low:
		var rise:=1.0-pow(1.0-t,2.0)
		for i in 2:
			GuSpellArt.sweep(c,base+Vector2(0,6-rise*46),Vector2(32,11)*(1.0-0.32*rise),i*PI+t*3.5,2.7,3.4,Color(col,fade*0.64))

static func guard_contact(c:CanvasItem,e:Dictionary,t:float,col:Color,low:bool) -> void:
	var center:Vector2=e.pos+GuardSurface.CENTER
	var dir:Vector2=e.incoming
	var broken:bool=e.kind=="guard_break"
	var fade:=1.0-smoothstep(0.24,1.0,t)
	var radius:=GuardSurface.SIZE
	if not broken:
		var at:=center+dir*radius*0.88
		var arc:=0.3+2.2*(1.0-pow(1.0-t,3.0))
		GuSpellArt.sweep(c,center,radius*(1.0+0.12*t),dir.angle()-arc*0.5,arc,4.2*fade,Color(col,fade))
		if low: return
		for i in 5:
			var axis:=dir.rotated((i-2)*0.62)
			var q:=at+axis*(2+t*(14+i%3*8))+Vector2.DOWN*10.0*t*t
			GuSpellArt.shard(c,q,axis*(3.1-1.8*t),0.94,Color(col.lightened(0.55),fade))
		return
	for i in (7 if low else 18):
		var a:=i*2.39996
		var axis:=Vector2.from_angle(a)
		var start:=center+axis*radius*(0.7+0.1*(i%4))
		var height:float=(14+i%5*6)*t*(1.0-t)*4
		var end:=start+axis*Vector2(31,11)*t+Vector2(0,28*t*t-height)
		GuSpellArt.shard(c,end,axis.rotated(5*t)*(3+float(i%4)),1.9*fade,Color(col,fade))
		if not low and i%3==0:
			c.draw_line(end,end+Vector2(0,height*0.46),Color(col,fade*0.34),1.0,true)

static func release(c:CanvasItem,base:Vector2,angle:float,t:float,col:Color,strong:bool,low:bool) -> void:
	var d:=Vector2.from_angle(angle)
	var center:=base+GuVfx.CAST_HEIGHT
	var fade:=1.0-smoothstep(0.15,1.0,t)
	var progress:=1.0-pow(1.0-t,3.0)
	var hand:=center+d*(15+progress*12)
	var radius:float=26.0 if strong else 20.0
	var start:=angle-1.16+progress*0.94
	center+=d*8
	GuSpellArt.sweep(c,center,Vector2.ONE*(radius+progress*9),start,1.63,6.5,Color(col,fade*0.88))
	if low: return
	GuSpellArt.sweep(c,center,Vector2.ONE*(radius+progress*16),start-0.23,2.12,1.6,Color(PEARL,fade*0.72))
	for i in (12 if strong else 7):
		var phase:=i*2.4+progress*3.8
		var wing:=Vector2.from_angle(phase)
		var r:float=(21+i%3*6)*(1.0-progress)+2.0
		var from:=hand+wing*Vector2(r,r*0.72)
		var speed:=(-wing+wing.orthogonal())*(1.6+r*0.09)
		GuSpellArt.shard(c,from,speed,1.05,Color(HONEY if strong and i%3==0 else PEARL,fade*0.8))
	if strong: GuSpellArt.sweep(c,base+Vector2.DOWN*6,Vector2(31,11)*(0.74+progress*0.9),angle+2.0+t,2.5,4.0,Color(MOON,fade*0.55))

static func moon_contact(c:CanvasItem,e:Dictionary,t:float,col:Color,low:bool) -> void:
	var at:Vector2=e.pos+GuVfx.CAST_HEIGHT
	var axis:=Vector2.from_angle(e.angle)
	var weight:=1.35 if e.strong else 1.0
	var fade:=1.0-smoothstep(0.23,1.0,t)
	var burst:=1.0-pow(1.0-t,2.6)
	var cut:Vector2=axis.orthogonal().rotated(0.30)
	GuSpellArt.shard(c,at,cut*(14+24*burst)*weight,2.55*fade,Color(PEARL,fade*0.94))
	if low: return
	if e.surface:
		GuSpellArt.sweep(c,e.pos,Vector2(37,13)*(0.23+burst)*weight,e.angle-1.9+t,4.1,3.1,Color(col,fade*0.68))
	for i in (15 if e.strong else 9):
		var a:float=i*2.39996+e.angle
		var d:=Vector2.from_angle(a)
		var dist:=weight*burst*(16.0+float(i%5)*9.2)
		var q:=at+d*Vector2(1,0.8)*dist+axis*(burst*8.0)
		q.y+=27.0*t*t-16.0*t
		var shard:=d.rotated(0.42*t)*(2.4+i%4)*(1.25-0.76*t)
		var color:=HONEY if e.strong and i%4==1 else (PEARL if i%2==0 else col)
		GuSpellArt.shard(c,q,shard,1.15*weight,Color(color,fade))
		if i%2==0: c.draw_line(q-d*(dist*0.3),q,Color(col,0.4*fade),0.9,true)
	for i in 2:
		var a:float=e.angle+PI*i+burst*0.82-1.36
		GuSpellArt.sweep(c,at,Vector2.ONE*(9.0+24.0*burst)*weight,a,1.9,3.6,Color(col,fade*0.63))

static func contact(c:CanvasItem,at:Vector2,angle:float,t:float,heavy:bool,low:bool) -> void:
	var direction:=Vector2.from_angle(angle)
	var power:=1.52 if heavy else 1.0
	var fade:=pow(1.0-t,1.4)
	var spread:=1.0-(1.0-t)*(1.0-t)
	var axis:=direction.orthogonal().rotated(-0.52)
	GuSpellArt.shard(c,at,axis*(8.0+spread*11.0)*power,2.4*fade,Color(HONEY,fade))
	if low: return
	for i in (11 if heavy else 5):
		var d:=direction.rotated(sin(3.9*i+0.57)*1.8)
		var at_d:=at+d*spread*power*(10.0+i%4*7.2)+Vector2.DOWN*t*t*18
		var warm:=Color("f4a44b") if i%3==0 else Color("ffebc0")
		GuSpellArt.shard(c,at_d,d*(4.8-3.0*t),1.2,Color(warm,fade))
	if heavy:
		GuSpellArt.sweep(c,at,Vector2.ONE*(8+29*spread),angle-1.17-t,2.4,4.5,Color(HONEY,fade*0.82))
