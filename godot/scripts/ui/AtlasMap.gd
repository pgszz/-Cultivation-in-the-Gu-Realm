class_name AtlasMap
extends Control

signal destination_selected(pos: Vector2, title: String)
signal destination_cleared
signal view_changed
signal hovered(text: String)
const DETAIL_ZOOM := 2.5
const FLAG := Color("ffda73")
const PIN := Color("dbbcff")
const DARK := Color("102522")
const MIN_ZOOM := 1.0
# 视野高度按格数固定。向南北扩图后，街区文字和三寨建筑仍保留原来的屏幕间距。
const SURFACE_ZOOM := GameData.MAP_H/29.0
const DISTRICT_ZOOM := GameData.MAP_H/58.0
const NEARBY_ZOOM := GameData.MAP_H/42.0
const CAVE_ZOOM := 8.0
var places:Array[Dictionary]=[]
var pins:Array[Dictionary]=[]
var hit_labels:Array[Dictionary]=[]
var game: Node
var display_layer := 0
var map_rect:=Rect2()
var markers:Array=[]
var label_rects:Array[Rect2]=[]
var zoom:=1.0
var center:=TerrainLayers.bounds(0).get_center()
var focus_anchor:=Vector2.INF
var drag_button:=0
var drag_start:=Vector2.ZERO
var drag_center:=Vector2.ZERO
var dragged:=false
var show_names:=true

func _ready() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	custom_minimum_size=Vector2(430,260)
	clip_contents=true
	mouse_filter=MOUSE_FILTER_STOP
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	resized.connect(_view_updated)
	visibility_changed.connect(func(): drag_button=0)
	mouse_exited.connect(func(): hovered.emit(""))

func extent() -> Vector2:
	return TerrainLayers.extent(display_layer)

func max_zoom() -> float:
	return SURFACE_ZOOM if display_layer==0 else CAVE_ZOOM

func map_scale() -> float:
	return maxf(0.001,minf((size.x-20)/extent().x,(size.y-20)/extent().y))*zoom

func world_to_map(pos: Vector2) -> Vector2:
	return size*0.5+(pos-center)*map_scale()

func map_to_world(pos: Vector2) -> Vector2:
	return center+(pos-size*0.5)/map_scale()

func _view_updated() -> void:
	# 首次打开时容器还在排版，按最终尺寸重新限制目标位置。
	if focus_anchor.is_finite(): center=focus_anchor
	var half_view:=size*0.5/map_scale()
	var area:=TerrainLayers.bounds(display_layer)
	var a:=area.position+half_view
	var b:=area.end-half_view
	center=center.clamp(a.min(b),a.max(b))
	if zoom==MIN_ZOOM: center=area.get_center()
	map_rect=Rect2(world_to_map(area.position),area.size*map_scale())
	hovered.emit("")
	queue_redraw()
	view_changed.emit()

func zoom_at(value: float, anchor: Vector2) -> void:
	var before:=map_to_world(anchor)
	focus_anchor=Vector2.INF
	zoom=clampf(value,MIN_ZOOM,max_zoom())
	center+=before-map_to_world(anchor)
	_view_updated()

func fit_world() -> void:
	focus_anchor=Vector2.INF
	zoom=MIN_ZOOM
	center=TerrainLayers.bounds(display_layer).get_center()
	_view_updated()

func focus_position(pos: Vector2, minimum: float = 0.0) -> void:
	if minimum<=0: minimum=4.5 if display_layer==0 else 3.0
	zoom=clampf(maxf(zoom,minimum),MIN_ZOOM,max_zoom())
	focus_anchor=pos
	_view_updated()

