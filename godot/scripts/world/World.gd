class_name World
extends Node2D

## 青茅山地图：程序生成 + 手绘瓦片 + 圆形碰撞。

const TILE := GameData.TILE
const MW := GameData.MAP_W
const MH := GameData.MAP_H
const LO := GameData.MAP_MIN
const HI := GameData.MAP_END
const SouthWilds = preload("res://scripts/world/SouthWilds.gd")

var map := PackedByteArray()
var road_tiles := {}
var bridge_tiles := {}
var bridge_art:=BridgeArt.new()
var south_terrain:=SouthTerrain.new()
const NorthArt := preload("res://scripts/art/NorthernPlainsArt.gd")
var north_terrain:=NorthTerrain.new()
var regions:=RegionalTerrain.new()
var travel_guide:=TravelGuide.new()
const CHUNK_TILES := 32
const MAX_TERRAIN_CHUNKS := 24
var terrain_chunks: Dictionary = {}
var dirty_chunks: Dictionary = {}
var minimap_dirty := false
var terrain_use := 0
var terrain_prefetch: Dictionary = {}
var _terrain_visible: Array[Vector2i] = []
var minimap_image: Image
# 初始地表只读底图。各角色的树石和岩层差异在副本上重绘。
var _base_minimap:Image
var _base_tiles:PackedByteArray
# 五域行图的明暗层。128 为原色，使用地表生成过程中已有的坡度、风纹和等深值。
const ATLAS_GLOW:=Color("fff8de")
var atlas_light:=PackedByteArray()
var destruction: DestructionSystem
var obstacles:=SurfaceObstacles.new()
var walls:=SettlementWalls.new()
var minimap_texture: ImageTexture
var tile_var := PackedFloat32Array()
var camera_pos := Vector2.ZERO
var view_size := Vector2(1280, 720)
var player_pos := Vector2.ZERO
var font: Font
var props: Node2D
var houses: Array = []
var interior: HouseInterior
var in_interior := false
var shang: ShangCity
var layer := 0
var environment := EnvironmentInteractions.new()
var blocks: TerrainLayers
var floor_image: Image
var ground_tiles: Dictionary = {}
var terrain_edges: Dictionary = {}
var _materials:=PackedByteArray()
var _edge_masks: Dictionary = {}
var shoulders:=RoadShoulder.new()
var prop_regions: Dictionary = {}
var active_props: Dictionary = {}
var street_props:Dictionary={}
var trail_gate:StreetScenery
# 离树生成地形和对照旧图时无需绘制节点。进入场景树后再创建，随世界一并释放。
@onready var sun:=SunShadows.new()
var light_revision:=0
@onready var details:=SurfaceDetails.new()
var _prop_view := Rect2()
const PROP_REGION_TILES := 16

static var HOUSE_DATA: Array = [
	{"id":"clinic","name":"古月药堂","pos":Vector2(320,896),"hint":"包扎 / 检查伤势"},
	{"id":"shop","name":"古月商铺","pos":Vector2(704,896),"hint":"月兰花瓣 / 青竹酒"},
	{"id":"home","name":"竹楼居所","pos":Vector2(320,1216),"hint":"休息 / 随身行囊"},
	{"id":"archive","name":"古月学堂","pos":Vector2(704,1216),"hint":"修行常识 / 山志"},
	{"id":"ancestral","name":"宗族祠堂","pos":Vector2(512,672),"hint":"古月一族"},
	SettlementData.HALLS[0],
	SettlementData.HALLS[1],
	{"id":"flower_cave","name":"巨石缝隙","pos":Vector2(1184,288),"hint":"后山密洞","kind":"cave"},
	{"id":"spring_cave","name":"地下溶洞","pos":Vector2(736,608),"hint":"灵泉 / 月兰花海","kind":"cave"},
] + SettlementData.HOUSES + TravelSettlements.by_id().values()

const RELOCATED_SETTLEMENTS := [
	{"old":Vector2(2048,672),"current":GameData.BAI_VILLAGE},
	{"old":Vector2(1664,1664),"current":GameData.XIONG_VILLAGE},
]

# 只迁移旧寨内/门前站位；其他已探索山林仍保持原坐标。
static func migrate_outdoor_position(pos: Vector2, source_version: int) -> Vector2:
	if source_version>=5: return pos
	for settlement in RELOCATED_SETTLEMENTS:
		if Rect2(settlement.old+Vector2(-160,-128),Vector2(320,288)).has_point(pos):
			return settlement.current+(pos-settlement.old)
	return pos

static var MOUNTAINS:Array = [
	{"pos":Vector2(1150,1030),"size":Vector2(330,350)},
	{"pos":Vector2(1800,620),"size":Vector2(390,410)},
	{"pos":Vector2(2300,1370),"size":Vector2(360,380)},
	{"pos":Vector2(700,420),"size":Vector2(330,350)},
	{"pos":Vector2(2770,560),"size":Vector2(440,460)},
	{"pos":Vector2(3230,370),"size":Vector2(400,430)},
	{"pos":Vector2(3920,470),"size":Vector2(480,510)},
	{"pos":Vector2(4730,660),"size":Vector2(520,540)},
	{"pos":Vector2(2900,1280),"size":Vector2(450,480)},
	{"pos":Vector2(4000,1330),"size":Vector2(440,460)},
	{"pos":Vector2(4750,2150),"size":Vector2(510,530)},
	{"pos":Vector2(3800,2530),"size":Vector2(500,520)},
	{"pos":Vector2(2860,2250),"size":Vector2(480,500)},
	{"pos":Vector2(1600,2400),"size":Vector2(460,490)},
	{"pos":Vector2(470,2550),"size":Vector2(440,480)},
	{"pos":Vector2(780,3340),"size":Vector2(480,510)},
	{"pos":Vector2(2370,3420),"size":Vector2(490,510)},
	{"pos":Vector2(4240,3600),"size":Vector2(500,520)},
	{"pos":Vector2(5600,640),"size":Vector2(460,490)},
	{"pos":Vector2(6800,480),"size":Vector2(540,570)},
	{"pos":Vector2(6200,1800),"size":Vector2(500,530)},
	{"pos":Vector2(7200,3300),"size":Vector2(480,500)},
	{"pos":Vector2(5600,4800),"size":Vector2(520,550)},
	{"pos":Vector2(3100,4400),"size":Vector2(500,540)},
	{"pos":Vector2(1100,4700),"size":Vector2(470,510)},
	{"pos":Vector2(6800,5400),"size":Vector2(540,570)},
	{"pos":Vector2(8200,2200),"size":Vector2(540,570)},
	{"pos":Vector2(9600,3100),"size":Vector2(480,520)},
	{"pos":Vector2(9200,5900),"size":Vector2(560,590)},
	{"pos":Vector2(7000,6900),"size":Vector2(500,550)},
	{"pos":Vector2(4500,6200),"size":Vector2(480,510)},
	{"pos":Vector2(2000,7100),"size":Vector2(510,540)},
	{"pos":Vector2(10400,880),"size":Vector2(620,650)},
	{"pos":Vector2(11900,1420),"size":Vector2(620,640)},
	{"pos":Vector2(13000,2760),"size":Vector2(560,600)},
	{"pos":Vector2(14600,3700),"size":Vector2(610,650)},
	{"pos":Vector2(13200,5260),"size":Vector2(640,680)},
	{"pos":Vector2(11200,6100),"size":Vector2(560,610)},
	{"pos":Vector2(14500,7800),"size":Vector2(600,640)},
	{"pos":Vector2(11500,9300),"size":Vector2(610,650)},
	{"pos":Vector2(9200,10100),"size":Vector2(540,580)},
	{"pos":Vector2(6600,8800),"size":Vector2(620,650)},
	{"pos":Vector2(4100,10100),"size":Vector2(560,600)},
	{"pos":Vector2(1600,8800),"size":Vector2(580,620)},
]+SouthWilds.MOUNTAINS

static func mountain_footprint(config: Dictionary) -> Rect2:
	return Rect2(config.pos+Vector2(-config.size.x*0.36,-config.size.y*0.12),Vector2(config.size.x*0.72,config.size.y*0.12))

# 第一卷第 14、65 节。大瀑布接白溪，地标落在白家北门外的干岸，原密洞仍在支瀑旁。
const BAI_POOL := SouthTerrain.BAI_POOL
const BAI_BANK := BAI_POOL+Vector2i(6,5)
const LANDMARKS := [
	{"pos":Vector2i(43,39),"name":"三寨山道","type":"gate"},
	{"pos":Vector2i(37,9),"name":"后山巨石","type":"ruin"},
	{"pos":Vector2i(31,10),"name":"巨石支瀑","type":"pond","hint":"北岭溪流在此跌落，往东可寻巨石缝隙。"},
	{"pos":BAI_BANK,"name":"后山大瀑布","type":"bai_falls","hint":"白家寨北门外，潭水往南流入白溪。"},
	{"pos":Vector2i(24,45),"name":"山腰梯田","type":"marsh"},
	{"pos":Vector2i(23,19),"name":"灵泉溶洞","type":"garden"},
]

const ZONE_GRASS := {
	"forest": Color("#203623"), "marsh": Color("#20332d"),
	"ruin": Color("#29252f"), "rock": Color("#2c2c25"),
}
const ZONE_DIRT := {
	"forest": Color("#b19364"), "marsh": Color("#333129"),
	"ruin": Color("#302b28"), "rock": Color("#3a3428"),
}

var _rng := RandomNumberGenerator.new()
var _last_camera := Vector2(-99999, -99999)
var _last_view_size := Vector2.ZERO
var preparing_arrival:=false


func _ready() -> void:
	font = ThemeDB.fallback_font
	z_index = -20
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if destruction==null: prepare_objects()
	if blocks==null:
		generate()
		prepare_atlas()
		prepare_trees()
	for level in [1,2]: blocks.bake_minimap(level)
	_prepare_ground_tiles()
	_publish_minimap(_base_minimap.duplicate())
	_build_props()
	sun.world=self
	add_child(sun)
	details.world=self
	add_child(details)
	_register_fixtures()
	queue_redraw()


func _process(_delta: float) -> void:
	if preparing_arrival: return
	# Camera smoothing can settle while gameplay is paused (menus / screenshot).
	var inverse:=get_viewport().get_canvas_transform().affine_inverse()
	camera_pos=inverse*Vector2.ZERO
	view_size=inverse*get_viewport_rect().size-camera_pos
	_sync_prop_views(Rect2(camera_pos,view_size))
	if trail_gate!=null and trail_gate.visible==destruction.broken("landmark:gate"):
		trail_gate.visible=not trail_gate.visible
		sun.invalidate()
	sun.update_light()
	details.update_view(detail_view())
	if on_surface() and visible and not terrain_chunks.is_empty():
		_prefetch_terrain(Rect2(camera_pos,view_size))
	if not environment.cells.is_empty(): queue_redraw()
	if on_surface() and visible and not get_parent().paused and (camera_pos.x+view_size.x>=GameData.EAST_RECT.position.x*TILE or FiveRegions.wall_at(TerrainLayers.cell_at(player_pos))!=""):
		queue_redraw()
	if camera_pos.distance_squared_to(_last_camera) > 0.25 or view_size!=_last_view_size:
		_last_camera = camera_pos
		_last_view_size = view_size
		queue_redraw()
	elif on_surface() and not get_parent().paused and (player_pos.distance_to(Vector2(992,320))<700 or player_pos.distance_to(TerrainLayers.center(BAI_POOL))<900):
		queue_redraw()


func detail_view() -> Rect2:
	# 雾外仍保留已探索地面、房屋和山体，细草、波光、飞沫只在可辨范围更新。
	var fog:FogOfWar=get_parent().fog
	var view:=Rect2(camera_pos,view_size)
	if fog==null or not on_surface(): return view
	var radius:=fog.radius_world()+80.0
	return view.intersection(Rect2(player_pos-Vector2.ONE*radius,Vector2.ONE*radius*2))

func prepare_objects() -> void:
	destruction=DestructionSystem.new()
	destruction.world=self
	add_child(destruction)

func prepare_atlas() -> void:
	blocks=TerrainLayers.new()
	blocks.setup(self,false)
	var mini:=_minimap_copy()
	var changes:Dictionary={}
	for y in MH: _paint_minimap_row(mini,y,changes)
	_base_minimap=mini
	_base_tiles=map.duplicate()

