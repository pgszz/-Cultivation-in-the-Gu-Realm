class_name ScrollAtlas
extends RefCounted

# 画卷只表示地貌。图标、路线和点击目标始终投影自已登记的世界坐标。
const BOUNDS:={"":GameData.MAP_RECT,"south":GameData.SOUTH_RECT,"north":GameData.NORTH_RECT,
	"central":GameData.CENTRAL_RECT,"west":GameData.WEST_RECT,"east":GameData.EAST_RECT}
const ATLAS:={
	"south":preload("res://assets/landscape/maps/south.png"),
	"north":preload("res://assets/landscape/maps/north.png"),
	"west":preload("res://assets/landscape/maps/west.png"),
	"east":preload("res://assets/landscape/maps/east.png"),
	"central":preload("res://assets/landscape/maps/central.png")}
const INK:=Color("203531")
const PAPER:=Color("ffedc5")
const SEAL:=Color("a73724")
const GOLD:=Color("edcb86")
const PINS:={"camp":Color("b3721f"),"market":Color("a33a22"),"visited":Color("2b8069"),"place":Color("265f72")}
const FEATURED:=["c_tianti","e_qi","w_zendu","icefield","c_longhu","e_rainbow","n_yin","s_trade","e_sail","w_shalang","ge_camp","shangliang","yueya"]
const AREA_AT:={"north":Vector2(0.48,0.17),"central":Vector2(0.46,0.455),"south":Vector2(0.51,0.785),
	"west":Vector2(0.162,0.45),"east":Vector2(0.836,0.475)}
var brush:=SystemFont.new()
var blocked:Array[Rect2]=[]
var label:=UIStyle.box(Color("f7e7c7ec"),Color("855e389a"),2)
var active:=UIStyle.box(Color("193e38f9"),GOLD,2)
var seal_box:=UIStyle.box(SEAL,Color("ffe5aa"),2)
var scroll:=UIStyle.box(Color("f9e6baf4"),Color("765436"),1)

func _init() -> void:
	brush.font_names=PackedStringArray(["KaiTi","STKaiti","Noto Serif CJK SC","SimSun"])
	for style in [label,active,seal_box,scroll]:
		style.set_content_margin_all(0)
		style.shadow_color=Color("32220950")
		style.shadow_offset=Vector2(1,2)
		style.shadow_size=2

func _free(box:Rect2) -> bool:
	for other in blocked:
		if other.intersects(box): return false
	return true

func paint(v:Control) -> void:
	blocked.clear()
	v.regions.clear()
	v.hit_labels.clear()
	v.hit_points.clear()
	var area:String=v.territory
	var picture:Texture2D=ATLAS.get(area,PaintedArt.ATLAS)
	v.draw_rect(Rect2(Vector2.ZERO,v.size),Color("e3c99f"))
	if picture!=null: v.draw_texture_rect(picture,v.page,false)
	if v.game==null: return
	if v.routes:
		_roads(v,v.land_paths,false)
		_roads(v,v.sea_paths,true)
	var rose:=Vector2(v.size.x-43,45)
	blocked.append(Rect2(rose-Vector2(39,42),Vector2(78,81)))
	# 题签兼作图志入口。放大后收起全图题签，让出查路的空间。
	if area.is_empty() and v.zoom<1.6:
		for id:String in AREA_AT:
			var center:Vector2=v.page.position+v.page.size*AREA_AT[id]
			var r:=Rect2((center-Vector2(18,38)).round(),Vector2(36,76))
			if v.panel.encloses(r): _ribbon(v,id,r)
	elif not area.is_empty():
		_ribbon(v,area,Rect2(18,16,41,85))
	var origin:=MapPlaces.origin(v.game)/GameData.TILE
	var here:Vector2=v._project(origin)
	var on_page:bool=v.game.world.layer==0 and v.bounds().has_point(origin) and v.panel.grow(-5).has_point(here)
	if on_page: blocked.append(Rect2(here-Vector2(9,9),Vector2(18,18)))
	var goal:Vector2=v._project(v.game.waypoint/GameData.TILE)
	var flagged:bool=v.game.waypoint_layer==0 and v.game.waypoint!=Vector2.ZERO and v.bounds().has_point(v.game.waypoint/GameData.TILE) and v.panel.grow(-3).has_point(goal)
	if flagged: blocked.append(Rect2(goal-Vector2(4,20),Vector2(20,22)))
	_points(v)
	if on_page:
		v.draw_circle(here,8,Color("12313285"),true,-1,true)
		v.draw_circle(here,6,Color("fff6cb"),true,-1,true)
		v.draw_circle(here,4,Color("078584"),true,-1,true)
		v.draw_line(here-Vector2(0,11),here-Vector2(0,6),INK,1.5,true)
		v.draw_line(here+Vector2(0,6),here+Vector2(0,11),INK,1.5,true)
	if flagged:
		v.draw_line(goal,goal-Vector2(0,20),INK,2.5,true)
		v.draw_colored_polygon(PackedVector2Array([goal-Vector2(0,20),goal+Vector2(15,-15),goal-Vector2(0,10)]),SEAL)
	_compass(v,rose)
	var frame:Rect2=v.panel.grow(-4)
	v.draw_rect(frame,Color("805831ad"),false,1)
	for x:float in [frame.position.x,frame.end.x]:
		for y:float in [frame.position.y,frame.end.y]:
			var p:=Vector2(x,y)
			var d:Vector2=(v.panel.get_center()-p).sign()
			v.draw_polyline(PackedVector2Array([p+d*Vector2(26,0),p+d*Vector2(9,0),p+d*Vector2(9,9),p+d*Vector2(0,9),p+d*Vector2(0,26)]),Color("70502c"),1.6,true)

