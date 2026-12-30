class_name RegionalTerrain
extends RefCounted

## 北原、南疆沿用各自生成器。中洲、东海及西漠在同一份地表字节数组上刻出水路和山体。
const Geo := preload("res://scripts/data/FiveRegions.gd")
const Desert := preload("res://scripts/world/WesternDesertTerrain.gd")
const W := GameData.MAP_W
const FIRST := 24
enum { PLAIN=16, GROVE, RIDGE, FROST, GORGE, ISLAND, BEACH, REEF, DEEP, SURF, MIST, YELLOW, CLOUD, SUNSET, SALT, CLIFF, GALE, FLOWERS, HONEY, BROCADE, GLASS, GLOW, RED_BANK, IRIS, GOLD, JADE, MAUVE }
const PALETTE := [
	Color("e0b773"),Color("637876"),Color("d6a066"),Color("efe0bc"),Color("a57958"),Color("bd7950"),
	Color("e5a35e"),Color("cf8d55"),Color("cd824d"),Color("f3cf8d"),Color("89a555"),Color("456f4b"),
	Color("628869"),Color("ad5437"),Color("d2b576"),Color("298583"),
	Color("94a862"),Color("527b5d"),Color("6c9181"),Color("a6c7cc"),Color("575750"),
	Color("569467"),Color("e6ca8f"),Color("379f9d"),Color("245d83"),Color("327ea3"),
	Color("72acc1"),Color("c2b86a"),Color("83bcca"),Color("c58389"),Color("d4caaa"),Color("b77a58"),
	Color("beebfb"),Color("bb889c"),Color("c99a4a"),Color("429598"),Color("d9be9b"),Color("876782"),Color("a34b3a"),
	Color("e19482"),Color("daa956"),Color("4fae96"),Color("8279bf"),
]
const ZONES := [
	"西漠 · 流沙坡","西漠 · 青鬼沙漠","西漠 · 风隼沙漠","西漠 · 翻天沙海","西漠 · 绝音戈壁","西漠 · 万像沙漠",
	"西漠 · 震荡沙漠","西漠 · 易位沙漠","西漠 · 狼漠","西漠 · 怎渡丘","西漠 · 绿洲","西漠 · 高松绿洲",
	"西漠 · 天露绿洲","西漠 · 匕首草丛","西漠 · 钢丝棉田","西漠 · 绿洲湖",
	"中洲 · 田野","中洲 · 松林","中洲 · 连山","中洲 · 霜岭","中洲 · 深谷",
	"东海 · 岛林","东海 · 白沙滩","东海 · 珊瑚浅海","东海 · 沧溟","东海 · 风浪带",
	"东海 · 雾峡","东海 · 黄泉海域","东海 · 气海外缘","东海 · 彩霞海","西漠 · 寒盐滩","西漠 · 赤岩峡",
	"东海 · 气海涡心","东海 · 花汐海","东海 · 蜜舟湾","东海 · 锦绣海域","西漠 · 琉璃风口","西漠 · 浮萤沙漠","西漠 · 赤河滩",
	"东海 · 彩虹海域","东海 · 彩虹海域","东海 · 彩虹海域","东海 · 彩虹海域",
]
# 沿两条原南北商道增设中洲支路；每个跨域相邻面都有可双向通行的接点。
const TRAILS := [
	["wanshe","s_void","s_blood","renyan"],["s_void","dazhai"],
	["blue_river","s_shadow","shangliang"],["feilai","s_ziyou","red_river","feihou"],
	["wuyi","s_bride","leici"],["mengqiu","n_yin","icefield"],
	["c_maojiao","c_moon","c_feihe"],
	["c_xuanyu","c_trench","c_gate","c_feishuang"],
	["w_dawn","w_mine","w_firefly"],["w_dawn","w_glass","w_qinggui"],
	["w_oak","w_red","w_bell"],["w_red","w_glimmer","w_fan"],["w_juling","w_glimmer"],
	["renyan",Vector2i(-132,-409),"c_reed","c_yuanyang","c_linghu","c_longhu","c_luotian","c_wood","willow"],
	["blue_river",Vector2i(365,-409),"c_bell","c_maojiao","c_dijun","c_huxin","c_changlang","yutian"],
	["c_wood","c_beifeng","c_changlang","c_xuanyu","c_feishuang","c_guan","c_shangui","c_outlet","c_anchor","e_wall"],
	["c_luotian","c_diyuan","c_linghu","c_zhenyang","c_yuanyang","c_feihe","c_maojiao","c_wude","c_outlet"],
	["c_diyuan","c_wugong","c_tianti","c_dijun","c_shangui","c_wude","c_bell"],
	["c_feihe","c_tianti","c_beifeng","c_longhu","c_wugong","c_yuanyang"],
	["c_tianti","c_changlang"],["c_huxin","c_guan","c_dijun"],["c_huxin","c_feishuang"],
	["w_dawn","w_drum","w_firefly","w_salt","hongyan"],
	["w_drum","w_qinggui"],["w_drum","w_fengsun"],["w_firefly","w_fantian"],["w_salt","w_baoyue"],
	["w_baoyue","c_diyuan"],["w_jueyin","c_zhenyang"],["w_yiwei","wanshe"],
	["w_wanxiang","w_evil","w_juling","w_bell","jiuyou"],["w_evil","w_moon","w_fan","wuyi"],
	["w_zhendang","w_oak","w_juling","w_fan","w_bell","w_langmo"],["w_oak","w_shalang"],
	["royal_plain","n_bone","n_light","taiqiu"],["n_bone","icefield"],["n_light","tianchuan"],
	["tianchuan","n_wind","e_lantern"],["n_wind","nuanzhao"],
	["huangjin","s_woods","s_trade","s_brick","s_wolf","s_tear","shangliang"],
	["wancheng","s_tide","e_sail"],["s_tide","feilai"],
]
# 以浮标标明航向，不在海面生成横穿整域的土路。
const LANES := [
	["e_strait","e_rainbow","e_field"],["e_rainbow","e_current"],
	["e_fish","e_forest","e_poem","e_honey","e_grill"],
	["e_honey","e_flower","e_tang","e_brocade","e_village"],["e_coral","e_brocade"],
	["e_lantern","e_strait","e_shark","e_yellow","e_horn","e_xie","e_light","e_xia"],
	["e_strait","e_rose","e_yellow"],["e_rose","e_field","e_mirror","e_light"],
	["e_wall","e_current","e_shen","e_merfolk","e_xia","e_fish","e_tang","e_village"],
	["e_field","e_shen"],["e_mirror","e_merfolk","e_poem","e_fish"],
	["e_current","e_drift","e_bumpy","e_qi","e_grill","e_village","e_coral","e_sail","e_bumpy"],
	["e_qi","e_drift"],["e_grill","e_poem","e_tang"],["e_poem","e_village"],
]
# 海景绘在可航行的水面，东侧留一条通外海的小湾。湾形和落脚礁均为游戏安排。
const BAYS:={"e_bumpy":SURF,"e_current":SURF,"e_yellow":YELLOW,"e_poem":DEEP,
	"e_mirror":MIST,"e_light":REEF,"e_fish":REEF,"e_shark":DEEP,"e_rose":SUNSET}
