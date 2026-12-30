class_name WorldAtlas
extends Control

signal region_selected(id: String)
signal site_selected(site: Dictionary)
signal view_changed()
var game:Node
var painted:=true
var territory:=""
var page:=Rect2()
var scroll:=ScrollAtlas.new()
var routes:=true
var zoom:=1.0
var focus:=Vector2(GameData.MAP_RECT.get_center())
var chosen:Dictionary={}
var region_counts:Dictionary={}
var streets:=StreetAtlas.new()
var doors:Array[Dictionary]=[]
var nearby_facades:=0
var filtered:=false
var book_layer:=false
var matches:Dictionary={}
var placed:Dictionary={}
var captions:Dictionary={}
var hit_points:Array[Dictionary]=[]
var hit_labels:Array[Dictionary]=[]
var dragging:=false
var pan_start:=Vector2.ZERO
var pan_origin:=Vector2.ZERO
var moved:=false
var hover_site:Dictionary={}
var panel:=Rect2()
var chart:=Rect2()
var land_paths:Array[PackedVector2Array]=[]
var sea_paths:Array[PackedVector2Array]=[]
const DEEP:=Color("092222")
const TAGS:={"north":Vector2(0.5,0.075),"central":Vector2(0.5,0.363),"south":Vector2(0.5,0.68),"west":Vector2(0.135,0.47),"east":Vector2(0.86,0.47)}
const NAMED:=["shangliang","ge_camp","yueya","c_dijun","w_han","w_shalang","e_xia","e_sail","e_lantern","e_village","s_trade","c_yuanyang","c_feishuang","tianchuan","w_juling"]
const LANDMARKS := {"central":"天梯山","north":"月牙湖","south":"青茅山","west":"怎渡丘","east":"气海"}
var hovered:=""
var selected := "south"
var regions := {}
var _label_box:=UIStyle.box(Color("0b2023df"),UIStyle.HUD_EDGE,4)
var _selected_box:=UIStyle.box(Color("163f3af5"),UIStyle.JADE,4)

func _ready() -> void:
	_selected_box.border_width_left=4
	custom_minimum_size=Vector2(340,280)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	clip_contents=true
	mouse_exited.connect(func(): _hover(""); _hover_point({}))
	visibility_changed.connect(func(): dragging=false; streets.clear())
	resized.connect(_layout)

func bounds() -> Rect2:
	return Rect2(ScrollAtlas.BOUNDS[territory if painted else ""])

func _hover(id:String) -> void:
	if hovered==id: return
	hovered=id
	mouse_default_cursor_shape=CURSOR_ARROW if id=="" else CURSOR_POINTING_HAND
	tooltip_text=WorldLore.REGIONS[id].text if id!="" else ""
	queue_redraw()

func show_scroll(id:String) -> void:
	painted=true
	territory=id
	if not id.is_empty(): selected=id
	chosen={}
	dragging=false
	_hover("")
	_hover_point({})
	fit()

func _path(chain:Array,offset:=Vector2i.ZERO) -> PackedVector2Array:
	var points:=PackedVector2Array()
	for step in chain:
		var cell:Vector2i=step+offset if step is Vector2i else FiveRegions.destination(step)
		if cell!=Vector2i.MAX: points.append(Vector2(cell)+Vector2(0.5,0.5))
	return points

func set_filter(active:bool,points:Dictionary,by_book:bool) -> void:
	filtered=active
	book_layer=by_book
	matches=points
	if filtered and not matches.has(hover_site.get("id","")): _hover_point({})
	queue_redraw()

func has_nearby_result() -> bool:
	if not filtered or matches.is_empty(): return true
	for id:String in matches:
		if placed.has(id) and panel.has_point(_project(Vector2(placed[id].pos)+Vector2(0.5,0.5))):
			return true
	return false

