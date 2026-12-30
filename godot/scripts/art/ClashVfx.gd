class_name ClashVfx
extends RefCounted

## 画面只保存碰撞瞬间的方向与色彩。碎光和冲击环没有二次判定。
const LIFE:=0.68
var bursts:Array[Dictionary]=[]
var sound_left:=0.0

func clear() -> void:
	bursts.clear()
	sound_left=0

func add(event:Dictionary,game:Node) -> void:
	var entry:=event.duplicate(true)
	entry["age"]=0.0
	bursts.append(entry)
	if bursts.size()>10: bursts.pop_front()
	if sound_left<=0:
		game.combat.sound("clash")
		sound_left=0.12

func advance(delta:float) -> void:
	sound_left=maxf(0,sound_left-delta)
	for j in range(bursts.size()-1,-1,-1):
		bursts[j].age+=delta
		if bursts[j].age>=LIFE: bursts.remove_at(j)

func draw(canvas:CanvasItem,origin:Vector2,scale:float,low:bool,world:World=null) -> void:
	for e in bursts:
		var at:=GroundPose.project(world,e.pos)+origin
		var t:float=e.age/LIFE
		var axis:Vector2=e.axis
		var fade:=1.0-smoothstep(0.30,1.0,t)
		var radius:=scale*(9.0+77.0*(1.0-pow(1.0-t,3.0)))
		# 两道弧光从撞点分离，胜方残波沿真实交汇轴偏移。
		for side in 2:
			var sign_x:float=-1 if side==0 else 1
			var tint:Color=e.colors[side]
			if Color(e.colors[0]).is_equal_approx(e.colors[1]):
				tint=tint.lerp(Color("75efff") if side==0 else Color("ffbb69"),0.78)
			var dir:=axis*sign_x
			var surge:=1.0 if e.result==0 or e.result*sign_x<0 else 0.6
			var center:=at+axis*float(e.result)*t*scale*48
			var edge:=center+dir*radius*0.20
			AttackArt.stamp(canvas,AttackArt.SLASH,edge,Vector2(1.53,2.55)*radius,7+t*37,dir.angle(),Color(tint.lightened(0.32),fade))
			if t<0.46:
				var length:float=scale*(1.0-t/0.46)*182*surge
				AttackArt.stamp(canvas,AttackArt.THRUST,at+dir*length*0.30,Vector2(length,91*scale),9+t*58,(-dir).angle(),Color(tint,1-t/0.46))
			for j in (4 if low else 11):
				var ray:=dir.rotated(sin(j*17.63)*1.46)
				var point:=center+ray*radius*(0.48+0.75*absf(sin(j*27.9)))
				GuSpellArt.shard(canvas,point,ray*(4+j%5*3)*fade,1.6*fade,Color(tint.lightened(0.35),fade))
		AttackArt.stamp(canvas,AttackArt.ENERGY,at,Vector2.ONE*scale*224,1+t*57,axis.angle(),Color(Color.WHITE,fade))
		if t<0.58:
			AttackArt.stamp(canvas,AttackArt.CRITICAL,at,Vector2.ONE*scale*148,2+t*80,-axis.angle(),Color("fff2c3",fade))