func generate(defer_domains:bool=false) -> void:
	travel_guide.reset()
	_base_minimap=null
	var legacy_w := 80
	var legacy_h := 60
	road_tiles.clear()
	bridge_tiles.clear()
	_rng.seed = 20261116
	map.resize(MW * MH)
	tile_var.resize(MW * MH)
	atlas_light.resize(MW * MH)
	atlas_light.fill(128)
	map.fill(GameData.T_GRASS)
	for y in legacy_h:
		for x in legacy_w:
			tile_var[_idx(x,y)] = _rng.randf()

	# 边界岩石
	for x in legacy_w:
		map[_idx(x, 0)] = GameData.T_ROCK
		map[_idx(x, legacy_h - 1)] = GameData.T_ROCK
	for y in legacy_h:
		map[_idx(0, y)] = GameData.T_ROCK
		map[_idx(legacy_w - 1, y)] = GameData.T_ROCK

	# 土斑
	for i in 90:
		var cx := 3 + _rng.randi_range(0, legacy_w - 7)
		var cy := 3 + _rng.randi_range(0, legacy_h - 7)
		var r := 1 + _rng.randi_range(0, 3)
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if x * x + y * y <= r * r and _in_legacy(cx + x, cy + y) and _rng.randf() < 0.65:
					map[_idx(cx + x, cy + y)] = GameData.T_DIRT

	# 水塘
	var ponds := [
		Vector3i(30, 13, 4), Vector3i(56, 40, 4),
		Vector3i(22, 50, 4), Vector3i(67, 22, 3),
	]
	for p in ponds:
		for y in range(-p.z, p.z + 1):
			for x in range(-p.z, p.z + 1):
				var d := sqrt(float(x * x + y * y))
				if d <= p.z - 0.3:
					map[_idx(p.x + x, p.y + y)] = GameData.T_WATER
				elif d <= p.z + 0.8 and _rng.randf() < 0.5:
					map[_idx(p.x + x, p.y + y)] = GameData.T_DIRT

	# 树林
	for i in 26:
		var cx := 5 + _rng.randi_range(0, legacy_w - 11)
		var cy := 5 + _rng.randi_range(0, legacy_h - 11)
		if abs(cx - GameData.VILLAGE.x) < 7 and abs(cy - GameData.VILLAGE.y) < 7:
			continue
		var n := 4 + _rng.randi_range(0, 9)
		for j in n:
			var x := cx + _rng.randi_range(-2, 2)
			var y := cy + _rng.randi_range(-2, 2)
			if _in_legacy(x, y) and map[_idx(x, y)] == GameData.T_GRASS:
				map[_idx(x, y)] = GameData.T_TREE

	# 岩石堆
	for i in 20:
		var cx := 5 + _rng.randi_range(0, legacy_w - 11)
		var cy := 5 + _rng.randi_range(0, legacy_h - 11)
		if abs(cx - GameData.VILLAGE.x) < 6 and abs(cy - GameData.VILLAGE.y) < 6:
			continue
		for j in 4 + _rng.randi_range(0, 5):
			var x := cx + _rng.randi_range(-1, 2)
			var y := cy + _rng.randi_range(-1, 2)
			if _in_legacy(x, y) and map[_idx(x, y)] != GameData.T_WATER:
				map[_idx(x, y)] = GameData.T_ROCK

	# 花
	for i in 260:
		var x := 2 + _rng.randi_range(0, legacy_w - 5)
		var y := 2 + _rng.randi_range(0, legacy_h - 5)
		if map[_idx(x, y)] == GameData.T_GRASS and _rng.randf() < 0.7:
			map[_idx(x, y)] = GameData.T_FLOWER

	# 村落空地
	for y in range(GameData.VILLAGE.y - 4, GameData.VILLAGE.y + 5):
		for x in range(GameData.VILLAGE.x - 5, GameData.VILLAGE.x + 6):
			if _in_legacy(x, y):
				map[_idx(x, y)] = GameData.T_DIRT

	for p in [GameData.BONFIRE, GameData.FURNACE]:
		var tx := int(p.x / TILE)
		var ty := int(p.y / TILE)
		for y in range(ty - 1, ty + 2):
			for x in range(tx - 1, tx + 2):
				if _in_legacy(x, y):
					map[_idx(x, y)] = GameData.T_DIRT

	# 村寨巷道与山路按地点关系连通，避免向每个地点铺一条穿潭直线。
	for h in HOUSE_DATA:
		var legacy_pos:Vector2=h.pos
		if h.id=="bai": legacy_pos=RELOCATED_SETTLEMENTS[0].old
		elif h.id=="xiong": legacy_pos=RELOCATED_SETTLEMENTS[1].old
		var q:=Vector2i(legacy_pos/TILE)
		for y in range(q.y-2,q.y+3):
			for x in range(q.x-3,q.x+4):
				if _in_legacy(x,y): map[_idx(x,y)]=GameData.T_DIRT
	for y in range(7,14):
		for x in range(28,34):
			if tile_at(x,y) in [GameData.T_TREE,GameData.T_ROCK]: map[_idx(x,y)]=GameData.T_GRASS
	var routes := [
		[Vector2i(16,23),Vector2i(16,40)],
		[Vector2i(9,22),Vector2i(13,22),Vector2i(13,29)],
		[Vector2i(10,48),Vector2i(23,48)],
		[Vector2i(10,29),Vector2i(22,29)],
		[Vector2i(10,39),Vector2i(22,39)],
		[Vector2i(16,23),Vector2i(23,21)],
		[Vector2i(23,21),Vector2i(28,20),Vector2i(35,16),Vector2i(35,11),Vector2i(37,10)],
		[Vector2i(35,11),Vector2i(34,11)],
		[Vector2i(16,32),Vector2i(28,34),Vector2i(43,40),Vector2i(55,34),Vector2i(64,24),Vector2i(64,22)],
		[Vector2i(43,40),Vector2i(47,47),Vector2i(52,54),Vector2i(52,53)],
		[Vector2i(16,39),Vector2i(17,44),Vector2i(19,47),Vector2i(24,49)],
	]
	for route in routes:
		for i in range(route.size()-1): _carve_road(route[i],route[i+1])
	# 梯田保留明确的水平台阶，与随机毒沼区分。
	for y in range(43,49):
		for x in range(20,29):
			if not road_tiles.has(_idx(x,y)): map[_idx(x,y)]=GameData.T_FLOWER if y%2==0 else GameData.T_DIRT
	# Remove stray obstacles from the four landmark approaches.
	for lm in LANDMARKS:
		var q: Vector2i = lm.pos
		for dy in range(-1,2):
			for dx in range(-1,2):
				if _in_legacy(q.x+dx,q.y+dy):
					if tile_at(q.x+dx,q.y+dy)==GameData.T_WATER:
						bridge_tiles[_idx(q.x+dx,q.y+dy)] = true
					map[_idx(q.x+dx,q.y+dy)] = GameData.T_DIRT
	_extend_wilderness()
	_extend_frontier()
	_extend_outer_ranges()
	_extend_settlement_routes()
	SouthWilds.generate(self)
	_build_settlement_grounds()
	_prepare_habitats()
	_complete_frontier()
	_bai_waterfall()
	south_terrain.generate(self)
	north_terrain.generate(self)
	if not defer_domains: generate_domains()

func generate_domains() -> void:
	regions.generate(self)
	walls.build(self)
	# 首次生成时山体还未建立，_ready 会在分层地形就绪后统一烘焙。
	if blocks!=null: _bake_textures()




# 两处旧路岔口没有单独站名，从接入岔口的上一处可踏查地点开始指路。
const SOUTH_FROM_GROVE := "沿东南山径到岔口，转西南去黄龙江西岸柳林。"
const SOUTH_FROM_BAMBOO := "沿西南古道可到黄龙江渡口营。"
const SOUTH_FROM_WATCH := "沿南路穿过溪谷，可到白骨山石峡口。"
const SOUTH_FROM_BRIDGE := "沿东南山道到岔口，转南去三叉山西麓杉林。"

# 这批地点把 480×480 地表的北缘、西陲、东境和南界补成连续可步行的
# 乡野网络。坐标、路线和采集内容属于本作自由探索设计，不冒充原著测绘。
static var FRONTIER_SITES:Array = [
	{"id":"north_bamboo_gate","name":"北岭竹门","pos":Vector2i(44,12),"kind":"timber","text":"北岭风口的老竹成片倒伏。拾取后可沿山门旧道返回东麓溪谷。"},
	{"id":"north_mist_camp","name":"北雾山坳","pos":Vector2i(120,12),"kind":"lookout","text":"山间雾气聚在低处，北行可到赤黄交汇。"},
	{"id":"stone_saddle","name":"石脊鞍口","pos":Vector2i(166,24),"kind":"lookout","text":"两道石脊在此相接。向东可去云外松林，向南能回赤松林口。"},
	{"id":"east_cold_spring","name":"东岭冷泉","pos":Vector2i(238,14),"kind":"lookout","text":"岩脚泉水清冷，沿北坡可眺望青茅山外缘。此处没有可直接取用的元石。"},
	{"id":"cloud_outside_pines","name":"云外松林","pos":Vector2i(310,18),"kind":"timber","text":"高处松枝被风折断，林间道路向东延伸到东岭风口。"},
	{"id":"far_east_camp","name":"东岭风口","pos":Vector2i(430,20),"kind":"lookout","text":"山口风势很急，沿东北山道可到商量山。"},
	{"id":"west_broken_cliff","name":"西陲断崖","pos":Vector2i(14,112),"kind":"rubble","text":"断崖下积着风化碎石。沿湿地小路南下，可以接回南境竹海。"},
	{"id":"moon_shadow_marsh","name":"月影湿地","pos":Vector2i(18,172),"kind":"lookout","text":"浅水和芦苇交错，夜里会映出月色。水边可以通行，但没有隐藏传送。"},
	{"id":"southwest_old_post","name":"西南石坡","pos":Vector2i(54,198),"kind":"lookout","text":"西侧山坡朝湿地倾斜，沿山脊南下可见低地竹湾。"},
	{"id":"southern_stone_gate","name":"荒南石门","pos":Vector2i(54,342),"kind":"lookout","text":"南界石门是旧山路的分水处。西返湿地，东行可到南岭垭口。"},
	{"id":"red_earth_foothill","name":"赤土岭脚","pos":Vector2i(206,344),"kind":"rubble","text":"赤色山土在雨后露出碎石层。向南可以看见黄龙江北岸的山影。"},
	{"id":"central_south_camp","name":"南岭垭口","pos":Vector2i(300,348),"kind":"lookout","text":"三条山路在垭口交汇，南侧能望见白骨山。"},
	{"id":"southeast_sky_gate","name":"东南天门","pos":Vector2i(430,330),"kind":"lookout","text":"东南高地能看到三叉山外圈。沿东坡下行可到东南断石台。"},
	{"id":"far_south_bamboo","name":"极南竹坡","pos":Vector2i(122,350),"kind":"timber","text":"南界竹坡的枯竹被山风压倒，可收集为木料。北路接回低地竹湾。"},
	{"id":"southeast_broken_stage","name":"东南断石台","pos":Vector2i(466,420),"kind":"rubble","text":"断石台临近南界山口，碎石沿坡滚落。沿外圈道路可返回东南天门。"},
	{"id":"southern_border_camp","name":"南界石脊","pos":Vector2i(454,470),"kind":"lookout","text":"石脊下是弯曲的江岸。向东北可到飞来山。"},
]

# New named sites are sandbox geography, not asserted novel locations.
static var EXPLORATION_SITES:Array = [
	{"id":"bamboo_hollow","name":"东麓竹坳","pos":Vector2i(87,24),"kind":"timber","text":"竹坳内倒伏的青矛竹可收集成木料，带回商铺换取补给。"},
	{"id":"river_ford","name":"溪谷渡口","pos":Vector2i(107,48),"kind":"lookout","text":"木桥连接两岸；北行通往高岭，南路绕过水潭。"},
	{"id":"high_ridge","name":"远山观景台","pos":Vector2i(138,18),"kind":"lookout","text":"山岭连绵。这里适合停步辨认山路，也可以自行打坐温养。"},
	{"id":"stone_gully","name":"东南石滩","pos":Vector2i(145,82),"kind":"rubble","text":"山水冲下的松散石料可以拾取；完整山体仍需要足够破坏力。"},
	{"id":"south_bamboo","name":"南麓竹坡","pos":Vector2i(31,76),"kind":"timber","text":"山脚竹林疏密相间。拾取枯竹不会惊动寨中守卫。"},
	{"id":"old_camp","name":"山民歇脚棚","pos":Vector2i(72,88),"kind":"camp","text":"棚下留有一个行路人补给包；领取后不会再生。"},
	{"id":"cedar_pool","name":"杉林深潭","pos":Vector2i(117,104),"kind":"lookout","text":"深潭旁有一片平坦岸地。打坐和探索均不要求击杀野兽。"},
	{"id":"south_pass","name":"南山石径","pos":Vector2i(46,108),"kind":"rubble","text":"碎石铺成的山路通向林间回环，沿路可以返回三寨。"},
	{"id":"central_camp","name":"溪边营地","pos":Vector2i(96,68),"kind":"camp","text":"一处能歇脚的临时营地。这里的补给由先到的旅人取走。"},
	{"id":"east_watch","name":"东岭望山台","pos":Vector2i(178,36),"kind":"lookout","text":"从东岭眺望青茅山腹地，沿山路可继续进入赤松林。"},
	{"id":"red_pine","name":"赤松林口","pos":Vector2i(208,26),"kind":"timber","text":"风折的松枝可以收集为木料，林地南侧有野鹿活动。"},
	{"id":"upper_ford","name":"上游石桥","pos":Vector2i(218,86),"kind":"lookout","text":"石桥连接东岭与南侧山径，溪岸有普通动物留下的足迹。"},
	{"id":"east_camp","name":"东山猎人棚","pos":Vector2i(228,116),"kind":"camp","text":"猎人留下可领取一次的补给；可在棚下包扎与歇脚。"},
	{"id":"south_stone","name":"南荒碎石坡","pos":Vector2i(152,146),"kind":"rubble","text":"南侧荒坡的散石可收集；继续向东是铁背妖熊栖息的深山。"},
	{"id":"reed_camp","name":"芦岸歇脚地","pos":Vector2i(46,150),"kind":"camp","text":"芦苇岸边有一份行路补给，北路可返回南麓竹坡。"},
	{"id":"cloud_pass","name":"云脊垭口","pos":Vector2i(258,30),"kind":"lookout","text":"云脊的低处连接赤松林与东境松台，沿石路可绕开两侧山体。"},
	{"id":"far_pine","name":"东境松台","pos":Vector2i(294,46),"kind":"timber","text":"高地上堆积着风折松枝，可拾取木料，南路通向云溪长桥。"},
	{"id":"cloud_bridge","name":"云溪长桥","pos":Vector2i(274,104),"kind":"lookout","text":"长桥横过云溪，两岸山路通往东山猎人棚和远岭驿棚。"},
	{"id":"far_camp","name":"远岭驿棚","pos":Vector2i(302,142),"kind":"camp","text":"远行者搭起的遮雨棚，留有一份补给，可以停步包扎与打坐。"},
	{"id":"gravel_valley","name":"东南砾谷","pos":Vector2i(266,204),"kind":"rubble","text":"溪水搬运的松散石料聚在谷底，沿岸可向西进入南泽。"},
	{"id":"south_islet","name":"南泽芦洲","pos":Vector2i(188,212),"kind":"lookout","text":"芦洲旁的木桥连通两岸，向西沿古道返回竹林，向北可回南荒。"},
	{"id":"trail_camp","name":"古道行脚营","pos":Vector2i(108,216),"kind":"camp","text":"古道旁设有行脚营，补给仅可领取一次，之后仍可包扎与歇脚。"},
	{"id":"south_grove","name":"南境竹海","pos":Vector2i(36,206),"kind":"timber","text":"竹林间留有宽敞山径，枯竹可以收集；北行可回芦岸歇脚地。"+SOUTH_FROM_GROVE,"south_hint":SOUTH_FROM_GROVE},
	{"id":"switchback_camp","name":"盘山歇脚棚","pos":Vector2i(332,52),"kind":"camp","text":"翻过云脊后的落脚处。东行沿盘山道抵达白家寨，棚下有一份行路补给。"},
	{"id":"white_stream","name":"白溪渡口","pos":Vector2i(354,92),"kind":"lookout","text":"往北穿白家寨，出北门即到后山大瀑布的深潭。南路绕山下往南泽与熊家寨。"},
	{"id":"east_scree","name":"东崖石坪","pos":Vector2i(412,54),"kind":"rubble","text":"崖下散石可供拾取。西返白家寨，东南可沿鹰回岭继续游历。"},
	{"id":"eagle_pass","name":"鹰回岭","pos":Vector2i(444,142),"kind":"lookout","text":"高岭山路在此折向南方，沿路可经杉林驿棚前往谷底。"},
	{"id":"cedar_station","name":"杉林驿棚","pos":Vector2i(390,206),"kind":"camp","text":"白家至熊家的长路中段，可领取一次补给并包扎歇脚。"},
	{"id":"long_bridge","name":"叠溪长桥","pos":Vector2i(344,256),"kind":"lookout","text":"桥下溪水汇入山脚。向西南经歇脚营下到熊家寨，北路回白溪。"+SOUTH_FROM_BRIDGE,"south_hint":SOUTH_FROM_BRIDGE},
	{"id":"foothill_camp","name":"山脚行旅营","pos":Vector2i(278,284),"kind":"camp","text":"靠近熊家寨的行旅营，可领取一份补给；西南继续下行即到寨口。"},
	{"id":"lowland_bamboo","name":"低地竹湾","pos":Vector2i(160,292),"kind":"timber","text":"古月至熊家的南行古道穿过竹湾，可收集枯竹补充木料。"+SOUTH_FROM_BAMBOO,"south_hint":SOUTH_FROM_BAMBOO},
	{"id":"south_watch","name":"山脚望溪台","pos":Vector2i(218,336),"kind":"lookout","text":"溪谷地势渐低，东北可返回熊家寨；向西接回低地竹湾的环路。"+SOUTH_FROM_WATCH,"south_hint":SOUTH_FROM_WATCH},
]+SouthWilds.SITES+FRONTIER_SITES+SouthTerrain.sites()+NorthernPlainsData.sites()+FiveRegions.sites()

