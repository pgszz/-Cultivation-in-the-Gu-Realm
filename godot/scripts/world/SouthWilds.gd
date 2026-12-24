extends RefCounted

## 主地表南境。江道、山形与驿路按自由探索需要缩尺布置，行路不检查纪年。
const START_Y := 359
const RIVER := "southland_huanglong"
const GORGE := "southland_baigu"
const RIDGES := "southland_sancha"

const SITES := [
	{"id":"southland_willow","name":"黄龙江西岸柳林","pos":Vector2i(34,385),"kind":"timber","text":"涨水后，枯枝挂在柳树根间。东边的上游木桥直通对岸行营。"},
	{"id":"southland_shoal","name":"黄龙江下滩","pos":Vector2i(130,452),"kind":"rubble","text":"河湾的浅滩积着圆石。往东上白骨山，往西过下游木桥。出桥向北沿沙洲绕过水湾，能回到西岸旧路。"},
	{"id":"southland_ferry","name":"黄龙江渡口营","pos":Vector2i(119,385),"kind":"camp","text":"渡口留着一份行旅补给。沿东岸南下可到江心洲，往北能回低地竹湾。"},
	{"id":"southland_isle","name":"黄龙江心洲","pos":Vector2i(82,417),"kind":"lookout","text":"过东桥往白骨山走，到山脚岔口折向西南，沿枯松径穿过林缘就到枯松坳。过西桥往西南走，到大弯处向东上沙洲，可沿水到下游木桥。"},
	{"id":"southland_drift","name":"白骨山枯松坳","pos":Vector2i(182,448),"kind":"timber","text":"坡上有风折的老松。西北的枯松径沿林缘绕过石丛，到岔口往西便回黄龙江东岸。北路直入石峡，东路绕开峡口。"},
	{"id":"southland_scree","name":"白骨山石峡口","pos":Vector2i(215,392),"kind":"rubble","text":"两壁之间散着浅色碎石。北路通往望溪台，顺峡道东南行可到崖下行营。"},
	{"id":"southland_ledge","name":"白骨山崖下营","pos":Vector2i(244,419),"kind":"camp","text":"石壁挡住山风，崖下留有一份补给。南路下山，东南的石板路穿过山隘，直抵东石门。"},
	{"id":"southland_gate","name":"白骨山东石门","pos":Vector2i(291,447),"kind":"lookout","text":"两座石峰间可望见东面的三条山脊。回崖下营可沿北路绕行，也可循石板路向西北穿过山隘。"},
	{"id":"southland_fir","name":"三叉山西麓杉林","pos":Vector2i(354,390),"kind":"timber","text":"西麓的山路从杉林间穿过。收起风折木，向东南可下到三脊围成的山谷。"},
	{"id":"southland_talus","name":"三叉山东崖","pos":Vector2i(446,421),"kind":"rubble","text":"崖脚积着可以拾取的碎石。沿外圈北上，到弯道折向西南，顺林间花径可绕回谷地。"},
	{"id":"southland_hollow","name":"三叉山谷底营","pos":Vector2i(397,425),"kind":"camp","text":"谷地行营存有一份补给。西去杉林，南登望谷台。往东去石崖，半途有条花径向东北穿林，接上外圈山道。"},
	{"id":"southland_overlook","name":"三叉山望谷台","pos":Vector2i(398,461),"kind":"lookout","text":"从南坡回望，北脊和两翼山脊环抱谷地。东西两条坡道都能绕回谷中。"},
]