var desert:=Desert.new()
var biome:=PackedByteArray()
var stations:Array=[]
var districts:Array=[]
var _district_cells:Dictionary={}
var nearby:Dictionary={}
var buoys:Dictionary={}
var _noise:=FastNoiseLite.new()
var _rng:=RandomNumberGenerator.new()

static func covers(x:int,y:int) -> bool:
	return x<GameData.SOUTH_RECT.position.x or x>=GameData.SOUTH_RECT.end.x or (y>=GameData.CENTRAL_RECT.position.y and y<GameData.CENTRAL_RECT.end.y)

func generate(w:Node) -> void:
	biome.resize(w.map.size())
	biome.fill(PLAIN)
	stations.clear()
	nearby.clear()
	districts.clear()
	_district_cells.clear()
	buoys.clear()
	_noise.seed=193211
	_noise.frequency=0.023
	_rng.seed=20261229
	if desert.image==null: desert.generate()
	_central(w)
	_desert(w)
	_sea(w)
	_landmarks(w)
	for chain in TRAILS:
		var from:=Vector2i.MAX
		for step in chain:
			var p:Vector2i=step if step is Vector2i else Geo.destination(step)
			if from!=Vector2i.MAX: w.south_terrain._path(w,from,p)
			from=p
	# 西漠地理志寻路的每个折点都映射到游戏商路上。
	for path in desert.paths:
		var prev:=Vector2i.MAX
		for point in path:
			var cell:=Geo.western_cell(Vector2i(point))
			if prev!=Vector2i.MAX:
				w._carve_road(prev,cell)
				w._carve_road(prev+Vector2i.RIGHT,cell+Vector2i.RIGHT)
			prev=cell
	for site in w.EXPLORATION_SITES:
		if not site.has("region") and not Geo.TOWNS.has(site.id): continue
		stations.append(site)
		var bucket:=Vector2i(site.pos.x>>5,site.pos.y>>5)
		for y in range(bucket.y-1,bucket.y+2):
			for x in range(bucket.x-1,bucket.x+2):
				var key:=Vector2i(x,y)
				if not nearby.has(key): nearby[key]=[]
				nearby[key].append(site)
		_clear(w,site.pos,3)
		if Geo.TOWNS.has(site.id): _town(w,site)
	for id:int in w.road_tiles: w.south_terrain.relief[id]=0
	for route in LANES:
		for i in range(1,route.size()): _buoy_line(w,Geo.destination(route[i-1]),Geo.destination(route[i]))
	for rect in [GameData.WEST_RECT,GameData.EAST_RECT]:
		for x in range(rect.position.x,rect.end.x):
			for y in [rect.position.y,rect.end.y-1]:
				w.map[GameData.surface_index(x,y)]=GameData.T_ROCK
	for y in range(GameData.MAP_MIN.y,GameData.MAP_END.y):
		w.map[GameData.surface_index(GameData.MAP_MIN.x,y)]=GameData.T_ROCK
		w.map[GameData.surface_index(GameData.MAP_END.x-1,y)]=GameData.T_ROCK