func _extend_frontier() -> void:
	# Separate seed and coordinates preserve every tile of the previous interior.
	_rng.seed=20261119
	for y in 180:
		for x in 240:
			if x>=160 or y>=120: tile_var[_idx(x,y)]=_rng.randf()
	for y in range(1,120): map[_idx(159,y)]=GameData.T_GRASS
	for x in range(1,160): map[_idx(x,119)]=GameData.T_GRASS
	for i in 500:
		var q:=Vector2i(_rng.randi_range(4,240-5),_rng.randi_range(4,180-5))
		if q.x<163 and q.y<123: continue
		for j in _rng.randi_range(3,8):
			var p:=q+Vector2i(_rng.randi_range(-2,2),_rng.randi_range(-2,2))
			map[_idx(p.x,p.y)]=GameData.T_TREE if i%4!=0 else GameData.T_ROCK
	for y in range(8,180-8):
		var x:=191+int(sin(y*0.06)*8)
		for offset in range(-2,2): map[_idx(x+offset,y)]=GameData.T_WATER
	for pond in [Vector3i(219,57,6),Vector3i(84,156,7),Vector3i(172,164,6)]:
		for dy in range(-pond.z,pond.z+1):
			for dx in range(-pond.z,pond.z+1):
				if dx*dx+dy*dy<=pond.z*pond.z: map[_idx(pond.x+dx,pond.y+dy)]=GameData.T_WATER
	var routes:Array=[
		[Vector2i(138,18),Vector2i(166,20),Vector2i(178,36),Vector2i(208,26),Vector2i(224,50),Vector2i(218,86),Vector2i(228,116),Vector2i(210,148),Vector2i(192,164),Vector2i(152,146)],
		[Vector2i(145,82),Vector2i(174,82),Vector2i(218,86)],
		[Vector2i(117,104),Vector2i(128,126),Vector2i(152,146)],
		[Vector2i(152,146),Vector2i(118,154),Vector2i(82,142),Vector2i(46,150),Vector2i(24,134),Vector2i(31,108)],
		[Vector2i(46,108),Vector2i(46,150)],
	]
	for route in routes:
		for i in range(route.size()-1): _carve_road(route[i],route[i+1])
	for site in EXPLORATION_SITES:
		if SouthTerrain.outside(site.pos.x,site.pos.y): continue
		if site.pos.x<160 and site.pos.y<120: continue
		if site.pos.x>=240 or site.pos.y>=180: continue
		for dy in range(-2,3):
			for dx in range(-2,3):
				var p:Vector2i=site.pos+Vector2i(dx,dy)
				if tile_at(p.x,p.y)!=GameData.T_WATER: map[_idx(p.x,p.y)]=GameData.T_DIRT
	for x in 240:
		map[_idx(x,0)]=GameData.T_ROCK
		map[_idx(x,179)]=GameData.T_ROCK
	for y in 180:
		map[_idx(0,y)]=GameData.T_ROCK
		map[_idx(239,y)]=GameData.T_ROCK

func _extend_outer_ranges() -> void:
	# Freeze earlier generators at their original dimensions before adding new land.
	_rng.seed=20261120
	for y in 240:
		for x in 320:
			if x>=240 or y>=180: tile_var[_idx(x,y)]=_rng.randf()
	for y in range(1,180): map[_idx(239,y)]=GameData.T_GRASS
	for x in range(1,240): map[_idx(x,179)]=GameData.T_GRASS
	for i in 760:
		var q:=Vector2i(_rng.randi_range(4,320-5),_rng.randi_range(4,240-5))
		if q.x<243 and q.y<183: continue
		for j in _rng.randi_range(3,9):
			var p:=q+Vector2i(_rng.randi_range(-2,2),_rng.randi_range(-2,2))
			map[_idx(p.x,p.y)]=GameData.T_TREE if i%4!=0 else GameData.T_ROCK
	for y in range(12,226):
		var x:=274+int(sin(y*0.065)*8)
		for offset in range(-2,3): map[_idx(x+offset,y)]=GameData.T_WATER
	for x in range(62,272):
		var y:=204+int(sin(x*0.045)*9)
		for offset in range(-2,2): map[_idx(x,y+offset)]=GameData.T_WATER
	for pond in [Vector3i(298,82,7),Vector3i(222,222,6),Vector3i(62,193,6)]:
		for dy in range(-pond.z,pond.z+1):
			for dx in range(-pond.z,pond.z+1):
				if dx*dx+dy*dy<=pond.z*pond.z: map[_idx(pond.x+dx,pond.y+dy)]=GameData.T_WATER
	var routes:Array=[
		[Vector2i(208,26),Vector2i(246,20),Vector2i(258,30),Vector2i(294,46),Vector2i(306,68),Vector2i(304,96),Vector2i(274,104),Vector2i(302,142),Vector2i(296,180),Vector2i(266,204)],
		[Vector2i(228,116),Vector2i(246,122),Vector2i(274,104)],
		[Vector2i(266,204),Vector2i(246,222),Vector2i(230,232),Vector2i(188,212),Vector2i(148,226),Vector2i(108,216),Vector2i(68,224),Vector2i(36,206),Vector2i(24,172),Vector2i(46,150)],
		[Vector2i(152,146),Vector2i(142,176),Vector2i(156,194),Vector2i(188,212)],
		[Vector2i(192,164),Vector2i(228,182),Vector2i(266,204)],
	]
	for route in routes:
		for i in range(route.size()-1): _carve_road(route[i],route[i+1])
	for site in EXPLORATION_SITES:
		if SouthTerrain.outside(site.pos.x,site.pos.y): continue
		if site.pos.x<240 and site.pos.y<180: continue
		if site.pos.x>=320 or site.pos.y>=240: continue
		for dy in range(-2,3):
			for dx in range(-2,3):
				var p:Vector2i=site.pos+Vector2i(dx,dy)
				if tile_at(p.x,p.y)!=GameData.T_WATER: map[_idx(p.x,p.y)]=GameData.T_DIRT
	for x in 320:
		map[_idx(x,0)]=GameData.T_ROCK
		map[_idx(x,239)]=GameData.T_ROCK
	for y in 240:
		map[_idx(0,y)]=GameData.T_ROCK
		map[_idx(319,y)]=GameData.T_ROCK

func _extend_settlement_routes() -> void:
	_rng.seed=20261121
	# 旧区保留原来的随机数消耗顺序。扩图只增行，不改变旧档的格索引。
	for y in 360:
		for x in SouthTerrain.OLD_SIZE:
			if x>=320 or y>=240: tile_var[_idx(x,y)]=_rng.randf()
	for y in range(1,240): map[_idx(319,y)]=GameData.T_GRASS
	for x in range(1,320): map[_idx(x,239)]=GameData.T_GRASS
	for i in 2100:
		var q:=Vector2i(_rng.randi_range(4,SouthTerrain.OLD_SIZE-5),_rng.randi_range(4,360-5))
		if q.x<323 and q.y<243: continue
		for j in _rng.randi_range(4,10):
			var p:=q+Vector2i(_rng.randi_range(-2,2),_rng.randi_range(-2,2))
			map[_idx(p.x,p.y)]=GameData.T_TREE if i%5!=0 else GameData.T_ROCK
	for y in range(18,330):
		var x:=338+int(sin(y*0.035)*12)
		for offset in range(-2,3): map[_idx(x+offset,y)]=GameData.T_WATER
	for x in range(80,430):
		var y:=270+int(sin(x*0.028)*12)
		for offset in range(-2,3): map[_idx(x,y+offset)]=GameData.T_WATER
	for pond in [Vector3i(394,122,10),Vector3i(444,244,12),Vector3i(110,326,9),Vector3i(292,328,8)]:
		for dy in range(-pond.z,pond.z+1):
			for dx in range(-pond.z,pond.z+1):
				if dx*dx+dy*dy<=pond.z*pond.z: map[_idx(pond.x+dx,pond.y+dy)]=GameData.T_WATER
	# Curving inter-village roads connect the earlier exploration network to both new gates.
	var routes:Array=[
		[Vector2i(294,46),Vector2i(318,40),Vector2i(332,52),Vector2i(344,72),Vector2i(360,66)],
		[Vector2i(360,66),Vector2i(380,46),Vector2i(412,54),Vector2i(446,90),Vector2i(444,142)],
		[Vector2i(360,66),Vector2i(354,92),Vector2i(380,106),Vector2i(414,120),Vector2i(444,142)],
		[Vector2i(302,142),Vector2i(326,132),Vector2i(354,92)],
		[Vector2i(444,142),Vector2i(416,178),Vector2i(390,206),Vector2i(370,230),Vector2i(344,256),Vector2i(308,272),Vector2i(278,284),Vector2i(266,300),Vector2i(248,306)],
		[Vector2i(390,206),Vector2i(422,220),Vector2i(430,264),Vector2i(392,294),Vector2i(344,256)],
		[Vector2i(266,204),Vector2i(290,224),Vector2i(314,242),Vector2i(344,256)],
		[Vector2i(188,212),Vector2i(212,240),Vector2i(228,266),Vector2i(248,306)],
		[Vector2i(108,216),Vector2i(128,242),Vector2i(142,266),Vector2i(160,292),Vector2i(202,306),Vector2i(248,306)],
		[Vector2i(36,206),Vector2i(58,244),Vector2i(88,260),Vector2i(118,286),Vector2i(160,292)],
		[Vector2i(160,292),Vector2i(180,324),Vector2i(218,336),Vector2i(240,326),Vector2i(248,306)],
	]
	for route in routes:
		for i in range(route.size()-1): _carve_road(route[i],route[i+1])
	for site in EXPLORATION_SITES.slice(23,32):
		for dy in range(-2,3):
			for dx in range(-2,3):
				var p:Vector2i=site.pos+Vector2i(dx,dy)
				if tile_at(p.x,p.y)!=GameData.T_WATER: map[_idx(p.x,p.y)]=GameData.T_DIRT
	for settlement in RELOCATED_SETTLEMENTS:
		var q:=Vector2i(settlement.current/TILE)
		for dy in range(-5,6):
			for dx in range(-7,8):
				map[_idx(q.x+dx,q.y+dy)]=GameData.T_DIRT
		_carve_road(q+Vector2i(-7,2),q+Vector2i(7,2))
	for x in 480:
		map[_idx(x,0)]=GameData.T_ROCK
		map[_idx(x,479)]=GameData.T_ROCK
	for y in 480:
		map[_idx(0,y)]=GameData.T_ROCK
		map[_idx(479,y)]=GameData.T_ROCK

func _extend_wilderness() -> void:
	_rng.seed=20261118
	for y in 120:
		for x in 160:
			if x>=80 or y>=60: tile_var[_idx(x,y)]=_rng.randf()
	# Remove former east/south borders; old interior coordinates stay unchanged.
	for y in range(1,60): map[_idx(79,y)]=GameData.T_GRASS
	for x in range(1,80): map[_idx(x,59)]=GameData.T_GRASS
	for i in 380:
		var q:=Vector2i(_rng.randi_range(4,160-5),_rng.randi_range(4,120-5))
		if q.x<83 and q.y<63: continue
		var kind:=GameData.T_TREE if i%4!=0 else GameData.T_ROCK
		for j in _rng.randi_range(3,9):
			var t:=q+Vector2i(_rng.randi_range(-2,2),_rng.randi_range(-2,2))
			map[_idx(t.x,t.y)]=kind
	for y in range(5,120-5):
		var river_x:=104+int(sin(y*0.09)*6)
		for x in range(river_x-2,river_x+2): map[_idx(x,y)]=GameData.T_WATER
	for pond in [Vector3i(121,102,6),Vector3i(32,94,5),Vector3i(136,42,5)]:
		for dy in range(-pond.z,pond.z+1):
			for dx in range(-pond.z,pond.z+1):
				if dx*dx+dy*dy<=pond.z*pond.z: map[_idx(pond.x+dx,pond.y+dy)]=GameData.T_WATER
	var routes: Array = [
		[Vector2i(64,24),Vector2i(77,25),Vector2i(87,24),Vector2i(96,16),Vector2i(112,22),Vector2i(138,18),Vector2i(148,34),Vector2i(137,54)],
		[Vector2i(64,48),Vector2i(82,50),Vector2i(98,48),Vector2i(107,48),Vector2i(118,55),Vector2i(137,54)],
		[Vector2i(52,54),Vector2i(56,70),Vector2i(72,88),Vector2i(95,98),Vector2i(117,104),Vector2i(143,98),Vector2i(145,82),Vector2i(137,54)],
		[Vector2i(24,49),Vector2i(30,64),Vector2i(31,76),Vector2i(22,87),Vector2i(40,104),Vector2i(46,108),Vector2i(72,88)],
		[Vector2i(98,48),Vector2i(96,68),Vector2i(89,76),Vector2i(72,88)],
	]
	for route in routes:
		for i in range(route.size()-1): _carve_road(route[i],route[i+1])
	for site in EXPLORATION_SITES:
		if SouthTerrain.outside(site.pos.x,site.pos.y): continue
		if site.pos.x>=160 or site.pos.y>=120: continue
		for dy in range(-2,3):
			for dx in range(-2,3):
				var q:Vector2i=site.pos+Vector2i(dx,dy)
				if tile_at(q.x,q.y)!=GameData.T_WATER: map[_idx(q.x,q.y)]=GameData.T_DIRT
	for x in 160:
		map[_idx(x,0)]=GameData.T_ROCK
		map[_idx(x,120-1)]=GameData.T_ROCK
	for y in 120:
		map[_idx(0,y)]=GameData.T_ROCK
		map[_idx(160-1,y)]=GameData.T_ROCK