func prepare() -> void:
	doors.clear()
	placed.clear()
	if captions.is_empty():
		for key:String in MapPlaces.APPROACHES:
			captions[MapPlaces.APPROACHES[key][0]]=SouthernBorderData.site(key).name
	for h in World.HOUSE_DATA:
		if MapPlaces.known_house(game,h): doors.append(MapPlaces.doorway(h))
	for door in doors: placed[door.id]=door
	region_counts.clear()
	for id in WorldLore.REGIONS: region_counts[id]=Vector2i.ZERO
	for site in World.EXPLORATION_SITES:
		placed[site.id]=site
		var id:=FiveRegions.region_at(site.pos)
		region_counts[id]+=Vector2i(int(game.visited_sites.has(site.id)),1)
	if land_paths.is_empty():
		for chain in SouthTerrain.TRAILS+RegionalTerrain.TRAILS: land_paths.append(_path(chain))
		for chain in NorthernPlainsData.TRAILS: land_paths.append(_path(chain,GameData.NORTH_RECT.position))
		for path in game.world.regions.desert.paths:
			var line:=PackedVector2Array()
			for pt:Vector2 in path: line.append(Vector2(FiveRegions.western_cell(Vector2i(pt)))+Vector2(0.5,0.5))
			land_paths.append(line)
		for chain in RegionalTerrain.LANES: sea_paths.append(_path(chain))
	_layout()

func fit() -> void:
	zoom=1.0
	focus=bounds().get_center()
	_layout()

func toggle_art() -> void:
	painted=not painted
	dragging=false
	_hover("")
	_hover_point({})
	if painted:
		fit()
	else:
		var region:=Rect2(ScrollAtlas.BOUNDS[territory])
		focus=region.get_center()
		zoom=1.0 if territory=="" else (1.84 if territory=="south" else (3.0 if territory in ["north","central"] else 2.3))
		if not chosen.is_empty():
			show_point(chosen)
		else: _layout()

func _layout() -> void:
	panel=Rect2(0,0,maxf(1,size.x),maxf(1,size.y-(0 if painted else 26)))
	if painted:
		var area:=bounds()
		# 预留卷首、卷尾，投影和逆投影使用同一矩形。边缘地点也能拖到画内。
		var inset:=Vector2(0.064,0.092)
		var portion:=Vector2.ONE-inset*2
		var offset:Vector2=((focus-area.get_center())/area.size)*portion*zoom
		var half:=Vector2.ONE*(zoom-1.0)*0.5
		offset=offset.clamp(-half,half)
		focus=area.get_center()+offset*area.size/(zoom*portion)
		page=Rect2(panel.get_center()-panel.size*(Vector2.ONE*zoom*0.5+offset),panel.size*zoom)
		chart=Rect2(page.position+page.size*inset,page.size*portion)
		queue_redraw()
		view_changed.emit()
		return
	var dims:=Vector2(GameData.MAP_RECT.size)
	var unit:=maxf(0.01,minf(panel.size.x/dims.x,panel.size.y/dims.y))*zoom
	var margin:=panel.size*0.5/unit
	var lo:=Vector2(GameData.MAP_MIN)+margin
	var hi:=Vector2(GameData.MAP_END)-margin
	focus=focus.clamp(lo.min(hi),lo.max(hi))
	if zoom==1.0: focus=Vector2(GameData.MAP_RECT.get_center())
	chart=Rect2(panel.get_center()-(focus-Vector2(GameData.MAP_MIN))*unit,dims*unit)
	queue_redraw()
	view_changed.emit()

func _project(cell:Vector2) -> Vector2:
	var area:=bounds()
	return chart.position+((cell-area.position)/area.size)*chart.size

func _cell(pixel:Vector2) -> Vector2:
	var area:=bounds()
	return area.position+(pixel-chart.position)*area.size/chart.size

func zoom_at(factor:float,pixel:Vector2) -> void:
	var before:=_cell(pixel)
	var next:=clampf(zoom*factor,1.0,6.0 if painted else 96.0)
	focus+=(before-focus)*(1.0-zoom/next)
	zoom=next
	_layout()

# 街图兼顾地面细节和两端渔村，竖向为门牌留出空间。
func street_zoom() -> float:
	var unit:=clampf(minf(panel.size.x/42.0,panel.size.y/26.0),11.75,18.0)
	return clampf(unit/maxf(0.01,chart.size.x/GameData.MAP_W/zoom),18,96)

