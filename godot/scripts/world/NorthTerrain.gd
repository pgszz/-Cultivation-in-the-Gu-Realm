class_name NorthTerrain
extends RefCounted

## 北原沿用原有 1152×448 图幅，图内坐标不随相邻区域扩展而改变。
const Data := preload("res://scripts/data/NorthernPlainsData.gd")
const ORIGIN := GameData.NORTH_RECT.position
const PASS := ORIGIN.y+Data.SIZE.y
const SOUTH := GameData.SOUTH_RECT.position.y
const GATES := {"willow":"renyan","yutian":"blue_river"}
enum { PRAIRIE, ICE, HAZE, EMBER, MARSH, GIANT, ONION, LAKE, HEART, PASTURE, ROAD }
const NAMES := ["北原 · 风雪草场","北原 · 北部大冰原","北原 · 腐毒草原","北原 · 红炎谷","北原 · 暖沼谷","北原 · 太丘","北原 · 葱谷","北原 · 月牙湖","北原 · 王庭地区","北原 · 玉田草场","中洲 · 南北驿路"]
const INK := [Color("90a86a"),Color("d1e6e8"),Color("87678e"),Color("b56643"),Color("99825b"),Color("457458"),Color("73a952"),Color("75a771"),Color("c0ad65"),Color("99bc63"),Color("749a74")]
const FIRST_TEXTURE := 13
const RIDGES := [
	# 山脊中心、横纵半径、斜率。两侧夹谷，草场腹地保持平坦。
	[Vector2(106,164),Vector2(56,12),-0.16],[Vector2(91,202),Vector2(43,15),-0.12],
	[Vector2(1045,138),Vector2(66,16),0.2],[Vector2(1092,184),Vector2(45,17),-0.35],
	[Vector2(508,328),Vector2(66,10),0.14],[Vector2(498,367),Vector2(70,12),0.08],
	[Vector2(760,49),Vector2(114,14),-0.12],[Vector2(125,88),Vector2(49,12),0.5]
]
var biomes:=PackedByteArray()

# 早期五域图与南疆专图都曾用版本 9。只有宽 704 的图在东北角放置过这五处。
const OLD_RECT := Rect2i(528,0,176,200)
const OLD_SITES := {
	"dufu":Vector2i(552,31),"snow":Vector2i(675,24),"yueya":Vector2i(613,91),
	"yutian":Vector2i(664,156),"willow":Vector2i(554,166),
}

static func legacy_cell(cell:Vector2i) -> Vector2i:
	if not OLD_RECT.has_point(cell): return cell
	var nearest:="dufu"
	for id:String in OLD_SITES:
		if cell.distance_squared_to(OLD_SITES[id])<cell.distance_squared_to(OLD_SITES[nearest]): nearest=id
	return Data.destination(nearest)+(cell-OLD_SITES[nearest])

static func _legacy_position(pos:Vector2) -> Vector2:
	if not pos.is_finite(): return pos
	var cell:=TerrainLayers.cell_at(pos)
	return pos+Vector2(legacy_cell(cell)-cell)*GameData.TILE

static func migrate_snapshot(source:Dictionary) -> Dictionary:
	if int(source.get("map_version",0))!=9 or int(source.get("map_width",0))!=704: return source
	var snapshot:=source.duplicate(true)
	for key:String in ["position","waypoint"]:
		if key=="position" and (snapshot.get("house_id","")!="" or int(snapshot.get("world_layer",0))!=0): continue
		if key=="waypoint" and int(snapshot.get("waypoint_layer",0))!=0: continue
		var pair:Variant=snapshot.get(key)
		if pair is Array and pair.size()==2:
			var p:=_legacy_position(Vector2(float(pair[0]),float(pair[1])))
			snapshot[key]=[p.x,p.y]
	for key:String in ["map_pins","ground_drops"]:
		var rows:Variant=snapshot.get(key)
		if not rows is Array: continue
		for row in rows:
			if not row is Dictionary or row.get("area","layer:0")!="layer:0" or row.get("layer",0)!=0: continue
			if typeof(row.get("x")) not in [TYPE_INT,TYPE_FLOAT] or typeof(row.get("y")) not in [TYPE_INT,TYPE_FLOAT]: continue
			var p:=_legacy_position(Vector2(row.x,row.y))
			row.x=p.x
			row.y=p.y
	return snapshot

# 每个交界带两侧各属一域，保留原有的五格总宽和地表分界。
static func wall_region(y:int) -> String:
	if absi(y-PASS)<=2: return "north" if y<PASS else "central"
	if absi(y-SOUTH)<=2: return "central" if y<SOUTH else "south"
	return ""

static func zone(code:int) -> String:
	return "plains_"+str(code)

func at(x:int,y:int) -> int:
	if not GameData.NORTH_RECT.has_point(Vector2i(x,y)): return PRAIRIE
	return biomes[(y-ORIGIN.y)*Data.SIZE.x+x-ORIGIN.x]

# 两个错开的椭圆相减。地表、北原图志共用湖岸，南岸行营至东岸石林留出陆路。
static func in_lake(x:int,y:int) -> bool:
	var u:=(x-379.0)/111.0
	var v:=(y-121.0)/53.0
	return u*u+v*v<1.0 and u*u+(v+0.63)*(v+0.63)>1.0