func _build_settlement_grounds() -> void:
	# Public underground entrances connect to existing trails before props are built.
	for entrance in TerrainLayers.ENTRANCES:
		var tile:=Vector2i(entrance.pos/TILE)
		var nearest:=tile
		var best:=INF
		for index in road_tiles:
			var cell:=GameData.surface_cell(index)
			var distance:=Vector2(cell-tile).length_squared()
			if distance<best: best=distance; nearest=cell
		_carve_road(nearest,tile)
		for dy in range(-2,3):
			for dx in range(-2,3): map[_idx(tile.x+dx,tile.y+dy)]=GameData.T_DIRT
	for district in SettlementData.DISTRICTS:
		var base:=Vector2i(district.pos/TILE)
		# Two parallel streets bypass the hall, with cross lanes and a south gate.
		for x in [-5,5]: _carve_road(base+Vector2i(x,-13),base+Vector2i(x,25))
		for y in [-13,-8,2,12,21,25]: _carve_road(base+Vector2i(-15,y),base+Vector2i(15,y))
		_carve_road(base+Vector2i(0,21),base+Vector2i(0,28))
		for house in HOUSE_DATA:
			if house.get("clan","")!=district.id: continue
			var tile:=Vector2i(house.pos/TILE)
			for y in range(tile.y-5,tile.y+3):
				for x in range(tile.x-4,tile.x+5):
					map[_idx(x,y)]=GameData.T_DIRT
					bridge_tiles.erase(_idx(x,y))
			var lane:=base+Vector2i(-5 if tile.x<base.x else 5,tile.y-base.y+2)
			_carve_road(tile+Vector2i(0,2),lane)
		# Small kitchen gardens and a courtyard make inhabited land distinct from wilderness.
		for y in range(17,23):
			for x in range(8,14):
				var p:=base+Vector2i(x,y)
				if not road_tiles.has(_idx(p.x,p.y)): map[_idx(p.x,p.y)]=GameData.T_FLOWER if y%2==0 else GameData.T_DIRT
	for person in SettlementData.PEOPLE:
		var tile:=Vector2i(person.pos/TILE)
		for dy in range(-1,2):
			for dx in range(-1,2): map[_idx(tile.x+dx,tile.y+dy)]=GameData.T_DIRT

func _bai_waterfall() -> void:
	# 潭口与白溪重叠。保持已有道路、寨门和所有建筑的坐标。
	for y in range(-6,7):
		for x in range(-8,9):
			var q:=BAI_POOL+Vector2i(x,y)
			var idx:=_idx(q.x,q.y)
			if road_tiles.has(idx): continue
			var d:=(Vector2(x,y)/Vector2(8,6)).length_squared()
			if d<=1.0: map[idx]=GameData.T_WATER
			elif d<1.35 and map[idx]!=GameData.T_WATER: map[idx]=GameData.T_GRASS
	var lane:=Vector2i(GameData.BAI_VILLAGE/TILE)+Vector2i(-5,-13)
	for offset in [-1,0,1]:
		_carve_road(BAI_BANK+Vector2i(offset,0),lane+Vector2i(offset,0))

func _prepare_habitats() -> void:
	# Small den clearings and approaches make each marked habitat reachable.
	var existing_roads:Array=road_tiles.keys()
	for habitat in WildlifeSystem.ORIGINAL_HABITATS:
		var home_tile:Vector2i=habitat.tile
		var nearest:=home_tile
		var best:=INF
		for index in existing_roads:
			var point:=GameData.surface_cell(index)
			var distance:=Vector2(point-home_tile).length_squared()
			if distance<best:
				best=distance
				nearest=point
		_carve_road(nearest,home_tile)
		for y in range(home_tile.y-1,home_tile.y+2):
			for x in range(home_tile.x-1,home_tile.x+2):
				if tile_at(x,y)!=GameData.T_WATER: map[_idx(x,y)]=GameData.T_GRASS


func _complete_frontier() -> void:
	# 沿旧地表边缘接入三寨与南境的道路。
	var routes:Array=[
		[Vector2i(35,11),Vector2i(44,12),Vector2i(82,8),Vector2i(120,12),Vector2i(166,24),Vector2i(208,14),Vector2i(238,14)],
		[Vector2i(166,24),Vector2i(200,40),Vector2i(238,14),Vector2i(284,18),Vector2i(310,18),Vector2i(350,16),Vector2i(390,24),Vector2i(430,20)],
		[Vector2i(24,49),Vector2i(28,62),Vector2i(14,112),Vector2i(18,172),Vector2i(36,206)],
		[Vector2i(14,112),Vector2i(28,152),Vector2i(18,172),Vector2i(54,198),Vector2i(80,240),Vector2i(54,342),Vector2i(122,350),Vector2i(160,292)],
		[Vector2i(122,350),Vector2i(160,360),Vector2i(206,344),Vector2i(248,350),Vector2i(300,348),Vector2i(360,336),Vector2i(430,330)],
		[Vector2i(300,348),Vector2i(340,380),Vector2i(382,410),Vector2i(466,420),Vector2i(454,470)],
		[Vector2i(430,20),Vector2i(454,60),Vector2i(466,100),Vector2i(454,150),Vector2i(460,210),Vector2i(446,280),Vector2i(430,330)],
	]
	for route in routes:
		for i in range(route.size()-1): _carve_road(route[i],route[i+1])

	for site in FRONTIER_SITES:
		var center:Vector2i=site.pos
		for dy in range(-3,4):
			for dx in range(-3,4):
				var p:=center+Vector2i(dx,dy)
				if not _in_map(p.x,p.y): continue
				var idx:=_idx(p.x,p.y)
				if map[idx]==GameData.T_WATER: bridge_tiles[idx]=true
				map[idx]=GameData.T_DIRT
				road_tiles[idx]=true

	for pond in [Vector3i(68,20,4),Vector3i(8,154,4),Vector3i(278,12,4),Vector3i(472,292,5),Vector3i(76,344,4),Vector3i(356,350,5)]:
		for dy in range(-pond.z,pond.z+1):
			for dx in range(-pond.z,pond.z+1):
				var p:=Vector2i(pond.x+dx,pond.y+dy)
				if not _in_map(p.x,p.y) or road_tiles.has(_idx(p.x,p.y)): continue
				if dx*dx+dy*dy<=pond.z*pond.z: map[_idx(p.x,p.y)]=GameData.T_WATER


func exploration_at(pos: Vector2) -> Dictionary:
	if not on_surface(): return {}
	for site in EXPLORATION_SITES:
		if pos.distance_to(Vector2(site.pos)*TILE+Vector2(16,16))<76: return site
	return {}

func safe_outdoor_position(pos: Vector2) -> Vector2:
	if not collides(pos.x,pos.y,12): return pos
	var q:=TerrainLayers.cell_at(pos)
	for radius in range(1,12):
		for dy in range(-radius,radius+1):
			for dx in range(-radius,radius+1):
				var p:=Vector2(q+Vector2i(dx,dy))*TILE+Vector2(16,16)
				if not collides(p.x,p.y,12): return p
	return Vector2(512,1040)


func random_spawn_position(seed_value: int) -> Vector2:
	# 每个新角色独立抽取。首次快照落盘前再次进入也会落在同一地点。
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var candidates:=PackedVector2Array()
	for site in EXPLORATION_SITES:
		if not GameData.SOUTH_RECT.has_point(site.pos): continue
		if site.id in ["bamboo_hollow","south_pass"]: continue # 避开两处强盗营
		var cell:Vector2i=site.pos+Vector2i.DOWN
		var pos:=TerrainLayers.center(cell)
		if _near_settlement(pos,180.0) or collides(pos.x,pos.y,12): continue
		if blocks.walk_height(cell)!=0 or bridge_tiles.has(_idx(cell.x,cell.y)): continue
		var dangerous:=false
		for habitat in WildlifeSystem.HABITATS:
			if pos.distance_to(WildlifeSystem.center(habitat))<habitat.radius+640:
				dangerous=true
				break
		if not dangerous: candidates.append(pos)
	if candidates.is_empty(): return safe_outdoor_position(Vector2(512,1040))
	return candidates[rng.randi_range(0,candidates.size()-1)]

func _near_settlement(pos: Vector2, distance: float) -> bool:
	for house in HOUSE_DATA:
		if pos.distance_to(house.pos)<distance: return true
	for district in SettlementData.DISTRICTS:
		if district.bounds.grow(distance*0.35).has_point(pos): return true
	return false

func _carve_road(a: Vector2i, b: Vector2i) -> void:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in steps + 1:
		var tt := float(i) / float(maxi(1, steps))
		var x := int(round(lerpf(float(a.x), float(b.x), tt)))
		var y := int(round(lerpf(float(a.y), float(b.y), tt)))
		for oy in range(0, 2):
			if _in_map(x, y + oy):
				var idx := _idx(x, y + oy)
				if map[idx] == GameData.T_WATER:
					bridge_tiles[idx] = true
				map[idx] = GameData.T_DIRT
				road_tiles[idx] = true


func _idx(x: int, y: int) -> int:
	return GameData.surface_index(x,y)


func _in_legacy(x: int, y: int) -> bool:
	return x>=0 and y>=0 and x<80 and y<60


func _in_map(x: int, y: int) -> bool:
	return x>=LO.x and y>=LO.y and x<HI.x and y<HI.y


func tile_at(tx: int, ty: int) -> int:
	if layer>0:
		var kind:=blocks.kind_at(Vector2i(tx,ty),layer)
		return GameData.T_WATER if kind==2 else (GameData.T_ROCK if kind in [1,3,4] else GameData.T_DIRT)
	if not _in_map(tx, ty):
		return GameData.T_ROCK
	return map[_idx(tx, ty)]


func is_solid_tile(t: int) -> bool:
	return t == GameData.T_WATER or t == GameData.T_ROCK or t == GameData.T_TREE or t == GameData.T_GALE


func collides(x: float, y: float, radius: float, allow_water: bool = false) -> bool:
	if shang!=null and shang.active: return shang.collides(Vector2(x,y),radius)
	if in_interior and interior != null:
		return interior.collides_at(Vector2(x,y),radius)
	if layer>0:
		for offset in [Vector2.ZERO,Vector2(-radius,-radius),Vector2(radius,-radius),Vector2(-radius,radius),Vector2(radius,radius)]:
			var cell:=TerrainLayers.cell_at(Vector2(x,y)+offset)
			if not blocks.valid(cell,layer): return true
			if blocks.solid(cell,layer) and not (allow_water and blocks.kind_at(cell,layer)==2): return true
		return false
	if walls.blocks(Vector2(x,y),radius): return true
	if obstacles.blocking_house(destruction,Vector2(x,y),radius)!="": return true
	for i in (1 if radius==0 else 5):
		var px := x
		var py := y
		match i:
			0: px -= radius; py -= radius
			1: px += radius; py -= radius
			2: px -= radius; py += radius
			3: px += radius; py += radius
			_: pass
		var tx := int(floor(px / TILE))
		var ty := int(floor(py / TILE))
		if not _in_map(tx,ty): return true
		if is_solid_tile(tile_at(tx, ty)) and not (allow_water and tile_at(tx,ty)==GameData.T_WATER):
			return true
		if Vector2(px,py).distance_squared_to(GameData.FURNACE)<256.0 and not destruction.broken("furnace"):
			return true
		if Vector2(px,py).distance_squared_to(GameData.BONFIRE)<196.0 and not destruction.broken("bonfire"):
			return true
	return false


func move_body(body: Node2D, dx: float, dy: float, radius: float) -> void:
	# Keep collision sampling shorter than the body radius, including low FPS dashes.
	var steps:=maxi(1,ceili(maxf(absf(dx),absf(dy))/maxf(4.0,radius*0.5)))
	var step:=Vector2(dx,dy)/steps
	for i in steps:
		if step.x!=0 and can_step(body,body.position+Vector2(step.x,0),radius):
			body.position.x += step.x
		if step.y!=0 and can_step(body,body.position+Vector2(0,step.y),radius):
			body.position.y += step.y

func can_step(body: Node2D, to: Vector2, radius: float) -> bool:
	if on_surface() and not blocks.can_cross(TerrainLayers.cell_at(body.position),TerrainLayers.cell_at(to)): return false
	return not collides(to.x,to.y,radius,body is Player)

func water_at(pos: Vector2) -> bool:
	if shang!=null and shang.active: return false
	if in_interior: return false
	var cell:=TerrainLayers.cell_at(pos)
	return blocks.valid(cell,layer) and tile_at(cell.x,cell.y)==GameData.T_WATER

func swimming_at(pos: Vector2) -> bool:
	return water_at(pos) and not environment.frozen(TerrainLayers.cell_at(pos),layer)

func sailing_at(pos:Vector2) -> bool:
	return on_surface() and GameData.EAST_RECT.has_point(TerrainLayers.cell_at(pos)) and swimming_at(pos)

