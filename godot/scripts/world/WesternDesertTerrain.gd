class_name WesternDesertTerrain
extends RefCounted

## 单独的缩尺地理志。每格一份地貌、高度和道路，渲染与查路共用，不读写 World。
const Data := preload("res://scripts/data/WesternDesertData.gd")
const W := Data.SIZE.x
const H := Data.SIZE.y
enum { SAND, GHOST, FALCON, WAVES, GOBI, STATUES, TREMOR, SHIFT, WOLF, RIDGE, GROVE, PINE, REEDS, GRASS, COTTON, LAKE }
const INK := [
	Color("d69e5d"),Color("536966"),Color("c5874c"),Color("efdbac"),Color("987766"),
	Color("b06840"),Color("e7af63"),Color("ca894c"),Color("bc7743"),Color("f4c66c"),Color("759756"),
	Color("426e50"),Color("4d8162"),Color("ba4e2f"),Color("d9b670"),Color("267e8a"),
]
# 两座有隶属关系的绿洲分别落在风隼和翻天沙区。椭圆外缘随风纹扰动。
const BASINS := {
	"qinggui":[GHOST,Vector2(107,65)],"fengsun":[FALCON,Vector2(140,70)],
	"fantian":[WAVES,Vector2(148,95)],"jueyin":[GOBI,Vector2(101,38)],
	"wanxiang":[STATUES,Vector2(109,61)],"zhendang":[TREMOR,Vector2(96,54)],
	"langmo":[WOLF,Vector2(158,79)],"yiwei":[SHIFT,Vector2(83,62)],
}
const OASES := {
	"shajing":[GROVE,Vector2(43,29)],"tianlu":[REEDS,Vector2(45,33)],
	"gaosong":[PINE,Vector2(25,17)],"baoyue":[GROVE,Vector2(29,20)],
	"shalang":[GROVE,Vector2(53,37)],
}
var surface:=PackedByteArray()
var elevation:=PackedFloat32Array()
var roads:=PackedByteArray()
var paths:Array[PackedVector2Array]=[]
var network:=AStar2D.new()
var image:Image

static func _crest(x:int) -> float:
	var dx:=x-Data.SITES.zendu.pos.x
	return Data.SITES.zendu.pos.y+15.0*sin(dx*0.016)+5.0*sin(dx*0.042)

static func ridge_y(x:int) -> int:
	return roundi(_crest(x))

static func index(p:Vector2i) -> int:
	return p.y*W+p.x

func generate() -> void:
	var noise:=FastNoiseLite.new()
	noise.seed=41297
	noise.frequency=0.038
	noise.fractal_octaves=4
	surface.resize(W*H)
	surface.fill(SAND)
	elevation.resize(W*H)
	roads.resize(W*H)
	roads.fill(0)
	paths.clear()
	network.clear()
	for zones in [BASINS,OASES]:
		for id:String in zones:
			var zone:Array=zones[id]
			_patch(noise,Data.SITES[id].pos,zone[1],zone[0])
	var lake:Vector2i=Data.SITES.tianlu.pos+Vector2i(-12,0)
	_patch(noise,lake,Vector2(10,13),LAKE)
	var village:Vector2i=Data.SITES.han.pos
	_patch(noise,village+Vector2i(5,2),Vector2(7,10),GRASS)
	for dx in range(-17,-5):
		for dy in range(3,10):
			surface[index(village+Vector2i(dx,dy))]=COTTON
	# 迁徙带优先级最高。不会被绿洲、戈壁、沙雕或湖水截断。
	for x in W:
		var y:=ridge_y(x)
		for dy in range(-8,9): surface[(y+dy)*W+x]=RIDGE
	_relief(noise)
	_routes()
	_paint(noise)

func _patch(noise:FastNoiseLite,origin:Vector2i,radii:Vector2,kind:int) -> void:
	var span:=Vector2i((radii*1.18).ceil())
	var area:=Rect2i(origin-span,span*2+Vector2i.ONE).intersection(Rect2i(Vector2i.ZERO,Data.SIZE))
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var distance:=(Vector2(x-origin.x,y-origin.y)/radii).length_squared()
			if distance<1.0+noise.get_noise_2d(x,y)*0.32:
				surface[y*W+x]=kind

