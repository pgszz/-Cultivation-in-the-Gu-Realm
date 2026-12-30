class_name TravelSettlements
extends RefCounted

## 每个街市的街面、铺号和住民是本作安排。屋内实例、耐久和交易走普通民居的入口。
const ROLES := ["inn","shop","clinic","tea","atelier","post"]
# 各行对应三张独立建筑原画。追加在旧入口之后，已有门牌与旧档不改号。
const NEW_STREETS := ["s_trade","c_dijun","ge_camp","w_shalang","e_sail","guyue",
	"c_yuanyang","c_feishuang","c_wude","w_han","w_baoyue","w_juling",
	"e_village","e_xia","e_lantern","yueya","tianchuan","bai","xiong"]
const VILLAGE_STREETS := {
	"guyue":["古月山寨",Vector2i(16,32),Vector2i(-7,-11),Vector2i(-6,15),Vector2i(7,15)],
	"bai":["白家寨",Vector2i(360,64),Vector2i(0,-8),Vector2i(-10,19),Vector2i(0,10)],
	"xiong":["熊家寨",Vector2i(248,304),Vector2i(0,-8),Vector2i(0,19),Vector2i(0,10)]
}
const NEW_NAMES := {
	"s_trade":["檐雨茶棚","竹器坊","听雨驿"],"c_dijun":["望京茶楼","百工坊","金阙驿"],
	"ge_camp":["奶茶帐","鞍具坊","逐风驿"],"w_shalang":["驼铃茶馆","砾石坊","西风驿"],
	"e_sail":["听帆茶楼","修船坊","白鸥驿"],"guyue":["青茅茶楼","青竹作坊","山南驿"],
	"c_yuanyang":["比翼茶楼","刻花坊","锦书驿"],"c_feishuang":["雪霁茶馆","制伞坊","霜风驿"],
	"c_wude":["松泉茶舍","雕版坊","山门驿"],"w_han":["井边茶棚","织棉坊","黄土驿"],
	"w_baoyue":["月影茶楼","琉璃坊","弯月驿"],"w_juling":["红岩茶馆","石匠坊","赤砂驿"],
	"e_village":["渔火茶棚","织网坊","浮槎驿"],"e_xia":["潮生茶楼","漆木坊","海燕驿"],
	"e_lantern":["灯影茶楼","扎灯坊","问潮驿"],"yueya":["月牙茶帐","鱼篓坊","芦岸驿"],
	"tianchuan":["暖泉茶馆","制毡坊","雪岭驿"],"bai":["白溪茶楼","银饰坊","飞瀑驿"],
	"xiong":["松脂茶楼","制革坊","山脚驿"]
}
const JOBS:=["掌茶人","手艺人","驿使"]
const SERVICES:=["茶馆 / 邻里闲谈","工坊 / 加工材料","驿站 / 寻人捎信"]
const OFFSETS := {
	"north":[Vector2i(-1,-5),Vector2i(-8,0),Vector2i(7,-1)],
	"central":[Vector2i(0,-5),Vector2i(-8,-2),Vector2i(8,-2)],
	"west":[Vector2i(-2,-5),Vector2i(-8,-1),Vector2i(7,-2)],
	"east":[Vector2i(0,-5),Vector2i(-8,-2),Vector2i(8,-1)],
	"south":[Vector2i(0,-5),Vector2i(-8,-1),Vector2i(8,-1)],
}
const DESKS := {
	"north":[["客帐","掌帐人",9],["行商帐","货郎",10],["药帐","医师",11]],
	"west":[["驼栈","驼队领路人",3],["香料铺","行商",4],["药坊","药师",5]],
	"east":[["船舍","船东",6],["鱼市","鱼贩",7],["草药屋","采药人",8]],
	"central":[["客栈","店家",0],["百货行","掌柜",2],["医馆","郎中",1]],
	"south":[["客舍","店家",48],["山货铺","掌柜",49],["药堂","医者",50]],
}
# 同域的屋型按街区单独绘制，每行取图次序同 ROLES。其余五处沿用 DESKS 的本地屋型。
const FACADES:={
	"c_yuanyang":204,"c_feishuang":207,"c_wude":210,
	"w_han":213,"w_baoyue":216,"w_juling":219,
	"e_lantern":222,"e_xia":225,"e_village":228,
	"yueya":231,"tianchuan":234,
}
const HINTS := ["歇脚 / 问路 / 行囊","交易 / 供养 / 收购","止血 / 包扎 / 补给"]
const VILLAGES := ["西村","南村","东村"]
static var _houses:Dictionary={}

