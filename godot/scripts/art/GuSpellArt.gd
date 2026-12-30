class_name GuSpellArt
extends RefCounted

## Deterministic paint strokes. Positions are read from the live projectile, never integrated here.
static func motif(id: String) -> String:
	match id:
		"ice_lance","rime_wing","glacier_centipede","frost_midge": return "ice"
		"vine_spider","thorn_seed": return "vine"
		"venom_gnat": return "venom"
	return GameData.GU.get(id,{}).get("element","none")

static func shard(c: CanvasItem, at: Vector2, axis: Vector2, width: float, color: Color) -> void:
	if axis.length_squared()<0.04 or width<0.1 or color.a<=0.005: return
	var n:=axis.normalized().orthogonal()*width
	var base:=at-axis*0.38
	# Fading slivers are subpixel at distant map coordinates. These convex shapes
	# have known topology, so avoid triangulating a near-zero area polygon.
	c.draw_primitive(PackedVector2Array([at-axis,base+n,at+axis,base-n]),PackedColorArray([color]),PackedVector2Array())
	c.draw_primitive(PackedVector2Array([base+n,at+axis,base]),PackedColorArray([Color(color.lightened(0.62),color.a)]),PackedVector2Array())

# A tapered brushstroke with a fine illuminated edge. Use an elliptical sweep for floor effects.
static func sweep(c: CanvasItem, center: Vector2, size: Vector2, angle: float, arc: float, width: float, col: Color) -> void:
	if col.a<=0.005: return
	var edge:=PackedVector2Array()
	var band:=PackedVector2Array()
	var shades:=PackedColorArray()
	for side in [1,-1]:
		for index in 15:
			var f:float=(index if side==1 else 14-index)/14.0
			var dir:=Vector2.from_angle(angle+arc*f)
			var taper:=0.08+sin(f*PI)*0.87
			var point:Vector2=center+dir*size*(1.0+width*side*taper*0.5/maxf(size.x,size.y))
			if side==1: edge.append(point)
			band.append(point)
			shades.append(Color(col,col.a*taper*(1.0 if side==1 else 0.23)))
	c.draw_polygon(band,shades)
	c.draw_polyline(edge,Color(col.lightened(0.58),col.a*0.88),0.85,true)

static func bolt(c: CanvasItem, start: Vector2, end: Vector2, phase: float, col: Color) -> void:
	var normal:=(end-start).normalized().orthogonal()
	var line:=PackedVector2Array([start])
	for i in range(1,7):
		line.append(start.lerp(end,i/7.0)+normal*(sin(phase+i*2.56)*3.6))
	line.append(end)
	c.draw_polyline(line,Color(col,col.a*0.32),3.5,true)
	c.draw_polyline(line,Color(col.lightened(0.72),col.a),1.05,true)

# The side-view wrist starts above the chest. Ease the painted trail down to the impact plane.
static func flight_offset(direction: Vector2, distance: float, kind: String) -> Vector2:
	var lift:=11.0*absf(direction.x)
	if kind=="earth": lift=-16.0
	if kind=="fire": lift=24.0
	return GuVfx.CAST_HEIGHT+Vector2.UP*(lift*(1.0-smoothstep(18.0,70.0,distance)))

## Shader ribbon in projectile-local space.
static func flight_path(pr: Dictionary, kind: String, low: bool) -> PackedVector2Array:
	var d:=Vector2(pr.vel).normalized()
	var n:=d.orthogonal()
	var t:=float(pr.life)*16.0
	var history:Array=pr.get("trail",[])
	var count:=mini(history.size(),6 if low else 13)
	var path:=PackedVector2Array()
	for i in count:
		var f:=float(i)/count
		var point:Vector2=history[history.size()-count+i]-pr.pos
		point+=flight_offset(d,pr.travel+point.dot(d),kind)
		if kind in ["water","vine","wind"]: point+=n*sin(t+f*TAU)*3.0*(1.0-f)
		path.append(point)
	return path