func _central(w:Node) -> void:
	var ink:PackedByteArray=w.atlas_light
	var rect:=GameData.CENTRAL_RECT
	for y in range(rect.position.y,rect.end.y):
		var row:=GameData.surface_index(0,y)
		for x in range(rect.position.x,rect.end.x):
			var i:=row+x
			var v:=_rng.randf()
			var n:=_noise.get_noise_2d(x,y)
			var slope:=_noise.get_noise_2d(x*0.41+y*0.3,y*0.57)
			var code:=FROST if x>516 and y< -640 and slope>0 else (GROVE if n>0.18 else PLAIN)
			var h:=clampi(roundi((slope+absf(n)*0.3-0.33)*9),0,4)
			if h>0 and code!=FROST: code=RIDGE
			w.tile_var[i]=v
			biome[i]=code
			ink[i]=clampi(128+roundi(slope*68.0+n*27.0+(v-0.5)*14.0),50,203)
			w.south_terrain.relief[i]=h
			if h==0:
				if v<(0.071 if code==GROVE else 0.009): w.map[i]=GameData.T_TREE
				elif v>0.992: w.map[i]=GameData.T_ROCK
				elif v>0.956: w.map[i]=GameData.T_FLOWER
	for row in [
		["c_beifeng",Vector2i(174,23),3],["c_tianti",Vector2i(50,38),5],
		["c_zhenyang",Vector2i(132,29),5],["c_feihe",Vector2i(43,24),5],["c_wude",Vector2i(42,28),5],
		["c_maojiao",Vector2i(30,18),4],["c_xuanyu",Vector2i(40,29),5],
	]:
		_hill(w,Geo.destination(row[0])+Vector2i(0,-row[1].y/2),row[1],row[2],RIDGE)
	for id in ["c_changlang","c_wugong","c_shangui","c_diyuan"]:
		var p:=Geo.destination(id)
		for side in [-1,1]:
			_hill(w,p+Vector2i(0,side*16),Vector2i(69,14),5,GORGE)
	for id in ["c_luotian","c_longhu","c_huxin","c_linghu"]:
		var p:=Geo.destination(id)
		var r:Vector2i={"c_luotian":Vector2i(57,25),"c_longhu":Vector2i(42,28),"c_huxin":Vector2i(53,31),"c_linghu":Vector2i(16,9)}[id]
		_pool(w,p,r,REEF)
		if id in ["c_longhu","c_huxin"]:
			_island(w,p,Vector2i(16,13),GROVE,false)
			_hill(w,p+Vector2i(0,-7),Vector2i(9,5),4,RIDGE)
	for pair in [[Geo.CENTRAL.LUOTIAN,5],[Geo.CENTRAL.GUAN,3]]:
		var curve:Array=pair[0]
		for k in range(1,curve.size()):
			_waterway(w,Geo.central_cell(curve[k-1]),Geo.central_cell(curve[k]),pair[1])

func _waterway(w:Node,a:Vector2i,b:Vector2i,radius:int) -> void:
	var steps:=maxi(absi(a.x-b.x),absi(a.y-b.y))
	for step in range(steps+1):
		var p:=Vector2i(Vector2(a).lerp(Vector2(b),float(step)/steps).round())
		var width:=radius+roundi(sin(step*0.095))
		for dy in range(-width,width+1):
			for dx in range(-width,width+1):
				var q:=p+Vector2i(dx,dy)
				if dx*dx+dy*dy>width*width or not GameData.CENTRAL_RECT.has_point(q): continue
				var index:=GameData.surface_index(q.x,q.y)
				w.map[index]=GameData.T_WATER
				w.south_terrain.relief[index]=0
				biome[index]=REEF

