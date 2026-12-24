class_name IceBloom
extends RefCounted

## 纯绘制。所有运动只取决于事件时钟，暂停、读档和切换画质不重掷冰面形状。
const RADIUS := 540.0
const SNOW := Color("e9feff")
const GLASS := Color("9aeaff")
const BLUE := Color("489fd4")
const DEEP := Color("164d7b")
static var _fog: GradientTexture2D

static func draw_layer(canvas: Node2D, center: Vector2, age: float, low: bool, foreground: bool) -> void:
	if age < -10.0 or (foreground and age>=8.0): return
	var view:=canvas.get_global_transform_with_canvas().affine_inverse()*canvas.get_viewport_rect()
	if not view.grow(RADIUS+165.0).has_point(center): return
	view.position-=center
	canvas.draw_set_transform(center)
	if age<0.0:
		_charge(canvas,age,low,foreground)
	else:
		var t:=minf(age,8.0)
		# 冰裂先走，紧随其后的雾墙在 1.6 秒内散至边界。
		var front:=RADIUS*(1.0-pow(1.0-clampf(t/1.6,0.0,1.0),2.4))
		if foreground:
			_blast(canvas,front,t,low)
			_air(canvas,view,t,low)
		else:
			_ice_sheet(canvas,minf(RADIUS,front+65.0),t,low)
			_outcrops(canvas,view,front,t,low)
	canvas.draw_set_transform(Vector2.ZERO)

# 固定序列不触碰战斗和掉落使用的随机数。
static func _noise(i: int) -> float:
	return fposmod(sin(i*47.721+2.84)*4967.13,1.0)

static func _haze(c: Node2D, pos: Vector2, radii: Vector2, tint: Color) -> void:
	if tint.a<0.005: return
	if _fog==null:
		_fog=GradientTexture2D.new()
		_fog.width=128
		_fog.height=128
		_fog.fill=GradientTexture2D.FILL_RADIAL
		_fog.fill_from=Vector2(0.5,0.5)
		_fog.fill_to=Vector2(1.0,0.5)
		var ramp:=Gradient.new()
		ramp.offsets=PackedFloat32Array([0.0,0.32,0.71,1.0])
		ramp.colors=PackedColorArray([Color.WHITE,Color(Color.WHITE,0.81),Color(Color.WHITE,0.19),Color(Color.WHITE,0.0)])
		_fog.gradient=ramp
	c.draw_texture_rect(_fog,Rect2(pos-radii,radii*2.0),false,tint)

static func _charge(c: Node2D, age: float, low: bool, foreground: bool) -> void:
	var k:=clampf(1.0+age/10.0,0.0,1.0)
	var power:=smoothstep(0.0,0.22,k)
	var heat:=k*k*k
	var heart:=Vector2(0,-22)
	if not foreground:
		_haze(c,Vector2.ZERO,Vector2(220,160)*(0.55+k),Color(BLUE,power*0.50))
		# 预警外沿保持固定，朝中心收拢的霜线与真正的向外冲击分开。
		for i in 24:
			var a:=TAU*i/24.0
			var d:=Vector2.from_angle(a)
			c.draw_arc(Vector2.ZERO,RADIUS,a-0.115,a+0.115,9,Color(GLASS,power*(0.33+0.39*k)),2.6,true)
			c.draw_line(d*RADIUS,d*(RADIUS-12.0-18.0*heat),Color(SNOW,power*0.8),2.0,true)
		for i in 6:
			var d:=Vector2.from_angle(i*TAU/6.0+0.18)
			var tip:=d*(56.0+108.0*heat)
			c.draw_line(Vector2.ZERO,tip,Color(GLASS,power*0.75),2.3,true)
			for side in [-1,1]:
				c.draw_line(tip*0.58,tip*0.77+tip.orthogonal()*0.22*side,Color(SNOW,power*0.72),1.4,true)
		return
	for i in (32 if low else 78):
		var f:=fposmod(_noise(i)+k*2.2+heat*1.8,1.0)
		var d:=Vector2.from_angle(i*2.4+k*1.3+1.35*f)
		var p:=heart+d*(15.0+(1.0-f)*(110.0+380.0*_noise(i+85)))
		var alpha:=sin(f*PI)*power
		c.draw_line(p,p+(d-d.orthogonal()*0.62)*(4.0+22.0*heat),Color(GLASS,alpha*0.69),1.4,true)
		c.draw_circle(p,1.0+1.5*_noise(17*i),Color(SNOW,alpha))
	_haze(c,heart,Vector2(66,128)*(0.65+heat),Color(GLASS,power*(0.28+0.45*heat)))

