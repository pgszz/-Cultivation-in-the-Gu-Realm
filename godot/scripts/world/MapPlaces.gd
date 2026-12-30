class_name MapPlaces
extends RefCounted

# 与地表实际结算共用同一份投放量。
const CAMP_PACK := GroundDrops.CAMP_PACK
const BASE_HARVEST := GroundDrops.BASE_HARVEST

# 小地标只用于认路。以落脚格的地表迷雾为准，不新增踏查、补给或存档字段。
const SOUTH_LANDMARKS := [
	{"name":"黄龙江上游木桥","short":"上游木桥","pos":Vector2i(71,385),"symbol":"bridge","hint":"向西到柳林，向东直达渡口营。"},
	{"name":"江心洲西短桥","short":"西短桥","pos":Vector2i(70,417),"symbol":"bridge","hint":"向东上江心洲，向西接柳林和下游的岔路。"},
	{"name":"江心洲东短桥","short":"东短桥","pos":Vector2i(94,417),"symbol":"bridge","hint":"向西上江心洲，向东上岸后可折向渡口营或下滩。"},
	{"name":"黄龙江下游木桥","short":"下游木桥","pos":Vector2i(89,452),"symbol":"bridge","hint":"东岸是下滩，西桥头往北可绕行沙洲。"},
	{"name":"黄龙江沙洲弯","short":"沙洲弯","pos":Vector2i(94,440),"symbol":"bank","hint":"沿沙洲往北折西接回西岸，往南折西通下游桥头。"},
	{"name":"白骨山枯松径","short":"枯松径","pos":Vector2i(166,442),"symbol":"pine","hint":"往东沿林缘到枯松坳拾木料。往西北回山脚岔口，向西接江心洲东岸。"},
	{"name":"白骨山石板隘","short":"石板隘","pos":Vector2i(268,433),"symbol":"pass","hint":"循石板往西北回崖下营，向东南直达东石门。"},
	{"name":"三叉山林间花径","short":"林间花径","pos":Vector2i(436,399),"symbol":"flowers","hint":"西南下谷，东北接外圈山道，再沿山道南下到东崖。"},
]

# 山名可以对应多个可到的落脚点。图签、筛选与离线行图均指向同一批实地入口。
const APPROACHES:={
	"qingmao":["house:home","house:bai","house:xiong"],
	"baigu":["southland_gate","southland_ledge","southland_drift","southland_scree"],
	"sancha":["southland_overlook","southland_hollow","southland_fir","southland_talus"],
	"yellow_river":["southland_ferry","southland_shoal","southland_isle","southland_willow"],
}
const CLAN_HALLS:={"guyue":"house:ancestral","bai":"house:bai","xiong":"house:xiong"}

# 图志里的家族、门派只关联有出处的地点。文字提及的邻居不能充当未知驻地。
static func destinations(entry:Dictionary) -> Array:
	if entry.kind==WorldDirectory.DOORS: return [entry.key]
	if not entry.site.is_empty(): return [entry.site]
	if entry.region=="south":
		var local:=SouthernBorderData.entry(entry.key)
		if CLAN_HALLS.has(local.get("id","")): return [CLAN_HALLS[local.id]]
		var site:=SouthernBorderData.focus_site(entry.key)
		if APPROACHES.has(site): return APPROACHES[site]
		if SouthTerrain.STOPS.has(site): return [site]
	elif entry.region=="central":
		var sect:Dictionary=CentralContinentData.SECTS.get(entry.key,{})
		if sect.has("site"): return ["c_"+sect.site]
	return []

# 两处隐蔽洞口沿用地表揭雾条件。全图、山川地表和行路都落到可互动的门前。
static func known_house(game:Node,house:Dictionary) -> bool:
	return house.id not in ["flower_cave","spring_cave"] or game.fog.discovered_on(house.pos,0)

static func doorway(house:Dictionary) -> Dictionary:
	var target:Vector2=house.pos+Vector2(0,40)
	var clan:String=house.get("clan","guyue")
	var district:String=house.get("district",{"guyue":"古月山寨","bai":"白家寨","xiong":"熊家寨"}.get(clan,""))
	var service:=SettlementData.service(house.id)
	var label:String={"inn":"歇脚","shop":"交易","clinic":"医治","hall":"会客","home":"民居","workshop":"工坊","archive":"学堂","tea":"茶叙","atelier":"加工","post":"驿务"}.get(service,"入口")
	if house.get("kind","")=="cave": label="洞口"
	return {"id":"house:"+house.id,"kind":"house","name":house.name,"pos":TerrainLayers.cell_at(target),
		"target":target,"house":house,"district":district,"label":label,"text":house.hint}

