class_name EasternSeaMap
extends Control

## 独立海图。只收发东海条目 ID，不读取角色或地表。
signal picked(id:String)
signal zoom_changed(value:float)
const Data := preload("res://scripts/data/EasternSeaData.gd")
const SEA := Color("103341")
const TIDE := Color("92e4df")
const SAND := Color("f1d3a1")
const MARGIN := Vector2(28,20)
var selected:="xia"
var zoom:=1.0
var center:=Vector2(0.5,0.5)
var show_sketch:=true
var labels:={}
var markers:={}
var _drag_button:=0
var _press:=Vector2.ZERO
var _start:=Vector2.ZERO
var _dragging:=false
var _hover:=""
var _label:=UIStyle.box(Color("09212fe0"),Color("578387a0"),4)
var _chosen:=UIStyle.box(Color("f1d296"),Color("ffe5a7"),4)

func _ready() -> void:
	clip_contents=true
	custom_minimum_size=Vector2(400,210)
	resized.connect(_clamp_view)
	mouse_exited.connect(func(): _highlight(""))
	visibility_changed.connect(func(): _drag_button=0)

func _span() -> Vector2:
	return (size-2*MARGIN).max(Vector2.ONE)*zoom

func project(point:Vector2) -> Vector2:
	return size*0.5+(point-center)*_span()

func unproject(point:Vector2) -> Vector2:
	return center+(point-size*0.5)/_span()

func _clamp_view() -> void:
	var half:=Vector2.ONE*(0.5/zoom)
	center=center.clamp(half,Vector2.ONE-half)
	queue_redraw()

func zoom_at(value:float,anchor:Vector2) -> void:
	var before:=unproject(anchor)
	zoom=clampf(value,1.0,4.0)
	center+=before-unproject(anchor)
	_clamp_view()
	zoom_changed.emit(zoom)

func reset_view() -> void:
	zoom_at(1.0,size*0.5)

func focus(id:String) -> void:
	selected=id
	var entry:Dictionary=Data.ENTRIES[id]
	if entry.has("pos") and zoom>1.0: center=entry.pos
	_clamp_view()

func _hit(p:Vector2) -> String:
	for id in labels:
		if labels[id].has_point(p): return id
	for id in markers:
		if p.distance_to(markers[id])<=12: return id
	return ""

func _highlight(id:String) -> void:
	if _hover==id: return
	_hover=id
	mouse_default_cursor_shape=CURSOR_POINTING_HAND if id!="" else CURSOR_ARROW
	queue_redraw()

func _gui_input(event:InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			zoom_at(zoom*(1.25 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 0.8),event.position)
			accept_event()
		elif event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE]:
			if event.pressed:
				_drag_button=event.button_index
				_press=event.position
				_start=center
				_dragging=false
			elif _drag_button==event.button_index:
				_drag_button=0
				var id:=_hit(event.position)
				if not _dragging and event.button_index==MOUSE_BUTTON_LEFT and id!="" and id==_hit(_press):
					picked.emit(id)
			accept_event()
	elif event is InputEventMouseMotion:
		if _drag_button!=0:
			var delta:Vector2=event.position-_press
			if delta.length()>4: _dragging=true
			if _dragging:
				center=_start-delta/_span()
				_clamp_view()
		else: _highlight(_hit(event.position))