func show_point(site:Dictionary,center:bool=true) -> void:
	chosen=site
	if not site.is_empty():
		selected=FiveRegions.region_at(site.pos)
		if painted and not site.has("house"):
			if not territory.is_empty() and territory!=selected: territory=selected
			if center:
				zoom=maxf(zoom,2.0)
				focus=Vector2(site.pos)+Vector2(0.5,0.5)
			_layout()
			return
		painted=false
		if center:
			zoom=street_zoom() if site.has("house") else maxf(minf(zoom,8.0),3.2)
			focus=Vector2(site.pos)+Vector2(0.5,0.5)
	_layout()

func _draw() -> void:
	nearby_facades=0
	if painted or game==null:
		scroll.paint(self)
		return
	if size.x<50 or size.y<50: return
	regions.clear()
	hit_points.clear()
	hit_labels.clear()
	draw_rect(Rect2(Vector2.ZERO,size),Color("0c2223"))
	if PaintedArt.ATLAS!=null:
		draw_texture_rect(PaintedArt.ATLAS,panel,false,Color(0.68,0.83,0.79,0.19))
	if game.world.minimap_texture!=null:
		draw_texture_rect(game.world.minimap_texture,chart,false,Color(0.93,0.97,0.93))
	var detailed:=streets.paint_view(self,game.world,chart,panel,dragging)
	draw_rect(chart,Color("dfc88f"),false,1.3)
	if routes and not detailed:
		for path in land_paths: _draw_path(path,false)
		for path in sea_paths: _draw_path(path,true)
	if game.world.travel_guide.update(game):
		game.world.travel_guide.draw_route(self,_project(Vector2.ZERO),chart.size/Vector2(GameData.MAP_RECT.size)/GameData.TILE,2.4)
	var boxes:Array[Rect2]=[]
	var here:=_project(MapPlaces.origin(game)/GameData.TILE)
	var player_visible:bool=game.world.layer==0 and panel.has_point(here)
	if player_visible: boxes.append(Rect2(here-Vector2(10,10),Vector2(20,20)))
	var selected_region:Dictionary=WorldLore.REGIONS[selected]
	var font:=ThemeDB.fallback_font
	if zoom<=1.4:
		var margin:=minf(chart.position.x,panel.end.x-chart.end.x)
		var spread:=margin>=106 and panel.size.y>=285
		if spread:
			_margins(margin)
			for edge:float in [8.0,panel.size.x-margin+8.0]:
				boxes.append(Rect2(edge,panel.size.y*0.18,margin-16.0,panel.size.y*0.49))
				boxes.append(Rect2(edge,panel.size.y-72,margin-16.0,68))
		var avoid:Array[Vector2]=[]
		for place in placed.values():
			if filtered and not matches.has(place.id): continue
			if captions.has(place.id) or (filtered and matches.size()<=32) or place.kind=="camp" or place.id in NAMED or FiveRegions.TOWNS.has(place.id):
				avoid.append(_project(Vector2(place.pos)+Vector2(0.5,0.5)))
		if player_visible: avoid.append(here)
		if not chosen.is_empty(): avoid.append(_project(Vector2(chosen.pos)+Vector2(0.5,0.5)))
		for id:String in TAGS:
			var center:Vector2=(chart.position+TAGS[id]*chart.size).round()
			if spread and id in ["west","east"]:
				center=Vector2(chart.position.x*0.5 if id=="west" else (chart.end.x+panel.size.x)*0.5,panel.size.y*0.50).round()
			else:
				center=_label_anchor(center,avoid)
			var d:Dictionary=WorldLore.REGIONS[id]
			var counts:Vector2i=region_counts.get(id,Vector2i.ZERO)
			var rect:=Rect2(center-Vector2(41,16),Vector2(82,32))
			regions[id]=rect
			boxes.append(rect.grow(2))
			draw_style_box(_selected_box if id==selected or hovered==id else _label_box,rect)
			draw_string(font,rect.position+Vector2(6,22),d.name,HORIZONTAL_ALIGNMENT_LEFT,36,16,UIStyle.GOLD)
			draw_string(font,rect.position+Vector2(39,21),"%d/%d"%[counts.x,counts.y],HORIZONTAL_ALIGNMENT_CENTER,39,12,UIStyle.INK)
			if not chosen.is_empty() and rect.has_point(_project(Vector2(chosen.pos)+Vector2(0.5,0.5))): regions[id]=Rect2()
	else:
		var loc:=FiveRegions.region_at(Vector2i(focus.floor()))
		if loc!="": selected_region=WorldLore.REGIONS[loc]
		var caption:=Rect2(6,6,155,29)
		draw_style_box(_label_box,caption)
		draw_string(font,Vector2(14,26),selected_region.name+"  ·  "+selected_region.wall,HORIZONTAL_ALIGNMENT_LEFT,143,15,UIStyle.GOLD)
		boxes.append(caption)
	var labels:Array[Dictionary]=[]
	for site in World.EXPLORATION_SITES:
		if filtered and not matches.has(site.id) and site!=chosen: continue
		var p:=_project(Vector2(site.pos)+Vector2(0.5,0.5))
		if not panel.grow(-3).has_point(p): continue
		var town:bool=FiveRegions.TOWNS.has(site.id) or site.id=="shangliang"
		var important:bool=town or site.kind=="camp"
		var marked:bool=site==chosen or site==hover_site
		if not filtered and not marked and not important and zoom<1.4 and not captions.has(site.id) and not site.has("region") and not NorthernPlainsData.SITES.has(site.id) and not SouthTerrain.STOPS.has(site.id): continue
		var blocked:=false
		for r:Rect2 in regions.values():
			if r.has_point(p): blocked=true
		if blocked and not marked and not filtered: continue
		# 街巷放大后让出铺面位置。其他踏查点仍可直接点图识别。
		if (marked or zoom>=4.0) and not (town and zoom>=12.0):
			var art:=RegionArt.sprite(RegionArt.site_frame(site))
			var extent:=clampf(zoom*3.7,40 if marked else 23,74)
			var box:=PaintedArt.fit(art,Rect2(p-Vector2(extent*0.5,extent+8),Vector2.ONE*extent))
			if panel.encloses(box) and not boxes.any(func(r:Rect2): return r.intersects(box)):
				draw_texture_rect(art,box,false)
				boxes.append(box)
				hit_labels.append({"rect":box,"site":site})
		var visited:bool=game.visited_sites.has(site.id)
		var ink:=Color("fde1a0") if important else Color("e9e8c8")
		if visited: ink=Color("6af6b8")
		if town:
			draw_rect(Rect2(p-Vector2(4.8,4.8),Vector2(9.6,9.6)),DEEP)
			draw_rect(Rect2(p-Vector2(3,3),Vector2(6,6)),ink)
		else:
			draw_circle(p,4 if important else 2.7,DEEP)
			draw_circle(p,2.5 if important else 1.5,ink)
		hit_points.append({"at":p,"site":site})
		if important or zoom>=2.0: boxes.append(Rect2(p-Vector2(5,5),Vector2(10,10)))
		if marked: draw_arc(p,8,0,TAU,24,Color("fff1a4"),2.2,true)
		if site==chosen: labels.push_front(hit_points.back())
		elif marked or (filtered and matches.size()<=36) or site.id in NAMED or zoom>=3.0 or (zoom>=1.5 and important): labels.append(hit_points.back())
	if zoom>=12.0:
		_streets(boxes,labels)
	elif filtered:
		_districts(boxes,labels)
	elif chosen.has("house"):
		_streets(boxes,labels)
	if zoom<3.0: _place_names(boxes)
	for pin in labels:
		if pin.get("captioned",false): continue
		var title:String=pin.site.name
		title=title.get_slice(" · ",1) if pin.site.has("house") and title.contains(" · ") else title.get_slice(" · ",0)
		if pin.has("district"): title=pin.district
		var rect:=_tag(title,pin.at,boxes,pin.site==chosen or pin.site==hover_site)
		if rect.has_area(): hit_labels.append({"rect":rect,"site":pin.site})
	if player_visible:
		draw_circle(here,7,DEEP)
		draw_circle(here,5,Color.WHITE)
		draw_circle(here,3,Color("00bfac"))
		_tag("我",here,boxes,true)
	if game.waypoint_layer==0 and game.waypoint!=Vector2.ZERO:
		var goal:=_project(game.waypoint/GameData.TILE)
		if panel.has_point(goal):
			draw_line(goal,goal-Vector2(0,19),DEEP,3)
			draw_colored_polygon(PackedVector2Array([goal-Vector2(0,19),goal+Vector2(14,-15),goal-Vector2(0,10)]),Color("ffd66f"))
	var legend:=Rect2(0,panel.end.y,size.x,26)
	draw_rect(legend,Color("0a2022"))
	var help:="上北下南   ·   ■ 街市   ● 踏查点   金线陆路   白虚线航线   ·   点击选点，滚轮缩放，拖动移图"
	if filtered:
		help="按右侧条件显示落脚点   ·   同街房屋合并，点门牌放大   ·   滚轮缩放"
		if matches.is_empty(): help="当前没有可显示的落脚点，未公开位置的条目可在右侧查阅。"
	if zoom>=12.0: help="街巷   ·   点击房屋查看服务与门前位置   ·   右键返回全图"
	if nearby_facades>0: help="淡色屋舍供辨路   ·   点亮色门牌查看服务   ·   右键返回全图"
	draw_string(font,legend.position+Vector2(0,18),help,HORIZONTAL_ALIGNMENT_CENTER,size.x,13,UIStyle.INK)