# 随波锋生长的冰盖，主裂纹有暗的断面、受光边与分岔。
static func _ice_sheet(c: Node2D, r: float, age: float, low: bool) -> void:
	var fresh:=1.0-smoothstep(1.7,7.8,age)
	var edge:=PackedVector2Array()
	for i in 96:
		var d:=Vector2.from_angle(TAU*i/96.0)
		edge.append(d*r*(0.942+0.058*_noise(i)))
	c.draw_colored_polygon(edge,Color(Color("68b8dc"),0.36+0.17*fresh))
	_haze(c,Vector2.ZERO,Vector2.ONE*(r*1.17),Color(GLASS,0.52+0.12*fresh))
	edge.append(edge[0])
	c.draw_polyline(edge,Color(SNOW,0.31+0.51*fresh),1.7,true)
	for i in (12 if low else 23):
		var d:=Vector2.from_angle(2.39996*i+_noise(4*i)*0.17)
		var n:=d.orthogonal()
		var length:=minf(r*0.95,RADIUS*(0.57+0.4*_noise(i+27)))
		var crack:=PackedVector2Array([d*9.0])
		for j in range(1,11):
			var seed:=i*37+j
			var outer:=j*51.0
			var p:=d*outer+n*(_noise(seed)-0.5)*minf(63.0,outer*0.62)
			if outer>length:
				crack.append(crack[-1].lerp(p,clampf((length-outer+51.0)/51.0,0.0,1.0)))
				break
			crack.append(p)
			if j%3==1 and not low:
				var extension:=(d*0.65+n*(1.0 if seed%2==0 else -1.0))*minf(64.0,(length-outer)*0.66)
				if extension.length_squared()>4.0:
					c.draw_polyline(PackedVector2Array([p,p+extension*0.55,p+extension+d*13]),Color(SNOW,0.34+0.28*fresh),1.1,true)
		c.draw_polyline(crack,Color(DEEP,0.44+0.22*fresh),3.6,true)
		for j in crack.size(): crack[j]+=n*1.6
		c.draw_polyline(crack,Color(SNOW,0.61+0.26*fresh),1.25,true)
		if not low:
			var mid:=crack[crack.size()/2]
			c.draw_polygon(PackedVector2Array([crack[0],mid,crack[-1],mid+n*length*0.09]),
				PackedColorArray([Color(GLASS,0.03),Color(SNOW,0.23),Color(GLASS,0.12),Color(BLUE,0.0)]))

# 结晶的亮棱朝光源，背面压成深蓝，根部用雾气接到地面。
static func _prism(c: Node2D, foot: Vector2, axis: Vector2, width: float, alpha: float) -> void:
	if width<0.45 or axis.length_squared()<4.0 or alpha<0.01: return
	var n:=axis.normalized().orthogonal()*width
	var tip:=foot+axis
	var left:=foot+axis*0.62+n
	var right:=foot+axis*0.72-n*0.8
	var ridge:=foot+axis*0.46+n*0.13
	c.draw_polygon(PackedVector2Array([foot,left,tip,ridge]),PackedColorArray([
		Color(DEEP,alpha*0.85),Color(BLUE,alpha),Color(GLASS,alpha),Color(Color("2764a5"),alpha)]))
	c.draw_polygon(PackedVector2Array([foot,ridge,tip,right]),PackedColorArray([
		Color(BLUE,alpha),Color(GLASS,alpha),Color(SNOW,alpha),Color(GLASS,alpha*0.83)]))
	c.draw_colored_polygon(PackedVector2Array([left,tip,right,ridge]),Color(SNOW,alpha*0.34))
	c.draw_polyline(PackedVector2Array([left,tip,right]),Color(SNOW,alpha),clampf(width*0.1,0.9,2.5),true)
	c.draw_line(tip,ridge,Color(SNOW,alpha*0.94),1.15,true)

static func _outcrops(c: Node2D, view: Rect2, front: float, age: float, low: bool) -> void:
	var clip:=view.grow(110)
	var still:=smoothstep(2.0,7.8,age)
	for i in (19 if low else 43):
		var d:=Vector2.from_angle(i*2.39996)
		var distance:=75.0+405.0*_noise(7*i+53)
		var p:=d*distance
		if not clip.has_point(p): continue
		var rise:=smoothstep(distance-45.0,distance+45.0,front)
		if rise<=0.02: continue
		var h:=rise*(28.0+_noise(i+23)*55.0)*(1.0-0.22*still)
		_haze(c,p,Vector2(40,14),Color(DEEP,0.6*rise))
		if not low: _prism(c,p+Vector2(6,2),Vector2(-d.x*0.57-0.25,-0.48)*h,h*0.12,0.78)
		_prism(c,p,(Vector2.UP+d*0.59)*h,h*0.15,0.93)
	# 中心保留一簇高低不齐的冰柱，平静后也能辨认爆心。
	var grow:=smoothstep(0.0,0.54,age)
	for i in 11:
		var d:=Vector2.from_angle(i*2.39996)
		var scale:=grow*(1.0-still*0.32)
		var axis:=(Vector2.UP*(70.0+106.0*_noise(31+i))+d*102.0)*scale
		_prism(c,d*Vector2(25,12),axis,(14.0+19.0*_noise(i))*scale,0.98)
	_prism(c,Vector2.ZERO,Vector2(-16,-246)*grow*(1.0-still*0.25),32.0*grow,0.97)
	_haze(c,Vector2.ZERO,Vector2(150,50),Color(SNOW,0.65*grow))