func _draw() -> void:
	if game==null or size.x<1 or size.y<1: return
	map_rect=Rect2(world_to_map(TerrainLayers.bounds(display_layer).position),extent()*map_scale())
	label_rects.clear()
	hit_labels.clear()
	markers.clear()
	var viewport:=Rect2(Vector2.ZERO,size)
	draw_rect(viewport,Color("0b1d1b"))
	draw_terrain(self,map_rect)
	var steps:=maxi(1,int(pow(2,floor(log(95.0/(map_scale()*GameData.TILE))/log(2.0)))))
	var length:=steps*GameData.TILE*map_scale()
	_draw_grid(map_rect.intersection(viewport),length)
	draw_rect(map_rect,Color("8b8d68"),false,1)
	var here:bool=display_layer==game.world.layer
	var player:=world_to_map(MapPlaces.origin(game))
	var target:=MapPlaces.next_target(game)
	if here and display_layer==0 and game.world.travel_guide.update(game):
		game.world.travel_guide.draw_route(self,world_to_map(Vector2.ZERO),Vector2.ONE*map_scale())
	elif here and target!=Vector2.ZERO:
		draw_dashed_line(player,world_to_map(target),Color(FLAG,0.9),2,6,true)
	var flag:=world_to_map(game.waypoint)
	var has_flag:bool=game.waypoint!=Vector2.ZERO and game.waypoint_layer==display_layer and _on_map(flag)
	var has_player:bool=here and _on_map(player)
	# 先为所有图标留位，再排地名，最后绘制玩家与旗标。
	if has_player: label_rects.append(Rect2(player-Vector2.ONE*10,Vector2.ONE*20))
	if has_flag: label_rects.append(Rect2(flag-Vector2(11,22),Vector2(29,34)))
	if display_layer==0 and zoom<DETAIL_ZOOM:
		for village in WorldLore.SETTLEMENTS:
			var door:Vector2=village.pos if village==WorldLore.SETTLEMENTS[0] else village.pos+Vector2(0,40)
			_draw_place({"name":village.name,"pos":door,"kind":"山寨"})
	for place in places:
		if zoom<DETAIL_ZOOM and (place.kind=="建筑" or place.has("symbol")): continue
		# 全图优先保留三寨、营地和通道，放大后展开密集的沿路资源。
		if display_layer==0 and zoom<1.6 and place.kind not in ["营地","通道"]: continue
		_draw_place(place)
	if display_layer==0:
		for pin in pins:
			if game.fog.discovered_on(pin.pos,0): _draw_place(pin)
	_draw_scale(length,steps)
	if has_flag: _map_label(flag,game.waypoint_name,FLAG,{"pos":game.waypoint,"name":game.waypoint_name})
	if has_player: _map_label(player,"你 · 出口" if game.world.in_interior else "你",Color.WHITE)
	if show_names:
		for marker in markers:
			if has_flag and game.waypoint.is_equal_approx(marker.pos): continue
			if display_layer==0 and zoom<1.6 and marker.kind not in ["山寨","通道","营地"]: continue
			if zoom<DETAIL_ZOOM and marker.kind in ["栖息地","地标"]: continue
			_map_label(marker.screen,marker.get("short",marker.name),marker.tint,marker)
	if has_flag:
		draw_arc(flag,11,0,TAU,32,DARK,5,true)
		draw_arc(flag,11,0,TAU,32,FLAG,2.5,true)
		draw_line(flag+Vector2(0,4),flag-Vector2(0,21),DARK,4,true)
		draw_line(flag+Vector2(0,4),flag-Vector2(0,21),FLAG,2,true)
		draw_colored_polygon(PackedVector2Array([flag-Vector2(0,21),flag+Vector2(16,-15),flag+Vector2(0,-9)]),FLAG)
	if has_player:
		draw_circle(player,9,DARK,true,-1,true)
		draw_circle(player,7,Color("55eec5"),true,-1,true)
		draw_circle(player,4,Color.WHITE,true,-1,true)

func draw_terrain(canvas: Control, area: Rect2) -> void:
	canvas.draw_texture_rect(game.world.map_texture(display_layer),area,false)
	if canvas==self and display_layer==0 and zoom>=DETAIL_ZOOM and game.fog!=null:
		game.world.walls.draw_gate_marks(canvas,game.fog,area,Rect2(GameData.MAP_RECT))
	if canvas==self and display_layer==0 and zoom>6.0 and game.fog!=null: _draw_surface_detail()
	if game.fog!=null:
		canvas.draw_texture_rect(game.fog.overlay_on(display_layer),area,false,Color(1.4,2.0,1.9,1.0))

