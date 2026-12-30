class_name NorthernPlainsMap
extends Control

## 印出地貌和行路示意。只读生成时的草场分区，不读取角色迷雾、个人图钉或可破坏物件。
signal picked(id:String)
const Data := preload("res://scripts/data/NorthernPlainsData.gd")
const UNDER := Color("101e20")
const MARK := Color("ffdf94")
const MINT := Color("a7e1ce")
var selected:="yueya"
var boxes:Dictionary={}
var traveler:=Vector2i.MAX
var visited:Dictionary={}
var _paper:ImageTexture
var _normal:=UIStyle.box(Color("102826ee"),Color("98aca08f"),4)
var _active:=UIStyle.box(Color("f3d397"),Color("ffe8ad"),4)
var _hover:=""

func _ready() -> void:
	custom_minimum_size=Vector2(405,258)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	clip_contents=true
	mouse_exited.connect(func(): _hover=""; queue_redraw())

func prepare(terrain:NorthTerrain) -> void:
	if _paper!=null or terrain.biomes.is_empty(): return
	var sheet:=Image.create(Data.SIZE.x/2,Data.SIZE.y/2,false,Image.FORMAT_RGB8)
	var noise:=FastNoiseLite.new()
	noise.seed=956
	noise.frequency=0.043
	for y in sheet.get_height():
		for x in sheet.get_width():
			var code:=terrain.biomes[y*2*Data.SIZE.x+x*2]
			var c:Color=NorthTerrain.INK[code]
			var grain:=noise.get_noise_2d(x,y)*0.14+0.03*sin(x*1.6+y*3.1)
			c=c.lerp(Color("15352f"),0.42+grain)
			if NorthTerrain.in_lake(x*2,y*2):
				c=Color("286578").lightened(grain+0.08)
				if not NorthTerrain.in_lake(x*2,y*2-4) or not NorthTerrain.in_lake(x*2,y*2+4): c=Color("95caca")
			sheet.set_pixel(x,y,c)
	_paper=ImageTexture.create_from_image(sheet)
	queue_redraw()

func point(cell:Vector2) -> Vector2:
	return Vector2(18,21)+cell/Vector2(Data.SIZE)*(size-Vector2(36,52))

func _draw() -> void:
	var font:=ThemeDB.fallback_font
	var bounds:=Rect2(Vector2.ZERO,size)
	draw_rect(bounds,Color("445c43"))
	if _paper!=null: draw_texture_rect(_paper,Rect2(point(Vector2.ZERO),size-Vector2(36,52)),false)
	for i in range(1,8):
		var x:=point(Vector2(144*i,0)).x
		draw_line(Vector2(x,21),Vector2(x,size.y-31),Color("cdf2c319"),1)
	for i in range(1,4):
		var y:=point(Vector2(0,112*i)).y
		draw_line(Vector2(18,y),Vector2(size.x-18,y),Color("cdf2c319"),1)
	# 山脊和车道与实地共用控制点，略去逐格弯道。
	for ridge in NorthTerrain.RIDGES:
		for j in range(-2,3):
			var shift:float=j*ridge[1].x*0.32
			var p:=point(ridge[0]+Vector2(shift,shift*ridge[2]))
			var h:=11.0-absf(j)*2
			draw_colored_polygon(PackedVector2Array([p+Vector2(-h,3),p-Vector2(0,h),p+Vector2(h,3)]),Color("334438"))
			draw_polyline(PackedVector2Array([p+Vector2(-h,3),p-Vector2(0,h),p+Vector2(h*0.45,-h*0.4)]),Color("dfd8abbe"),1.6,true)
	for route in Data.TRAILS:
		for i in range(1,route.size()):
			var a:=point(Data.point(route[i-1]))
			var b:=point(Data.point(route[i]))
			draw_line(a,b,Color("223629b0"),4.0,true)
			draw_dashed_line(a,b,Color("ead8a5"),1.6,5.0)
	for id in NorthTerrain.GATES:
		var target:=point(Data.SITES[id].at)
		var base:=Vector2(target.x,size.y-23)
		draw_dashed_line(target,base,Color("ead8a5"),1.6,5)
		var label:String="↓ 经中洲至"+SouthernBorderData.site(NorthTerrain.GATES[id]).name
		draw_string(font,base+Vector2(-70,15),label,HORIZONTAL_ALIGNMENT_CENTER,140,13,Color("fff2c9"))
	draw_string(font,Vector2(10,16),"↑ 北",HORIZONTAL_ALIGNMENT_LEFT,-1,13,MARK)
	draw_string(font,Vector2(size.x-165,16),"山川方位 · 游戏缩尺",HORIZONTAL_ALIGNMENT_RIGHT,155,13,Color("e2e4cf"))
	draw_rect(bounds.grow(-1),Color("baa774"),false,1.5)
	boxes.clear()
	for id:String in Data.SITES:
		var entry:Dictionary=Data.SITES[id]
		var pos:=point(entry.at)
		var is_active:=id==selected
		var ink:=MARK if is_active or _hover==id else MINT
		var title:String=entry.name.trim_prefix("北原").trim_suffix("行营").trim_suffix("柳坡")
		var font_size:=15 if size.x>=630 else 13
		var w:=ceilf(font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)+16
		var r:=Rect2(Vector2(clampf(pos.x-w*0.5,3,size.x-w-3),pos.y+9),Vector2(w,24))
		if id in ["willow","caofu","yutian","cong_valley","stone_forest"]: r.position.y=pos.y-33
		boxes[id]=r
		draw_line(pos,Vector2(pos.x,r.get_center().y),UNDER,2.0)
		draw_circle(pos,6,UNDER)
		if entry.kind=="camp":
			draw_colored_polygon(PackedVector2Array([pos+Vector2(-5,3),pos-Vector2(0,5),pos+Vector2(5,3)]),MARK)
		else: draw_circle(pos,3.2,ink)
		if is_active: draw_arc(pos,9,0,TAU,24,MARK,2,true)
		draw_style_box(_active if is_active else _normal,r)
		draw_string(font,r.position+Vector2(0,17),title,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,font_size,UNDER if is_active else (MARK if id==_hover else UIStyle.INK))
		if visited.has(id):
			var corner:=r.position+Vector2(4,4)
			draw_circle(corner,3.2,UNDER)
			draw_circle(corner,2.1,MINT)
	if Rect2i(Vector2i.ZERO,Data.SIZE).has_point(traveler):
		var p:=point(traveler)
		draw_arc(p,7,0,TAU,24,UNDER,4,true)
		draw_arc(p,7,0,TAU,24,Color("65faff"),2,true)

func hit(pos:Vector2) -> String:
	for id:String in boxes:
		if boxes[id].has_point(pos) or point(Data.SITES[id].at).distance_to(pos)<9: return id
	return ""

func _gui_input(event:InputEvent) -> void:
	if event is InputEventMouseMotion:
		var id:=hit(event.position)
		if id!=_hover:
			_hover=id
			mouse_default_cursor_shape=CURSOR_POINTING_HAND if id!="" else CURSOR_ARROW
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var id:=hit(event.position)
		if id!="":
			picked.emit(id)
			accept_event()
