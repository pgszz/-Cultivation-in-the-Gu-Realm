class_name AtlasOverview
extends Control

# 只操作山志的视图。图层、地形与迷雾始终取自主图。
var atlas: AtlasMap
var dragging:=false
var village_labels: Array[Dictionary]=[]
var highlights:=PackedVector2Array()

func _ready() -> void:
	size_flags_vertical=SIZE_SHRINK_CENTER
	clip_contents=true
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	mouse_force_pass_scroll_events=false
	tooltip_text="金框是当前视野。点击或拖动移图，点寨名查看街区。"
	atlas.view_changed.connect(_sync_view)
	_sync_view()
	visibility_changed.connect(func(): dragging=false)

func _sync_view() -> void:
	# 地表与地下长宽比不同，概览、拖动坐标和金框共用实际图层比例。
	var extent:=atlas.extent()
	custom_minimum_size=Vector2(roundf(102.0*extent.x/extent.y),102)
	queue_redraw()

func point_on_overview(pos: Vector2) -> Vector2:
	return (pos-TerrainLayers.bounds(atlas.display_layer).position)/atlas.extent()*size

func view_rect() -> Rect2:
	var top_left:=point_on_overview(atlas.map_to_world(Vector2.ZERO))
	var bottom_right:=point_on_overview(atlas.map_to_world(atlas.size))
	return Rect2(top_left,bottom_right-top_left).intersection(Rect2(Vector2.ZERO,size))

func _draw() -> void:
	var area:=Rect2(Vector2.ZERO,size)
	atlas.draw_terrain(self,area)
	draw_rect(area,Color("577366"),false,2)
	var frame:=view_rect()
	draw_rect(frame,Color(AtlasMap.FLAG,0.12))
	draw_rect(frame,AtlasMap.DARK,false,3)
	draw_rect(frame,AtlasMap.FLAG,false,1.5)
	var game:=atlas.game
	if game.world.layer==atlas.display_layer and game.waypoint!=Vector2.ZERO:
		var target:=MapPlaces.next_target(game)
		if atlas.display_layer==0 and game.world.travel_guide.update(game):
			game.world.travel_guide.draw_route(self,point_on_overview(Vector2.ZERO),size/atlas.extent(),1.2)
		elif target!=Vector2.ZERO:
			draw_dashed_line(point_on_overview(MapPlaces.origin(game)),point_on_overview(target),AtlasMap.FLAG,1,3)
	# 仅标出索引筛选出的已知地点，保留寨名、旗标和玩家的显示与点击优先级。
	for pos in highlights:
		var point:=point_on_overview(pos)
		draw_circle(point,3,AtlasMap.DARK)
		draw_circle(point,2,Color("76efde"))
	village_labels.clear()
	if atlas.display_layer==0:
		for village in WorldLore.SETTLEMENTS:
			var point:=point_on_overview(village.pos)
			var text:String=village.name.left(2)
			var origin:=(point+Vector2(7,5)).clamp(Vector2(24,14),size-Vector2(27,4))
			if village.pos==GameData.XIONG_VILLAGE or village==WorldLore.SETTLEMENTS[0]:
				origin=Vector2(maxf(3,point.x-32),point.y+4)
			village_labels.append({"rect":Rect2(origin-Vector2(1,12),Vector2(26,15)),"pos":village.pos})
			draw_circle(point,3,UIStyle.GOLD)
			draw_string_outline(ThemeDB.fallback_font,origin,text,HORIZONTAL_ALIGNMENT_LEFT,-1,12,4,AtlasMap.DARK)
			draw_string(ThemeDB.fallback_font,origin,text,HORIZONTAL_ALIGNMENT_LEFT,-1,12,UIStyle.INK)
	else:
		for place in atlas.places:
			if place.kind=="通道": draw_circle(point_on_overview(place.pos),2.5,Color("91d7f2"))
	if game.waypoint_layer==atlas.display_layer and game.waypoint!=Vector2.ZERO:
		var flag:=point_on_overview(game.waypoint)
		draw_circle(flag,5,AtlasMap.DARK)
		draw_circle(flag,4,AtlasMap.FLAG)
	if game.world.layer==atlas.display_layer:
		var player:=point_on_overview(MapPlaces.origin(game))
		draw_circle(player,4,AtlasMap.DARK)
		draw_circle(player,3,Color("55eec5"))
		draw_circle(player,1.5,Color.WHITE)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		dragging=event.pressed
		accept_event()
		if event.pressed:
			for label in village_labels:
				if label.rect.has_point(event.position):
					atlas.focus_position(label.pos,AtlasMap.DISTRICT_ZOOM)
					return
	elif not event is InputEventMouseMotion: return
	if dragging:
		atlas.focus_position(TerrainLayers.bounds(atlas.display_layer).position+event.position.clamp(Vector2.ZERO,size)/size*atlas.extent(),AtlasMap.DETAIL_ZOOM)
		accept_event()