# 坐标为格。旧区仅在四条接入道上清障，两条横贯山地的驿路在峡谷间彼此连通。
const MAIN_ROUTES := [
	[Vector2i(88,260),Vector2i(64,290),Vector2i(55,321),Vector2i(30,365),Vector2i(34,385)],
	[Vector2i(160,292),Vector2i(143,318),Vector2i(136,346),Vector2i(125,363),Vector2i(119,385)],
	[Vector2i(218,336),Vector2i(225,362),Vector2i(215,392)],
	[Vector2i(392,294),Vector2i(379,338),Vector2i(384,359),Vector2i(354,390)],
	# 三条过江路，中路在江心洲落脚。
	[Vector2i(34,385),Vector2i(119,385)],
	[Vector2i(34,385),Vector2i(24,401),Vector2i(40,417),Vector2i(24,436),Vector2i(36,452)],
	[Vector2i(40,417),Vector2i(82,417),Vector2i(132,417)],
	[Vector2i(119,385),Vector2i(114,403),Vector2i(132,417),Vector2i(137,435),Vector2i(130,452)],
	[Vector2i(36,452),Vector2i(130,452)],
	# 白骨山，北口、峡道与南麓环路。
	[Vector2i(119,385),Vector2i(159,377),Vector2i(185,397),Vector2i(215,392)],
	[Vector2i(132,417),Vector2i(158,427),Vector2i(185,397)],
	[Vector2i(130,452),Vector2i(155,460),Vector2i(182,448),Vector2i(192,420),Vector2i(215,392)],
	[Vector2i(215,392),Vector2i(237,400),Vector2i(244,419),Vector2i(226,440),Vector2i(182,448)],
	[Vector2i(215,392),Vector2i(247,375),Vector2i(278,383),Vector2i(308,404),Vector2i(354,390)],
	[Vector2i(244,419),Vector2i(271,413),Vector2i(308,404),Vector2i(315,426),Vector2i(291,447)],
	[Vector2i(226,440),Vector2i(241,461),Vector2i(265,457),Vector2i(291,447)],
	# 三叉山，外圈与谷中三岔。
	[Vector2i(291,447),Vector2i(332,438),Vector2i(354,390)],
	[Vector2i(354,390),Vector2i(374,402),Vector2i(397,425),Vector2i(422,417),Vector2i(446,421)],
	[Vector2i(354,390),Vector2i(389,370),Vector2i(425,377),Vector2i(455,391),Vector2i(446,421)],
	[Vector2i(332,438),Vector2i(355,458),Vector2i(398,461),Vector2i(433,456),Vector2i(461,445),Vector2i(446,421)],
	[Vector2i(397,425),Vector2i(389,443),Vector2i(398,461)],
]

# 支路在旧驿路的节点汇合，避开六处木牌的岔口和原有营地空地。
const PASS_ROUTE := [
	Vector2i(244,419),Vector2i(253,424),Vector2i(260,430),Vector2i(268,433),
	Vector2i(276,438),Vector2i(283,440),Vector2i(291,447),
]
const FOREST_ROUTE := [
	Vector2i(422,417),Vector2i(425,410),Vector2i(432,406),Vector2i(436,399),
	Vector2i(443,400),Vector2i(449,398),Vector2i(455,391),
]
# 西岸旧路的大弯处向东，沿下游水湾外缘的长沙洲南行，在桥西上岸。
const BANK_ROUTE := [
	Vector2i(24,436),Vector2i(37,433),Vector2i(48,435),Vector2i(60,431),
	Vector2i(69,427),Vector2i(76,427),Vector2i(81,428),Vector2i(89,433),
	Vector2i(94,438),Vector2i(94,443),Vector2i(91,447),Vector2i(84,449),
	Vector2i(78,449),Vector2i(78,452),
]
# 枯松径从黄龙江东岸旧路的折角绕过石丛，沿林缘接到枯松坳。只取原有平地，保留树石和山脚。
const WEST_GORGE_ROUTE := [
	Vector2i(158,427),Vector2i(156,431),Vector2i(156,434),Vector2i(160,438),
	Vector2i(166,442),Vector2i(173,442),Vector2i(176,444),Vector2i(177,446),
	Vector2i(181,446),Vector2i(182,448),
]
static var ROUTES:Array = MAIN_ROUTES + [PASS_ROUTE,FOREST_ROUTE,BANK_ROUTE,WEST_GORGE_ROUTE]