func _ribbon(v:Control,id:String,rect:Rect2) -> void:
	var name_text:String=WorldLore.REGIONS[id].name
	var hot:bool=v.hovered==id or v.selected==id
	v.regions[id]=rect
	blocked.append(rect.grow(5))
	v.draw_style_box(active if hot else scroll,rect)
	v.draw_rect(rect.grow(-3),Color("dfbc77ae") if hot else Color("a1774694"),false,1)
	for i in name_text.length():
		var p:=rect.position+Vector2(0,rect.size.y*(0.333+i*0.286))
		v.draw_string(brush,p,name_text[i],HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,21 if rect.size.x>36 else 19,PAPER if hot else INK)
	var seal:=Rect2(rect.get_center().x-7,rect.end.y-22,14,14)
	v.draw_style_box(seal_box,seal)
	v.draw_string(brush,seal.position+Vector2(0,11),"志",HORIZONTAL_ALIGNMENT_CENTER,14,11,PAPER)

func _compass(v:Control,o:Vector2) -> void:
	v.draw_circle(o,29,Color("f9e9bfcb"),true,-1,true)
	for radius in [19,24,28]:
		v.draw_arc(o,radius,0,TAU,56,Color("76542dd4"),1.0,true)
	for i in 32:
		var d:=Vector2.UP.rotated(i*TAU/32.0)
		v.draw_line(o+d*24,o+d*(19 if i%4==0 else 22),INK,0.85,true)
	for i in 4:
		var d:=Vector2.UP.rotated(i*PI*0.5)
		var side:=d.orthogonal()*4
		var tip:=o+d*(26.0 if i==0 else 19.0)
		v.draw_colored_polygon(PackedVector2Array([o,tip,o+side]),SEAL if i==0 else INK)
		v.draw_colored_polygon(PackedVector2Array([o,tip,o-side]),Color("ca9848") if i==0 else Color("957447"))
	v.draw_circle(o,2.7,GOLD,true,-1,true)
	v.draw_string_outline(brush,o-Vector2(12,28),"北",HORIZONTAL_ALIGNMENT_CENTER,24,14,3,PAPER)
	v.draw_string(brush,o-Vector2(12,28),"北",HORIZONTAL_ALIGNMENT_CENTER,24,14,INK)

func _roads(v:Control,paths:Array[PackedVector2Array],water:bool) -> void:
	var limit:Rect2=v.bounds()
	var box:=PackedVector2Array([limit.position,Vector2(limit.end.x,limit.position.y),limit.end,Vector2(limit.position.x,limit.end.y)])
	for path in paths:
		if path.size()<2: continue
		for section in Geometry2D.intersect_polyline_with_polygon(path,box):
			var line:=PackedVector2Array()
			for step in section: line.append(v._project(step))
			if line.size()<2: continue
			if water:
				for i in range(1,line.size()):
					if line[i-1].distance_to(line[i])<0.1: continue
					v.draw_dashed_line(line[i-1],line[i],Color("154d56bb"),1.5,5,true)
			else:
				# 全图商路密集，保留沿途节点，收细长线以露出山水。
				var wide:bool=not v.territory.is_empty() or v.zoom>1.5
				v.draw_polyline(line,Color("fff1c954"),1.7 if wide else 1.15,true)
				for i in range(1,line.size()):
					if line[i-1].distance_to(line[i])<0.1: continue
					v.draw_dashed_line(line[i-1],line[i],Color("8a3c21bb") if wide else Color("742e1882"),1.1 if wide else 0.88,4.0,true)