func _desert(w:Node) -> void:
	var ink:PackedByteArray=w.atlas_light
	var elevation:=desert.elevation
	for y in range(GameData.WEST_RECT.position.y,GameData.WEST_RECT.end.y):
		var local_y:=y-Geo.WEST_ORIGIN.y
		var row:=GameData.surface_index(Geo.WEST_ORIGIN.x,y)
		var chart_row:=clampi(local_y/3,0,Desert.H-1)*Desert.W
		var fold:=maxi(-local_y,local_y-Desert.H*3+1)
		var blend:=posmod(local_y,3)/3.0
		var ridge_row:=clampi(local_y/3,1,Desert.H-2)*Desert.W
		for x in Desert.W:
			var i:=row+x
			var v:=_rng.randf()
			var k:=chart_row+x
			var kind:=desert.surface[k]
			var n:=_noise.get_noise_2d(x,y)
			var h:=0
			if local_y<0 or local_y>=Desert.H*3:
				# 沙海腹地以外为北部盐滩和南部谷地，两端另有回路。
				if local_y<0: kind=SALT if n+0.002*local_y< -0.42 else Desert.GOBI
				elif y>340 and n> -0.1: kind=CLIFF
				else: kind=Desert.WAVES if n>0.2 else Desert.SAND
				h=clampi(roundi((n-0.21)*10),0,4) if kind in [CLIFF,Desert.GOBI] else 0
			elif kind in [Desert.GOBI,Desert.STATUES,Desert.SHIFT]:
				h=clampi(floori(desert.elevation[k]+n*3-0.3),0,4)
			# 西漠专题一行铺三格，沿纵向插值，西北斜光与专题的沙丘方向相同。
			var shade:=n*36.0+(v-0.5)*15.0
			var edge_code:=kind
			# 沙海外围只延伸原有沙纹与底色，山高、水体、树石和势力范围保持不变。
			if fold>0 and fold<80 and fold<35+n*56 and desert.surface[k]<=Desert.WOLF:
				edge_code=desert.surface[k]
			if fold<=0 and x>0:
				var ridge:=ridge_row+x
				var a:=elevation[ridge]-elevation[ridge-Desert.W-1]
				var b:=elevation[ridge+Desert.W]-elevation[ridge-1]
				shade+=lerpf(a,b,blend)*46.0
			elif edge_code!=kind or kind==Desert.SAND or kind==Desert.WAVES:
				shade+=sin(x*0.26+local_y*0.13+n*1.5)*17.0
			ink[i]=clampi(128+roundi(shade),40,221)
			w.tile_var[i]=v
			biome[i]=edge_code
			w.south_terrain.relief[i]=h
			if h>0: continue
			if kind==Desert.LAKE: w.map[i]=GameData.T_WATER
			elif kind in [Desert.PINE,Desert.REEDS,Desert.GROVE] and v<0.058: w.map[i]=GameData.T_TREE
			elif kind in [Desert.GOBI,Desert.GHOST,Desert.STATUES,CLIFF] and v<0.022: w.map[i]=GameData.T_ROCK
	for row in [["w_juling",Vector2i(58,44)],["w_salt",Vector2i(19,16)],["w_bell",Vector2i(24,17)]]:
		var p:=Geo.destination(row[0])
		_island(w,p,row[1],Desert.GROVE,false)
		_pool(w,p+Vector2i(-9,6),Vector2i(7,6),Desert.LAKE)
	for info in [["w_mine",74,43,Desert.GOBI],["w_glass",58,62,GLASS],["w_glimmer",68,51,GLOW],["w_red",51,19,RED_BANK]]:
		var center:=Geo.destination(info[0])
		var radius:=Vector2i(info[1],info[2])
		var area:=Rect2i(center-radius,radius*2).intersection(GameData.WEST_RECT.grow(-1))
		for y in range(area.position.y,area.end.y):
			for x in range(area.position.x,area.end.x):
				if (Vector2(Vector2i(x,y)-center)/Vector2(radius)).length_squared()>0.95+_noise.get_noise_2d(x*2,y*2)*0.28: continue
				biome[GameData.surface_index(x,y)]=info[3]
	for id in ["w_mine","w_glimmer"]:
		_hill(w,Geo.destination(id)+Vector2i(0,-15),Vector2i(38,11),4,Desert.GOBI if id=="w_mine" else GLOW)
	var lake:=Geo.destination("w_moon")
	_pool(w,lake+Vector2i(13,-16),Vector2i(48,24),Desert.LAKE)
	_island(w,lake+Vector2i(13,-27),Vector2i(39,19),SALT,false)
	for side in [-1,1]:
		_hill(w,Geo.destination("w_fan")+Vector2i(0,20*side),Vector2i(104,14),5,CLIFF)