# 远看同街合为一块门牌，按目录次序选最近的营业柜台。放大后每扇门单独绘制。
func _districts(boxes:Array[Rect2],labels:Array[Dictionary]) -> void:
	var groups:={}
	for id:String in matches:
		if not id.begins_with("house:") or not placed.has(id): continue
		var door:Dictionary=placed[id]
		var key:String=id if door.label=="洞口" else door.district
		if not groups.has(key): groups[key]=[]
		groups[key].append(door)
	for group:Array in groups.values():
		var door:Dictionary=group[0]
		var p:=_project(door.target/GameData.TILE)
		if not panel.grow(-4).has_point(p): continue
		var name_text:String=door.name if group.size()==1 else door.district
		if zoom<1.75 and door.house.get("travel",false): name_text=door.district
		if group.size()>1: name_text+=" ×"+str(group.size())
		var pin:={"at":p,"site":door,"district":name_text}
		draw_rect(Rect2(p-Vector2(5,5),Vector2(10,10)),DEEP)
		draw_rect(Rect2(p-Vector2(3,3),Vector2(6,6)),Color("6ef4d2"))
		hit_points.append(pin)
		boxes.append(Rect2(p-Vector2(5,5),Vector2(10,10)))
		labels.append(pin)

# 山川本身不重复计入踏查数。点山名直接到可走的寨门、山口或渡口。
func _place_names(boxes:Array[Rect2]) -> void:
	var names:=captions.duplicate() if not filtered or book_layer else {}
	if not filtered or book_layer:
		for id:String in ["c_tianti","e_qi","w_zendu","icefield","e_rainbow","n_yin"]:
			if placed.has(id): names[id]=placed[id].name.get_slice(" · ",0)
	for id:String in names:
		if filtered and not matches.has(id): continue
		if not placed.has(id) or chosen.get("id","")==id: continue
		var site:Dictionary=placed[id]
		var p:=_project(site.target/GameData.TILE if site.has("house") else Vector2(site.pos)+Vector2(0.5,0.5))
		if not panel.grow(-2).has_point(p): continue
		var title:String=names[id]
		var dims:=Vector2(13*title.length()+12,20)
		var box:=Rect2()
		for distance in [10,23,36,49]:
			var gap:=float(distance)
			var left:=Vector2(-dims.x-gap,-10)
			var right:=Vector2(gap,-10)
			var above:=Vector2(-dims.x*0.5,-dims.y-gap)
			var below:=Vector2(-dims.x*0.5,gap)
			var shifts:=[left,right,below,above,Vector2(-dims.x-gap,-dims.y-gap),Vector2(gap,gap)]
			if title=="白骨山": shifts=[below,above,left,right]
			if title=="三叉山": shifts=[right,above,below,Vector2(gap,-dims.y-gap),left]
			for shift in shifts:
				var candidate:=Rect2((p+shift).round(),dims)
				if not panel.encloses(candidate): continue
				if boxes.any(func(other:Rect2): return other.intersects(candidate)): continue
				box=candidate
				break
			if box.has_area(): break
		if not box.has_area(): continue
		var end:=p.clamp(box.position,box.end)
		draw_line(p,end,DEEP,2.5,true)
		draw_line(p,end,Color("fae6b8"),1.0,true)
		draw_style_box(_selected_box if hover_site==site else _label_box,box)
		draw_string(ThemeDB.fallback_font,box.position+Vector2(0,15),title,HORIZONTAL_ALIGNMENT_CENTER,dims.x,13,Color("ffe2a1"))
		boxes.append(box.grow(1))
		hit_labels.append({"rect":box,"site":site,"title":title})
		for pin in hit_points:
			if pin.site.id==id: pin.captioned=true

