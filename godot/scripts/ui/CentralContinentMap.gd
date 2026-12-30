class_name CentralContinentMap
extends Control

signal picked(key:String)
signal view_changed

const Data := preload("res://scripts/data/CentralContinentData.gd")
const INK := Color("203f3d")
const WATER := Color("3e8793")
const PAPER := Color("d8cb9e")
const RED := Color("9c4432")
const LUOTIAN := Data.LUOTIAN
const GUAN := Data.GUAN
var zoom:=1.0
var center:=Data.EXTENT*0.5
var selected_site:="tianti"
var show_sects:=true
var show_names:=true
var evidence_only:=false
var markers:Dictionary={}
var labels:Dictionary={}
var drag_button:=0
var drag_start:=Vector2.ZERO
var drag_center:=Vector2.ZERO
var dragged:=false

func _ready() -> void:
	clip_contents=true
	mouse_filter=MOUSE_FILTER_STOP
	custom_minimum_size=Vector2(390,230)
	resized.connect(_changed)

func scale_factor() -> Vector2:
	# 全图铺满图框，绘制和命中使用同一个投影，缩放时两轴都能跟随指针。
	return size.max(Vector2.ONE)/Data.EXTENT*zoom

func to_map(point:Vector2) -> Vector2:
	return size*0.5+(point-center)*scale_factor()

func from_map(point:Vector2) -> Vector2:
	return center+(point-size*0.5)/scale_factor()

func _changed() -> void:
	var half:=Data.EXTENT/(2.0*zoom)
	center=center.clamp(half,Data.EXTENT-half)
	queue_redraw()
	view_changed.emit()

func zoom_at(value:float,anchor:Vector2) -> void:
	var point:=from_map(anchor)
	zoom=clampf(value,1.0,5.0)
	center+=point-from_map(anchor)
	_changed()

func fit_map() -> void:
	zoom=1
	center=Data.EXTENT*0.5
	_changed()

func select_site(id:String,focus:bool) -> void:
	var entry:Dictionary=Data.SITES.get(id,{})
	selected_site=id if entry.has("pos") else ""
	if selected_site=="":
		fit_map()
		return
	if focus:
		center=entry.pos
		zoom=maxf(zoom,2.0)
	_changed()

func nearest(p:Vector2) -> String:
	for id in markers:
		if p.distance_to(markers[id])<=11: return id
	for id in labels:
		if labels[id].has_point(p): return id
	return ""

func _gui_input(event:InputEvent) -> void:
	if event is InputEventMouseMotion:
		if drag_button!=0:
			if event.position.distance_to(drag_start)>5: dragged=true
			if dragged:
				center=drag_center-(event.position-drag_start)/scale_factor()
				_changed()
		else:
			var id:=nearest(event.position)
			mouse_default_cursor_shape=CURSOR_POINTING_HAND if id!="" else CURSOR_DRAG
			tooltip_text=Data.SITES[id].name+" · 点选查看依据" if id!="" else ""
		accept_event()
	elif event is InputEventMouseButton:
		if event.pressed:
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				zoom_at(zoom*(1.25 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 0.8),event.position)
			elif event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE]:
				drag_button=event.button_index
				drag_start=event.position
				drag_center=center
				dragged=false
		elif event.button_index==drag_button:
			drag_button=0
			if not dragged and event.button_index==MOUSE_BUTTON_LEFT:
				var id:=nearest(event.position)
				if id!="": picked.emit(id)
		accept_event()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("102526"))
	var projection:=scale_factor()
	var corner:=to_map(Vector2.ZERO)
	draw_set_transform(corner,0,projection)
	_landscape()
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(corner,Data.EXTENT*projection),Color("a38d63"),false,1.5)
	_markers()