func _sea(w:Node) -> void:
	var ink:PackedByteArray=w.atlas_light
	# 海域采用低频等深线。每次生成固定岛链，在各个可踏查的礁岸留出干燥落脚地。
	for y in range(GameData.EAST_RECT.position.y,GameData.EAST_RECT.end.y):
		var row:=GameData.surface_index(0,y)
		for x in range(GameData.EAST_RECT.position.x,GameData.EAST_RECT.end.x):
			var i:=row+x
			var n:=_noise.get_noise_2d(x*0.45,y*0.5)
			w.tile_var[i]=n*0.5+0.5
			ink[i]=clampi(128+roundi(n*74.0),58,198)
			biome[i]=REEF if n>0.37 else (SURF if n>0.09 else DEEP)
			w.map[i]=GameData.T_WATER
	for row in [
		["e_flower",Vector2i(63,54),FLOWERS],["e_honey",Vector2i(58,62),HONEY],
		["e_brocade",Vector2i(71,78),BROCADE],["e_rainbow",Vector2i(58,49),REEF],
		["e_qi",Vector2i(93,78),CLOUD],["e_yellow",Vector2i(79,80),YELLOW],
		["e_rose",Vector2i(82,69),SUNSET],["e_strait",Vector2i(73,55),MIST],
		["e_current",Vector2i(82,93),SURF],["e_bumpy",Vector2i(68,131),SURF],
		["e_mirror",Vector2i(55,93),MIST],["e_coral",Vector2i(81,59),REEF],
	]:
		_pool(w,Geo.destination(row[0]),row[1],row[2])
	for i in 132:
		var p:=Vector2i(_rng.randi_range(795,1380),_rng.randi_range(-1314,550))
		var r:=Vector2i(_rng.randi_range(5,19),_rng.randi_range(5,26))
		_island(w,p,r,ISLAND,true)
	for site in w.EXPLORATION_SITES:
		if site.get("region","")!="east": continue
		var p:Vector2i=site.pos
		var r:=Vector2i(15,12)
		if site.id in ["e_yellow","e_qi","e_wall","e_rose","e_bumpy","e_current","e_mirror","e_shark"]: r=Vector2i(7,6)
		if Geo.TOWNS.has(site.id): r=Vector2i(32,26)
		if site.id=="e_village": r=Vector2i(40,32)
		_island(w,p,r,ISLAND,true)
		if site.id=="e_strait":
			for side in [-1,1]:
				_island(w,p+Vector2i(0,side*22),Vector2i(33,10),ISLAND,true)
				_hill(w,p+Vector2i(0,side*22),Vector2i(25,8),5,RIDGE)
		if site.id=="e_rainbow":
			for delta in [Vector2i(-23,-13),Vector2i(27,-14),Vector2i(-24,16),Vector2i(25,17)]:
				_island(w,p+delta,Vector2i(10,8),ISLAND,true)
		if site.id=="e_grill":
			for j in 9:
				var q:=p+Vector2i(Vector2.from_angle(j*TAU/9.0)*_rng.randf_range(26,49))
				_island(w,q,Vector2i(9,8),ISLAND,true)

	for id:String in BAYS:
		var anchor:=Geo.destination(id)
		for dx in range(3,30):
			var radius:=mini(15,5+dx/3)
			for dy in range(-radius-2,radius+3):
				var q:=anchor+Vector2i(dx,dy)
				var i:=GameData.surface_index(q.x,q.y)
				var line:=roundi(radius+_noise.get_noise_2d(q.x*5,q.y*5)*3)
				if dx==3 or absi(dy)>line:
					if w.map[i]!=GameData.T_WATER: biome[i]=BEACH
					continue
				w.map[i]=GameData.T_WATER
				biome[i]=BAYS[id]
				w.south_terrain.relief[i]=0
	# 正文彩虹岛一带的海水分色流淌，各股水流沿海岸弯折。
	var rainbow:=Geo.destination("e_rainbow")
	var ribbons:=[IRIS,GOLD,JADE,REEF,DEEP,MAUVE]
	for dy in range(-49,50):
		for dx in range(-59,60):
			var pos:=rainbow+Vector2i(dx,dy)
			if (Vector2(dx,dy)/Vector2(57,48)).length_squared()>1.0+_noise.get_noise_2d(pos.x*2,pos.y*2)*0.14: continue
			var idx:=GameData.surface_index(pos.x,pos.y)
			if w.map[idx]==GameData.T_WATER:
				biome[idx]=ribbons[posmod(floori((dy+0.27*dx+7*sin(dx*0.11))/7.5),ribbons.size())]
	# 原著气海由气流组成。海路从北侧绕行，水域的移动、冰冻与登舟规则不进入涡心。
	var eye:=Geo.destination("e_qi")+Vector2i(0,43)
	for dy in range(-36,37):
		for dx in range(-45,46):
			var pos:=eye+Vector2i(dx,dy)
			if (Vector2(dx,dy)/Vector2(42,33)).length_squared()>1.0+0.13*_noise.get_noise_2d(pos.x*3,pos.y*3): continue
			var idx:=GameData.surface_index(pos.x,pos.y)
			w.map[idx]=GameData.T_GALE
			biome[idx]=GALE
			w.south_terrain.relief[idx]=0