func _streets(boxes:Array[Rect2],labels:Array[Dictionary]) -> void:
	var unit:=chart.size.x/GameData.MAP_W
	for door in doors:
		var marked:bool=door.id==chosen.get("id","")
		if not marked and zoom<12.0: continue
		var muted:=filtered and not marked and not matches.has(door.id)
		var p:=_project(door.target/GameData.TILE)
		if not panel.grow(-3).has_point(p): continue
		var extent:=clampf(unit*4.6,12,68)
		var art:=PaintedArt.prop("house",door.id)
		var box:=PaintedArt.fit(art,Rect2(p-Vector2(extent*0.5,extent+3),Vector2.ONE*extent))
		var broken:bool=game.world.destruction.broken(door.id)
		# 只从已发现的门牌中取邻屋。淡色屋舍帮助对照街口，不进入筛选结果和点击区域。
		if muted:
			if not broken:
				draw_texture_rect(art,box,false,Color("bccac3a6"))
				nearby_facades+=1
			continue
		draw_texture_rect(art,box,false,Color("918b7e") if broken else Color.WHITE)
		draw_circle(p,4.4,DEEP)
		draw_circle(p,2.6,UIStyle.GOLD)
		if marked or hover_site.get("id","")==door.id: draw_arc(p,7,0,TAU,24,Color("fff1a4"),2.2,true)
		boxes.append(box.grow(1))
		hit_labels.append({"rect":box,"site":door})
		var item:={"at":p,"site":door}
		hit_points.append(item)
		if marked: labels.push_front(item)
		elif unit>=4.0: labels.append(item)

