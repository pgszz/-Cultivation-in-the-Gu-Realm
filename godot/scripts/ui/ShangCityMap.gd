class_name ShangCityMap
extends Control

## 五栋商楼和南门按城中原坐标投影，使用街面着色器和门前同款插图。
signal selected(id:String)
var city:ShangCity
var targets:Dictionary={}
var hover:=""
var _ground:TextureRect
var text_scale:=1.0

func _ready() -> void:
	custom_minimum_size=Vector2(490,396)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	_ground=TextureRect.new()
	_ground.show_behind_parent=true
	_ground.mouse_filter=MOUSE_FILTER_IGNORE
	_ground.texture=city.ground.texture
	_ground.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ground.texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED
	_ground.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_ground.material=city.ground.material
	add_child(_ground)
	UIStyle.fill(_ground)
	mouse_exited.connect(_hover.bind(""))

func _hover(id:String) -> void:
	if hover==id: return
	hover=id
	mouse_default_cursor_shape=CURSOR_ARROW if id=="" else CURSOR_POINTING_HAND
	tooltip_text="" if id=="" else ShangCityData.place_name(id)+" · "+ShangCityData.SERVICES[id]
	queue_redraw()

func _gui_input(event:InputEvent) -> void:
	if not (event is InputEventMouseMotion or event is InputEventMouseButton): return
	var id:=""
	for key:String in targets:
		if targets[key].has_point(event.position):
			id=key
			break
	_hover(id)
	if id!="" and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		selected.emit(id)

static func _project(point:Vector2,box:Rect2) -> Vector2:
	return box.position+(point-ShangCityData.ORIGIN)/ShangCityData.SIZE*box.size

static func _walk(c:CanvasItem,city_ref:ShangCity,box:Rect2,mini:bool) -> void:
	if not city_ref.active: return
	var route:=city_ref.route()
	if route.size()>1 and route[0].distance_to(route[-1])>4:
		var line:=PackedVector2Array()
		for p in route: line.append(_project(p,box))
		c.draw_polyline(line,Color("493315"),2.8 if mini else 6.0,true)
		c.draw_polyline(line,Color("ffdf83"),1.4 if mini else 3.0,true)
	var here:=_project(city_ref.game.player.position,box)
	var radius:=3.3 if mini else 5.8
	c.draw_circle(here,radius+2,Color("092626"))
	c.draw_circle(here,radius,Color("b2ffdd"))
	c.draw_circle(here,radius*0.55,Color.WHITE)

static func miniature(c:CanvasItem,city_ref:ShangCity,box:Rect2) -> void:
	c.draw_rect(box,Color("3b493f"))
	var fac:=box.size/ShangCityData.SIZE
	c.draw_rect(Rect2(box.position,Vector2(box.size.x,340*fac.y)),Color("223836"))
	for road:Rect2 in [Rect2(930,340,130,1010),Rect2(90,600,980,120),Rect2(90,1050,1810,120),Rect2(370,610,120,510),Rect2(740,500,120,620),ShangCityData.ARENA]:
		c.draw_rect(Rect2(box.position+road.position*fac,road.size*fac),Color("646c58"))
	for id:String in ShangCityData.SERVICES:
		var point:=ShangCityData.GATE if id=="gate" else Vector2(ShangCityData.building(id).pos)
		var at:=box.position+point*fac
		var art:=ShangCityData.illustration(id)
		var broken:bool=id!="gate" and city_ref.game.world.destruction.broken("shang:"+id)
		if broken: art=PaintedArt.ruin("house")
		if city_ref.guide==id: c.draw_arc(at,10,0,TAU,24,UIStyle.GOLD,1.5,true)
		c.draw_texture_rect(art,PaintedArt.fit(art,Rect2(at-Vector2(10,12),Vector2(20,18))),false,UIStyle.RED if broken else Color.WHITE)
	_walk(c,city_ref,box,true)

func _letter(font:Font,where:Vector2,caption:String,width:float,height:int,ink:Color) -> void:
	# 导出附图时，在实际像素尺寸生成字形，避免放大小字号的缓存字形。
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE/text_scale)
	draw_string(font,where*text_scale,caption,HORIZONTAL_ALIGNMENT_CENTER,width*text_scale,roundi(height*text_scale),ink)
	draw_set_transform(Vector2.ZERO)