func _draw_surface_detail() -> void:
	# 只遍历视口相交的树石分区，不请求世界地块或改变场景缓存。
	var world:World=game.world
	var visible_area:=Rect2(map_to_world(Vector2.ZERO),size/map_scale()).grow(96)
	var span:=World.PROP_REGION_TILES*GameData.TILE
	var opacity:=smoothstep(6.0,9.0,zoom)
	for y in range(floori(visible_area.position.y/span),ceili(visible_area.end.y/span)):
		for x in range(floori(visible_area.position.x/span),ceili(visible_area.end.x/span)):
			for id:String in world.prop_regions.get(Vector2i(x,y),[]):
				var prop:Dictionary=world.destruction.objects[id]
				var pos:Vector2=prop.rect.get_center()
				if prop.hp<=0 or not visible_area.has_point(pos) or not game.fog.discovered_on(pos,0): continue
				var art:=PaintedArt.prop(prop.kind,id)
				var side:=(46 if prop.kind=="rock" else 83)*map_scale()
				var box:=Rect2(world_to_map(pos)-Vector2(side*0.5,side*0.8),Vector2.ONE*side)
				draw_texture_rect(art,PaintedArt.fit(art,box),false,Color(Color.WHITE,opacity))

func _draw_grid(area: Rect2, length: float) -> void:
	var line:=Color(0.69,0.84,0.74,0.12)
	var start:=map_rect.position+(area.position-map_rect.position).snapped(Vector2.ONE*length)
	var x:=start.x
	while x<area.end.x:
		if x>=area.position.x: draw_line(Vector2(x,area.position.y),Vector2(x,area.end.y),line)
		x+=length
	var y:=start.y
	while y<area.end.y:
		if y>=area.position.y: draw_line(Vector2(area.position.x,y),Vector2(area.end.x,y),line)
		y+=length

func _draw_place(place: Dictionary) -> void:
	var point:=world_to_map(place.pos)
	if not _on_map(point): return
	var tint:=UIStyle.JADE
	var bounds:=Rect2(point-Vector2.ONE*6,Vector2.ONE*12)
	match place.kind:
		"建筑":
			var house:Dictionary=place.house
			var building:=PaintedArt.prop(String(house.get("kind","house")),"house:"+house.id)
			if game.world.destruction.broken("house:"+house.id): building=PaintedArt.ruin("house")
			var width:=clampf(150.0*map_scale(),24,76)
			bounds=Rect2(point-Vector2(width*0.5,width*0.84),Vector2(width,width*0.84+3))
			draw_texture_rect(building,PaintedArt.fit(building,bounds),false)
			tint=UIStyle.GOLD
		"山寨":
			tint=UIStyle.GOLD
			draw_circle(point,9,DARK)
			draw_rect(Rect2(point-Vector2(5,2),Vector2(10,7)),tint)
			draw_colored_polygon(PackedVector2Array([point+Vector2(-8,-1),point-Vector2(0,7),point+Vector2(8,-1)]),tint)
		"通道":
			tint=Color("91d7f2")
			draw_circle(point,7,DARK)
			draw_colored_polygon(PackedVector2Array([point+Vector2.LEFT*6,point+Vector2.UP*6,point+Vector2.RIGHT*6,point+Vector2.DOWN*6]),tint)
		"营地":
			draw_circle(point,7,DARK)
			draw_colored_polygon(PackedVector2Array([point+Vector2(-6,4),point+Vector2(0,-6),point+Vector2(6,4)]),tint)
		"图钉":
			tint=PIN
			var head:=point-Vector2(0,9)
			bounds=Rect2(head-Vector2(7,7),Vector2(14,17))
			draw_line(head,point,DARK,5,true)
			draw_line(head,point,PIN,2,true)
			draw_circle(head,7,DARK,true,-1,true)
			draw_circle(head,5,PIN,true,-1,true)
			draw_circle(head,2,DARK,true,-1,true)
		"栖息地":
			tint=UIStyle.RED if WildlifeData.MONSTERS.has(place.habitat.species) else Color("eddab1")
			if zoom>=DETAIL_ZOOM: draw_arc(point,float(place.habitat.radius)*map_scale(),0,TAU,32,Color(tint,0.65),1,true)
			draw_circle(point,5,DARK)
			draw_arc(point,3,0,TAU,16,tint,1.5,true)
		"地标":
			if place.has("symbol"):
				tint=_draw_landmark(point,place.symbol)
				bounds=Rect2(point-Vector2.ONE*8,Vector2.ONE*16)
			else:
				tint=UIStyle.INK
				draw_circle(point,5,DARK)
				draw_circle(point,3.5,tint)
		_:
			draw_circle(point,5,DARK)
			draw_circle(point,3.5,tint)
	label_rects.append(bounds)
	var marker:=place.duplicate()
	marker.merge({"screen":point,"bounds":bounds,"tint":tint})
	markers.append(marker)