# 域名挪开人、街市与营地，保留各域相对方位。窄屏时仍可从上方工具栏进入图志。
func _label_anchor(center:Vector2,avoid:Array[Vector2]) -> Vector2:
	var best:=center
	var score:=INF
	for dy in [0,-20,20,-34,34]:
		for dx in [0,-30,30,-60,60]:
			var point:Vector2=center+Vector2(dx,dy)
			var box:=Rect2(point-Vector2(41,16),Vector2(82,32))
			if not panel.encloses(box) or not chart.encloses(box): continue
			var cost:=center.distance_to(point)
			for site in avoid:
				if box.grow(7).has_point(site): cost+=150.0
			if cost<score:
				score=cost
				best=point
	return best

func _margins(margin:float) -> void:
	var font:=ThemeDB.fallback_font
	var ink:=Color("bbab7b")
	for side in [-1,1]:
		var x:=chart.position.x*0.5 if side<0 else (chart.end.x+panel.size.x)*0.5
		var w:=minf(122,margin-12)
		var mid:=panel.size.y*0.50
		var atlas:=RegionArt.sprite(61 if side<0 else 17)
		var dims:=atlas.get_size()
		dims*=minf(w/dims.x,panel.size.y*0.31/dims.y)
		draw_texture_rect(atlas,Rect2(Vector2(x,mid-27)-Vector2(dims.x*0.5,dims.y),dims),false,Color("efe6ccdc"))
		var id:="west" if side<0 else "east"
		var label:String=WorldLore.REGIONS[id].wall
		draw_string(font,Vector2(x-w*0.5,mid+38),label,HORIZONTAL_ALIGNMENT_CENTER,w,14,ink)
		var foot:=panel.size.y-46
		draw_line(Vector2(x-w*0.40,foot-21),Vector2(x+w*0.40,foot-21),Color("d5ba7a73"),1,true)
		if side<0:
			var count:=Vector2i.ZERO
			for item:Vector2i in region_counts.values(): count+=item
			draw_string(font,Vector2(x-w/2,foot),"五域踏查",HORIZONTAL_ALIGNMENT_CENTER,w,14,UIStyle.INK)
			draw_string(font,Vector2(x-w/2,foot+24),"%d / %d"%[count.x,count.y],HORIZONTAL_ALIGNMENT_CENTER,w,18,UIStyle.GOLD)
		else:
			var ticks:=100 if chart.size.x>590 else 200
			var length:=ticks*chart.size.x/GameData.MAP_W
			var origin:=Vector2(x-length*0.5,foot+12)
			draw_string(font,Vector2(x-w/2,foot),"%d 步"%ticks,HORIZONTAL_ALIGNMENT_CENTER,w,14,UIStyle.INK)
			draw_line(origin,origin+Vector2(length,0),ink,2)
			for i in 3:
				var p:=origin+Vector2(i*length*0.5,0)
				draw_line(p-Vector2(0,4),p+Vector2(0,4),ink,1.5)

