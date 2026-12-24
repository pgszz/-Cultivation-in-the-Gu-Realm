extends Control

## 三域地理示意图。点位只用于查阅见闻，与角色位置和移动无关。
signal picked(site: String)

const STOPS := [
	["qingmao","青茅山",Vector2(0.10,0.819)],
	["huanglong","黄龙江",Vector2(0.30,0.854)],
	["baigu","白骨山",Vector2(0.50,0.778)],
	["shang","商家城",Vector2(0.70,0.836)],
	["sancha","三叉山",Vector2(0.90,0.736)],
	["danghun","狐仙福地",Vector2(0.45,0.510)],
	["dufu","腐毒草原",Vector2(0.14,0.316)],
	["yueya","月牙湖",Vector2(0.37,0.276)],
	["langya","琅琊福地",Vector2(0.59,0.316)],
	["yutian","玉田草场",Vector2(0.85,0.286)],
	["wangting","王庭福地",Vector2(0.74,0.094)],
	["zhenyang","真阳楼",Vector2(0.52,0.101)],
	["zhenchuan","真传秘境",Vector2(0.30,0.078)],
]
const GOLD := Color("ffda89")
const JADE := Color("8aedd0")
const DARK := Color("0a2223")
const PAPER := Color("eee8cf")
const FOOT := 26.0
var _selected := ""
var _hover := ""

func _ready() -> void:
	clip_contents=true
	mouse_filter=MOUSE_FILTER_STOP
	resized.connect(queue_redraw)
	mouse_exited.connect(_set_hover.bind(""))

func display(selected: String) -> void:
	_selected=selected
	queue_redraw()

func _point(v: Vector2) -> Vector2:
	return (v*Vector2(size.x,maxf(1.0,size.y-FOOT))).round()

func marker_position(site: String) -> Vector2:
	for stop in STOPS:
		if stop[0]==site: return _point(stop[2])
	return Vector2.INF

func _type_size() -> int:
	return clampi(floori(minf(size.x/31.0,(size.y-FOOT)/22.0)),10,16)