# 与 World.MOUNTAINS 一致，使用像素锚点与尺寸。TerrainLayers 生成分层山体时会避让 road_tiles。
const MOUNTAINS := [
	# 江岸孤峰
	{"pos":Vector2(560,12240),"size":Vector2(640,800)},
	{"pos":Vector2(880,15130),"size":Vector2(768,720)},
	{"pos":Vector2(4720,13226),"size":Vector2(640,1120)},
	{"pos":Vector2(4752,15181),"size":Vector2(832,560)},
	# 白骨山两重石峡
	{"pos":Vector2(5648,12262),"size":Vector2(768,880)},
	{"pos":Vector2(6384,12435),"size":Vector2(960,1040)},
	{"pos":Vector2(6160,13194),"size":Vector2(704,1120)},
	{"pos":Vector2(5680,13770),"size":Vector2(768,1120)},
	{"pos":Vector2(7024,13728),"size":Vector2(1024,1200)},
	{"pos":Vector2(7536,13190),"size":Vector2(832,880)},
	{"pos":Vector2(8048,12883),"size":Vector2(896,1040)},
	{"pos":Vector2(8720,13053),"size":Vector2(896,960)},
	{"pos":Vector2(9552,12544),"size":Vector2(1024,1200)},
	{"pos":Vector2(9680,13712),"size":Vector2(832,800)},
	{"pos":Vector2(8688,14230),"size":Vector2(1088,1280)},
	{"pos":Vector2(8112,14384),"size":Vector2(832,800)},
	{"pos":Vector2(6864,14982),"size":Vector2(1216,880)},
	{"pos":Vector2(9712,15078),"size":Vector2(1024,880)},
	# 三叉山北脊、西脊、东脊
	{"pos":Vector2(12176,12688),"size":Vector2(768,800)},
	{"pos":Vector2(12720,12851),"size":Vector2(960,1040)},
	{"pos":Vector2(13296,12947),"size":Vector2(960,1040)},
	{"pos":Vector2(13744,13213),"size":Vector2(576,960)},
	{"pos":Vector2(11632,13555),"size":Vector2(704,1040)},
	{"pos":Vector2(11728,14154),"size":Vector2(704,1120)},
	{"pos":Vector2(12016,14394),"size":Vector2(704,720)},
	{"pos":Vector2(13936,14003),"size":Vector2(640,1040)},
	{"pos":Vector2(13744,14320),"size":Vector2(768,800)},
	{"pos":Vector2(13296,14490),"size":Vector2(768,720)},
	{"pos":Vector2(14864,12371),"size":Vector2(704,1040)},
]

static func zone_at(tx:int,ty:int) -> String:
	if ty<START_Y or ty>=GameData.MAP_H or tx<0 or tx>=GameData.MAP_W: return ""
	if tx<160: return RIVER
	if tx<320: return GORGE
	return RIDGES

static func zone_name(zone:String) -> String:
	match zone:
		RIVER: return "黄龙江"
		GORGE: return "白骨山"
		RIDGES: return "三叉山"
	return ""

static func zone_color(zone:String) -> Color:
	match zone:
		RIVER: return Color("86dacc")
		GORGE: return Color("e4d7b3")
		RIDGES: return Color("b4d995")
	return Color("d8e6d2")

static func minimap_color(x:int,y:int,tile:int) -> Color:
	var zone:=zone_at(x,y)
	match tile:
		GameData.T_WATER: return Color("3d8891")
		GameData.T_ROCK: return Color("77776b") if zone==GORGE else Color("4d5346")
		GameData.T_TREE: return Color("386956") if zone==RIVER else Color("375437")
		GameData.T_DIRT: return Color("d1b784") if zone==RIVER else Color("c5a77b")
		GameData.T_RUIN: return Color("eed6a4") if zone==GORGE else Color("716351")
	match zone:
		RIVER: return Color("6c996f")
		GORGE: return Color("a3a17b")
		RIDGES: return Color("658451")
	return Color("789552")

static func generate(world:Node) -> void:
	_generate_mainland(world)
	_backroad(world,PASS_ROUTE,GameData.T_RUIN)
	_backroad(world,FOREST_ROUTE,GameData.T_DIRT)
	_backroad(world,BANK_ROUTE,GameData.T_DIRT)
	_sandbanks(world)
	_backroad(world,WEST_GORGE_ROUTE,GameData.T_DIRT)

static func _generate_mainland(world:Node) -> void:
	# 一条独立随机序列，旧区域只在接入道上改动。旧南边界成为新地表第一行。
	var rng:=RandomNumberGenerator.new()
	rng.seed=20261214
	for y in range(START_Y,GameData.MAP_H):
		for x in GameData.MAP_W:
			var idx:=y*GameData.MAP_W+x
			var v:=rng.randf()
			world.tile_var[idx]=v
			var edge:=x==0 or x==GameData.MAP_W-1 or y==GameData.MAP_H-1
			world.map[idx]=GameData.T_ROCK if edge else (GameData.T_FLOWER if v<0.025 else GameData.T_GRASS)
	# 岩群集中在中段，两侧以片林为主。河水、路面和驻地优先于植被。
	for i in 760:
		var cx:=rng.randi_range(4,GameData.MAP_W-5)
		var cy:=rng.randi_range(START_Y+3,GameData.MAP_H-5)
		var rocky:=rng.randf()<(0.72 if cx>=160 and cx<320 else 0.19)
		var kind:=GameData.T_ROCK if rocky else GameData.T_TREE
		for j in rng.randi_range(5,12):
			var x:=cx+rng.randi_range(-3,3)
			var y:=cy+rng.randi_range(-3,3)
			world.map[y*GameData.MAP_W+x]=kind
	_river(world)
	for route in MAIN_ROUTES:
		for i in range(1,route.size()):
			var a:Vector2i=route[i-1]
			var b:Vector2i=route[i]
			# 复用地表铺路和遇水架桥的逻辑。原方法沿 y 铺两格，竖路另向左右拓宽。
			world._carve_road(a,b)
			if absi(b.x-a.x)>=absi(b.y-a.y):
				world._carve_road(a+Vector2i.UP,b+Vector2i.UP)
			else:
				world._carve_road(a+Vector2i.LEFT,b+Vector2i.LEFT)
				world._carve_road(a+Vector2i.RIGHT,b+Vector2i.RIGHT)
	for site in SITES:
		var center:Vector2i=site.pos
		for dy in range(-3,4):
			for dx in range(-3,4):
				if dx*dx+dy*dy>10: continue
				var idx:=(center.y+dy)*GameData.MAP_W+center.x+dx
				world.map[idx]=GameData.T_DIRT
				world.road_tiles[idx]=true