func _landmarks(w:Node) -> void:
	for id in ["n_bone","n_light","w_drum","n_yin","s_shadow","c_trench"]:
		var p:=Geo.destination(id)
		for side in [-1,1]:
			_hill(w,p+Vector2i(14*side,0),Vector2i(7,16),3,Desert.GOBI if id=="w_drum" else RIDGE)
	for id in ["s_blood","s_void"]:
		var p:=Geo.destination(id)+Vector2i(0,-16)
		var r:=Vector2i(30,17)
		_hill(w,p,r,4,GORGE)
		for y in range(-14,15):
			for x in range(-26,27):
				var c:=p+Vector2i(x,y)
				var index:=GameData.surface_index(c.x,c.y)
				if w.road_tiles.has(index) or w.south_terrain.rivers[index]!=0: continue
				if (Vector2(x,y)/Vector2(25,13)).length_squared()<0.90+_noise.get_noise_2d(c.x*2,c.y*2)*0.2:
					w.south_terrain.relief[index]=0
					w.map[index]=GameData.T_ROCK if absi(x*17+y*11)%13==0 else GameData.T_GRASS
		# 踏查点北面是俯视坑口，不在坑口画面上再生成高于地表的独立碎石。
		for y in range(7,16):
			for x in range(-4,5):
				var i:=GameData.surface_index(p.x+x,p.y+y)
				if w.map[i] in [GameData.T_TREE,GameData.T_ROCK]: w.map[i]=GameData.T_GRASS
	_pool(w,Geo.destination("s_bride")+Vector2i(0,19),Vector2i(45,19),REEF)
	for id in ["s_trade","s_wolf","s_woods","s_tear","s_brick","s_ziyou","c_gate","c_moon"]:
		var p:=Geo.destination(id)
		_hill(w,p+Vector2i(0,-8),Vector2i(28,17),5,RIDGE)
		if id=="s_trade":
			for side in [-1,1]: _hill(w,p+Vector2i(17*side,2),Vector2i(7,12),5,RIDGE)

func _hill(w:Node,p:Vector2i,r:Vector2i,top:int,code:int) -> void:
	var bounds:=Rect2i(p-r,r*2+Vector2i.ONE).intersection(GameData.MAP_RECT.grow(-1))
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			var i:=GameData.surface_index(x,y)
			if w.road_tiles.has(i) or w.map[i]==GameData.T_WATER: continue
			var d:=(Vector2(x-p.x,y-p.y)/Vector2(r)).length()+_noise.get_noise_2d(x*3,y*3)*0.21
			var h:=clampi(ceili((1.0-d)*top),0,top)
			if h<=w.south_terrain.relief[i]: continue
			w.south_terrain.relief[i]=h
			w.map[i]=GameData.T_GRASS
			biome[i]=code

func _pool(w:Node,p:Vector2i,r:Vector2i,code:int) -> void:
	var bounds:=Rect2i(p-r,r*2+Vector2i.ONE).intersection(GameData.MAP_RECT.grow(-1))
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			var d:=(Vector2(x-p.x,y-p.y)/Vector2(r)).length_squared()
			if d>0.9+_noise.get_noise_2d(x*2,y*2)*0.25: continue
			var i:=GameData.surface_index(x,y)
			if w.road_tiles.has(i):
				w.bridge_tiles[i]=true
				w.map[i]=GameData.T_DIRT
			else: w.map[i]=GameData.T_WATER
			w.south_terrain.relief[i]=0
			biome[i]=code

func _island(w:Node,p:Vector2i,r:Vector2i,code:int,beach:bool) -> void:
	var bounds:=Rect2i(p-r,r*2+Vector2i.ONE).intersection(GameData.MAP_RECT.grow(-1))
	if beach: bounds=bounds.intersection(GameData.EAST_RECT)
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			var d:=(Vector2(x-p.x,y-p.y)/Vector2(r)).length()+_noise.get_noise_2d(x*2,y*2)*0.26
			if d>0.97: continue
			var i:=GameData.surface_index(x,y)
			var v:=_rng.randf()
			w.tile_var[i]=v
			biome[i]=BEACH if beach and d>0.65 else code
			w.south_terrain.relief[i]=0
			w.map[i]=GameData.T_TREE if d<0.65 and v<0.07 and code!=SALT else GameData.T_GRASS

func _clear(w:Node,p:Vector2i,r:int) -> void:
	for dy in range(-r,r+1):
		for dx in range(-r,r+1):
			if dx*dx+dy*dy>r*r+1: continue
			var i:=GameData.surface_index(p.x+dx,p.y+dy)
			w.map[i]=GameData.T_DIRT
			w.road_tiles[i]=true
			if w.south_terrain.rivers[i]!=0: w.bridge_tiles[i]=true
			else: w.bridge_tiles.erase(i)
			w.south_terrain.relief[i]=0