func _plaque(stop: Array) -> Rect2:
	var font_size:=_type_size()
	var w:=ceilf(ThemeDB.fallback_font.get_string_size(stop[1],HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)+10
	return Rect2((_point(stop[2])+Vector2(-w*0.5,11)).round(),Vector2(w,font_size+7))

func site_at(point: Vector2) -> String:
	for stop in STOPS:
		if _point(stop[2]).distance_squared_to(point)<=144 or _plaque(stop).grow(2).has_point(point):
			return stop[0]
	return ""

func _set_hover(id: String) -> void:
	if _hover==id: return
	_hover=id
	mouse_default_cursor_shape=CURSOR_POINTING_HAND if id!="" else CURSOR_ARROW
	queue_redraw()

func _get_tooltip(at_position: Vector2) -> String:
	var id:=site_at(at_position)
	for stop in STOPS:
		if stop[0]!=id: continue
		return "%s · 点击查阅地理见闻"%stop[1]
	return ""

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_set_hover(site_at(event.position))
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		var id:=site_at(event.position)
		if id!="":
			accept_event()
			picked.emit(id)

func _text(center: Vector2, words: String, pixels: int, tint: Color) -> void:
	var font:=ThemeDB.fallback_font
	var width:=font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
	var baseline:=(font.get_ascent(pixels)-font.get_descent(pixels))*0.5
	var origin:=(center+Vector2(-width*0.5,baseline)).round()
	draw_string_outline(font,origin,words,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,3,DARK)
	draw_string(font,origin,words,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,tint)

# 纸面远山按固定相位叠染。近山的岩面和松枝另画，不使用游戏随机数。
func _ridge(level: float, amplitude: float, phase: float, tint: Color) -> void:
	var line:=PackedVector2Array()
	var colors:=PackedColorArray()
	for i in 149:
		var x:=float(i)/148.0
		var rise:=sin(x*10.0+phase)*0.51+sin(x*23.0-phase)*0.28+sin(x*58.0+phase)*0.14
		rise+=0.065*sin(i*2.4+phase)+0.045*sin(i*8.37)
		line.append(Vector2(x*size.x,(level+amplitude*rise)*(size.y-FOOT)))
		colors.append(tint.lerp(Color("d8dcaf"),maxf(0,-rise)*0.17))
	var shape:=line.duplicate()
	for i in range(line.size()-1,-1,-1):
		shape.append(line[i]+Vector2.DOWN*(size.y-FOOT)*0.26)
		colors.append(Color(tint.darkened(0.28),0.1))
	draw_polygon(shape,colors)
	draw_polyline(line,Color("b6cca635"),1,true)

func _mist(origin: Vector2, radius: float) -> void:
	for band in 3:
		var edge:=PackedVector2Array()
		var mid:=origin+Vector2(0.18*band,0.046*band)*radius
		for i in 21:
			var t:=i/10.0-1.0
			var rise:=(1.0-t*t)*(0.057+0.021*cos(t*13+band)+0.027*cos(6*t-band))
			edge.append(mid+Vector2(t*(1.0-0.14*band),-rise)*radius)
		draw_colored_polygon(edge,Color("e2ebcf17"))
		draw_polyline(edge,Color("d3e2c31d"),1,true)

func _summit(base: Vector2, h: float, seed_value: float, face: Color) -> void:
	# 两道明暗山面共用一道略弯的脊线，山脚淡出至下方的雾带。
	var spine:=PackedVector2Array()
	var rim:=PackedVector2Array()
	var shadow:=PackedVector2Array()
	for i in 15:
		var t:=i/14.0
		var x:=h*(sin(4*t+seed_value)*0.09+cos(15*t+seed_value)*0.027)
		var p:=base+Vector2(x,(t-1)*h)
		var spread:=h*(0.05+t*0.74+0.11*sin(t*6.0+seed_value)*t)
		spine.append(p)
		rim.append(p-Vector2(spread*(0.87+0.105*sin(i*1.76+seed_value)),0))
		shadow.append(p+Vector2(spread*(1.02+0.13*sin(i*1.1+seed_value)),0))
	for side in 2:
		var border:=rim if side==0 else shadow
		var poly:=border.duplicate()
		var wash:=PackedColorArray()
		var pigment:=face if side==0 else face.darkened(0.44)
		for i in border.size(): wash.append(Color(pigment,1.0-0.90*pow(i/14.0,3)))
		for i in range(spine.size()-1,-1,-1):
			poly.append(spine[i])
			wash.append(Color(pigment.darkened(0.23),1.0-0.90*pow(i/14.0,3)))
		draw_polygon(poly,wash)
		for i in range(2,11,2):
			var a:=spine[i].lerp(border[i],0.25)
			draw_polyline(PackedVector2Array([a,a.lerp(border[i+2],0.56)+Vector2(0,1),border[i+3]]),Color("0f262852"),1,true)
	draw_polyline(rim.slice(0,10),Color("d4ddb373"),1,true)
	draw_polyline(spine.slice(0,6),Color("d4ddb33e"),1,true)

func _peaks(origin: Vector2, h: float, seed_value: float) -> void:
	_summit(origin+Vector2(-0.62,-0.09)*h,h*0.65,seed_value+1.6,Color("618679"))
	_summit(origin+Vector2(0.44,0.02)*h,h*0.72,seed_value+3.4,Color("507767"))
	_summit(origin,h,seed_value,Color("638b74"))
	_summit(origin+Vector2(-0.39,0.11)*h,h*0.52,seed_value+0.4,Color("477058"))
	for i in 5:
		var foot:=origin+Vector2((i-2)*0.4,0.07*sin(seed_value+i))*h
		var top:=foot-Vector2(0,h*(0.12+0.08*absf(cos(seed_value+i))))
		draw_line(foot,top,Color("0f2c29"),1,true)
		for k in 3:
			var p:=top.lerp(foot,0.25+0.23*k)
			var wing:=Vector2(0.025+0.015*k,0.025)*h
			draw_polyline(PackedVector2Array([p+Vector2(-wing.x,wing.y),p,p+wing]),Color("123531"),1.4,true)
	_mist(origin+Vector2.DOWN*h*0.13,1.1*h)

func _pagoda(base: Vector2, scale: float, tiers: int) -> void:
	var tip:=base-Vector2(0,tiers*6+3)*scale
	draw_line(tip,base,Color("1a322f"),2.0,true)
	for i in tiers:
		var center:=base-Vector2(0,6*i)*scale
		var half:=(10-i*1.35)*scale
		draw_rect(Rect2(center-Vector2(half*0.56,4*scale),Vector2(half*1.12,4*scale)),Color("19332f"))
		for j in [-1,1]:
			draw_line(center+Vector2(j*half*0.27,-3*scale),center+Vector2(j*half*0.27,-scale),Color("f5bb6a"),1.4)
		var left:=center+Vector2(-half,-4.7*scale)
		var right:=center+Vector2(half,-4.7*scale)
		var crest:=center-Vector2(0,7.7*scale)
		draw_colored_polygon(PackedVector2Array([left,crest,right,center-Vector2(0,3*scale)]),Color("092925"))
		draw_polyline(PackedVector2Array([left,crest,right]),Color("d1b585"),1,true)

func _lake(center: Vector2, r: float) -> void:
	var shore:=PackedVector2Array()
	for i in 33:
		var t:=i/16.0-1
		shore.append(center+Vector2(t,0.58*(1-t*t)-0.2*t)*r)
	var water:=shore.duplicate()
	for i in range(31,0,-1):
		var t:=i/16.0-1
		water.append(center+Vector2(t,0.23*(1-t*t)-0.2*t)*r)
	draw_colored_polygon(water,Color("5a9d9a"))
	draw_polyline(shore,Color("a2c8bb"),1.1,true)

func _landscape() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("193638"))
	_ridge(0.014,0.06,3.8,Color("486463"))
	_ridge(0.12,0.064,0.9,Color("526d59"))
	_ridge(0.228,0.063,1.3,Color("586c4d"))
	_ridge(0.322,0.055,5.7,Color("365947"))
	_ridge(0.432,0.047,1.7,Color("2b5b59"))
	_ridge(0.545,0.058,4.9,Color("48746b"))
	_ridge(0.658,0.062,2.4,Color("22473b"))
	_ridge(0.780,0.097,4.3,Color("41674b"))
	_ridge(0.927,0.072,1.4,Color("305541"))
	var scale:=clampf(minf(size.x/440.0,size.y/320.0),0.65,1.6)
	for i in 20:
		var p:=_point(Vector2(fposmod(i*0.621+0.063,1.0),0.038+fposmod(i*0.295,0.91)))
		_mist(p,(18+i%5*8)*scale)
	for hill:Vector3 in [Vector3(0.04,0.31,37),Vector3(0.224,0.245,24),Vector3(0.65,0.245,19),Vector3(0.984,0.375,45),Vector3(0.36,0.565,42),Vector3(0.848,0.565,39),Vector3(0.783,0.58,24),Vector3(0.197,0.789,39),Vector3(0.462,0.756,32),Vector3(0.601,0.79,27),Vector3(0.932,0.722,42),Vector3(0.848,0.975,31),Vector3(0.026,0.998,23)]:
		_peaks(_point(Vector2(hill.x,hill.y)),hill.z*scale,hill.x*39)
	var river:=PackedVector2Array()
	for i in 81:
		var y:=float(i)/80.0
		var x:=0.33+0.042*sin(y*8.0)+0.026*cos(y*18.0)-0.03*y
		river.append(Vector2(x*size.x,(0.612+y*0.39)*(size.y-FOOT)))
	draw_polyline(river,Color("143e40"),6.4*scale,true)
	draw_polyline(river,Color("4d8b8a"),4.6*scale,true)
	draw_polyline(river,Color("a0cabb"),1.1*scale,true)
	_lake(_point(Vector2(0.37,0.19)),22*scale)
	_pagoda(_point(Vector2(0.587,0.089)),scale*0.82,4)
	_pagoda(_point(Vector2(0.69,0.781)),scale,3)
	_pagoda(_point(Vector2(0.731,0.793)),scale*0.78,2)
	_mist(_point(Vector2(0.724,0.81)),40*scale)
	var title_size:=_type_size()+3
	_text(_point(Vector2(0.10,0.102)),"北 原",title_size,Color("e5debd"))
	_text(_point(Vector2(0.10,0.538)),"中 洲",title_size,Color("e5debd"))
	_text(_point(Vector2(0.10,0.687)),"南 疆",title_size,Color("e5debd"))