static func _backroad(world:Node,route:Array,surface:int) -> void:
	# 沿折线等宽扫出山隘，分层山体会在路面让开。林径只在既有草地上点花，不种挡路的树。
	for i in range(1,route.size()):
		var a:=Vector2(route[i-1])
		var b:=Vector2(route[i])
		var bounds:=Rect2i(Vector2i(a),Vector2i(b-a)).abs().grow(3)
		for y in range(bounds.position.y,bounds.end.y+1):
			for x in range(bounds.position.x,bounds.end.x+1):
				var idx:=y*GameData.MAP_W+x
				if world.road_tiles.has(idx): continue
				var p:=Vector2(x,y)
				var distance:=p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))
				if distance<=1.55:
					world.map[idx]=surface
					world.road_tiles[idx]=true
				elif x>=320 and distance<=2.8 and world.map[idx]==GameData.T_GRASS:
					world.map[idx]=GameData.T_FLOWER

static func _sandbanks(world:Node) -> void:
	# 两端沙嘴宽，中段只在回弯处露出一小片卵石滩。路肩保留天然岸滩的绘制与步行规则。
	for shelf:Rect2i in [Rect2i(67,424,14,7),Rect2i(92,436,5,9),Rect2i(73,446,13,5)]:
		var radius:=Vector2(shelf.size)*0.5
		for y in range(shelf.position.y,shelf.end.y):
			for x in range(shelf.position.x,shelf.end.x):
				var idx:=y*GameData.MAP_W+x
				if world.road_tiles.has(idx) or world.map[idx] not in [GameData.T_WATER,GameData.T_GRASS,GameData.T_FLOWER]: continue
				var offset:=(Vector2(x,y)+Vector2(0.5,0.5)-Vector2(shelf.position)-radius)/radius
				if offset.length()<0.9+0.2*world.tile_var[idx]: world.map[idx]=GameData.T_DIRT
	# 沙嘴与原岸斜接时，不在脚边留下四面封闭的单格水坑。
	for y in range(426,451):
		for x in range(74,94):
			var idx:=y*GameData.MAP_W+x
			if world.map[idx]!=GameData.T_WATER: continue
			if world.map[idx-1]==GameData.T_WATER or world.map[idx+1]==GameData.T_WATER: continue
			if world.map[idx-GameData.MAP_W]!=GameData.T_WATER and world.map[idx+GameData.MAP_W]!=GameData.T_WATER:
				world.map[idx]=GameData.T_DIRT

static func _river(world:Node) -> void:
	# 两股水道在梭形江心洲两头汇合，沙滩可步行，深水由地表原有规则处理。
	for y in range(START_Y,GameData.MAP_H-1):
		var dy:=float(y-417)
		var middle:=82.0+13.0*sin(dy*0.083)-4.5*sin(dy*0.147)
		var half_width:=9.0+3.5*cos(dy*0.14)+4.0*maxf(0.0,1.0-absf(dy)/19.0)
		var shoal:=3.0+2.0*sin(dy*0.18)
		for x in range(floori(middle-half_width-shoal-1.0),ceili(middle+half_width+shoal+2.0)):
			var idx:=y*GameData.MAP_W+x
			var distance:=absf(x-middle)+float(world.tile_var[idx])-0.5
			var island:=distance/7.5+pow(absf(dy)/13.0,2.0)
			if island<1.0:
				world.map[idx]=GameData.T_DIRT if island>0.68 else GameData.T_GRASS
			elif distance<=half_width:
				world.map[idx]=GameData.T_WATER
			elif distance<=half_width+shoal:
				world.map[idx]=GameData.T_DIRT