func _town(w:Node,site:Dictionary) -> void:
	var anchor:Vector2i=site.pos
	var outer:=20 if site.id=="e_village" else 12
	var region:=Geo.region_at(anchor)
	var bounds:=Rect2i(anchor-Vector2i(outer,17),Vector2i(2*outer+1,34 if site.id=="e_village" else 24))
	var district:={"id":site.id,"rect":bounds,"center":anchor}
	districts.append(district)
	# 同一套分区用于短距离走动和整块地材取样，负坐标按向下取整分组。
	for cy in range(bounds.position.y>>5,((bounds.end.y-1)>>5)+1):
		for cx in range(bounds.position.x>>5,((bounds.end.x-1)>>5)+1):
			var key:=Vector2i(cx,cy)
			if not _district_cells.has(key): _district_cells[key]=[]
			_district_cells[key].append(district)
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			var i:=GameData.surface_index(x,y)
			w.south_terrain.relief[i]=0
			if w.south_terrain.rivers[i]!=0:
				if w.road_tiles.has(i): w.bridge_tiles[i]=true
				continue
			w.bridge_tiles.erase(i)
			if not w.road_tiles.has(i): w.map[i]=GameData.T_GRASS
			var local:=Vector2i(x,y)-anchor
			if region=="central": biome[i]=PLAIN
			elif region=="east": biome[i]=BEACH if local.y>1 else ISLAND
			# 西漠的绿洲、棉田与沙面保留专题图原值。脚下铺装仅改变可走地砖。
			elif region=="west" and biome[i]==Desert.LAKE: biome[i]=Desert.GROVE
			# 中洲街心用整片石铺广场，沙漠和草场则留出不规则的土坪。
			if region in ["central","south"] and absi(local.x)<=9 and local.y>=-4 and local.y<=2:
				w.map[i]=GameData.T_DIRT
			elif region=="west" and (Vector2(local)/Vector2(10.5,4.8)).length()+0.1*_noise.get_noise_2d(x*8,y*8)<1:
				w.map[i]=GameData.T_DIRT
	for j in TravelSettlements.ROLES.size():
		var building:=anchor+TravelSettlements.offset(site.id,j)
		var door:=building+Vector2i(0,1)
		_clear(w,door,2)
		if j>=3:
			var lane:=anchor+Vector2i(5 if building.x>anchor.x else -5,door.y-anchor.y)
			w._carve_road(door,lane)
			w._carve_road(lane,Vector2i(lane.x,anchor.y))
			continue
		w._carve_road(door,Vector2i(door.x,anchor.y))
		w._carve_road(Vector2i(door.x,anchor.y),anchor)
	# 内环绕过屋后，使上游来路与入口即使位于同一列也不会被屋墙截断。
	for x in [-5,5]:
		w._carve_road(anchor+Vector2i(x,-9),anchor+Vector2i(x,1))
	w._carve_road(anchor+Vector2i(-11,-11),anchor+Vector2i(11,-11))
	w._carve_road(anchor+Vector2i(-10,-7),anchor+Vector2i(10,-7))
	w._carve_road(anchor+Vector2i(-9,1),anchor+Vector2i(9,1))
	if region=="east" and site.id!="e_village": _port(w,anchor)
	if region in ["south","central","west"]:
		w._carve_road(anchor,anchor+Vector2i(0,5))
		w._carve_road(anchor+Vector2i.LEFT,anchor+Vector2i(-1,5))
		if site.id in ["c_dijun","c_yuanyang","c_feishuang","c_wude","w_juling","w_shalang"]:
			for dx in range(-1,2): w._carve_road(anchor+Vector2i(dx,4),anchor+Vector2i(dx,10))

func _port(w:Node,anchor:Vector2i) -> void:
	# 码头街南面挖出回湾，木栈桥沿中线伸入可行舟的海水，原跨域路不截断。
	for dy in range(4,42):
		var span:=mini(21,5+dy/2)
		for dx in range(-span,span+1):
			var cell:=anchor+Vector2i(dx,dy)
			if not GameData.EAST_RECT.grow(-1).has_point(cell): continue
			var i:=GameData.surface_index(cell.x,cell.y)
			if w.road_tiles.has(i): continue
			w.south_terrain.relief[i]=0
			w.map[i]=GameData.T_WATER
			biome[i]=REEF if dy<12 else SURF
	for dx in [-1,0,1]:
		w._carve_road(anchor+Vector2i(dx,1),anchor+Vector2i(dx,9))
	w._carve_road(anchor+Vector2i(-3,8),anchor+Vector2i(3,8))