func water_speed(pos: Vector2) -> float:
	if not water_at(pos): return 1.0
	if not swimming_at(pos): return 0.9
	if sailing_at(pos): return 1.65
	for direction in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		if not water_at(pos+direction*32): return 0.7
	return 0.5

func on_surface() -> bool:
	return layer==0 and not in_interior and not (shang!=null and shang.active)

func map_texture(map_layer: int) -> Texture2D:
	return minimap_texture if map_layer==0 else blocks.minimaps[map_layer]

func attack_obstacle(pos: Vector2, attack_height: int = 0, radius: float = 0) -> Dictionary:
	if shang!=null and shang.active: return shang.obstacle(pos,radius)
	if in_interior:
		for id in HouseInterior.FIXTURES:
			var full_id:String="interior:"+interior.house_id+":"+id
			if not destruction.objects.has(full_id) or destruction.broken(full_id): continue
			if destruction.structure_blocks(full_id,destruction.objects[full_id].rect,pos,radius): return {"id":full_id,"pos":pos,"block":false}
		return {}
	if layer==0:
		if walls.blocks(pos,radius): return {"id":"settlement_wall","pos":pos,"block":false}
		var house_id:=obstacles.blocking_house(destruction,pos,radius,true)
		if house_id!="": return {"id":house_id,"pos":pos,"block":false}
	for offset in [Vector2.ZERO,Vector2(-radius,-radius),Vector2(radius,-radius),Vector2(-radius,radius),Vector2(radius,radius)]:
		var cell:=TerrainLayers.cell_at(pos+offset)
		if not blocks.valid(cell,layer): return {"id":"boundary","pos":pos,"block":false}
		if layer>0 and blocks.kind_at(cell,layer) in [1,3,4]: return {"id":blocks.key(cell,layer),"cell":cell,"pos":pos,"block":true}
		if layer==0:
			var tile_id:="tile:%d:%d"%[cell.x,cell.y]
			if destruction.objects.has(tile_id) and not destruction.broken(tile_id): return {"id":tile_id,"pos":pos,"block":false}
			var h:=blocks.walk_height(cell)
			if h>maxi(attack_height,0):
				var lateral:=attack_height<=0
				return {"id":blocks.key(cell,0,1 if lateral else h),"cell":cell,"pos":pos,"block":true,"lateral":lateral}
		if radius==0: break
	if layer==0:
		for id in ["bonfire","furnace"]:
			if destruction.objects.has(id) and not destruction.broken(id) and Rect2(destruction.objects[id].rect).grow(radius).has_point(pos): return {"id":id,"pos":pos,"block":false}
	return {}

func attack_trace(from: Vector2, to: Vector2, radius: float = 0) -> Dictionary:
	var steps:=maxi(1,ceili(from.distance_to(to)/4.0))
	var height:=blocks.walk_height(TerrainLayers.cell_at(from)) if on_surface() else 0
	for i in range(1,steps+1):
		var point:=from.lerp(to,float(i)/steps)
		var obstacle:=attack_obstacle(point,height,radius)
		if not obstacle.is_empty(): return obstacle
	return {}

func conversation_clear(from: Vector2, to: Vector2) -> bool:
	# Climbable hill tiers do not silence nearby people; walls and solid props do.
	var steps:=maxi(1,ceili(from.distance_to(to)/4.0))
	for i in range(1,steps):
		var point:=from.lerp(to,float(i)/steps)
		if collides(point.x,point.y,0,true): return false
	return true

func attack_clear(from: Vector2, to: Vector2, target_id: String = "") -> bool:
	var obstacle:=attack_trace(from,to)
	return obstacle.is_empty() or obstacle.id==target_id

func aimed_block(from: Vector2, target: Vector2, reach: float = 80) -> Dictionary:
	if shang!=null and shang.active: return {}
	if in_interior: return {}
	var delta:=target-from
	var end:=from+delta.limit_length(reach)
	var obstacle:=attack_trace(from,end)
	if not obstacle.is_empty():
		return blocks.info(obstacle.cell,layer,obstacle.get("lateral",false)) if obstacle.block else {}
	return blocks.info(TerrainLayers.cell_at(end),layer)

func safe_position(pos: Vector2, allow_water: bool = false) -> Vector2:
	if allow_water and pos.is_finite() and not collides(pos.x,pos.y,12,true): return pos
	if layer==0: return safe_outdoor_position(pos)
	if not pos.is_finite(): pos=Vector2(592,592)
	var area:=TerrainLayers.bounds(layer).grow(-16)
	pos=pos.clamp(area.position,area.end)
	var start:=TerrainLayers.cell_at(pos)
	if not collides(pos.x,pos.y,12): return pos
	for radius in range(1,128):
		for y in range(-radius,radius+1):
			for x in range(-radius,radius+1):
				if absi(x)!=radius and absi(y)!=radius: continue
				var p:=TerrainLayers.center(start+Vector2i(x,y))
				if not collides(p.x,p.y,12): return p
	return Vector2(592,592)


func _draw() -> void:
	if preparing_arrival: return
	if layer>0:
		draw_rect(Rect2(camera_pos,view_size),Color("10171b"))
		blocks.draw(self,Rect2(camera_pos,view_size),layer)
		environment.draw(self,get_parent(),Rect2(camera_pos,view_size))
		return
	var tsec:=fposmod(get_parent().weather.now,3600.0)
	if not ground_tiles.is_empty():
		for key in _ensure_terrain(Rect2(camera_pos,view_size).grow(TILE)):
			var chunk:Dictionary=terrain_chunks[key]
			draw_texture(chunk.texture,chunk.rect.position)
	else:
		_draw_tiles_fallback()

	if blocks!=null:
		details.relief.cast_shadows(self)
		blocks.draw(self,Rect2(camera_pos,view_size),0)
	RegionArt.draw(self,detail_view(),tsec)
	_draw_stations()
	if camera_pos.y+view_size.y>=SouthWilds.START_Y*TILE and camera_pos.x<SouthTerrain.OLD_SIZE*TILE and camera_pos.y<SouthTerrain.OLD_SIZE*TILE:
		preload("res://scripts/art/SouthWildsArt.gd").draw(self,Rect2(camera_pos,view_size))
	environment.draw(self,get_parent(),Rect2(camera_pos,view_size))


