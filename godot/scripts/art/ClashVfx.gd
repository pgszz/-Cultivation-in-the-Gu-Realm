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

func draw(canvas:CanvasItem,origin:Vector2,scale:float,low:bool) -> void:
	for e in bursts:
		var at:Vector2=e.pos+origin
		var t:float=e.age/LIFE
		var fade:=1.0-smoothstep(0.35,1,t)
		var heat:=1.0-smoothstep(0.12,0.55,t)
		var r:=16+104*(1.0-pow(1.0-t,3))
		var axis:Vector2=e.axis
		canvas.draw_set_transform(at,axis.angle(),Vector2.ONE*scale)
		var colors:Array=e.colors.duplicate()
		if Color(colors[0]).is_equal_approx(colors[1]):
			colors[0]=Color(colors[0]).lerp(Color("28efff"),0.65)
			colors[1]=Color(colors[1]).lerp(Color("ffb863"),0.75)
		for side in 2:
			var sign_x:float=-1 if side==0 else 1
			var tint:Color=colors[side]
			var angle:=PI if side==0 else 0.0
			var surge:=1.0 if e.result==0 or e.result*sign_x<0 else 0.58
			if heat>0:
				var length:=heat*142*surge+6
				# 两股收束的弧光。边缘旋流在撞点汇合，再从中线喷出。
				for j in (2 if low else 4):
					var line:=PackedVector2Array()
					var shades:=PackedColorArray()
					for k in 17:
						var u:=k/16.0
						var wave:=sin(t*31+u*4+j*PI/2)*sin(u*PI)
						line.append(Vector2(u*sign_x*length,wave*(10+3*j)*heat))
						shades.append(Color(tint.lightened(0.15*j),heat*(1-u*u)))
					canvas.draw_polyline_colors(line,shades,15 if j==0 else 3,true)
				GuSpellArt.bolt(canvas,Vector2(sign_x*length,0),Vector2.ZERO,t*50,Color(tint,heat))
			for ring in (1 if low else 3):
				var extent:float=(r+ring*7)*(1-ring*0.12)
				GuSpellArt.sweep(canvas,Vector2.ZERO,Vector2(extent*(0.57+0.4*t),extent),angle-1.4+sin(t*6+ring)*0.27,2.8,9-ring*3,Color(tint,fade*(0.95-0.22*ring)))
			for j in (9 if low else 21):
				var d:=Vector2.from_angle(angle+sin(j*17.63)*1.48)
				var travel:float=r*(0.34+0.53*absf(sin(j*27.9))+0.43*(j%2))
				var point:=d*travel+Vector2.RIGHT*float(e.result)*t*58
				GuSpellArt.shard(canvas,point,d*(4+j%5*3)*fade,1.9*fade,Color(tint.lightened(0.36),fade))
		if heat>0:
			for j in range(8,0,-1):
				canvas.draw_circle(Vector2.ZERO,(8+j*5)*heat,Color(1,0.98,0.83,0.14*heat))
			for j in [-1,1]:
				var tip:=Vector2(0,j*(r+52)*heat)
				GuSpellArt.bolt(canvas,Vector2.ZERO,tip,t*80,Color("fff5cc"))
				GuSpellArt.shard(canvas,tip*0.5,tip*0.5,5*heat,Color.WHITE)
			canvas.draw_circle(Vector2.ZERO,10*heat,Color.WHITE)
		canvas.draw_set_transform(Vector2.ZERO)