func _buoy_line(w:Node,a:Vector2i,b:Vector2i) -> void:
	var count:=maxi(2,ceili(a.distance_to(b)/10.0))
	for i in range(1,count):
		var p:=Vector2i(Vector2(a).lerp(Vector2(b),float(i)/count).round())
		if w.map[GameData.surface_index(p.x,p.y)]!=GameData.T_WATER: continue
		var chunk:=Vector2i(floori(p.x/32.0),floori(p.y/32.0))
		if not buoys.has(chunk): buoys[chunk]=[]
		buoys[chunk].append(p)

func code_at(x:int,y:int) -> int:
	if not GameData.MAP_RECT.has_point(Vector2i(x,y)): return PLAIN
	return biome[GameData.surface_index(x,y)]

func zone(cell:Vector2i) -> String:
	var block:=Vector2i(cell.x>>5,cell.y>>5)
	for town in _district_cells.get(block,[]):
		if town.rect.has_point(cell): return "market_"+town.id
	var closest:=""
	var radius:=22*22
	for site in nearby.get(block,[]):
		var distance:=cell.distance_squared_to(site.pos)
		if distance<radius and Geo.region_at(cell)==Geo.region_at(site.pos):
			closest=site.id
			radius=distance
	if closest!="": return "place_"+closest
	if not covers(cell.x,cell.y): return ""
	var code:=code_at(cell.x,cell.y)
	if GameData.CENTRAL_RECT.has_point(cell) and code==REEF: return "land_river"
	if GameData.EAST_RECT.has_point(cell) and code==RIDGE: return "land_reef"
	return "land_"+str(code)

func zone_title(key:String) -> String:
	if key.begins_with("market_"):
		var town:Array=Geo.TOWNS[key.trim_prefix("market_")]
		return WorldLore.REGIONS[town[1]].name+" · "+town[0]
	if key.begins_with("place_"):
		for site in stations:
			if site.id==key.trim_prefix("place_"): return WorldLore.REGIONS[Geo.region_at(site.pos)].name+" · "+site.name
	if key=="land_river": return "中洲 · 河湾湖泽"
	if key=="land_reef": return "东海 · 峡岸"
	return ZONES[key.get_slice("_",1).to_int()]

func color(i:int,tile:int,height:int=0) -> Color:
	var code:=biome[i]
	var c:Color=PALETTE[code]
	if tile==GameData.T_WATER: return c
	if height>0: return c.lerp(Color("f1deb0"),float(height)*0.13)
	if tile==GameData.T_TREE: return c.darkened(0.38)
	if tile==GameData.T_ROCK: return c.darkened(0.29)
	return c

# 海面横跨大量地块。用最后一格和第一格的重叠样本相接，避免每八格出现直线。
static func _sea_surface(original:Image) -> Image:
	var tile:Image=original.duplicate()
	var edge:=GameData.TILE
	var period:=8*edge
	tile.resize(period+edge,period+edge,Image.INTERPOLATE_LANCZOS)
	for j in edge:
		var factor:=smoothstep(0.0,float(edge-1),float(j))
		for y in period+edge:
			tile.set_pixel(j,y,tile.get_pixel(j+period,y).lerp(tile.get_pixel(j,y),factor))
	for j in edge:
		var factor:=smoothstep(0.0,float(edge-1),float(j))
		for x in period:
			tile.set_pixel(x,j,tile.get_pixel(x,j+period).lerp(tile.get_pixel(x,j),factor))
	return tile.get_region(Rect2i(0,0,period,period))

static func prepare_textures(tiles:Dictionary) -> void:
	var sand:Image=preload("res://assets/regions/aerial_beach_01.jpg").get_image()
	var stony:Image=preload("res://assets/regions/sandy_gravel_02.jpg").get_image()
	for image:Image in [sand,stony]:
		image.convert(Image.FORMAT_RGBA8)
		image.resize(256,256,Image.INTERPOLATE_LANCZOS)
	var sea:=_sea_surface(tiles[2])
	var wash:=Image.create(256,256,false,Image.FORMAT_RGBA8)
	for i in PALETTE.size():
		var src:Image=tiles[9]
		var opacity:=0.44
		if i in [Desert.GOBI,Desert.GHOST,Desert.STATUES,CLIFF,GORGE]:
			src=stony
			opacity=0.54
		elif i<=Desert.RIDGE or i in [BEACH,SALT,Desert.COTTON,GLASS,GLOW,RED_BANK]:
			src=sand
			opacity=0.46
		elif (i>=REEF and i<=SUNSET) or i in [Desert.LAKE,GALE,FLOWERS,HONEY,BROCADE] or i>=IRIS:
			src=sea
			opacity=0.58
		elif i in [GROVE,RIDGE,ISLAND]: src=tiles[10]
		var tex:Image=src.duplicate()
		wash.fill(Color(PALETTE[i],opacity))
		tex.blend_rect(wash,Rect2i(0,0,256,256),Vector2i.ZERO)
		tiles[FIRST+i]=tex