func _draw_tiles_fallback() -> void:
	var x0 := max(LO.x, int(camera_pos.x / TILE) - 1)
	var y0 := max(LO.y, int(camera_pos.y / TILE) - 1)
	var x1 := min(HI.x - 1, int((camera_pos.x + view_size.x) / TILE) + 1)
	var y1 := min(HI.y - 1, int((camera_pos.y + view_size.y) / TILE) + 1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			draw_rect(Rect2(x * TILE, y * TILE, TILE, TILE), _tile_color(x, y))


func prepare_ground_source(index:int) -> void:
	# 加载画面可逐张准备。主线程独占 Image 与贴图，地形生成线程只更新地图数据。
	if ground_tiles.has(index): return
	if index<6:
		if floor_image==null:
			floor_image=PaintedArt.TERRAIN.get_image()
			floor_image.convert(Image.FORMAT_RGBA8)
		var base:=floor_image.get_region(Rect2i((index%3)*512,(index/3)*512,512,512))
		base.resize(128,128,Image.INTERPOLATE_LANCZOS)
		ground_tiles[index]=base
		return
	var file:String=["paving","earth","courtyard","meadow","forest","moss","gravel"][index-6]
	var texture:Texture2D=load("res://assets/shang_city/"+file+".png")
	var surface:=texture.get_image()
	surface.convert(Image.FORMAT_RGBA8)
	surface.resize(256,256,Image.INTERPOLATE_LANCZOS)
	ground_tiles[index]=surface

func _prepare_ground_tiles() -> void:
	for i in 13: prepare_ground_source(i)
	if not ground_tiles.has(NorthTerrain.FIRST_TEXTURE): NorthTerrain.prepare_textures(ground_tiles)
	if not ground_tiles.has(RegionalTerrain.FIRST): RegionalTerrain.prepare_textures(ground_tiles)

func _bake_textures() -> void:
	var t0 := Time.get_ticks_msec()
	_prepare_ground_tiles()
	var mini:=_minimap_copy()
	var terrain_changes:=blocks.surface_changes()
	for y in MH: _paint_minimap_row(mini,y,terrain_changes)
	if _base_minimap==null and blocks.damage.is_empty():
		_base_minimap=mini.duplicate()
		_base_tiles=map.duplicate()
	_publish_minimap(mini)
	print("WORLD minimap ms=%d; terrain cache limit=%d" % [Time.get_ticks_msec()-t0,MAX_TERRAIN_CHUNKS])

func bake_loaded_map() -> void:
	# 进档时保留完整旧图，分帧绘制后一次替换，避免显示半张地图。
	var mini:=_minimap_copy()
	var terrain_changes:=blocks.surface_changes()
	var until:=Time.get_ticks_usec()+10000
	for y in MH:
		_paint_minimap_row(mini,y,terrain_changes)
		if Time.get_ticks_usec()>=until:
			await get_tree().process_frame
			until=Time.get_ticks_usec()+10000
	_publish_minimap(mini)

func _minimap_copy() -> Image:
	if _base_minimap!=null: return _base_minimap.duplicate()
	return Image.create(MW,MH,false,Image.FORMAT_RGBA8)

func _paint_minimap_row(mini:Image,y:int,terrain_changes:Dictionary) -> void:
	var first:=y*MW
	if _base_minimap!=null:
		for x in MW:
			var idx:=first+x
			if map[idx]!=_base_tiles[idx] or terrain_changes.has(idx): mini.set_pixel(x,y,_minimap_color(x+LO.x,y+LO.y))
		return
	# 每格用已有字节数组取色。稀疏的商路、城墙、界壁与改造痕迹在末行统一覆盖，
	# 无需给四百多万个格子各做寻路表查询、地块键拼接和重复高度计算。
	var gy:=y+LO.y
	var north:=gy<NorthTerrain.PASS
	var central:=not north and gy<NorthTerrain.SOUTH
	var left:=GameData.WEST_RECT.size.x
	var right:=left+GameData.SOUTH_RECT.size.x
	var heights:=blocks.heights
	var water:=south_terrain.rivers
	var codes:=regions.biome
	var trees:=south_terrain.vegetation
	var plains:=north_terrain.biomes
	var north_row:=y*GameData.NORTH_RECT.size.x-left
	for x in MW:
		var i:=first+x
		var outer:=central or x<left or x>=right
		var h:=heights[i]
		var tile:=map[i]
		var c:Color
		if water[i]!=0 and tile==GameData.T_WATER:
			c=SouthTerrain.river_ink(x+LO.x,gy,water[i])
		elif outer:
			c=RegionalTerrain.PALETTE[codes[i]]
			if h>0: c=c.lerp(Color("f1deb0"),float(h)*0.13)
			elif tile==GameData.T_TREE: c=c.darkened(0.38)
			elif tile==GameData.T_ROCK: c=c.darkened(0.29)
		elif h>0:
			c=Color("697c52").lerp(Color("b9b7a3"),clampf(h/5.0,0,1)) if north else south_terrain.hill_color(i,h)
		elif tile==GameData.T_WATER: c=Color("316e80")
		elif tile==GameData.T_TREE: c=Color("345b43")
		elif tile==GameData.T_ROCK: c=Color("515f51")
		elif tile==GameData.T_RUIN: c=Color("786c58")
		elif tile==GameData.T_DIRT: c=Color("968a64")
		else: c=NorthTerrain.INK[plains[north_row+x]] if north else SouthTerrain.FOREST[trees[i]]
		# 与 _shade_ink 使用同一换算。整图内联，减少生成时的数百万次调用。
		if atlas_light[i]!=128:
			var light:=(atlas_light[i]-128)/255.0
			c=c.lerp(ATLAS_GLOW,light) if light>0.0 else c.darkened(-light)
		mini.set_pixel(x,y,c)
	if y==MH-1: _minimap_features(mini,terrain_changes)

func _minimap_features(mini:Image,changes:Dictionary) -> void:
	for group:Dictionary in [road_tiles,bridge_tiles,changes]:
		for idx:int in group:
			var cell:=GameData.surface_cell(idx)
			if GameData.MAP_RECT.has_point(cell):
				mini.set_pixel(cell.x-LO.x,cell.y-LO.y,_minimap_color(cell.x,cell.y))
	for cell:Vector2i in walls.cells:
		mini.set_pixel(cell.x-LO.x,cell.y-LO.y,Color("464d45"))
	for delta in range(-2,3):
		for gx in [GameData.WEST_RECT.end.x+delta,GameData.EAST_RECT.position.x+delta]:
			for y in MH: mini.set_pixel(gx-LO.x,y,_minimap_color(gx,y+LO.y))
		for gy in [NorthTerrain.PASS+delta,NorthTerrain.SOUTH+delta]:
			for x in range(GameData.SOUTH_RECT.position.x,GameData.SOUTH_RECT.end.x):
				mini.set_pixel(x-LO.x,gy-LO.y,_minimap_color(x,gy))

func _publish_minimap(mini:Image) -> void:
	light_revision+=1
	details.invalidate()
	_materials.resize(map.size())
	_materials.fill(0)
	terrain_chunks.clear()
	shoulders.paving.clear()
	terrain_prefetch.clear()
	_terrain_visible.clear()
	dirty_chunks.clear()
	minimap_dirty=false
	minimap_image=mini
	minimap_texture = ImageTexture.create_from_image(mini)
	queue_redraw()

func _chunk_keys(view:Rect2) -> Array[Vector2i]:
	var visible_keys:Array[Vector2i]=[]
	var span:=CHUNK_TILES*TILE
	var columns:=HI.x/CHUNK_TILES
	var rows:=HI.y/CHUNK_TILES
	for y in range(clampi(floori(view.position.y/span),LO.y/CHUNK_TILES,rows),clampi(ceili(view.end.y/span),LO.y/CHUNK_TILES,rows)):
		for x in range(clampi(floori(view.position.x/span),LO.x/CHUNK_TILES,columns),clampi(ceili(view.end.x/span),LO.x/CHUNK_TILES,columns)):
			visible_keys.append(Vector2i(x,y))
	return visible_keys

# 真实角色页进场时，在过场内分帧完成落脚处的图块。只读已经迁移、恢复和校正过的视野。
# 未完成的图块留在普通预取队列里，地表编辑和换档采用相同的作废逻辑。
func prepare_arrival() -> void:
	if on_surface():
		var keys:=_chunk_keys(Rect2(camera_pos,view_size).grow(TILE))
		var until:=Time.get_ticks_usec()+6300
		for key in keys:
			while not terrain_chunks.has(key):
				if not terrain_prefetch.has(key): terrain_prefetch[key]=_terrain_job(key)
				var job:Dictionary=terrain_prefetch[key]
				while job.next<job.count and Time.get_ticks_usec()<until: _paint_chunk_step(job)
				if job.next>=job.count:
					_finish_chunk(key,job)
					_trim_terrain(keys)
				if Time.get_ticks_usec()>=until:
					await get_tree().process_frame
					until=Time.get_ticks_usec()+6300
		_terrain_visible=keys
	preparing_arrival=false
	queue_redraw()
	# 把首帧遮挡、地层和树木挂载留在过场内，不提前推进居民日程或玩家状态。
	await get_tree().process_frame
	await get_tree().process_frame

func _ensure_terrain(view: Rect2) -> Array[Vector2i]:
	var visible_keys:=_chunk_keys(view)
	for key in visible_keys:
		if not terrain_chunks.has(key): _bake_chunk(key)
		terrain_use+=1
		terrain_chunks[key].used=terrain_use
	_terrain_visible=visible_keys
	_trim_terrain(visible_keys)
	return visible_keys

func _trim_terrain(visible_keys: Array[Vector2i]) -> void:
	# Keep the current viewport and a bounded number of recently visited chunks.
	while terrain_chunks.size()>maxi(MAX_TERRAIN_CHUNKS,visible_keys.size()):
		var oldest:=Vector2i(-1,-1)
		var stamp:=terrain_use+1
		for key in terrain_chunks:
			if not visible_keys.has(key) and int(terrain_chunks[key].used)<stamp:
				stamp=int(terrain_chunks[key].used)
				oldest=key
		if stamp>terrain_use: break
		terrain_chunks.erase(oldest)
		dirty_chunks.erase(oldest)

func _bake_chunk(key: Vector2i) -> void:
	var job:Dictionary=terrain_prefetch.get(key,{})
	if job.is_empty(): job=_terrain_job(key)
	while job.next<job.count: _paint_chunk_step(job)
	_finish_chunk(key,job)

func _terrain_job(key: Vector2i) -> Dictionary:
	var origin:=key*CHUNK_TILES
	var dimensions:=Vector2i(mini(CHUNK_TILES,HI.x-origin.x),mini(CHUNK_TILES,HI.y-origin.y))
	var image:=Image.create(dimensions.x*TILE,dimensions.y*TILE,false,Image.FORMAT_RGBA8)
	return {"origin":origin,"dimensions":dimensions,"image":image,"next":0,"count":dimensions.x*dimensions.y}

func _paint_chunk_step(job: Dictionary) -> void:
	var index:int=job.next
	var origin:Vector2i=job.origin
	var width:int=job.dimensions.x
	var x:=index%width
	var y:=origin.y+index/width
	if x==0:
		# 逐行准备一圈邻格，保证分帧预取也不会在开头一次烘焙整块。
		_prime_materials(origin.x-1,origin.x+width+1,y-1 if index==0 else y+1,y+2)
	_paint_tile(job.image,origin.x+x,y,origin*TILE,true)
	job.next+=1

func _prime_materials(x0:int,x1:int,y0:int,y1:int) -> void:
	if _materials.is_empty(): _materials.resize(map.size())
	var start:=maxi(x0,LO.x)
	var stop:=mini(x1,HI.x)
	for y in range(maxi(y0,LO.y),mini(y1,HI.y)):
		var base:=GameData.surface_index(start,y)-start
		for x in range(start,stop):
			if _materials[base+x]==0: _materials[base+x]=_ground_material(x,y)

func _finish_chunk(key: Vector2i, job: Dictionary) -> void:
	terrain_use+=1
	terrain_chunks[key]={"image":job.image,"texture":ImageTexture.create_from_image(job.image),"rect":Rect2(Vector2(job.origin)*TILE,Vector2(job.dimensions)*TILE),"used":terrain_use}
	terrain_prefetch.erase(key)

func _prefetch_terrain(view: Rect2) -> void:
	# Idle time prepares the next 512 px of travel. Do at most ~2 ms of tile
	# painting per frame; a newly visible chunk can finish its partial job.
	var ahead:=view.grow(512)
	var span:=CHUNK_TILES*TILE
	var wanted:Array[Vector2i]=[]
	for y in range(maxi(LO.y/CHUNK_TILES,floori(ahead.position.y/span)),mini(HI.y/CHUNK_TILES,ceili(ahead.end.y/span))):
		for x in range(maxi(LO.x/CHUNK_TILES,floori(ahead.position.x/span)),mini(HI.x/CHUNK_TILES,ceili(ahead.end.x/span))):
			var key:=Vector2i(x,y)
			if not _terrain_visible.has(key): wanted.append(key)
	wanted.sort_custom(func(a:Vector2i,b:Vector2i): return (Vector2(a)*span+Vector2.ONE*span*0.5).distance_squared_to(view.get_center())<(Vector2(b)*span+Vector2.ONE*span*0.5).distance_squared_to(view.get_center()))
	# Wide/high-resolution views must not continually prefetch and evict the
	# same neighbours when all slots are occupied by the visible ground.
	wanted.resize(mini(wanted.size(),maxi(0,MAX_TERRAIN_CHUNKS-_terrain_visible.size())))
	wanted=wanted.filter(func(key:Vector2i): return not terrain_chunks.has(key))
	for key:Vector2i in terrain_prefetch.keys():
		if not wanted.has(key): terrain_prefetch.erase(key)
	if wanted.is_empty(): return
	var key:Vector2i=wanted[0]
	if not terrain_prefetch.has(key): terrain_prefetch[key]=_terrain_job(key)
	var job:Dictionary=terrain_prefetch[key]
	var deadline:=Time.get_ticks_usec()+2000
	while job.next<job.count and Time.get_ticks_usec()<deadline: _paint_chunk_step(job)
	if job.next==job.count:
		_finish_chunk(key,job)
		_trim_terrain(_terrain_visible)


func _tile_color(x: int, y: int) -> Color:
	var t := map[_idx(x, y)]
	var v := tile_var[_idx(x, y)]
	var gz := zone_at(Vector2(x * TILE, y * TILE))
	match t:
		GameData.T_GRASS:
			var gc: Color = ZONE_GRASS.get(gz, Color("#203623"))
			return gc.lightened(0.08) if v > 0.5 else gc
		GameData.T_DIRT:
			var dc: Color = ZONE_DIRT.get(gz, Color("#b19364"))
			if road_tiles.has(_idx(x, y)):
				dc = dc.lightened(0.12)
			elif v > 0.5:
				dc = dc.darkened(0.05)
			return dc
		GameData.T_WATER: return Color("#448b8a")
		GameData.T_ROCK: return Color("#2a2f2a")
		GameData.T_TREE: return Color("#1c2c1c")
		GameData.T_FLOWER: return Color("#233a25") if v > 0.5 else Color("#203623")
		GameData.T_RUIN: return Color("#2c2a26")
	return Color("#203623")


func paving_at(x:int,y:int) -> int:
	var zone:=surface_zone_at(Vector2(x*TILE,y*TILE))
	if zone.begins_with("market_"):
		return {"central":6,"west":7,"east":8,"north":7,"south":7}[FiveRegions.region_at(Vector2i(x,y))]
	return 6 if zone in ["village","bai"] else (8 if zone=="xiong" else 7)

func _paint_tile(image: Image, x: int, y: int, origin: Vector2i = Vector2i.ZERO, primed:bool=false) -> void:
	var p:=Vector2i(x*TILE,y*TILE)-origin
	var ix:=GameData.surface_index(x,y)
	var t:=map[ix]
	var cell:=Rect2i(posmod(x,8)*TILE,posmod(y,8)*TILE,TILE,TILE)
	if not primed: _prime_materials(x-1,x+2,y-1,y+2)
	var base:=_materials[ix]
	var inside:=x>LO.x and y>LO.y and x<HI.x-1 and y<HI.y-1
	if base>=RegionalTerrain.FIRST:
		# 邻近海面取实际水色。相邻水深之间不露出原本的绿色草地底图。
		image.blit_rect(ground_tiles[base],cell,p)
		if inside and not road_tiles.has(ix):
			ShoreArt.feather(image,p,ground_tiles,map,regions.biome,ix)
			ShoreArt.stamp(image,p,map,ix,x>=GameData.EAST_RECT.position.x)
	elif not SouthTerrain.outside(x,y) and y>=SouthWilds.START_Y and (absi(x-160)<=10 or absi(x-320)<=10):
		_paint_south_foothill(image,p,cell,x,y)
	elif base<=12 and inside:
		image.blit_rect(ground_tiles[base],cell,p)
		var left:=_materials[ix-1]
		var right:=_materials[ix+1]
		var up:=_materials[ix-MW]
		var down:=_materials[ix+MW]
		if left!=base or right!=base or up!=base or down!=base or _materials[ix-MW-1]!=base or _materials[ix-MW+1]!=base or _materials[ix+MW-1]!=base or _materials[ix+MW+1]!=base:
			shoulders.soil_edge(self,image,p,x,y,base,left,right,up,down)
	else:
		image.blit_rect(ground_tiles[9],cell,p)
		var base_edges:=0
		for i in 4:
			var side:Vector2i=[Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN][i]
			if _natural_ground_material(x+side.x,y+side.y)!=base: base_edges|=1<<i
		if base!=9: _blend_ground_tile(image,p,x,y,base,base_edges)
	if bridge_tiles.has(ix):
		bridge_art.paint(image,p,x,y,bridge_tiles)
		return
	var material_index:=0
	match t:
		GameData.T_DIRT:
			# 内圈的覆盖率与铺面类型由路沿一起求出。地图外缘无完整邻格。
			if x==LO.x or x==HI.x-1 or y==LO.y or y==HI.y-1: material_index=paving_at(x,y)
		GameData.T_WATER: material_index=0 if RegionalTerrain.covers(x,y) else 2
		GameData.T_ROCK,GameData.T_RUIN: material_index=3
		GameData.T_TREE: material_index=0 if RegionalTerrain.covers(x,y) else 10
	if t==GameData.T_RUIN: material_index=8
	if inside and t in [GameData.T_DIRT,GameData.T_GRASS,GameData.T_FLOWER,GameData.T_TREE,GameData.T_ROCK]:
		shoulders.paint(self,image,p,x,y)
		if t==GameData.T_DIRT: material_index=0
	if material_index>0:
		var edges:=0
		if inside:
			edges=int(map[ix-1]!=t)+2*int(map[ix+1]!=t)+4*int(map[ix-MW]!=t)+8*int(map[ix+MW]!=t)
		else:
			for i in 4:
				var side: Vector2i=[Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN][i]
				if tile_at(x+side.x,y+side.y)!=t: edges|=1<<i
		_blend_ground_tile(image,p,x,y,material_index,edges)
	if t==GameData.T_WATER:
		south_terrain.paint_water(image,p,Vector2i(x,y))
	if t==GameData.T_FLOWER:
		_image_circle(image,p.x+12,p.y+15,2,Color("dfce9f"))
		_image_circle(image,p.x+22,p.y+23,2,Color("bda9d0"))


# 两侧山脚仅混合底纹。分区、道路、物件和可破坏山体仍用原坐标。
static func _foothill_edge(border:int,row:float) -> float:
	var phase:=row+border*0.37
	return border+3.2*sin(phase*0.19)+1.6*sin(phase*0.47)+0.48*cos(phase*1.32)

func _paint_south_foothill(image:Image,p:Vector2i,cell:Rect2i,x:int,y:int) -> void:
	var border:=160 if x<240 else 320
	var west:Image=ground_tiles[11 if border==160 else 12]
	var east:Image=ground_tiles[12 if border==160 else 10]
	var edge:=_foothill_edge(border,y+0.5)
	if absf(x+0.5-edge)>6.0:
		image.blit_rect(west if x<edge else east,cell,p)
		return
	# 用世界像素连续取样。只在过渡带烘焙时计算，切换地块不会重置纹理。
	for dy in TILE:
		var rim:=_foothill_edge(border,y+(dy+0.5)/TILE)
		var sy:=cell.position.y+dy
		for dx in TILE:
			var sx:=cell.position.x+dx
			var a:=west.get_pixel(sx,sy)
			var b:=east.get_pixel(sx,sy)
			var offset:=x+(dx+0.5)/TILE-rim
			var grain:=(b.g-a.g)*1.7
			image.set_pixel(p.x+dx,p.y+dy,a.lerp(b,smoothstep(-3.4,3.4,offset+grain)))

func _natural_ground_material(x: int, y: int) -> int:
	if _materials.is_empty() or not _in_map(x,y): return _ground_material(x,y)
	var i:=GameData.surface_index(x,y)
	if _materials[i]==0: _materials[i]=_ground_material(x,y)
	return _materials[i]

func _ground_material(x:int,y:int) -> int:
	if RegionalTerrain.covers(x,y): return RegionalTerrain.FIRST+regions.code_at(x,y)
	if y<NorthTerrain.PASS: return NorthTerrain.FIRST_TEXTURE+north_terrain.at(x,y)
	# Surface art only; geology, walkability and the saved map remain authoritative.
	if x>LO.x and y>LO.y and x<HI.x-1 and y<HI.y-1:
		var i:=GameData.surface_index(x,y)
		if map[i-1]==GameData.T_WATER or map[i+1]==GameData.T_WATER or map[i-MW]==GameData.T_WATER or map[i+MW]==GameData.T_WATER: return 12
	else:
		for side in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			if tile_at(x+side.x,y+side.y)==GameData.T_WATER: return 12
	# 旧图生态区的矩形分界只用于规则。表土随低频地貌弯曲，村落、道路与水线仍取实地。
	var at:=Vector2(x,y)
	if x>=-7 and y>=-7 and x<SouthTerrain.OLD_SIZE+7 and y<SouthWilds.START_Y:
		at+=Vector2(shoulders.soil.get_noise_2d(x,y),shoulders.soil.get_noise_2d(x+421,y-178))*7.5
	var zone:=surface_zone_at(at*TILE)
	if zone==SouthTerrain.LAND: return 10
	if zone in ["marsh","southern_marsh","valley",SouthWilds.RIVER]: return 11
	if zone in ["forest","south_forest","east_frontier",SouthWilds.RIDGES]: return 10
	if zone in ["rock","ridge","outer_ridge","cloud_range",SouthWilds.GORGE]: return 12
	return 9


func _blend_ground_tile(image: Image, p: Vector2i, x: int, y: int, material_index: int, edges: int, strength: float = 1.0) -> void:
	var repeat_size:=8 if material_index>=6 else 4
	var cell:=Rect2i(posmod(x,repeat_size)*TILE,posmod(y,repeat_size)*TILE,TILE,TILE)
	if edges==0 and strength==1.0:
		image.blit_rect(ground_tiles[material_index],cell,p)
		return
	image.blend_rect(ground_edge(material_index,cell,edges,strength),Rect2i(0,0,TILE,TILE),p)

func ground_edge(material_index:int,cell:Rect2i,edges:int,strength:float=1.0) -> Image:
	var key:=Vector3i(material_index,cell.position.x+cell.position.y*256,edges+roundi(strength*100)*16)
	if not terrain_edges.has(key):
		var tile:Image=ground_tiles[material_index].get_region(cell)
		if edges>0 or strength<1:
			# 同一轮廓的不同纹理格共享羽化值。地表素材在导入后已统一为 RGBA8。
			var mask:=_edge_mask(material_index in [7,10,11,12],edges,strength)
			var pixels:=tile.get_data()
			for i in TILE*TILE: pixels[i*4+3]=mask[i]
			tile.set_data(TILE,TILE,false,Image.FORMAT_RGBA8,pixels)
		terrain_edges[key]=tile
	return terrain_edges[key]


func _edge_mask(wide:bool,edges:int,strength:float) -> PackedByteArray:
	var key:=Vector3i(int(wide),edges,roundi(strength*100))
	if _edge_masks.has(key): return _edge_masks[key]
	# 使用与源纹理相同的 RGBA8 转换，保留边缘及角落的混合精度。
	var alpha:=Image.create(TILE,TILE,false,Image.FORMAT_RGBA8)
	for yy in TILE:
		for xx in TILE:
			var fade:=1.0
			var rim:=(10.0 if wide else 5.0)+sin(float(xx+yy)*0.7)*1.5
			if edges&1: fade*=smoothstep(0.0,rim,float(xx))
			if edges&2: fade*=smoothstep(0.0,rim,float(TILE-1-xx))
			if edges&4: fade*=smoothstep(0.0,rim,float(yy))
			if edges&8: fade*=smoothstep(0.0,rim,float(TILE-1-yy))
			alpha.set_pixel(xx,yy,Color(0,0,0,fade*strength))
	var mask:=PackedByteArray()
	mask.resize(TILE*TILE)
	var rgba:=alpha.get_data()
	for i in mask.size(): mask[i]=rgba[i*4+3]
	_edge_masks[key]=mask
	return mask

func _image_circle(image: Image, cx: int, cy: int, r: int, col: Color) -> void:
	for yy in range(-r, r + 1):
		for xx in range(-r, r + 1):
			if xx * xx + yy * yy <= r * r:
				var ix := cx + xx
				var iy := cy + yy
				if ix >= 0 and iy >= 0 and ix < image.get_width() and iy < image.get_height():
					image.set_pixel(ix, iy, col)


func _shade_ink(i:int,c:Color) -> Color:
	var light:=(atlas_light[i]-128)/255.0
	if light>0.0: return c.lerp(ATLAS_GLOW,light)
	return c.darkened(-light)

func _minimap_color(x: int, y: int) -> Color:
	if walls.cells.has(Vector2i(x,y)): return Color("464d45")
	var idx:=_idx(x,y)
	var river:=south_terrain.rivers[idx]
	if river!=0 and map[idx]==GameData.T_WATER:
		return SouthTerrain.river_ink(x,y,river)
	if blocks!=null and blocks.height_at(Vector2i(x,y))!=0:
		var rock:=blocks.color_at(Vector2i(x,y),0)
		return rock if atlas_light[idx]==128 or blocks.tunnel_at(Vector2i(x,y)) else _shade_ink(idx,rock)
	if bridge_tiles.has(idx): return Color("e0b075")
	if road_tiles.has(idx): return Color("b19a6c")
	var border:=FiveRegions.wall_at(Vector2i(x,y))
	if border!="": return WorldLore.REGIONS[border].color
	var base:=_map_ground_color(x,y,idx)
	return base if atlas_light[idx]==128 else _shade_ink(idx,base)

func _map_ground_color(x:int,y:int,idx:int) -> Color:
	if RegionalTerrain.covers(x,y): return regions.color(idx,map[idx])
	match map[idx]:
		GameData.T_WATER: return Color("316e80")
		GameData.T_TREE: return Color("345b43")
		GameData.T_ROCK: return Color("515f51")
		GameData.T_RUIN: return Color("786c58")
		GameData.T_DIRT: return Color("968a64")
	if y<NorthTerrain.PASS: return NorthTerrain.INK[north_terrain.at(x,y)]
	return SouthTerrain.FOREST[south_terrain.vegetation[idx]]


func _draw_stations() -> void:
	_draw_landmarks()
	_draw_exploration_sites()
	_draw_settlements()

func _draw_settlements() -> void:
	for district in SettlementData.DISTRICTS:
		if not Rect2(camera_pos,view_size).grow(160).intersects(district.bounds): continue
		var gate:Vector2=district.pos+Vector2(16,880)
		var color:Color=district.color
		draw_string(font,gate+Vector2(-80,45),district.name+" · 南门",HORIZONTAL_ALIGNMENT_CENTER,160,18,color)
		for offset in RegionArt.FLAG_OFFSETS:
			RegionArt._prop(self,RegionArt.CLAN_FLAGS[district.id],district.pos+offset,48)


# ------------------------------------------------------------------ 生态分区

func zone_at(pos: Vector2) -> String:
	if layer>0: return "underground_"+str(layer)
	return surface_zone_at(pos)

func surface_zone_at(pos: Vector2) -> String:
	if Rect2(224,560,640,752).has_point(pos) or Rect2(224,1424,640,184).has_point(pos): return "village"
	for district in SettlementData.DISTRICTS:
		if district.bounds.has_point(pos): return district.id
	var tx := floori(pos.x / TILE)
	var ty := floori(pos.y / TILE)
	var location:=regions.zone(Vector2i(tx,ty))
	if location!="": return location
	if ty<NorthTerrain.PASS: return NorthTerrain.zone(north_terrain.at(tx,ty))
	if SouthTerrain.outside(tx,ty): return SouthTerrain.LAND
	if ty>=SouthWilds.START_Y: return SouthWilds.zone_at(tx,ty)
	if ty>=240: return "foothills"
	if tx>=320: return "outer_ridge"
	if tx>=240: return "cloud_range"
	if ty>=180: return "southern_marsh"
	if tx>=160: return "east_frontier"
	if ty>=120: return "south_frontier"
	if tx>=80:
		if absi(tx-104)<9: return "valley"
		if ty<40: return "ridge"
		return "forest" if ty>90 else "rock"
	if ty>=60: return "south_forest"
	if tx<40: return "forest" if ty<30 else "marsh"
	return "ruin" if ty<30 else "rock"


func zone_name(zone: String) -> String:
	if zone.begins_with("land_") or zone.begins_with("place_") or zone.begins_with("market_"): return regions.zone_title(zone)
	if zone.begins_with("plains_"): return NorthTerrain.NAMES[int(zone.get_slice("_",1))]
	if zone==SouthTerrain.LAND: return "南疆 · 三江群山"
	if zone.begins_with("southland_"): return SouthWilds.zone_name(zone)
	if zone.begins_with("underground_"): return TerrainLayers.NAMES[layer]
	match zone:
		"outer_ridge": return "青茅山 · 白溪远山"
		"foothills": return "青茅山 · 叠溪山脚"
		"cloud_range": return "青茅山 · 云脊远岭"
		"southern_marsh": return "青茅山 · 南泽古道"
		"east_frontier": return "青茅山 · 东岭深山"
		"south_frontier": return "青茅山 · 南部荒野"
		"valley": return "青茅山 · 东麓溪谷"
		"ridge": return "青茅山 · 远山高岭"
		"south_forest": return "青茅山 · 南麓林地"
		"bai": return "白家寨 · 后山"
		"xiong": return "熊家寨 · 前山山脚"
		"village": return "古月山寨 · 山腰"
		"forest": return "青茅山 · 青矛竹林"
		"marsh": return "青茅山 · 山腰梯田"
		"ruin": return "青茅山 · 高处山林"
		"rock": return "青茅山 · 岩坡"
	return "青茅山"


func zone_color(zone: String) -> Color:
	if zone.begins_with("land_"): return RegionalTerrain.PALETTE[zone.get_slice("_",1).to_int()].lightened(0.4)
	if zone.begins_with("plains_"): return NorthTerrain.INK[int(zone.get_slice("_",1))]
	if zone==SouthTerrain.LAND: return Color("80b985")
	if zone.begins_with("southland_"): return SouthWilds.zone_color(zone)
	match zone:
		"village": return Color("#d9c46a")
		"forest": return Color("#6fbf73")
		"marsh": return Color("#5aa9c9")
		"ruin": return Color("#c9a0ff")
		"rock": return Color("#d9b06a")
	return Color("#d8e6d2")

func prepare_trees() -> void:
	for y in range(LO.y+1,HI.y-1):
		for x in range(LO.x+1,HI.x-1):
			var idx:=GameData.MAP_BIAS+y*MW+x
			var t:=map[idx]
			if t!=GameData.T_TREE and t!=GameData.T_ROCK: continue
			var v:=tile_var[idx]
			var kind:="rock" if t==GameData.T_ROCK else ("bamboo" if GameData.SOUTH_RECT.has_point(Vector2i(x,y)) and v>0.35 else "tree")
			var id:="tile:%d:%d"%[x,y]
			# Collision and durability stay resident; only the visual is streamed.
			destruction.register(id,kind,Rect2(x*TILE,y*TILE,TILE,TILE),45.0 if t==GameData.T_TREE else 100.0,1.0 if t==GameData.T_TREE else 2.0,null,Vector2i(x,y))
			var region:=Vector2i(floori(float(x)/PROP_REGION_TILES),floori(float(y)/PROP_REGION_TILES))
			if not prop_regions.has(region): prop_regions[region]=[]
			prop_regions[region].append(id)

func _build_props() -> void:
	props = Node2D.new()
	props.name = "VillageAndForest"
	props.y_sort_enabled = true
	get_parent().add_child(props)
	walls.mount(props,sun.nearby)
	for h in HOUSE_DATA:
		var house := WorldProp.new()
		house.world = self
		house.kind = String(h.get("kind","house"))
		house.title = h.name
		house.position = h.pos
		house.source = Rect2(192 if h.id in ["clinic","home"] else 256,96,64,80 if h.id in ["clinic","home"] else 64)
		house.draw_size = Vector2(186,170) if house.kind=="house" else Vector2(210,185)
		props.add_child(house)
		houses.append(house)
		destruction.register_building("house:"+h.id,house.kind,SurfaceObstacles.attack_rect(h.pos),house)


func _sync_prop_views(view: Rect2) -> void:
	# The outer margin covers tall bamboo, shadows and falling debris. Refresh
	# before the camera reaches it; stationary frames do no registry traversal.
	var wanted:=view.grow(192) if on_surface() else Rect2()
	if _prop_view==wanted: return
	if wanted.has_area() and _prop_view.encloses(view.grow(144)) and _prop_view.size.x<=wanted.size.x+160. and _prop_view.size.y<=wanted.size.y+160.: return
	_prop_view=wanted
	sun.invalidate()
	StreetScenery.mount(self,wanted)
	var keep:Dictionary={}
	if wanted.has_area():
		var span:=PROP_REGION_TILES*TILE
		for y in range(maxi(LO.y/PROP_REGION_TILES,floori(wanted.position.y/span)),mini(HI.y/PROP_REGION_TILES,ceili(wanted.end.y/span))):
			for x in range(maxi(LO.x/PROP_REGION_TILES,floori(wanted.position.x/span)),mini(HI.x/PROP_REGION_TILES,ceili(wanted.end.x/span))):
				for id:String in prop_regions.get(Vector2i(x,y),[]):
					var obj:Dictionary=destruction.objects[id]
					var pos:=Vector2(obj.tile)*TILE+Vector2(16,26)
					if not wanted.has_point(pos): continue
					keep[id]=true
					if not active_props.has(id): _create_prop_visual(obj,pos)
	for id:String in active_props.keys():
		if keep.has(id): continue
		destruction.objects[id].visual=null
		active_props[id].queue_free()
		active_props.erase(id)

func _create_prop_visual(obj: Dictionary, pos: Vector2) -> void:
	var prop:=WorldProp.new()
	prop.world=self
	prop.object_id=obj.id
	prop.kind=obj.kind
	prop.position=pos
	var v:float=tile_var[_idx(obj.tile.x,obj.tile.y)]
	prop.draw_size=Vector2(42,42) if obj.kind=="rock" else (Vector2(90,128) if obj.kind=="bamboo" else (Vector2(112,96) if v>0.45 else Vector2(96,88)))
	if RegionalTerrain.covers(obj.tile.x,obj.tile.y):
		var code:=regions.code_at(obj.tile.x,obj.tile.y)
		if obj.kind=="tree" and (code==RegionalTerrain.ISLAND or code in [WesternDesertTerrain.GROVE,WesternDesertTerrain.REEDS]):
			prop.art_id="coast_palm"
			prop.draw_size=Vector2(93,124)
		elif obj.kind=="rock" and code==WesternDesertTerrain.STATUES:
			prop.art_id="desert_colossus"
			prop.draw_size=Vector2(128,146)
		elif obj.kind=="rock" and GameData.WEST_RECT.has_point(obj.tile):
			prop.field_frame=RegionArt.SANDSTONE if code==RegionalTerrain.CLIFF or v<0.013 else RegionArt.GOBI
			if code in [RegionalTerrain.SALT,RegionalTerrain.GLASS]: prop.field_frame=RegionArt.SALT
			prop.draw_size=Vector2(49,44)
		elif GameData.CENTRAL_RECT.has_point(obj.tile):
			if obj.kind=="rock": prop.field_frame=RegionArt.ICE if code==RegionalTerrain.FROST else RegionArt.SLATE
			elif code==RegionalTerrain.FROST: prop.field_frame=RegionArt.SNOW_PINE
			elif code==RegionalTerrain.GROVE:
				prop.field_frame=RegionArt.FIR if v<0.043 else RegionArt.PINE
				prop.draw_size=Vector2(100,123)
			elif v<0.003: prop.field_frame=RegionArt.BLOSSOM
		if obj.kind=="tree" and GameData.WEST_RECT.has_point(obj.tile):
			prop.field_frame=RegionArt.DATE_PALM if code==WesternDesertTerrain.GROVE else RegionArt.POPLAR
			prop.draw_size=Vector2(106,120)
	if GameData.NORTH_RECT.has_point(obj.tile):
		var biome:=north_terrain.at(obj.tile.x,obj.tile.y)
		if obj.kind=="rock" and biome==NorthTerrain.LAKE:
			prop.stone_pillar=true
			prop.draw_size=Vector2(34,55+v*670)
			prop.tint=[Color("cfc8b9"),Color("726583"),Color("b8aa6d")][posmod(obj.tile.x+obj.tile.y,3)]
		elif biome==NorthTerrain.ICE:
			prop.field_frame=RegionArt.SNOW_PINE if obj.kind=="tree" else RegionArt.ICE
		elif obj.kind=="tree" and biome==NorthTerrain.HAZE:
			prop.tint=Color("d8ffff")
	LandscapeArt.select(prop,obj.tile)
	prop.max_hp=obj.max_hp
	prop.wood_impact=int(destruction.wood_impacts.get(obj.id,1))
	prop.sync_damage(obj.hp)
	props.add_child(prop)
	obj.visual=prop
	active_props[obj.id]=prop


func entrance_open(id:String) -> bool:
	# 天然洞口外岩碎裂后仍有窄缝。保留废墟与一次性产料记录。
	return id in ["spring_cave","flower_cave"] or not destruction.broken("house:"+id)

func house_at(pos: Vector2) -> Dictionary:
	if layer>0: return {}
	for h in HOUSE_DATA:
		if not entrance_open(h.id): continue
		if pos.distance_to(h.pos+Vector2(0,20)) < 58:
			return h
	return {}


func interaction_prompt(pos: Vector2) -> String:
	if shang!=null and shang.active: return shang.prompt()
	if in_interior and interior != null: return interior.interaction_prompt(pos)
	var portal:=blocks.portal_at(pos,layer)
	if not portal.is_empty(): return "E  "+portal.name
	if layer>0:
		var site:=blocks.site_at(pos,layer)
		return "E  "+site.name if not site.is_empty() else "左键开凿 · F 查看方块 · M 分层地图"
	var h := house_at(pos)
	if not h.is_empty() and destruction.broken("house:"+h.id): return "E  从碎岩裂口进入"+h.name
	if not h.is_empty(): return "E  进入%s · %s" % [h.name,h.hint]
	for house in HOUSE_DATA:
		if destruction.broken("house:"+house.id) and destruction.within_reach("house:"+house.id,pos,""):
			return "F  检查%s · %s"%[house.name,"废墟可重建" if destruction.repairable("house:"+house.id) else "地物已毁损"]
	var site:=exploration_at(pos)
	if site.get("kind","")=="city": return "E  进入商家城 · 外城商区"
	if not site.is_empty(): return "E  探索"+site.name
	var region:=FiveRegions.wall_at(TerrainLayers.cell_at(pos))
	if region!="": return WorldLore.REGIONS[region].wall+" · 穿越时步履放缓"
	if sailing_at(pos):
		if regions.code_at(floori(pos.x/TILE),floori(pos.y/TILE))==RegionalTerrain.CLOUD:
			var eye:=FiveRegions.destination("e_qi")+Vector2i(0,43)
			if (Vector2(TerrainLayers.cell_at(pos)-eye)/Vector2(42,33)).length_squared()<1.46:
				return "气流挡船 · 涡心没有水，循北侧浮标绕行"
		return "行舟 · WASD 掌舵  /  靠岸下船  /  M 查海路"
	return ""


func _draw_landmarks() -> void:
	for lm in LANDMARKS:
		if destruction.broken("landmark:"+lm.type): continue
		var tile: Vector2i = lm["pos"]
		var p := Vector2(tile.x, tile.y) * TILE
		var kind: String = lm["type"]
		if kind=="bai_falls":
			var pool:=TerrainLayers.center(BAI_POOL)
			if not Rect2(camera_pos,view_size).grow(420).has_point(pool): continue
			_draw_waterfall(pool-Vector2(0,22),true)
			var label:=pool+Vector2(-75,110)
			draw_string_outline(font,label,lm.name,HORIZONTAL_ALIGNMENT_CENTER,150,16,5,Color("17272e"))
			draw_string(font,label,lm.name,HORIZONTAL_ALIGNMENT_CENTER,150,16,Color("c5f4ed"))
		elif not Rect2(camera_pos,view_size).grow(190).has_point(p):
			continue
		var prompt:=""
		if player_pos.distance_to(p)<110.0 and house_at(player_pos).is_empty() and blocks.portal_at(player_pos,0).is_empty() and exploration_at(player_pos).is_empty():
			var act := "探查"
			match kind:
				"garden": act = "查看花田"
				"pond": act = "查看支瀑"
				"bai_falls": act = "查看深潭"
				"marsh": act = "查看梯田"
				"ruin": act = "查看石缝"
				"gate": act = "查看山门"
			prompt=" · E "+act
		match kind:
			"gate": pass # 门楼与来往人物按脚底排序。
			"pond":
				_draw_waterfall(p+Vector2(76,-12))
				draw_string_outline(font,p+Vector2(-16,-143),lm.name,HORIZONTAL_ALIGNMENT_CENTER,130,14,4,Color("17272e"))
				draw_string(font,p+Vector2(-16,-143),lm.name,HORIZONTAL_ALIGNMENT_CENTER,130,14,Color("bbdcda"))
				continue
			"marsh": LandscapeArt.landmark(self,2,p+Vector2(89,40),148)
			"garden": LandscapeArt.landmark(self,3,p+Vector2(0,24),97)
			"ruin": LandscapeArt.landmark(self,1,p+Vector2(0,15),88)
			_: continue
		var caption:=p+Vector2(-117,48 if kind=="gate" else -78)
		if kind=="marsh": caption=p+Vector2(50,59)
		if kind=="gate" and absf(player_pos.x-p.x)<89 and player_pos.y-p.y>32. and player_pos.y-p.y<109.:
			caption.y=p.y+125
		draw_string_outline(font,caption,lm.name+prompt,HORIZONTAL_ALIGNMENT_CENTER,234,14,4,Color("14252b"))
		draw_string(font,caption,lm.name+prompt,HORIZONTAL_ALIGNMENT_CENTER,234,14,Color("ffe4b7"))

func _draw_waterfall(origin:Vector2,main:bool=false) -> void:
	var scale_xy:=Vector2(1.75,1.4) if main else Vector2(0.73,0.88)
	if not detail_view().intersects(Rect2(origin-Vector2(115,170)*scale_xy,Vector2(230,227)*scale_xy)): return
	var t:=fposmod(get_parent().weather.now,3600.0)
	draw_set_transform(origin,0,scale_xy)
	draw_texture_rect(PaintedArt.prop("mountain",""),Rect2(-115,-170,230,210),false)
	# 岩顶收束，落水处向两侧散开。支瀑随山岩偏斜，保留东侧的石缝入口。
	var foot:=Vector2(0 if main else -28,37)
	var width:=36.0 if main else 14.0
	for i in 25:
		var u:=(i-12)/12.0
		var stream:=PackedVector2Array()
		var high:=-108+absf(u)*13+sin(i*0.91)*4
		for j in 9:
			var f:=j/8.0
			var x:=u*width*(0.40+0.65*f*f)+foot.x*f+sin(i*2.4+f*4+t*1.3)*1.3
			stream.append(Vector2(x,lerpf(high,foot.y,f)))
		var tone:=Color("4d99ae").lerp(Color("daf8ed"),0.48+0.3*cos(i*2.3))
		draw_polyline(stream,Color(tone,0.63),width*0.17,true)
		var fall:=fposmod(t*0.94+i*0.618,1.0)
		var stripe:=stream[0].lerp(foot+Vector2(u*width,0),fall*fall)
		draw_line(stripe,stripe+Vector2(foot.x/10+u*1.5,4+fall*13),Color("f4fffda0"),1.3,true)
	draw_set_transform(origin+foot*scale_xy,0,scale_xy*Vector2(1,0.36))
	for i in 3:
		var f:=fposmod(t*0.65+i/3.0,1.0)
		draw_arc(Vector2.ZERO,width*(1+f*1.4),0.05,PI-0.05,32,Color(0.8,1,1,0.72*(1-f)),1.7,true)
	draw_set_transform(origin,0,scale_xy)
	for i in 42:
		var phase:=fposmod(t*1.3+i*0.372,1.0)
		var foam:=foot+Vector2(sin(i*2.71)*width*(0.96+phase*0.46),cos(i)*3-sin(phase*PI)*8)
		draw_circle(foam,3+i%6,Color(0.92,1.0,0.98,0.58*(1-phase)))
		draw_circle(foam-Vector2(0,phase*13),1.2,Color("edffffac"))
	draw_set_transform(Vector2.ZERO)

func poi_at(pos: Vector2, radius: float = 100.0) -> Dictionary:
	if not on_surface(): return {}
	var best: Dictionary = {}
	var best_d := radius
	for lm in LANDMARKS:
		if destruction.broken("landmark:"+lm.type): continue
		var tile: Vector2i = lm["pos"]
		var p := Vector2(tile.x, tile.y) * TILE
		var d := pos.distance_to(p)
		if d < best_d:
			best_d = d
			best = lm
	return best

func _draw_exploration_sites() -> void:
	for site in EXPLORATION_SITES:
		var p:=Vector2(site.pos)*TILE+Vector2(16,16)
		if not Rect2(camera_pos,view_size).grow(560 if site.id=='s_trade' else 316).has_point(p): continue
		if GameData.NORTH_RECT.has_point(site.pos) and not FiveRegions.TOWNS.has(site.id) and site.kind!="camp":
			NorthArt.site(self,p,site)
		RegionArt.site(self,p,site)
		var label:=p+Vector2(-92,30)
		if player_pos.distance_to(p+Vector2(0,30))<48: label.y+=42
		draw_string_outline(font,label,site.name,HORIZONTAL_ALIGNMENT_CENTER,184,14,4,Color("281d15"))
		draw_string(font,label,site.name,HORIZONTAL_ALIGNMENT_CENTER,184,14,UIStyle.GOLD)

func refresh_terrain_tile(tile: Vector2i) -> void:
	light_revision+=1
	details.invalidate()
	travel_guide.reset()
	shoulders.paving.erase(GameData.surface_index(tile.x,tile.y))
	# 邻水材质影响其四角。缓存中已有的取样就地更新，预取任务不会读到半行空值。
	var radius:=1
	if not _materials.is_empty():
		for d:Vector2i in [Vector2i.ZERO,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var at:=tile+d
			if not _in_map(at.x,at.y): continue
			var ix:=GameData.surface_index(at.x,at.y)
			if _materials[ix]==0: continue
			var base:=_ground_material(at.x,at.y)
			if _materials[ix]!=base:
				_materials[ix]=base
				if d!=Vector2i.ZERO: radius=2
	minimap_image.set_pixel(tile.x-LO.x,tile.y-LO.y,_minimap_color(tile.x,tile.y))
	minimap_dirty=true
	# 路肩读取对角地格，邻块边角也必须一同重画。
	for dy in range(-radius,radius+1):
		for dx in range(-radius,radius+1):
			var p:=tile+Vector2i(dx,dy)
			if not _in_map(p.x,p.y): continue
			var key:=Vector2i(floori(float(p.x)/CHUNK_TILES),floori(float(p.y)/CHUNK_TILES))
			terrain_prefetch.erase(key)
			if not terrain_chunks.has(key): continue
			_paint_tile(terrain_chunks[key].image,p.x,p.y,key*CHUNK_TILES*TILE,true)
			dirty_chunks[key]=true

func flush_terrain_changes() -> void:
	for key in dirty_chunks: terrain_chunks[key].texture.update(terrain_chunks[key].image)
	if minimap_dirty: minimap_texture.update(minimap_image)
	minimap_dirty=false
	dirty_chunks.clear()
	queue_redraw()

func _register_fixtures() -> void:
	destruction.register_building("furnace","furnace",Rect2(GameData.FURNACE-Vector2(18,18),Vector2(36,36)))
	destruction.register_building("bonfire","bonfire",Rect2(GameData.BONFIRE-Vector2(14,14),Vector2(28,28)))
	for lm in LANDMARKS:
		if lm.type=="bai_falls": continue # 深潭为自然水体
		var pos: Vector2=Vector2(lm.pos)*TILE
		destruction.register_building("landmark:"+lm.type,"landmark",Rect2(pos-Vector2(20,20),Vector2(40,40)))
		if lm.type=="gate":
			trail_gate=StreetScenery.new()
			trail_gate.art=LandscapeArt.frame(LandscapeArt.LANDMARKS,0)
			trail_gate.position=pos+Vector2(0,23)
			trail_gate.box=Rect2(-63.5,-115,127,115)
			trail_gate.material=sun.nearby
			trail_gate.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
			props.add_child(trail_gate)
	for house in HOUSE_DATA:
		if not SettlementData.is_cave(house.id):
			for y in 6:
				for x in 10:
					var cell:=Vector2i(x,y)
					var corner:=HouseInterior.ORIGIN+HouseInterior.FLOOR.position+Vector2(cell)*64
					destruction.register_building(HouseInterior.plank_id(house.id,cell),"plank",Rect2(corner,Vector2(64,64)),null,house.id)
		for id in HouseInterior.FIXTURES:
			if SettlementData.is_cave(house.id) and not id.begins_with("wall"): continue
			var rect: Rect2=HouseInterior.FIXTURES[id]
			destruction.register_building("interior:"+house.id+":"+id,"wall" if id.begins_with("wall") else "furniture",Rect2(rect.position+HouseInterior.ORIGIN,rect.size),null,house.id)
