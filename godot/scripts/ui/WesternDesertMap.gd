class_name WesternDesertMap
extends Control

signal picked(id:String)
signal view_changed
const Data := preload("res://scripts/data/WesternDesertData.gd")
const EXTENT := Vector2(Data.SIZE)
const MAX_ZOOM := 5.0
var terrain:=WesternDesertTerrain.new()
var texture:ImageTexture
var selected:="shajing"
var origin:=""
var preview:=PackedVector2Array()
var show_roads:=true
var zoom:=1.0
var center:=EXTENT*0.5
var labels:={}
var _drag:=0
var _press:=Vector2.ZERO
var _before:=Vector2.ZERO
var _moved:=false
var _caption:=UIStyle.box(Color("241c14d9"),Color("eed3a16b"),4)
var _active:=UIStyle.box(Color("123c38"),Color("ffe59e"),4)

func _ready() -> void:
	clip_contents=true
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	custom_minimum_size=Vector2(380,210)
	resized.connect(_constrain)
	visibility_changed.connect(_on_visibility)

func _on_visibility() -> void:
	_drag=0
	if is_visible_in_tree() and texture==null:
		if terrain.image==null: terrain.generate()
		texture=ImageTexture.create_from_image(terrain.image)
		queue_redraw()

func scale_factor() -> float:
	return maxf(0.001,minf(size.x/EXTENT.x,size.y/EXTENT.y)*zoom)

func to_map(p:Vector2) -> Vector2:
	return size*0.5+(p+Vector2(0.5,0.5)-center)*scale_factor()

func _constrain() -> void:
	var half:=size/(2*scale_factor())
	for axis in 2:
		center[axis]=EXTENT[axis]*0.5 if half[axis]*2>=EXTENT[axis] else clampf(center[axis],half[axis],EXTENT[axis]-half[axis])
	queue_redraw()
	view_changed.emit()

func zoom_at(value:float,anchor:Vector2) -> void:
	var offset:=anchor-size*0.5
	var old:=offset/scale_factor()
	zoom=clampf(value,1,MAX_ZOOM)
	center+=old-offset/scale_factor()
	_constrain()

func fit_map() -> void:
	zoom=1
	_constrain()

func select(id:String,focus:bool) -> void:
	selected=id
	if not origin.is_empty():
		fit_map()
	elif focus:
		center=Vector2(Data.SITES[id].pos)+Vector2(0.5,0.5)
		zoom=maxf(zoom,2.0)
		_constrain()
	preview=terrain.route(origin,id) if origin!=id else PackedVector2Array()
	queue_redraw()

func _draw() -> void:
	if texture==null: return
	var area:=Rect2(size*0.5-center*scale_factor(),EXTENT*scale_factor())
	draw_texture_rect(texture,area,false)
	if show_roads:
		for path in terrain.paths:
			var line:=_line(path)
			draw_polyline(line,Color("492d1aca"),3.6,true)
			draw_polyline(line,Color("ffe9b7dc"),1.4,true)
	if not preview.is_empty():
		var line:=_line(preview)
		draw_polyline(line,Color("133c37"),6,true)
		draw_polyline(line,Color("96ffdf"),3,true)
	draw_rect(area,Color("d5b47c"),false,1.2)
	labels.clear()
	var visible_points:={}
	for id:String in Data.SITES:
		var p:=to_map(Data.SITES[id].pos)
		if not Rect2(Vector2.ZERO,size).has_point(p): continue
		visible_points[id]=p
		var kind:String=Data.SITES[id].kind
		if id==selected or id==origin:
			draw_circle(p,10.5,Color("13352c"))
			draw_arc(p,9.0,0,TAU,32,UIStyle.JADE if id==origin else UIStyle.GOLD,2,true)
		draw_circle(p,6.5,Color("31271c"))
		if kind=="绿洲":
			draw_circle(p,4.3,Color("84f4cd"))
		elif kind=="城村":
			draw_rect(Rect2(p-Vector2(4,4),Vector2(8,8)),Color("fff4ce"))
		else:
			draw_colored_polygon(PackedVector2Array([p+Vector2.UP*5,p+Vector2.RIGHT*5,p+Vector2.DOWN*5,p+Vector2.LEFT*5]),Color("ffcd72"))
	# 先放选中地点与起点，图签避开其他标记，并与点击范围共用同一矩形。
	for id:String in [selected,origin]+visible_points.keys():
		if not visible_points.has(id) or labels.has(id): continue
		_label(id,visible_points[id],visible_points)

func _line(path:PackedVector2Array) -> PackedVector2Array:
	var line:=PackedVector2Array()
	for p in path: line.append(to_map(p))
	return line

func _label(id:String,p:Vector2,points:Dictionary) -> void:
	var active:=id==selected or id==origin
	var title:String=Data.SITES[id].name
	var font_size:=15 if active else 14
	var width:=ceilf(ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)+14
	var gap:=12 if active else 9
	var above:=Vector2(-width*0.5,-24-gap)
	var below:=Vector2(-width*0.5,gap)
	if id in ["baoyue","langmo"] or (id=="han" and zoom<1.8):
		var temp:=above
		above=below
		below=temp
	for offset in [above,below,Vector2(gap,-12),Vector2(-width-gap,-12)]:
		var r:=Rect2((p+offset).round(),Vector2(width,24))
		r.position=r.position.clamp(Vector2(2,2),size-r.size-Vector2(2,2))
		var blocked:=false
		for other in points:
			if r.grow(7).has_point(points[other]): blocked=true; break
		if blocked: continue
		for box:Rect2 in labels.values():
			if r.grow(2).intersects(box): blocked=true; break
		if blocked: continue
		labels[id]=r
		draw_style_box(_active if active else _caption,r)
		var ink:=UIStyle.JADE if id==origin else (UIStyle.GOLD if active else Color("fff4df"))
		draw_string(ThemeDB.fallback_font,r.position+Vector2(0,17),title,HORIZONTAL_ALIGNMENT_CENTER,width,font_size,ink)
		break

func hit(pos:Vector2) -> String:
	for id in labels:
		if labels[id].has_point(pos): return id
	for id in Data.SITES:
		if pos.distance_to(to_map(Data.SITES[id].pos))<=10: return id
	return ""

func _gui_input(event:InputEvent) -> void:
	if event is InputEventMouseMotion:
		if _drag!=0:
			if event.position.distance_to(_press)>5: _moved=true
			if _moved:
				center=_before-(event.position-_press)/scale_factor()
				_constrain()
		else:
			var id:=hit(event.position)
			mouse_default_cursor_shape=CURSOR_POINTING_HAND if id!="" else CURSOR_ARROW
			tooltip_text=Data.SITES[id].name if id!="" else ""
	if not event is InputEventMouseButton: return
	if event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			zoom_at(zoom*(1.25 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 0.8),event.position)
		elif event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE]:
			_drag=event.button_index
			_press=event.position
			_before=center
			_moved=false
	elif event.button_index==_drag:
		if not _moved and _drag==MOUSE_BUTTON_LEFT:
			var id:=hit(event.position)
			if not id.is_empty(): picked.emit(id)
		_drag=0
	accept_event()