func _draw_path(path:PackedVector2Array,water:bool) -> void:
	var line:=PackedVector2Array()
	for p in path: line.append(_project(p))
	if line.size()<2: return
	if water:
		for i in range(1,line.size()):
			if line[i-1].is_equal_approx(line[i]): continue
			draw_dashed_line(line[i-1],line[i],Color("dcfffed6"),1.35,4,true)
	else:
		draw_polyline(line,Color("62473389"),2.5,true)
		draw_polyline(line,Color("ffe39ebd"),1.2,true)

func _tag(label:String,point:Vector2,boxes:Array[Rect2],important:bool) -> Rect2:
	var dims:=Vector2(13*label.length()+10,19)
	for offset in [Vector2(7,-10),Vector2(-dims.x-7,-10),Vector2(-dims.x*0.5,6),Vector2(-dims.x*0.5,-25)]:
		var rect:=Rect2((point+offset).round(),dims)
		if not panel.encloses(rect): continue
		var overlaps:=false
		for box in boxes:
			if rect.intersects(box): overlaps=true; break
		if overlaps: continue
		boxes.append(rect.grow(1))
		draw_rect(rect,Color("153338e5") if important else Color("0b2725c9"))
		draw_string(ThemeDB.fallback_font,rect.position+Vector2(0,14),label,HORIZONTAL_ALIGNMENT_CENTER,dims.x,13,Color("ffe19b") if important else Color("f5f2d7"))
		return rect
	return Rect2()

func _hover_point(site:Dictionary) -> void:
	if hover_site==site: return
	hover_site=site
	tooltip_text=site.name+" · 点击查看行路与标记" if not site.is_empty() else ""
	mouse_default_cursor_shape=CURSOR_POINTING_HAND if not site.is_empty() else CURSOR_ARROW
	queue_redraw()

func _gui_input(event:InputEvent) -> void:

	if not event is InputEventMouse: return
	var pixel:Vector2=event.position
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			zoom_at(1.3 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0/1.3,pixel)
			accept_event()
			return
		if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
			fit()
			accept_event()
			return
		if event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
			dragging=true
			pan_start=pixel
			pan_origin=focus
			moved=false
			accept_event()
			return
	if event is InputEventMouseMotion and dragging:
		if pixel.distance_to(pan_start)>4: moved=true
		if moved:
			focus=pan_origin-(pixel-pan_start)*bounds().size/chart.size
			_layout()
		return
	var click:=false
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		click=dragging and not moved
		dragging=false
		if moved: queue_redraw()
	for id:String in regions:
		if regions[id].has_point(pixel):
			_hover_point({})
			_hover(id)
			if click:
				_hover("")
				region_selected.emit(id)
				accept_event()
			return
	_hover("")
	for label in hit_labels:
		if not label.rect.has_point(pixel): continue
		_hover_point(label.site)
		if click:
			site_selected.emit(label.site)
			accept_event()
		return
	var near:={}
	var best:=10.0
	for pin in hit_points:
		var dist:=pixel.distance_to(pin.at)
		if dist<best:
			near=pin.site
			best=dist
	_hover_point(near)
	if click and not near.is_empty():
		site_selected.emit(near)
		accept_event()