func _tag(font:Font,box:Rect2,caption:String,ink:Color,selected_now:bool=false) -> void:
	var edge:=UIStyle.GOLD if selected_now else Color("907b59")
	var fill:=Color("4a351b") if selected_now else Color("0b2423f2")
	draw_style_box(UIStyle.box(fill,edge,5),box)
	_letter(font,box.position+Vector2(0,19),caption,box.size.x,15,ink)

func _draw() -> void:
	var font:=ThemeDB.fallback_font
	var unit:=size/ShangCityData.SIZE
	var height:=size.y*360.0/ShangCityData.SIZE.y
	var pano:=city.panorama
	draw_texture_rect_region(pano,Rect2(0,0,size.x,height),Rect2(0,pano.get_height()*0.3,pano.get_width(),pano.get_width()*0.18))
	draw_rect(Rect2(Vector2.ZERO,size),Color("0c211d4a"))
	var arena:=Rect2(ShangCityData.ARENA.position*unit,ShangCityData.ARENA.size*unit)
	draw_rect(arena,Color("e1c08a"),false,2)
	draw_arc(arena.get_center(),minf(arena.size.x,arena.size.y)*0.33,0,TAU,56,Color("634c32"),2,true)
	_letter(font,arena.get_center()+Vector2(-50,6),"演武坪",100,16,Color("392716"))
	for prop in ShangCityData.DECORATIONS:
		var sprite:=RegionArt.sprite(prop[0])
		var dim:Vector2=sprite.get_size()*unit.y*int(prop[2])/sprite.get_width()
		draw_texture_rect(sprite,Rect2(prop[1]*unit-Vector2(dim.x/2,dim.y),dim),false)
	_tag(font,Rect2(10,10,156,27),"商量山  ·  外城商区",UIStyle.GOLD)
	_tag(font,Rect2(size.x-66,10,56,27),"北 ↑",UIStyle.INK)
	targets.clear()
	for id:String in ShangCityData.SERVICES:
		var point:=ShangCityData.GATE if id=="gate" else Vector2(ShangCityData.building(id).pos)
		var at:=point*unit
		var selected_now:=id==hover or id==city.guide
		var broken:bool=id!="gate" and city.game.world.destruction.broken("shang:"+id)
		var art:=PaintedArt.ruin("house") if broken else ShangCityData.illustration(id)
		var extent:=Vector2(minf(size.x*0.146,120),minf(size.y*0.22,108))
		var bounds:=Rect2(at-Vector2(extent.x*0.5,extent.y),extent)
		var caption:=ShangCityData.place_name(id)
		var w:=maxf(80,font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+18)
		var label:=Rect2(at+Vector2(-w*0.5,3),Vector2(w,27))
		# 玩家到店时常站在门下方，文字放在屋檐外侧，避开角色圆点。
		if id in ["inn","stones"]: label.position=at-Vector2(extent.x*0.45+w,extent.y*0.83 if id=="inn" else 27.0)
		elif id=="gate": label.position=at+Vector2(unit.x*248,-33)
		elif id in ["arena","market"]: label.position=at+Vector2(extent.x*0.46,-extent.y*0.72)
		else: label.position=at+Vector2(extent.x*0.44,-27)
		label.position.x=clampf(label.position.x,5,size.x-w-5)
		targets[id]=bounds.merge(label)
		if selected_now:
			draw_style_box(UIStyle.box(Color("ffda8252"),UIStyle.GOLD,6),bounds.grow(2))
		draw_texture_rect(art,PaintedArt.fit(art,bounds),false,Color("ffac9c") if broken else Color.WHITE)
		_tag(font,label,caption,UIStyle.RED if broken else UIStyle.GOLD if selected_now else UIStyle.INK,selected_now)
	_walk(self,city,Rect2(Vector2.ZERO,size),false)
	draw_rect(Rect2(Vector2.ZERO,size),Color("ac9466"),false,1)