static func _biome(x:int,y:int,n:float) -> int:
	if y>=Data.SIZE.y: return ROAD
	if y<51+sin(x*0.018)*12+n*29: return ICE
	var p:=Vector2(x,y)
	var rim:=1.0+n*0.55
	if x<430:
		if ((p-Vector2(325,279))/Vector2(84,55)).length_squared()<rim: return HAZE
		if ((p-Vector2(106,182))/Vector2(60,32)).length_squared()<rim: return EMBER
	if x>700:
		if ((p-Vector2(1064,164))/Vector2(71,45)).length_squared()<rim: return MARSH
		if ((p-Vector2(785,241))/Vector2(88,60)).length_squared()<rim: return GIANT
	if ((p-Vector2(503,347))/Vector2(72,27)).length_squared()<rim: return ONION
	if ((p-Vector2(380,131))/Vector2(142,78)).length_squared()<rim: return LAKE
	if ((p-Vector2(576,224))/Vector2(76,59)).length_squared()<rim: return HEART
	if ((p-Vector2(669,370))/Vector2(94,53)).length_squared()<rim: return PASTURE
	return PRAIRIE

func generate(world:Node) -> void:
	var noise:=FastNoiseLite.new()
	noise.seed=17535546
	noise.frequency=0.032
	var rng:=RandomNumberGenerator.new()
	rng.seed=16800664
	biomes.resize(Data.SIZE.x*Data.SIZE.y)
	var ink:PackedByteArray=world.atlas_light
	for y in Data.SIZE.y:
		var row:=GameData.surface_index(ORIGIN.x,ORIGIN.y+y)
		for x in Data.SIZE.x:
			var idx:=row+x
			if y==0 or x==0 or x==Data.SIZE.x-1:
				world.map[idx]=GameData.T_ROCK if y==0 else GameData.T_GRASS
				continue
			var v:=rng.randf()
			var n:=noise.get_noise_2d(x,y)
			var code:=_biome(x,y,n)
			biomes[y*Data.SIZE.x+x]=code
			ink[idx]=clampi(128+roundi(n*90.0+(v-0.5)*12.0),60,195)
			world.tile_var[idx]=v
			var tile:=GameData.T_GRASS
			if in_lake(x,y) or (code==MARSH and n>0.28) or (x>945 and y>225 and y<312 and n>0.4):
				tile=GameData.T_WATER
			elif code==ICE:
				if v<0.004: tile=GameData.T_ROCK
			elif code==EMBER:
				if v<0.032: tile=GameData.T_ROCK
			elif (code==HAZE and v<0.035) or (code==LAKE and v<0.013) or (code==ROAD and v<0.024):
				tile=GameData.T_TREE
			elif v>0.94-n*0.12: tile=GameData.T_FLOWER
			world.map[idx]=tile
	# 石柱使用真正的可破坏岩石格。
	for dy in range(-15,16):
		for dx in range(-16,17):
			var cell:Vector2i=Data.SITES.stone_forest.at+Vector2i(dx,dy)
			var idx:=GameData.surface_index(ORIGIN.x+cell.x,ORIGIN.y+cell.y)
			if world.map[idx]!=GameData.T_WATER and world.tile_var[idx]<0.085: world.map[idx]=GameData.T_ROCK
	for ridge in RIDGES:
		var c:Vector2=ridge[0]
		var r:Vector2=ridge[1]
		for x in range(int(c.x-r.x),int(c.x+r.x)):
			var mid:=roundi(c.y+(x-c.x)*ridge[2])
			for y in range(mid-int(r.y),mid+int(r.y)):
				var idx:=GameData.surface_index(ORIGIN.x+x,ORIGIN.y+y)
				if world.map[idx]==GameData.T_WATER: continue
				var h:=1.0-(Vector2(x-c.x,y-mid)/r).length()+noise.get_noise_2d(x*3,y*3)*0.2
				world.south_terrain.relief[idx]=clampi(ceili(h*5.0),0,5)
				if h>0: world.map[idx]=GameData.T_GRASS
	for route in Data.TRAILS:
		for i in range(1,route.size()):
			world.south_terrain._path(world,ORIGIN+Data.point(route[i-1]),ORIGIN+Data.point(route[i]))
	for id:String in Data.SITES:
		var p:=Data.destination(id)
		for dx in range(-3,4):
			for dy in range(-3,4):
				if dx*dx+dy*dy>10: continue
				var idx:=GameData.surface_index(p.x+dx,p.y+dy)
				world.map[idx]=GameData.T_DIRT
				world.road_tiles[idx]=true
				world.bridge_tiles.erase(idx)
	for idx:int in world.road_tiles: world.south_terrain.relief[idx]=0

# 共用已有的草甸笔触。每种底色在启动时生成一次，视野移动时仍走地块缓存。
static func prepare_textures(tiles:Dictionary) -> void:
	var base:Image=tiles[9]
	var wash:=Image.create(256,256,false,Image.FORMAT_RGBA8)
	for i in INK.size():
		var tile:Image=base.duplicate()
		var color:Color=INK[i]
		color.a=0.77 if i==ICE else 0.48
		wash.fill(color)
		tile.blend_rect(wash,Rect2i(0,0,256,256),Vector2i.ZERO)
		tiles[FIRST_TEXTURE+i]=tile
