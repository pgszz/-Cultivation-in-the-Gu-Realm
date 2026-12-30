class_name BridgeArt
extends RefCounted

## 桥面仅在生成地表块时烘焙，水上的梁、桩和护栏由 CrossingDetails 单独排布。
const SOURCE:=preload("res://assets/regions/wood_planks.jpg")
const SPAN:=GameData.TILE
const ROW:=GameData.MAP_W
var north:Image
var east:Image
var pier:Image
var pier_east:Image

func _prepare() -> void:
	# 取十块完整木板。板缝以地图坐标对齐，竖桥和横桥的木纹相互垂直。
	north=LandscapeArt.CROSSING.get_image().get_region(Rect2i(350,31,251,247))
	north.convert(Image.FORMAT_RGB8)
	north.resize(64,64,Image.INTERPOLATE_LANCZOS)
	north.convert(Image.FORMAT_RGBA8)
	east=north.duplicate()
	east.rotate_90(CLOCKWISE)
	# 东海宽栈道用更长的海船木板。
	pier=SOURCE.get_image()
	pier.convert(Image.FORMAT_RGBA8)
	pier.resize(128,64,Image.INTERPOLATE_LANCZOS)
	pier_east=pier.duplicate()
	pier_east.rotate_90(CLOCKWISE)

# 比较附近三格内桥面两轴的延伸长度，斜路由相连的拐角铺出。每个外侧边都独立判断。
static func eastbound(bridges:Dictionary,index:int) -> bool:
	var horizontal:=0
	var vertical:=0
	for step in [-3,-2,-1,1,2,3]:
		if bridges.has(index+step): horizontal+=1
		if bridges.has(index+step*ROW): vertical+=1
	return horizontal>vertical

func paint(image:Image,p:Vector2i,x:int,y:int,bridges:Dictionary) -> void:
	if north==null: _prepare()
	var i:=GameData.surface_index(x,y)
	var along:=eastbound(bridges,i)
	var deck:=east if along else north
	if GameData.EAST_RECT.has_point(Vector2i(x,y)): deck=pier_east if along else pier
	var cell:=Rect2i(posmod(x*SPAN,deck.get_width()),posmod(y*SPAN,deck.get_height()),SPAN,SPAN)
	image.blit_rect(deck,cell,p)