static func by_id() -> Dictionary:
	if not _houses.is_empty(): return _houses
	for town:String in FiveRegions.TOWNS:
		var data:Array=FiveRegions.TOWNS[town]
		var district:String=data[0]
		var region:String=data[1]
		var anchor:=FiveRegions.destination(town)
		for i in DESKS[region].size():
			var entry:Array=DESKS[region][i]
			var id:String="road_"+town+"_"+ROLES[i]
			var tile:=anchor+offset(town,i)
			var frame:int=FACADES[town]+i if FACADES.has(town) else entry[2]
			var place:=String(VILLAGES[i]) if town=="e_village" else district
			_houses[id]={"id":id,"clan":town,"district":district,"region":region,"service":ROLES[i],
				"name":place+" · "+str(entry[0]),"resident":place+str(entry[1]),"hint":HINTS[i],
				"pos":Vector2(tile)*GameData.TILE+Vector2(16,16),"art":frame,"travel":true}
	for town:String in NEW_STREETS:
		var village:bool=VILLAGE_STREETS.has(town)
		var data:Array=VILLAGE_STREETS[town] if village else FiveRegions.TOWNS[town]
		var anchor:Vector2i=data[1] if village else FiveRegions.destination(town)
		for i in 3:
			var id:String="road_"+town+"_"+ROLES[3+i]
			var tile:Vector2i=anchor+offset(town,i+3)
			var place:String=NEW_NAMES[town][i]
			_houses[id]={"id":id,"clan":town,"district":data[0],"region":"south" if village else data[1],
				"service":ROLES[3+i],"name":data[0]+" · "+place,"resident":StreetFolk.LIST[town][0][i]+" · "+JOBS[i],"hint":SERVICES[i],
				"pos":Vector2(tile)*GameData.TILE+Vector2(16,16),"art":500+NEW_STREETS.find(town)*3+i,
				"travel":true,"annex":true,"village":village}
	return _houses

static func offset(town:String,i:int) -> Vector2i:
	if VILLAGE_STREETS.has(town): return VILLAGE_STREETS[town][i-1]
	if i>=3:
		if town=="e_village": return [Vector2i(-7,-6),Vector2i(0,-12),Vector2i(7,-6)][i-3]
		var side:=-1 if town in ["yueya","c_yuanyang","w_baoyue","w_juling","e_xia"] else 1
		return [Vector2i(-9*side,-8),Vector2i(0,-12),Vector2i(9*side,-8)][i-3]
	if town=="e_village": return [Vector2i(-15,-6),Vector2i(0,11),Vector2i(15,-6)][i]
	var district:Array=FiveRegions.TOWNS[town]
	var spot:Vector2i=OFFSETS[district[1]][i]
	if town in ["yueya","c_yuanyang","w_baoyue","w_juling","e_xia"]: spot.x=-spot.x
	if town in ["tianchuan","c_wude","w_han","e_lantern"] and i!=0: spot.y+=i
	return spot

static func near_service(town:String,service:String) -> Dictionary:
	return by_id().get("road_"+town+"_"+service,{})

static func stock(id:String) -> Dictionary:
	var shop:Dictionary=by_id()[id]
	match shop.service:
		"clinic": return {"bandage":1}
		"inn": return {"bandage":1,"bamboo_wine":2}
		"shop":
			# 各域普通食粮对远行者开放。只出售背包已支持的供给，不远程复制三寨稀有蛊。
			var goods:={"moon_petals":1,"bandage":1,"bamboo_wine":2,"jade":4,"pork_ration":12,
				"light_care":1,"moon_glow_care":1,"moon_raiment_care":2}
			match String(shop.region):
				"west": goods["rubble"]=2
				"east","north": goods["timber"]=2
				_: goods.merge({"timber":2,"rubble":2})
			for gu in GameData.EXPANSION_GU: goods[GameData.GU[gu].preferred_food]=1
			goods.merge(GameData.utility_food_stock())
			return goods
	return {}

static func connections(town:String) -> Array[Dictionary]:
	var keys:={}
	for chain in RegionalTerrain.TRAILS+RegionalTerrain.LANES+NorthernPlainsData.TRAILS+SouthTerrain.TRAILS:
		var previous:=""
		for id in chain:
			if not id is String: continue
			if previous==town: keys[id]=true
			elif id==town and previous!="": keys[previous]=true
			previous=id
	for pair in WesternDesertData.LINKS:
		if "w_"+pair[0]==town: keys["w_"+pair[1]]=true
		if "w_"+pair[1]==town: keys["w_"+pair[0]]=true
	var result:Array[Dictionary]=[]
	for site in World.EXPLORATION_SITES:
		if keys.has(site.id): result.append(site)
	return result

static func direction(delta:Vector2) -> String:
	return ["东","东南","南","西南","西","西北","北","东北"][posmod(roundi(delta.angle()*4.0/PI),8)]