func _draw_landmark(p:Vector2, symbol:String) -> Color:
	draw_circle(p,8,DARK,true,-1,true)
	match symbol:
		"bridge":
			var wood:=Color("ffe3ab")
			draw_polyline(PackedVector2Array([p+Vector2(-6,2),p+Vector2(-3,-2),p+Vector2(3,-2),p+Vector2(6,2)]),wood,1.8,true)
			for x in [-4,4]: draw_line(p+Vector2(x,-4),p+Vector2(x,3),wood,1.5,true)
			draw_line(p+Vector2(-3,4),p+Vector2(3,4),Color("79d6d4"),1.5,true)
			return wood
		"flowers":
			var pink:=Color("ffb7b3")
			for i in 5: draw_circle(p+Vector2.from_angle(i*TAU/5.0-PI/2)*3.4,2.3,pink,true,-1,true)
			draw_circle(p,1.8,Color("ffe39c"),true,-1,true)
			return pink
		"pine":
			var pine:=Color("bcdf9a")
			draw_line(p+Vector2(0,-5),p+Vector2(0,6),Color("e7bd87"),2.0,true)
			for level in 2:
				var tip:=p+Vector2(0,-6+level*4)
				var spread:=3.5+level
				draw_polyline(PackedVector2Array([tip+Vector2(-spread,4),tip,tip+Vector2(spread,4)]),pine,1.9,true)
			return pine
		"pass":
			var stone:=Color("efe4ca")
			draw_polyline(PackedVector2Array([p+Vector2(-6,3),p+Vector2(-3,-4),p+Vector2(0,1),p+Vector2(3,-4),p+Vector2(6,3)]),stone,1.8,true)
			return stone
		_:
			var sand:=Color("ffdf9c")
			draw_arc(p+Vector2(0,1),4,PI,TAU,12,sand,2,true)
			draw_line(p+Vector2(-5,3),p+Vector2(5,3),Color("79d6d4"),1.8,true)
			return sand

func _draw_scale(length: float, steps: int) -> void:
	var compass:=Rect2(8,8,52,27)
	var scale_box:=Rect2(8,size.y-42,length+16,34)
	for box in [compass,scale_box]:
		if label_rects.any(func(rect:Rect2): return rect.intersects(box)): continue
		label_rects.append(box)
		draw_style_box(UIStyle.box(Color(0.04,0.10,0.09,0.9)),box)
		if box==compass:
			draw_string(ThemeDB.fallback_font,Vector2(19,27),"↑ 北",HORIZONTAL_ALIGNMENT_LEFT,-1,13,UIStyle.INK)
		else:
			var origin:=Vector2(16,size.y-16)
			draw_line(origin,origin+Vector2(length,0),UIStyle.INK,2)
			draw_line(origin-Vector2(0,4),origin+Vector2(0,4),UIStyle.INK,2)
			draw_line(origin+Vector2(length,-4),origin+Vector2(length,4),UIStyle.INK,2)
			draw_string(ThemeDB.fallback_font,origin+Vector2(0,-7),"%d 步"%steps,HORIZONTAL_ALIGNMENT_LEFT,-1,12,UIStyle.INK)

func _on_map(point: Vector2) -> bool:
	return Rect2(Vector2(4,4),size-Vector2(8,8)).has_point(point)

func _nearest_marker(point: Vector2) -> Dictionary:
	for label in hit_labels:
		if label.rect.has_point(point): return label.marker
	var best:Dictionary={}
	var distance:=10.0
	for marker in markers:
		var current:=point.distance_to(marker.bounds.get_center() if marker.kind=="建筑" else marker.screen)
		if marker.bounds.has_point(point): current=minf(current*0.5,9.0)
		elif not map_rect.has_point(point): continue
		if current<distance:
			best=marker
			distance=current
	return best

func _get_tooltip(at_position:Vector2) -> String:
	if drag_button!=0 or display_layer!=0 or Input.is_key_pressed(KEY_SHIFT): return ""
	var marker:=_nearest_marker(at_position)
	return marker.get("hint","")