# 固定纸面坐标绘制，缩放和移图只改变投影。水纹、林带、山形都是示意。
func _landscape() -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=1937
	draw_rect(Rect2(Vector2.ZERO,Data.EXTENT),PAPER)
	# 淡墨分层晕染，保留中央平原和两岸的空白。
	for i in 110:
		var p:=Vector2(rng.randf_range(70,1130),rng.randf_range(50,730))
		var radius:=rng.randf_range(30,96)
		var wash:=Color("51674005") if i%3 else Color("fff1c70a")
		for j in 5:
			draw_circle(p,radius*(1.0-j*0.15),wash)
	for i in 1200:
		var p:=Vector2(rng.randf_range(1,1193),rng.randf_range(1,779))
		draw_line(p,p+Vector2(4,0),Color("6747251b"),1.0)
	var shore:=PackedVector2Array([Vector2(1200,0),Vector2(1140,0),Vector2(1163,90),Vector2(1130,176),Vector2(1151,236),Vector2(1118,310),Vector2(1143,370),Vector2(1113,447),Vector2(1131,518),Vector2(1106,576),Vector2(1143,628),Vector2(1121,696),Vector2(1159,780),Vector2(1200,780)])
	draw_colored_polygon(shore,Color("73a6a0"))
	draw_polyline(shore,Color("faf0c2"),4,true)
	for j in 36:
		var p:=Vector2(1164+(j*23)%14,20+j*21)
		draw_arc(p,14,0.2*PI,0.8*PI,8,Color("d3e7ba77"),1.5,true)
	# 地渊的纵深用嵌套崖线表现，不给地下各层虚构入口。
	var chasm:=PackedVector2Array([Vector2(91,209),Vector2(57,275),Vector2(81,348),Vector2(62,389),Vector2(104,451),Vector2(86,518)])
	for i in 4:
		draw_polyline(chasm,[Color("988754"),Color("635f45"),Color("384b40"),INK][i],37-10*i,true)
	for ridge in [[Vector2(198,87),Vector2(714,134),17],[Vector2(77,641),Vector2(266,554),9],
			[Vector2(300,417),Vector2(480,315),7],[Vector2(566,400),Vector2(649,397),4],
			[Vector2(607,666),Vector2(767,706),6],[Vector2(794,155),Vector2(1020,116),8],
			[Vector2(795,641),Vector2(1044,667),7],[Vector2(758,463),Vector2(888,450),5],
			[Vector2(380,713),Vector2(498,688),5]]:
		for j in ridge[2]:
			var p:Vector2=ridge[0].lerp(ridge[1],float(j)/ridge[2])
			_peak(p+Vector2(0,rng.randf_range(-17,21)),rng.randf_range(22,49),rng)
	_peak(Data.SITES.tianti.pos,84,rng)
	_peak(Data.SITES.feihe.pos,53,rng)
	for i in 48:
		var p:=Vector2(rng.randf_range(146,1060),rng.randf_range(50,732))
		for j in 8:
			var q:=p+Vector2(rng.randf_range(-34,34),rng.randf_range(-11,11))
			draw_line(q,q+Vector2(0,-8),Color("48604499"),2.0)
			draw_circle(q-Vector2(0,7),rng.randf_range(3,6),Color("45654e8a"))
	_river(LUOTIAN,14)
	_river(GUAN,7)
	_lake(Data.SITES.luotian.pos,Vector2(60,37))
	_lake(Data.SITES.longhu.pos,Vector2(53,39))
	draw_circle(Data.SITES.longhu.pos,16,PAPER)
	_lake(Data.SITES.huxin.pos,Vector2(52,41))
	_peak(Data.SITES.huxin.pos+Vector2(0,12),36,rng)
	_lake(Data.SITES.linghu.pos,Vector2(18,13))
	for id in ["dijun","yuanyang","feishuang"]:
		var p:Vector2=Data.SITES[id].pos
		draw_rect(Rect2(p-Vector2(24,16),Vector2(48,22)),Color("8e6347"))
		for tier in (3 if id=="dijun" else 2):
			var base:=p-Vector2(0,14+tier*12)
			var w:=24.0-tier*4.0
			draw_rect(Rect2(base-Vector2(w-9,10),Vector2(w*2-18,10)),Color("a34e36"))
			for x in [-1,0,1]:
				draw_line(base+Vector2(x*(w-11),0),base+Vector2(x*(w-11),-9),Color("f1ce85"),1.6)
			var roof:=PackedVector2Array([base+Vector2(-w,-13),base+Vector2(-w*0.62,-13),base+Vector2(0,-21),base+Vector2(w*0.62,-13),base+Vector2(w,-13),base+Vector2(w-7,-8),base+Vector2(-w+7,-8)])
			draw_colored_polygon(roof,INK)
	for i in 2:
		var border:=Rect2(6+i*6,6+i*6,1188-i*12,768-i*12)
		draw_rect(border,Color("725f3c99"),false,2-i)
	draw_string(ThemeDB.fallback_font,Vector2(56,102),"北",HORIZONTAL_ALIGNMENT_CENTER,32,23,INK)
	draw_colored_polygon(PackedVector2Array([Vector2(72,26),Vector2(60,72),Vector2(72,62),Vector2(84,72)]),INK)
	for i in 2:
		draw_string(ThemeDB.fallback_font,Vector2(1144,389+i*37),"东海"[i],HORIZONTAL_ALIGNMENT_CENTER,40,27,INK)

