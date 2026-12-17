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
	c.draw_colored_polygon(PackedVector2Array([at-axis,base+n,at+axis,base-n]),color)
	c.draw_colored_polygon(PackedVector2Array([base+n,at+axis,base]),Color(color.lightened(0.62),color.a))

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

static func projectile(c: CanvasItem, pr: Dictionary, low: bool) -> void:
	var id:String=pr.gu_id
	var kind:=motif(id)
	# Local polygon coordinates retain subpixel width even in remote interiors.
	c.draw_set_transform(pr.pos)
	var col:Color=pr.color
	var d:=Vector2(pr.vel).normalized()
	var n:=d.orthogonal()
	var at:=flight_offset(d,pr.travel,kind)
	var t:=float(pr.life)*16.0
	var history:Array=pr.get("trail",[])
	var count:=mini(history.size(),6 if low else 13)
	var path:=PackedVector2Array()
	var colors:=PackedColorArray()
	for i in count:
		var f:=float(i)/count
		var point:Vector2=history[history.size()-count+i]-pr.pos
		point+=flight_offset(d,pr.travel+point.dot(d),kind)
		if kind in ["water","vine","wind"]: point+=n*sin(t+f*TAU)*3.0*(1.0-f)
		path.append(point)
		colors.append(Color(col,f*f*0.74))
		if not low and i%3==0 and kind in ["fire","water","venom"]:
			c.draw_circle(point+n*sin(i+t)*5.0,0.7+f,Color(col,f*0.8))
	if count>1:
		if not low: c.draw_polyline_colors(path,colors,3.8,true)
		c.draw_polyline_colors(path,colors,1.4,true)
	c.draw_circle(at,9,Color(col,0.12))
	match kind:
		"fire":
			for i in [-1,1,0]:
				var tail:Vector2=d*(8+3*sin(t+i))+n*i*3
				shard(c,at-tail*0.7,tail,3.5,Color(col,0.9))
			c.draw_circle(at,4,Color("ffdf89"))
		"water":
			c.draw_circle(at,5.5,col)
			sweep(c,at-d*2,Vector2(8,8),d.angle()-1.7,3.1,3.0,col)
			for i in [-1,1]: c.draw_circle(at-d*8+n*i*4,1.8,Color(col,0.8))
		"ice":
			for i in [-1,1]: shard(c,at-d*6+n*i*3,d*6-n*i*2,1.5,col)
			shard(c,at,d*12,3.0,col.lightened(0.25))
		"thunder":
			bolt(c,at-d*26,at,t,col)
			if not low: bolt(c,at-d*10+n*8,at+d*6,t+1.3,col)
			GuVfx._star(c,at,7,col,t)
		"wind":
			for i in 2: sweep(c,at-d*(5+i*7),Vector2.ONE*(11+i*3),d.angle()-1.18,2.36,4-i,col)
		"vine":
			for i in 3:
				var v:=Vector2.from_angle(i*TAU/3+t*0.45)
				shard(c,at+v*4,v.orthogonal()*5,2.6,col)
		"venom":
			for i in 4: c.draw_circle(at-d*i*2+n*sin(t+i)*4,3.5-i*0.6,Color(col,0.83))
		"earth":
			GuVfx._plate(c,at,Vector2(8,7),col,1)
			for i in 3: shard(c,at-d*(8+i*2)+n*sin(i*3+t)*6,Vector2.from_angle(t+i)*3,2,col)
		_:
			shard(c,at,d*12,3.5,col)
			for i in [-1,1]: shard(c,at-d*5+n*i*4,d*4-n*i*2,1.4,col)
	c.draw_circle(at,1.9,col.lightened(0.85))
	c.draw_set_transform(Vector2.ZERO)

static func impact(c: CanvasItem, event: Dictionary, t: float, low: bool) -> void:
	c.draw_set_transform(event.pos)
	var kind:=motif(event.id)
	var pos:=flight_offset(Vector2.from_angle(event.angle),event.travel,kind)
	var col:Color=event.color
	var fade:=1.0-t
	var spread:=1.0-fade*fade
	var r:=4.0+20.0*spread
	var count:=5 if low else 9
	if event.get("surface",false):
		# Keep the airborne burst at the projectile height and mark the actual terrain contact below.
		var floor_size:=Vector2(r,r*0.34)
		sweep(c,Vector2.ZERO,floor_size,event.angle+t*1.8,4.6,3.2,Color(col,fade*0.85))
		if not low:
			sweep(c,Vector2.ZERO,floor_size*0.77,event.angle+PI-t*1.5,3.8,2.0,Color(col,fade*0.55))
	if t<0.38: GuVfx._star(c,pos,11.0*(1.0-t/0.38),Color(col.lightened(0.75),fade),event.angle)
	for i in count:
		var a:float=event.angle+TAU*i/count
		var d:=Vector2.from_angle(a)
		var v:=d*r*(0.65+0.35*sin(7.4*i+0.8))
		var color:=Color(col,fade)
		match kind:
			"thunder":
				if i%2==0: bolt(c,pos+d*r*0.26,pos+d*r*1.3,t*11+i,color)
			"fire":
				var flame:=pos+v-Vector2(0,18*t)
				shard(c,flame,Vector2(sin(a+t*4)*3,-2-6*fade),2.7*fade+0.2,color)
				c.draw_circle(flame,1.4,Color("ffdd87",fade))
			"vine","wind":
				if i%3==0: sweep(c,pos,Vector2.ONE*r,a+t*3.0,1.78,3.5,color)
				if kind=="vine": shard(c,pos+v,Vector2.from_angle(a+t*3)*4.5,2,color)
			"water","venom":
				c.draw_circle(pos+v+Vector2.DOWN*t*t*13,1.3+fade*(i%3),color)
				if i==0: sweep(c,pos,Vector2(r,r*0.55),t,4.8,3,color)
			"earth":
				GuVfx._plate(c,pos+v+Vector2.DOWN*18*t*t,Vector2(3,2)*fade,color,1)
			_:
				shard(c,pos+v,d*(1.5+5*fade),1.7 if kind=="ice" else 0.85,color)
	c.draw_set_transform(Vector2.ZERO)