static func projectile(c:CanvasItem, pr:Dictionary, low:bool) -> void:
	var kind:=motif(pr.gu_id)
	var d:=Vector2(pr.vel).normalized()
	var at:Vector2=pr.pos+flight_offset(d,pr.travel,kind)
	var angle:=d.angle()
	var frame:=fposmod(pr.travel*0.36,64.0)
	var tint:Color=pr.color
	var modulate:=Color.WHITE.darkened(0.24) if pr.get("weakened",false) else Color.WHITE
	# 原图中向右飞行的弹头偏右，按图格里的弹头位置校准到实际判定点。
	match kind:
		"fire":
			AttackArt.stamp(c,AttackArt.FIRE,at-d*11,Vector2(64,48),frame,angle,modulate)
		"ice":
			AttackArt.stamp(c,AttackArt.ICE,at-d*15,Vector2(68,70),frame,angle,modulate)
			shard(c,at,d*9,2.5,Color(tint.lightened(0.5),0.85))
		"metal":
			AttackArt.stamp(c,AttackArt.ARROW,at-d*14,Vector2(70,55),frame,angle,modulate)
		"water":
			AttackArt.stamp(c,AttackArt.WATER,at,Vector2(42,36),frame,angle,modulate)
			c.draw_circle(at,4.5,tint.lightened(0.42))
		"thunder":
			AttackArt.stamp(c,AttackArt.SHOCK,at,Vector2.ONE*32,3+fmod(frame,11),angle,modulate)
			GuVfx._star(c,at,5.5,tint.lightened(0.75),frame*0.12)
		"vine":
			AttackArt.stamp(c,AttackArt.LEAVES,at,Vector2.ONE*43,frame,angle+PI/2,modulate)
			for i in 3:
				var v:=Vector2.from_angle(i*TAU/3+pr.travel*0.025)
				shard(c,at+v*4,v.orthogonal()*5,2.6,tint)
		"wind":
			AttackArt.stamp(c,AttackArt.WIND,at-d*8,Vector2(49,48),frame,angle,modulate)
			sweep(c,at-d*8,Vector2.ONE*11,angle-1.2,2.4,3,tint)
		"venom":
			AttackArt.stamp(c,AttackArt.ACID,at-d*11,Vector2(54,50),frame,angle,modulate)
		"earth":
			AttackArt.stamp(c,AttackArt.ROCK,at-d*5,Vector2.ONE*39,7+fmod(frame,10),angle,modulate)
			# 岩芯随行程滚动，碎屑向后散落。
			c.draw_set_transform(at,angle+pr.travel*0.06)
			c.draw_colored_polygon(PackedVector2Array([Vector2(-7,1),Vector2(-4,-6),Vector2(3,-7),
				Vector2(8,-2),Vector2(6,5),Vector2(-2,7)]),tint.darkened(0.43))
			c.draw_colored_polygon(PackedVector2Array([Vector2(-7,1),Vector2(-4,-6),Vector2(3,-7),
				Vector2(4,-1),Vector2(-1,3)]),tint)
			c.draw_line(Vector2(-4,-5),Vector2(2,-6),tint.lightened(0.58),1.4,true)
			c.draw_set_transform(Vector2.ZERO)
		_:
			shard(c,at,d*12,3.5,tint)
	if not low and kind in ["water","fire","metal","venom"]:
		c.draw_circle(at,1.9,tint.lightened(0.9))

static func impact(c:CanvasItem, event:Dictionary, t:float, low:bool) -> void:
	var kind:=motif(event.id)
	var at:Vector2=event.pos+flight_offset(Vector2.from_angle(event.angle),event.travel,kind)
	if event.get("surface",false):
		# 保持地面接触点与空中爆开的位置分离。
		AttackArt.stamp(c,AttackArt.RING,event.pos,Vector2(67,24),3+45*t,0,Color(event.color,0.86))
	impact_at(c,kind,at,event.angle,event.color,t,low)

static func impact_at(c:CanvasItem, kind:String, at:Vector2, angle:float, col:Color, t:float, low:bool) -> void:
	var fade:=1.0-smoothstep(0.58,1.0,t)
	var tint:=Color(Color.WHITE,fade)
	match kind:
		"fire":
			AttackArt.stamp(c,AttackArt.FLAME,at+Vector2.UP*15,Vector2(81,79),4+54*t,0,tint)
		"water":
			AttackArt.stamp(c,AttackArt.SPLASH,at+Vector2.UP*6,Vector2(76,60),3+31*t,0,tint)
			for i in (4 if low else 9):
				var v:=Vector2.from_angle(-2.9+i*(2.65/(3 if low else 8)))*(26+11*(i%3))
				var drop:=at+v*t*1.7+Vector2.DOWN*(55*t*t)
				var tangent:=(v*1.7+Vector2.DOWN*(110*t)).normalized()
				shard(c,drop,tangent*3.3,1.5,Color(col.lightened(0.48),fade))
		"ice":
			AttackArt.stamp(c,AttackArt.SHATTER,at,Vector2.ONE*78,6+36*t,angle,tint)
			if not low: AttackArt.stamp(c,AttackArt.FROST,at-Vector2.from_angle(angle)*15,Vector2.ONE*68,4+45*t,angle,tint)
		"thunder":
			AttackArt.stamp(c,AttackArt.SHOCK,at,Vector2.ONE*87,2+40*t,angle,tint)
		"earth":
			AttackArt.stamp(c,AttackArt.ROCK,at,Vector2.ONE*77,3+49*t,0,tint)
		"vine":
			AttackArt.stamp(c,AttackArt.LEAVES,at,Vector2.ONE*(54+32*t),t*60,0,tint)
		"venom":
			AttackArt.stamp(c,AttackArt.VENOM,at,Vector2.ONE*74,2+49*t,angle,tint)
		"wind":
			var edge:=Color(col.lightened(0.55),fade)
			AttackArt.stamp(c,AttackArt.SWEEP,at,Vector2.ONE*93,3+38*t,angle+t*PI,edge)
			AttackArt.stamp(c,AttackArt.SLASH,at,Vector2.ONE*76,4+38*t,angle+t*PI+PI,edge)
			sweep(c,at,Vector2.ONE*(10+25*t),angle+TAU*t,3.6,4.0,edge)
		_:
			AttackArt.stamp(c,AttackArt.CUT,at,Vector2.ONE*75,4+42*t,angle,Color("ffe195",fade))
	if not low and t<0.45 and kind in ["water","ice","thunder"]:
		AttackArt.stamp(c,AttackArt.ENERGY,at,Vector2.ONE*49,t*78,angle,Color(col.lightened(0.4),0.65*(1.0-t/0.45)))