func _relief(noise:FastNoiseLite) -> void:
	for y in H:
		for x in W:
			var idx:=y*W+x
			var kind:=surface[idx]
			var n:=noise.get_noise_2d(x,y)
			var a:=x*0.18+y*0.34+n*2.4+sin(x*0.073)*1.4
			var h:=sin(a)+n*2.0
			match kind:
				GHOST: h=n*4.4+0.7*sin(a)
				FALCON: h=sin(x*0.35+y*0.16+n*2)*1.4+n
				WAVES: h=absf(sin(a*0.52))*3.0+n
				GOBI: h=floorf(n*5.0)*0.85
				STATUES: h=pow(maxf(noise.get_noise_2d(x*4,y*4)+0.3,0),3)*5
				TREMOR: h=sin(Vector2(x,y).distance_to(Data.SITES.zhendang.pos)*0.43+n)+n
				SHIFT: h=sin(a+floorf(n*4))+n
				RIDGE: h=cos((y-_crest(x))*0.36)*1.6+sin(x*0.24+y*0.14)*0.8
				COTTON: h=0.0
				GROVE,PINE,REEDS,GRASS: h=noise.get_noise_2d(x*6,y*6)*1.4
				LAKE: h=-1
			elevation[idx]=h

# 先在有代价的地形上铺路，再从实际铺好的格点建图。交叉路口可换道，湖水不可经过。
func _routes() -> void:
	var ground:=AStarGrid2D.new()
	ground.region=Rect2i(Vector2i.ZERO,Data.SIZE)
	ground.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	ground.update()
	for y in H:
		for x in W:
			var cell:=Vector2i(x,y)
			var idx:=index(cell)
			if surface[idx]==LAKE:
				ground.set_point_solid(cell)
				continue
			var rough:=absf(elevation[idx]-elevation[idx-1]) if x>0 else 0.0
			if y>0: rough+=absf(elevation[idx]-elevation[idx-W])
			ground.set_point_weight_scale(cell,1.0+rough*0.7+maxf(0,elevation[idx])*0.45)
	for link in Data.LINKS:
		var line:=ground.get_id_path(Data.SITES[link[0]].pos,Data.SITES[link[1]].pos)
		var path:=PackedVector2Array()
		var previous:=-1
		for p in line:
			var idx:=index(p)
			if roads[idx]==0:
				network.add_point(idx,Vector2(p))
				roads[idx]=1
			if previous>=0 and not network.are_points_connected(previous,idx):
				network.connect_points(previous,idx)
			previous=idx
			path.append(p)
		paths.append(path)

func route(start:String,end:String) -> PackedVector2Array:
	if not Data.SITES.has(start) or not Data.SITES.has(end): return PackedVector2Array()
	return network.get_point_path(index(Data.SITES[start].pos),index(Data.SITES[end].pos))

func _paint(noise:FastNoiseLite) -> void:
	image=Image.create(W,H,false,Image.FORMAT_RGBA8)
	for y in H:
		for x in W:
			var idx:=y*W+x
			var c:Color=INK[surface[idx]]
			# 西北斜光，砂砾、背风坡与向阳坡分开着色。
			var light:=elevation[idx]-elevation[maxi(y-1,0)*W+maxi(x-1,0)]
			light=clampf(light*0.22+noise.get_noise_2d(x*12,y*12)*0.13,-0.42,0.46)
			if surface[idx]==COTTON:
				c=Color("f2e0b7") if x%3 else Color("866841")
			elif surface[idx]==LAKE:
				c=c.lerp(Color("93dfc1"),0.3+0.15*sin(y*2))
			elif light>0: c=c.lerp(Color("fff3ca"),light)
			else: c=c.darkened(-light)
			image.set_pixel(x,y,c)