func _gui_input(event:InputEvent) -> void:
	if event is InputEventMouseMotion:
		if drag_button!=0:
			if event.position.distance_to(drag_start)>5: dragged=true
			if dragged:
				focus_anchor=Vector2.INF
				center=drag_center-(event.position-drag_start)/map_scale()
				_view_updated()
			accept_event()
		else:
			var marker:Dictionary={} if display_layer==0 and event.shift_pressed else _nearest_marker(event.position)
			var pos:Vector2=marker.get("pos",map_to_world(event.position))
			var tile:=Vector2i(pos/GameData.TILE)
			if not TerrainLayers.bounds(display_layer).has_point(pos): hovered.emit("")
			elif display_layer==0 and marker.is_empty() and not game.fog.discovered_on(pos,0): hovered.emit("地表尚未探索")
			else: hovered.emit("%s  (%d, %d)"%[marker.get("name",""),tile.x,tile.y])
	if not event is InputEventMouseButton: return
	if event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				zoom_at(zoom*pow(1.25,maxf(0.1,event.factor)*(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)),event.position)
			MOUSE_BUTTON_RIGHT:
				drag_button=0
				destination_cleared.emit()
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE:
				drag_button=event.button_index
				drag_start=event.position
				drag_center=center
				dragged=false
	elif event.button_index==drag_button:
		var click:bool=drag_button==MOUSE_BUTTON_LEFT and not dragged and event.position.distance_to(drag_start)<=5
		drag_button=0
		if click and Rect2(Vector2.ZERO,size).has_point(event.position): _select_point(event.position,display_layer==0 and event.shift_pressed)
	accept_event()

func _select_point(point: Vector2, ground_only: bool = false) -> void:
	var pos:=map_to_world(point)
	# Shift 可点选旗标、建筑或地名下的地面，不改变普通点击时的命中顺序。
	if not ground_only and game.waypoint_layer==display_layer and game.waypoint!=Vector2.ZERO:
		var offset:=point-world_to_map(game.waypoint)
		if offset.length()<=11 or Rect2(-2,-21,18,13).has_point(offset):
			destination_cleared.emit()
			return
	var marker:Dictionary={} if ground_only else _nearest_marker(point)
	if not marker.is_empty():
		if marker.get("kind","")=="图钉" and (display_layer!=0 or not game.fog.discovered_on(marker.pos,0)): return
		if game.waypoint_layer==display_layer and game.waypoint.is_equal_approx(marker.pos): destination_cleared.emit()
		else: destination_selected.emit(marker.pos,marker.name)
	elif TerrainLayers.bounds(display_layer).has_point(pos):
		if display_layer==0 and not game.fog.discovered_on(pos,0):
			hovered.emit("请先探索这片地表")
			return
		destination_selected.emit(pos,"自定标记 (%d, %d)"%[floori(pos.x/GameData.TILE),floori(pos.y/GameData.TILE)])

func _map_label(point: Vector2, title: String, color: Color, marker: Dictionary = {}) -> void:
	var label_size:=ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,14)+Vector2(12,4)
	var offsets:=[Vector2(14,-12),Vector2(-label_size.x-14,-12),Vector2(14,8),Vector2(-label_size.x-14,8),Vector2(-label_size.x/2,14),Vector2(-label_size.x/2,-label_size.y-24),Vector2(-label_size.x-16,-40),Vector2(16,-40),Vector2(-label_size.x-16,18),Vector2(16,18)]
	if marker.get("kind","")=="山寨":
		offsets.append_array([Vector2(-label_size.x/2,34),Vector2(-label_size.x/2,-label_size.y-39)])
	if marker.get("kind","")=="建筑":
		var bounds:Rect2=marker.bounds
		var side:=bounds.size.x*0.5+5
		var mid:=bounds.get_center().y-point.y-label_size.y*0.5
		if zoom>=8.0: offsets.push_front(Vector2(-label_size.x/2,6))
		offsets.append_array([Vector2(-side-label_size.x,mid),Vector2(side,mid),Vector2(-label_size.x/2,-bounds.size.y-label_size.y-3)])
	for offset in offsets:
		var origin:Vector2=(point+offset).clamp(Vector2(4,4),size-label_size-Vector2(4,4)).round()
		var rect:=Rect2(origin,label_size)
		if label_rects.any(func(other:Rect2): return other.intersects(rect.grow(2))): continue
		label_rects.append(rect)
		if not marker.is_empty(): hit_labels.append({"rect":rect,"marker":marker})
		draw_style_box(UIStyle.box(Color(0.03,0.09,0.08,0.94),Color(color,0.38),5),rect)
		draw_string(ThemeDB.fallback_font,origin+Vector2(6,16),title,HORIZONTAL_ALIGNMENT_LEFT,int(label_size.x),14,color)
		return