# 图面和地点索引使用同一份可见地点。建筑坐标始终指向门前。
static func known(game: Node, layer: int) -> Array[Dictionary]:
	var places:Array[Dictionary]=[]
	for portal in game.world.blocks.portals(layer):
		places.append({"name":portal.name,"pos":portal.pos,"kind":"通道","short":portal.name.get_slice(" · ",0)})
	if layer!=0:
		for site in TerrainLayers.SITES:
			if site.layer!=layer: continue
			var visited:bool=game.world.blocks.visited.has(site.id)
			if visited or game.fog.discovered_on(site.pos,layer):
				var supplies:Dictionary={} if game.world.blocks.claimed.has(site.id) else site.loot
				places.append({"name":site.name,"pos":site.pos,"kind":"探索","visited":visited,"site":site,"supplies":supplies})
		return places
	if game.fog.discovered_on(SettlementWalls.GATE,0):
		places.append({"name":"古月寨东门","pos":SettlementWalls.GATE,"kind":"地标"})
	for house in World.HOUSE_DATA:
		if not known_house(game,house): continue
		places.append({"name":house.name,"pos":house.pos+Vector2(0,40),"kind":"建筑","house":house})
	for site in World.EXPLORATION_SITES:
		var pos:=Vector2(site.pos)*GameData.TILE+Vector2.ONE*GameData.TILE*0.5
		var visited:bool=game.visited_sites.has(site.id)
		if visited or game.fog.discovered_on(pos,0):
			var place:={"name":site.name,"pos":pos,"kind":"营地" if site.kind=="camp" else "探索","visited":visited,"site":site,"supplies":{}}
			if site.has("south_hint"): place.hint=site.south_hint
			# 踏查、营地领取和材料恢复分别结算。只为已知地点读取状态。
			if site.kind=="camp":
				place.camp_claimed=game.claimed_camps.has(site.id)
				if not place.camp_claimed: place.supplies=CAMP_PACK
			elif site.kind in ["timber","rubble"]:
				place.gather_seconds=maxi(0,ceili(float(game.poi_cd.get(site.id,0))))
				if place.gather_seconds==0:
					place.supplies[site.kind]=BASE_HARVEST+game.player.utility_gu.harvest_bonus(site.kind)
			elif GroundDrops.TRAIL_ITEMS.has(site.id):
				# GroundDrops.load_data 在地点中心偏移处放置一次。只读该落点原有品类的实存量，
				# 不扫描周围猎获、玩家放下的其他物品或同坐标的其他地层。
				var pile:Dictionary=game.ground_drops.areas.get("layer:0",{}).get(pos+Vector2(32,16),{})
				for item in GroundDrops.TRAIL_ITEMS[site.id]:
					if pile.get(item,0)>0: place.supplies[item]=pile[item]
			places.append(place)
	for landmark in World.LANDMARKS:
		var pos:=Vector2(landmark.pos)*GameData.TILE
		if game.fog.discovered_on(pos,0):
			var place:={"name":landmark.name,"pos":pos,"kind":"地标"}
			if landmark.has("hint"): place.hint=landmark.hint
			places.append(place)
	for landmark in SOUTH_LANDMARKS:
		var pos:=TerrainLayers.center(landmark.pos)
		if not game.fog.discovered_on(pos,0): continue
		var place:Dictionary=landmark.duplicate()
		place.pos=pos
		place.kind="地标"
		places.append(place)
	for habitat in WildlifeSystem.HABITATS:
		var pos:=WildlifeSystem.center(habitat)
		if game.fog.discovered_on(pos,0):
			places.append({"name":habitat.name,"pos":pos,"kind":"栖息地","habitat":habitat})
	return places

static func origin(game: Node) -> Vector2:
	return game.outdoor_return if game.world.in_interior else game.player.position

# 室内的步行指引指向房门，图上则从屋外门口开始绘制下一段。
static func next_target(game: Node) -> Vector2:
	if game.waypoint==Vector2.ZERO or game.world.layer==game.waypoint_layer: return game.waypoint
	var portal:Dictionary=game.world.blocks.navigation_portal(origin(game),game.world.layer,game.waypoint_layer,game.waypoint)
	return portal.get("pos",Vector2.ZERO)