func _point(id:String) -> Vector2:
	return project(Data.ENTRIES[id].pos)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),SEA)
	_seascape()
	markers.clear()
	labels.clear()
	for id in Data.ENTRIES:
		var entry:Dictionary=Data.ENTRIES[id]
		if not entry.has("pos") or (not show_sketch and Data.placement(id)==Data.SKETCH): continue
		var p:=_point(id)
		if Rect2(Vector2.ZERO,size).grow(-7).has_point(p): markers[id]=p
	for pair in Data.RELATIONS:
		var line_color:=Color("a5eddd") if selected in pair else Color("80c5bfaa")
		draw_line(_point(pair[0]),_point(pair[1]),line_color,1.7,true)
	if show_sketch:
		draw_dashed_line(_point("poem"),_point("village"),Color("f0d09db0"),1.3,5.0,true)
	for id in markers:
		var p:Vector2=markers[id]
		var tint:=SAND if Data.placement(id)==Data.SKETCH else TIDE
		var active:bool=id==selected
		if active or id==_hover:
			tint=UIStyle.GOLD
			draw_circle(p,13,Color("ffdf793a"))
			draw_arc(p,10,0,TAU,36,tint,1.6,true)
		draw_circle(p,6,Color("08252d"))
		if Data.placement(id)==Data.SKETCH:
			draw_polyline(PackedVector2Array([p+Vector2.UP*5,p+Vector2.RIGHT*5,p+Vector2.DOWN*5,p+Vector2.LEFT*5,p+Vector2.UP*5]),tint,2,true)
		else: draw_circle(p,4,tint,true,-1,true)
	for id in markers:
		if id==selected: _name(id)
	for id in markers:
		if id!=selected: _name(id)
	draw_rect(Rect2(Vector2.ZERO,size),Color("679895"),false,1.5)

func _name(id:String) -> void:
	var font:=ThemeDB.fallback_font
	var title:String=Data.ENTRIES[id].name
	var fs:=16 if size.x>670 else 14
	var width:=ceilf(font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x)+14.0
	var p:Vector2=markers[id]
	var h:=fs+8.0
	var offsets:=[Vector2(-width/2,12),Vector2(-width/2,-12-h),Vector2(12,-h/2),Vector2(-12-width,-h/2)]
	if id=="poem": offsets.push_front(Vector2(-12-width,-h/2))
	for offset:Vector2 in offsets:
		var box:=Rect2((p+offset).round(),Vector2(width,h))
		box.position.x=clampf(box.position.x,3,size.x-width-3)
		if box.position.y<3 or box.end.y>size.y-3: continue
		if labels.values().any(func(other:Rect2): return other.grow(2).intersects(box)): continue
		if markers.values().any(func(q:Vector2): return box.grow(8).has_point(q)): continue
		labels[id]=box
		var active:=id==selected
		draw_style_box(_chosen if active else _label,box)
		var color:=Color("112b2c") if active else (SAND if id==_hover else UIStyle.INK)
		draw_string(font,box.position+Vector2(0,fs+2),title,HORIZONTAL_ALIGNMENT_CENTER,width,fs,color)
		return

# 海岸、浅滩与山脊共用一条不规则等高线，所有图案都随海图平移缩放。
func _island(at:Vector2,radii:Vector2,seed_value:float,warm:bool=false) -> void:
	var p:=project(at)
	var r:=radii*_span()
	if not Rect2(Vector2.ZERO,size).grow(r.length()*1.55).has_point(p): return
	var outline:=PackedVector2Array()
	for i in 52:
		var a:=TAU*i/52.0
		var length:=0.96+0.15*sin(a*3+seed_value)+0.09*cos(a*8-seed_value)+0.05*sin(a*13)
		outline.append(Vector2(cos(a)+0.24*sin(a),sin(a))*length*r)
	var colors:=[Color("1b5060"),Color("347576"),Color("d7ba81"),Color("a47d50") if warm else Color("5e956f"),Color("874d38") if warm else Color("38665b")]
	var scales:=[1.38,1.17,1.0,0.88,0.60]
	for layer in scales.size():
		var points:=PackedVector2Array()
		for v in outline: points.append(p+v*scales[layer])
		draw_colored_polygon(points,colors[layer])
		if layer==0 or layer==3:
			points.append(points[0])
			draw_polyline(points,Color("79cac364") if layer==0 else Color("efd397"),1.0,true)