static func _blast(c: Node2D, front: float, age: float, low: bool) -> void:
	if age>2.25: return
	var force:=1.0-smoothstep(0.74,2.25,age)
	var flash:=1.0-smoothstep(0.0,1.18,age)
	_haze(c,Vector2(0,-36),Vector2(278,320),Color(SNOW,0.86*flash))
	_haze(c,Vector2(0,-108),Vector2(72,340),Color(GLASS,0.8*flash))
	if front<4.0: return
	var wave:=PackedVector2Array()
	for i in 97:
		var d:=Vector2.from_angle(i*TAU/96.0)
		wave.append(d*front*(0.93+0.07*_noise(i%96+410)))
	if not low: c.draw_polyline(wave,Color(BLUE,force*0.26),minf(45.0,front*0.25),true)
	c.draw_polyline(wave,Color(GLASS,force*0.62),minf(14.0,front*0.2),true)
	c.draw_polyline(wave,Color(SNOW,force*0.96),2.45,true)
	for i in (18 if low else 41):
		var d:=Vector2.from_angle(i*2.39996+_noise(i)*0.12)
		var tip:=d*front*(0.67+_noise(i+67)*0.33)
		var n:=d.orthogonal()*(3.0+_noise(i+5)*16.0)
		c.draw_polygon(PackedVector2Array([tip*0.09,tip*0.70+n,tip,tip*0.64-n*0.71]),
			PackedColorArray([Color(BLUE,0),Color(GLASS,0.12*force),Color(SNOW,0.87*force),Color(BLUE,0.35*force)]))
		_haze(c,tip,Vector2(88,58),Color(SNOW,force*0.48))

static func _air(c: Node2D, view: Rect2, t: float, low: bool) -> void:
	var clip:=view.grow(72)
	var fade:=1.0-smoothstep(2.3,8.0,t)
	for i in (10 if low else 26):
		var d:=Vector2.from_angle(i*2.39996)
		var p:=d*(0.22+0.69*_noise(i+8))*RADIUS*smoothstep(0.0,1.9,t)
		p+=Vector2(14*sin(t+i),-8.0*t)
		_haze(c,p,Vector2(140,47+15*sin(i+t)),Color(GLASS,fade*0.25))
	for i in (46 if low else 136):
		var d:=Vector2.from_angle(i*2.39996)
		var size:=_noise(i*5+48)
		var flight:=(t-0.31*_noise(i+12))/(1.3+1.75*_noise(i+23))
		if flight>0.0 and flight<1.0:
			# 水平速度随阻力衰减，高度按抛物线落回冰面。
			var p:=d*(160.0+365.0*_noise(i+95))*flight*(2.0-flight)
			p.y-=4.0*flight*(1.0-flight)*(72.0+190.0*size)
			if clip.has_point(p):
				var spin:=Vector2.from_angle(i*2.4+t*(2.0+size*7.0))
				var alpha:=1.0-smoothstep(0.68,1.0,flight)
				if i%3==0:
					_prism(c,p,spin*(14.0+32.0*size),3.0+4.0*size,alpha)
				else:
					c.draw_line(p,p+spin*(3.0+11.0*size),Color(SNOW,alpha),1.9,true)
		if t<0.7: continue
		var fall:=fposmod(_noise(i+55)+t*0.23,1.0)
		var snow:=d*(55.0+430.0*size)+Vector2(22.0*sin(i+t*1.8),fall*205.0-155.0)
		if clip.has_point(snow):
			var light:=fade*sin(fall*PI)*smoothstep(0.7,1.7,t)
			c.draw_circle(snow,1.0+1.5*size,Color(SNOW,light))
			if not low and i%6==0:
				c.draw_line(snow+Vector2.UP*6,snow+Vector2.DOWN*6,Color(SNOW,light*0.78),1.0,true)
				c.draw_line(snow+Vector2.LEFT*4,snow+Vector2.RIGHT*4,Color(SNOW,light*0.78),1.0,true)