func _marker(stop: Array) -> void:
	var id:String=stop[0]
	var pos:=_point(stop[2])
	var rect:=_plaque(stop)
	var active:=id==_selected
	var hot:=id==_hover
	var tint:=GOLD if active else (JADE if hot else PAPER)
	draw_circle(pos,7,DARK)
	draw_circle(pos,5,tint)
	if not active: draw_circle(pos,3,DARK)
	if active or hot: draw_arc(pos,9,0,TAU,30,tint,2,true)
	draw_rect(rect,Color("503f24") if active else (Color("214b44") if hot else Color("0d2425e8")))
	if active or hot: draw_rect(rect,tint,false,1.0)
	_text(rect.get_center(),stop[1],_type_size(),tint)

func _legend() -> void:
	var y:=size.y-FOOT*0.5
	var font_size:=mini(_type_size(),13)
	draw_rect(Rect2(0,size.y-FOOT,size.x,FOOT),Color("0b2224"))
	draw_line(Vector2(0,size.y-FOOT),Vector2(size.x,size.y-FOOT),Color("537467"))
	_text(Vector2(size.x*0.5,y),"地理示意图 · 点击地名查阅见闻 · 行走请回主世界",font_size,PAPER)

func _draw() -> void:
	if size.x<1 or size.y<=FOOT: return
	_landscape()
	for stop in STOPS: _marker(stop)
	_legend()
	draw_rect(Rect2(Vector2.ZERO,size),Color("687e66"),false,1.5)