func _peak(p:Vector2,h:float,rng:RandomNumberGenerator) -> void:
	var ridge:=PackedVector2Array()
	var rock:=Color("547360").lerp(Color("93a077"),rng.randf())
	# 层叠的两侧坡面与山脚淡墨。脊线的横坐标单调，放大后多边形不会交叉。
	for i in range(-9,10):
		var u:=i/9.0
		var rise:=pow(1.0-absf(u),1.35)*(1.0+0.11*sin(10*u))+rng.randf_range(0.01,0.11)
		ridge.append(p+Vector2(u*h*0.79,-h*rise))
	var base:=ridge.duplicate()
	base.append(p+Vector2(h*0.79,3))
	base.append(p+Vector2(-h*0.79,3))
	draw_colored_polygon(base,rock)
	var shade:=ridge.slice(9)
	shade.append(p+Vector2(h*0.79,3))
	shade.append(p+Vector2(-h*0.15,3))
	draw_colored_polygon(shade,Color("244f4ba6"))
	draw_polyline(ridge,Color("294e46"),1.5,true)
	for i in range(3,16):
		var start:=ridge[i]
		var end:=start.lerp(Vector2(start.x-h*0.12,p.y+3),rng.randf_range(0.36,0.97))
		draw_line(start,end,Color("f3e5ae90") if i<=9 else Color("17363270"),1.1,true)
	for i in 12:
		var side:=h*(0.74+i*0.016)
		draw_line(p+Vector2(-side,4-i),p+Vector2(side,4-i),Color(PAPER,0.95-i*0.08),1.25)
	for i in 8:
		var q:=p+Vector2(rng.randf_range(-h*0.6,h*0.65),rng.randf_range(-6,1))
		draw_circle(q,rng.randf_range(1,2.3),Color("37584599"))

func _river(path:Array,width:float) -> void:
	var points:=PackedVector2Array()
	for i in range(path.size()-1):
		for j in 16:
			points.append(path[i].cubic_interpolate(path[i+1],path[maxi(0,i-1)],path[mini(i+2,path.size()-1)],j/16.0))
	points.append(path.back())
	draw_polyline(points,Color("f4ebc2"),width+5,true)
	draw_polyline(points,WATER,width,true)
	draw_polyline(points,Color("9ed3c7"),width*0.34,true)

func _lake(p:Vector2,radius:Vector2) -> void:
	var ring:=PackedVector2Array()
	for i in 48:
		var t:=TAU*i/48
		ring.append(p+radius*Vector2.from_angle(t)*(1+0.09*sin(5*t)+0.06*cos(7*t)))
	draw_colored_polygon(ring,WATER)
	ring.append(ring[0])
	draw_polyline(ring,Color("f1ebbf"),3,true)
	for i in range(-2,3):
		var a:=p+Vector2(-radius.x*0.5,i*radius.y*0.26)
		draw_line(a,a+Vector2(radius.x,0),Color("c2e6d485"),1.5,true)

func _markers() -> void:
	markers.clear()
	labels.clear()
	for id in Data.SITES:
		var row:Dictionary=Data.SITES[id]
		if not row.has("pos") or (evidence_only and not row.get("relative",false)): continue
		var p:=to_map(row.pos)
		if not Rect2(Vector2.ZERO,size).grow(-6).has_point(p): continue
		markers[id]=p
		var tint:=RED if id==selected_site else INK
		draw_circle(p,7,Color("fff5d2"))
		if row.get("relative",false): draw_circle(p,5,tint)
		else: draw_polyline(PackedVector2Array([p+Vector2.UP*5,p+Vector2.RIGHT*5,p+Vector2.DOWN*5,p+Vector2.LEFT*5,p+Vector2.UP*5]),tint,2,true)
		if id==selected_site: draw_arc(p,10,0,TAU,32,RED,2.5,true)
	# 先安放选中项和主要地名；其余标签避开图标及已排好的题签。
	for priority in 3:
		for id in markers:
			var row:Dictionary=Data.SITES[id]
			var level:=0 if id==selected_site else (1 if row.get("major",false) else 2)
			if level!=priority or (level>0 and not show_names): continue
			var home:=Data.home_name(id) if show_sects else ""
			var title:String=row.name
			if home!="": title+=" · "+home
			if not _label(id,title,level==0) and home!="": _label(id,row.name,level==0)

func _label(id:String,title:String,active:bool) -> bool:
	var font:=ThemeDB.fallback_font
	var fs:=15 if active else 13
	var width:=ceilf(font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x)+12
	var p:Vector2=markers[id]
	for offset in [Vector2(12,-11),Vector2(-width-12,-11),Vector2(-width*0.5,12),Vector2(-width*0.5,-34),Vector2(9,9),Vector2(-width-9,9)]:
		var rect:=Rect2((p+offset).round(),Vector2(width,23))
		if not Rect2(Vector2.ZERO,size).grow(-2).encloses(rect): continue
		var blocked:=false
		for pt in markers.values():
			if rect.grow(7).has_point(pt): blocked=true; break
		for other in labels.values():
			if rect.grow(2).intersects(other): blocked=true; break
		if blocked: continue
		labels[id]=rect
		draw_style_box(UIStyle.box(RED if active else Color("173531eb"),Color("ffecc1") if active else Color("b8be94"),3),rect)
		draw_string(font,rect.position+Vector2(6,17),title,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color("fff6d9"))
		return true
	return false