func _points(v:Control) -> void:
	var featured:Array[Dictionary]=[]
	var rest:Array[Dictionary]=[]
	var fine:bool=not v.territory.is_empty() or v.zoom>1.55
	var search:bool=v.filtered and v.matches.size()<=20
	for site:Dictionary in v.placed.values():
		var id:String=site.id
		var marked:bool=v.chosen.get("id","")==id or v.hover_site.get("id","")==id
		if v.filtered and not v.matches.has(id) and not marked: continue
		var anchored:bool=v.captions.has(id)
		if site.has("house") and not (marked or anchored or (v.filtered and v.matches.has(id))): continue
		var cell:Vector2=site.target/GameData.TILE if site.has("house") else Vector2(site.pos)+Vector2(0.5,0.5)
		if not v.bounds().has_point(cell): continue
		var p:Vector2=v._project(cell)
		if not v.panel.grow(-7).has_point(p): continue
		var major:bool=FiveRegions.TOWNS.has(id) or id=="shangliang"
		var main:bool=anchored or id in FEATURED or marked or search
		if not (fine or main or major or v.filtered): continue
		var pin:={"site":site,"at":p,"main":main,"market":major,"hot":marked}
		if marked: featured.push_front(pin)
		elif main: featured.append(pin)
		else: rest.append(pin)
	var labels:Array[Dictionary]=[]
	for pin:Dictionary in featured+rest:
		var site:Dictionary=pin.site
		var p:Vector2=pin.at
		var radius:=5.6 if pin.main or pin.market else 3.4
		var area:=Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2)
		if not _free(area) and not pin.hot: continue
		blocked.append(area.grow(2.0))
		var key:="market" if pin.market else ("camp" if site.kind=="camp" else "place")
		if v.game.visited_sites.has(site.id): key="visited"
		var ink:Color=PINS[key]
		if pin.market or pin.main:
			var diamond:=PackedVector2Array([p+Vector2.UP*6,p+Vector2.RIGHT*6,p+Vector2.DOWN*6,p+Vector2.LEFT*6,p+Vector2.UP*6])
			v.draw_polyline(diamond,INK,3,true)
			v.draw_colored_polygon(diamond.slice(0,4),ink)
			v.draw_polyline(diamond,PAPER,1.4,true)
			v.draw_circle(p,1.6,PAPER,true,-1,true)
		else:
			v.draw_circle(p,radius,INK,true,-1,true)
			v.draw_circle(p,radius-0.7,PAPER,true,-1,true)
			v.draw_circle(p,radius-1.5,ink,true,-1,true)
		if pin.hot: v.draw_arc(p,10,0,TAU,28,SEAL,2.0,true)
		v.hit_points.append(pin)
		if pin.main or (fine and (pin.market or site.kind=="camp" or v.zoom>=1.6)): labels.append(pin)
	for pin in labels: _name_tag(v,pin)

func _name_tag(v:Control,pin:Dictionary) -> void:
	var title:String=v.captions.get(pin.site.id,pin.site.name.get_slice(" · ",0))
	if pin.site.has("house") and not v.captions.has(pin.site.id): title=pin.site.name.get_slice(" · ",1) if " · " in pin.site.name else pin.site.name
	var p:Vector2=pin.at
	var face:Font=ThemeDB.fallback_font if pin.hot else brush
	var size:=17 if pin.hot else 14
	var extent:=Vector2(ceilf(face.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x)+16,27 if pin.hot else 21)
	var gap:=14.0 if pin.hot else 10.0
	var shifts:=[Vector2(gap,-extent.y/2),Vector2(-extent.x-gap,-extent.y/2),Vector2(-extent.x/2,gap),
		Vector2(-extent.x/2,-extent.y-gap),Vector2(gap,gap),Vector2(-extent.x-gap,-extent.y-gap),
		Vector2(gap,-extent.y-gap),Vector2(-extent.x-gap,gap)]
	for shift in shifts:
		var r:=Rect2((p+shift).round(),extent)
		if not v.panel.grow(-6).encloses(r) or not _free(r): continue
		blocked.append(r.grow(2))
		if pin.hot:
			var end:=p.clamp(r.position,r.end)
			v.draw_line(p+p.direction_to(end)*9,end,SEAL,1.8,true)
		v.draw_style_box(active if pin.hot else label,r)
		v.draw_string(face,r.position+Vector2(0,20 if pin.hot else 15),title,HORIZONTAL_ALIGNMENT_CENTER,extent.x,size,PAPER if pin.hot else INK)
		v.hit_labels.append({"site":pin.site,"rect":r,"title":title})
		return