func _whirl(id:String,color:Color,turn:float) -> void:
	var p:=_point(id)
	var r:=minf(_span().x*0.085,_span().y*0.135)
	for i in 5:
		draw_circle(p,r*(1.0-i*0.15),Color(color,0.045))
	for i in 9:
		var curve:=PackedVector2Array()
		for j in 28:
			var t:=float(j)/27
			var angle:=TAU*i/9+turn*t*3.6
			var tail:=0.76+0.26*sin(i*4.1)
			curve.append(p+Vector2(cos(angle),0.73*sin(angle))*(0.14+t*tail)*r)
		draw_polyline(curve,color,r*(0.021+0.006*(i%4)),true)
		draw_circle(curve[-1],r*0.027,Color(color,0.76))

func _waves() -> void:
	# 颠簸海域的浪峰和王庭周围的珍珠纹只用于辨识水域。
	for row in 3:
		var swell:=PackedVector2Array()
		for j in 65:
			var t:=j/64.0
			var offset:=Vector2((t-0.5)*0.16,0.012*sin(PI*t*8+row*2.0)-0.034*row-0.033)
			swell.append(project(Data.ENTRIES.bumpy.pos+offset))
		draw_polyline(swell,Color("71bbc491"),zoom*1.3,true)
	var p:=_point("merfolk")
	for i in 9:
		var a:=(i-4)*0.31
		var tip:=p+Vector2(sin(a),-cos(a))*(27+6*cos(a*4.0))*zoom
		draw_line(p,tip,Color("73c9cd80"),zoom*1.5,true)
		draw_circle(tip,zoom*2.6,Color("a9ddcf"))
		draw_circle(tip-Vector2.ONE*zoom,zoom*1.1,Color("fff4d9"))

func _seascape() -> void:
	for i in 12:
		var a:=float(i)/12
		draw_line(project(Vector2(a,-1)),project(Vector2(a,2)),Color("80b1af16"))
		draw_line(project(Vector2(-1,a)),project(Vector2(2,a)),Color("80b1af16"))
	for i in 170:
		var p:=project(Vector2(fposmod(i*0.619,1.1)-0.05,fposmod(i*i*0.0317,1.1)-0.05))
		draw_arc(p,7*zoom,0.8,2.3,8,Color("94ded734"),1,true)
	for i in 6:
		var wall:=PackedVector2Array()
		for j in 65:
			var t:=j/64.0
			wall.append(project(Vector2(0.01+0.009*i+0.018*sin(t*8.0+4.0),t*1.4-0.2)))
		draw_polyline(wall,Color("478cbe85") if i%2==0 else Color("30649699"),zoom*3.5,true)
	_whirl("current",Color("82ccd09b"),-1)
	_whirl("qi",Color("acdefcce"),1)
	_waves()
	_island(Vector2(0.84,0.39),Vector2(0.058,0.102),3)
	_island(Vector2(0.919,0.127),Vector2(0.035,0.069),5)
	_island(Vector2(0.90,0.66),Vector2(0.049,0.067),7)
	for i in 7:
		_island(Vector2(0.54+0.017*i,0.70+0.065*sin(i*2.5)),Vector2(0.012+0.003*(i%3),0.03),i,true)
	if show_sketch:
		_island(Data.ENTRIES.village.pos,Vector2(0.038,0.042),0.5)
		_island(Vector2(0.205,0.13),Vector2(0.025,0.081),4)
		_island(Vector2(0.28,0.10),Vector2(0.024,0.071),1)
		_island(Vector2(0.449,0.212),Vector2(0.05,0.042),9)
		for i in 7:
			draw_arc(_point("yellow"),(9+i*4)*zoom,0.15+i,4.5+i,36,Color("e7c66c71"),2.5*zoom,true)
	# 方位标固定在图框上。
	var north:=Vector2(26,36)
	draw_circle(north,15,Color("0c2431df"))
	draw_arc(north,15,0,TAU,36,Color("d6c18c"),1,true)
	draw_colored_polygon(PackedVector2Array([north+Vector2(0,-13),north+Vector2(5,9),north,north+Vector2(-5,9)]),UIStyle.GOLD)
	draw_string(ThemeDB.fallback_font,Vector2(19,18),"北",HORIZONTAL_ALIGNMENT_LEFT,-1,14,UIStyle.GOLD)
