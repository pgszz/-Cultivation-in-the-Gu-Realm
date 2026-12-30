class_name StreetAtlas
extends RefCounted

## 山志街巷取实地的地面和陈设。只画固定地物，房屋和门前服务另由 WorldAtlas 根据本局状态覆盖。
const UNIT:=12
const TOWN_SIZE:=Vector2i(80,52)
const REGIONAL_TREES:={"east":RegionArt.PALM,"central":RegionArt.BLOSSOM,"north":RegionArt.FIR,"west":RegionArt.DATE_PALM}
var bounds:=Rect2i()
var texture:ImageTexture
var _details:Dictionary={}

static func centers() -> Dictionary:
	var origins:={"guyue":Vector2i(16,32),"bai":TerrainLayers.cell_at(GameData.BAI_VILLAGE),"xiong":TerrainLayers.cell_at(GameData.XIONG_VILLAGE)}
	for town in FiveRegions.TOWNS: origins[town]=FiveRegions.destination(town)
	return origins

func clear() -> void:
	texture=null
	bounds=Rect2i()

# 拖动时保留最近一幅，无需为鼠标途经的每个世界格重画。不会挤掉玩家视野的地面缓存。
func paint_view(canvas:Control,w:World,chart:Rect2,panel:Rect2,dragging:bool) -> bool:
	var unit:=chart.size.x/GameData.MAP_W
	if unit<11.5 or w.layer!=0: return false
	var from:=Vector2(GameData.MAP_MIN)+(panel.position-chart.position)/unit
	var size:=Vector2i((panel.size/unit).ceil())+Vector2i.ONE
	var view:=Rect2i(Vector2i(from.floor()),size).intersection(GameData.MAP_RECT)
	if not view.has_area() or view.get_area()>3800: return false
	if texture==null or not bounds.encloses(view):
		if dragging: return false
		bounds=view.grow(3).intersection(GameData.MAP_RECT)
		texture=ImageTexture.create_from_image(bake(w,bounds))
	var origin:=chart.position+Vector2(bounds.position-GameData.MAP_MIN)*unit
	canvas.draw_texture_rect(texture,Rect2(origin,Vector2(bounds.size)*unit),false,Color("e3dfcc"))
	return true

func _stamp(image:Image,frame:int,x:float,y:float,width:float) -> void:
	var pixels:=maxi(4,roundi(width*UNIT/32.0))
	var key:=Vector2i(frame,pixels)
	if not _details.has(key):
		var tex:=RegionArt.street_sprite(frame) if frame not in [-1,-2] else PaintedArt.sprite("scenery",1 if frame==-1 else 3)
		var detail:=tex.get_image()
		if detail.is_compressed(): detail.decompress()
		detail.convert(Image.FORMAT_RGBA8)
		detail.resize(pixels,maxi(3,roundi(pixels*float(detail.get_height())/detail.get_width())),Image.INTERPOLATE_LANCZOS)
		_details[key]=detail
	var patch:Image=_details[key]
	var foot:=Vector2i(roundi(x*UNIT-pixels*0.5),roundi(y*UNIT)-patch.get_height())
	image.blend_rect(patch,Rect2i(Vector2i.ZERO,patch.get_size()),foot)

func bake(w:World,area:Rect2i) -> Image:
	var dims:=area.size*GameData.TILE
	var image:=Image.create(dims.x,dims.y,false,Image.FORMAT_RGBA8)
	var base:=area.position*GameData.TILE
	var accents:=[]
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			w._paint_tile(image,x,y,base)
			var tile:=w.tile_at(x,y)
			if tile not in [GameData.T_TREE,GameData.T_ROCK]: continue
			var region:=FiveRegions.region_at(Vector2i(x,y))
			var frame:int=REGIONAL_TREES.get(region,-1)
			if tile==GameData.T_ROCK:
				frame=RegionArt.GOBI if region=="west" else -2
			elif region=="central" and (x+y)%3!=0: frame=RegionArt.PINE
			accents.append([frame,x-area.position.x+0.5,y-area.position.y+0.7,68 if tile==GameData.T_TREE else 36])
	image.resize(area.size.x*UNIT,area.size.y*UNIT,Image.INTERPOLATE_BILINEAR)
	for item in accents: _stamp(image,item[0],item[1],item[2],item[3])
	for district in SettlementData.DISTRICTS:
		if not area.grow(4).has_point(TerrainLayers.cell_at(district.pos)) and not Rect2(Vector2(base),Vector2(dims)).intersects(district.bounds): continue
		for offset in RegionArt.FLAG_OFFSETS:
			var flag:Vector2=(district.pos+offset-Vector2(base))/GameData.TILE
			_stamp(image,RegionArt.CLAN_FLAGS[district.id],flag.x,flag.y,48)
	for id:String in FiveRegions.TOWNS:
		var center:=FiveRegions.destination(id)
		if not area.grow(14).has_point(center): continue
		var p:=Vector2(center-area.position)+Vector2(0.5,0.5)
		for item in RegionArt.street_items(id):
			_stamp(image,item[0],p.x+item[1]/32.0,p.y+item[2]/32.0,item[3])
	return image
