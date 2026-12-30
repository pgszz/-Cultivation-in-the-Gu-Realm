class_name FiveRegions
extends RefCounted

## 五张地理志和连续地表之间的换算。图上方位沿用专题考据；距离、驿道、码头均为游戏设计。
const CENTRAL := preload("res://scripts/data/CentralContinentData.gd")
const WEST := preload("res://scripts/data/WesternDesertData.gd")
const EAST := preload("res://scripts/data/EasternSeaData.gd")
const WEST_ORIGIN := Vector2i(-1024,-1024)
const SEA_POINTS := {
	"mirror":Vector2(0.72,0.30),"light":Vector2(0.895,0.31),
	"fish":Vector2(0.86,0.52),"shark":Vector2(0.47,0.09),
}
# 势力的标记落在外海路标，不公开山门、海底城址或秘境入口。
const COASTS := {
	"xia":"夏家外港","merfolk":"鲛人王庭外海","shen":"沈家西渡","xie":"谢家北岸","tang":"汤家南湾",
	"qi":"气海外缘","wall":"苍水界壁","current":"乱流海域","field":"登天野岸","yellow":"黄泉海域边礁",
}
const TOWNS := {
	"ge_camp":["葛家营地","north","营外有毡帐，营里可见灰顶蘑菇屋。东行过腐毒草原，西北去红炎谷。"],
	"yueya":["月牙湖","north","顺南岸东行到石林，西南是葛家营地。"],
	"tianchuan":["天川","north","谷里暖泥深，往西翻雪脊可到冰原。"],
	"c_dijun":["帝君城","central","城南路通毛脚山。沿西北路到天梯山，往东南循岸边走向落天河口。"],
	"c_yuanyang":["鸳鸯城","central","西邻真阳山脉，东路经过飞鹤山麓。"],
	"c_feishuang":["飞霜阁","central","海风透着寒意。向西是湖心山，向南可到罐河。"],
	"c_wude":["五德山","central","山门外的玉阶通往山中。向西走可抵毛脚山。"],
	"w_han":["韩家村","west","村西种钢丝棉花，东侧可见红色匕首草。西北是沙井绿洲腹地。"],
	"w_shalang":["沙狼城","west","石城在绿洲中心。西北走怎渡丘，东南入狼漠。"],
	"w_baoyue":["宝月绿洲","west","绿洲外沙浪起伏。向西南越过绝音戈壁可到韩家村。"],
	"w_juling":["巨灵绿洲","west","白沙外是邪灵沙漠。向东到驼铃井，过山口便是南疆。"],
	"e_village":["渔村小岛","east","岛上三处渔村共用南码头。沿西北海路可到诗情海。"],
	"e_xia":["夏家外港","east","往西是鲛人王庭外海。东北到谢家北岸，东南到汤家南湾。"],
	"e_lantern":["听潮港","east","北线向双极海峡，东行通登天野。沿西侧栈道可到北原。"],
	"e_sail":["归帆埠","east","西岸接南疆，顺东风航向烧烤群岛，向东可到渔村小岛。"],
	"s_trade":["童家寨","south","沿商道东南去黄金山，北行经啸月山、血泪山前往商量山。"],
}
# 新增地名中的“外缘、岸、台、渡”等均为地表落脚点。章节只支持地名与专题注明的关系。
# [名称，世界格，交互，现场见闻，出处]。无第五项的地点为本作原创。
const EXTRA := {
	"s_ziyou":["紫幽山",Vector2i(530,359),"timber","紫色林木间有山民的小道。往北经赤龙江渡口到匪猴山。","第二卷《幽豹殉情》《村庄休整》"],
	"s_blood":["血潮天坑",Vector2i(-234,-296),"lookout","坑缘深红。绕东壁可以回到人烟山，向南能到归空天坑。这里只能沿坑口踏查。","第五卷《栽赃嫁祸血潮坑》"],
	"s_void":["归空天坑",Vector2i(-278,-98),"rubble","岩层向坑底断落，南面的谷路通往万蛇山。","第五卷《乔家有难兔娘情深》"],
	"s_shadow":["掠影地沟",Vector2i(656,-345),"rubble","峡口树影斜映。沿沟外的南行山路可以走到商量山。","第五卷《掠影》"],
	"s_bride":["嫁衣湖",Vector2i(184,512),"lookout","临水的栈道向东接雷磁山，往西沿谷回武仪山。","第五卷《乔家有难兔娘情深》"],
	"n_yin":["阴流巨城外崖",Vector2i(-148,-1283),"lookout","黑色城垣背倚地沟。西南下猛丘，东侧山道通大冰原。这里只走外崖。","第四卷《阴流巨城》《终入地沟》"],
	"c_moon":["月华丘",Vector2i(163,-460),"lookout","银白的山丘在暮色里反照月光。东路通毛脚山，往北可登飞鹤山麓。","第五卷《杀八！》"],
	"c_gate":["驱邪派山下",Vector2i(625,-794),"lookout","西北即安祖地沟，往南下霜岭，可到飞霜阁。这里止于山门外。","第四卷《炼蛊大会的由来》"],
	"c_trench":["安祖地沟",Vector2i(584,-822),"rubble","绕过沟沿的罅隙，向东南找到驱邪派山门，向西接玄玉蛇窟。","第四卷《炼蛊大会的由来》"],
	"w_mine":["万矿戈壁",Vector2i(-724,-1274),"rubble","碎石嵌着各色矿脉，沿东南商道可抵燎萤戈壁。","第五卷《财富蛊》"],
	"w_red":["赤河滩",Vector2i(-610,85),"rubble","水道旁红芦丛生，向西北可见枯胡杨，沿东岸往南有一口驼铃井。"],
	"w_glimmer":["浮萤沙漠",Vector2i(-640,380),"lookout","入暮后砂粒之间闪着浮萤，西北可回巨灵绿洲，东南是赤扇峡。"],
	"w_glass":["琉璃风口",Vector2i(-934,-1061),"lookout","碎沙在风中反照日光，东南沿旧驼道接青鬼沙漠。"],
	"e_rainbow":["彩虹岛 · 彩虹海域",Vector2i(900,-875),"lookout","岛周可见几股不同颜色的海水。西北接双极海峡，东边的浮标指向登天野岸。","第四卷《酒酣饭饱来钓鲨》"],
	"e_forest":["万森海域",Vector2i(1250,-341),"timber","海树的树冠探出海面。西南走水路可到诗情海。","第四卷《酒酣饭饱来钓鲨》"],
	"e_honey":["蜜舟湾",Vector2i(1100,-45),"lookout","海面带着蜜色，东北航线接诗情海。"],
	"e_brocade":["锦绣海域",Vector2i(1329,369),"lookout","水下的珊瑚、鱼群斑斓如锦，西北方是渔村小岛。","第四卷《酒酣饭饱来钓鲨》"],
	"e_flower":["花汐海",Vector2i(1260,37),"lookout","浅水里满是花形的海葵。往西北有蜜舟湾，东面可到汤家南湾。"],
	"s_woods":["魂木山",Vector2i(478,144),"timber","山中树形奇诡，商队在此收木。向西北走可到巨雨山。","第二卷《二转高阶》"],
	"s_trade":["巨雨山 · 童家寨",Vector2i(439,97),"lookout","大雨如坛，童家寨藏在山洞中。往北可到方砖山。","第二卷《二转高阶》"],
	"s_brick":["方砖山",Vector2i(442,40),"rubble","山石形如砖块。大方家的山寨依山而筑，东北路通啸月山。","第二卷《二转高阶》"],
	"s_wolf":["啸月山",Vector2i(494,-12),"timber","林子尽头一片荒山，山间没有村舍。东北去血泪山。","第二卷《二转高阶》"],
	"s_tear":["血泪山",Vector2i(550,-61),"rubble","沿商道再往东北可见商量山轮廓。","第二卷《二转高阶》"],
	"s_tide":["海棠渡",Vector2i(707,328),"camp","驿棚下备好行囊。往东越过瘴气与苍水两道界壁，可在归帆埠起帆。"],
	"n_light":["璇光坑",Vector2i(325,-1132),"rubble","坑壁泛着浅青色的微光，向西北可到骨葬场。","第五卷《又洗劫了一处》"],
	"n_bone":["骨葬场",Vector2i(258,-1193),"lookout","草浪之间露出巨大的白骨。璇光坑在东南边。","第五卷《凶器在手杀心易起》"],
	"n_wind":["白翎滩",Vector2i(707,-1250),"camp","看守木筏的行旅在此落脚。东南出草场可到东海听潮港。"],
	"c_reed":["鹤汀驿",Vector2i(-119,-420),"camp","南路过界就是人烟山，往北经鸳鸯城可到落天河上游。"],
	"c_bell":["铜铃关",Vector2i(369,-428),"camp","官道在此分向两处，北去帝君城，往南出界到碧龙江。"],
	"c_wood":["松涛隘",Vector2i(-157,-851),"timber","走下山隘便是落天河内海。往北出关是风柳滩。"],
	"c_anchor":["白鹭津",Vector2i(731,-521),"camp","落天河在此出境。栈道往东通苍水界壁，再顺水进入乱流海域。"],
	"w_drum":["鸣沙坑",Vector2i(-819,-1130),"rubble","旧路沿层层下陷的坑缘绕行，东去燎萤戈壁。"],
	"w_firefly":["燎萤戈壁",Vector2i(-574,-1176),"lookout","点点星火在砾间明灭。东边的盐井接着草原商道。","第五卷《凶杀案》"],
	"w_evil":["邪灵沙漠",Vector2i(-935,208),"rubble","白日里风声细如耳语，中央的巨灵绿洲是这一段的水源。","第六卷《围攻习家太上大家老》"],
	"w_juling":["巨灵绿洲",Vector2i(-820,272),"lookout","绿洲坐落在邪灵沙漠中心。西北可回沙漠边缘。","第六卷《围攻习家太上大家老》"],
	"w_salt":["寒盐井",Vector2i(-449,-1100),"camp","井口一圈白霜。往东过狂炎与甘草两壁，能到红炎谷。"],
	"w_dawn":["霞石滩",Vector2i(-960,-1281),"lookout","日出时远处的砾石泛红，向东南沿谷可以看到鸣沙坑。"],
	"w_oak":["枯胡杨湾",Vector2i(-734,41),"timber","白沙淹过旧车辙，商旅靠几株胡杨辨认通往巨灵绿洲的岔路。"],
	"w_bell":["驼铃井",Vector2i(-494,162),"camp","此处向东出漠可达南疆九幽山脉，西南去巨灵绿洲。"],
	"w_fan":["赤扇峡",Vector2i(-550,469),"rubble","峡口两壁如扇骨，东行能到武仪山，西北可回绿洲。"],
	"w_moon":["弦月盐湖",Vector2i(-933,502),"lookout","沿弯月般的盐壳往北走，越过沙丘可到巨灵绿洲。"],
	"e_rose":["彩霞海",Vector2i(1036,-958),"lookout","晨昏时水天映出霞色。向南可到登天野岸。","第五卷《炼化态度蛊》"],
	"e_lantern":["听潮港",Vector2i(838,-1172),"camp","港外升帆，往东南可穿过双极海峡。西边的长堤连着北原白翎滩。"],
	"e_sail":["归帆埠",Vector2i(839,332),"camp","循西堤回南疆海棠渡，或从东边的浅滩沿岸出海。"],
	"e_coral":["鹿角珊瑚洲",Vector2i(1095,453),"rubble","浅海里的珊瑚枝连成一线，往东遇见渔船，往西可回归帆埠。"],
	"e_drift":["浮杉屿",Vector2i(936,-101),"timber","海浪带来几根老杉。往北是乱流海域，向南为颠簸海域。"],
	"e_horn":["望鲸岬",Vector2i(1340,-1233),"camp","瞭望台隔海对着黄泉海域。往南沿岛链可到谢家北岸。"],
}
# 出处与地表指路分开，避免把游戏安排的方向、资源当作正文断言。
const NOTES := {
	"s_ziyou":"紫色山林是紫幽山一带的标志，山中昼夜有别。",
	"s_blood":"南疆天坑之一。只取地貌，不触发后文事件。",
	"s_void":"南疆一处天坑，与嫁衣湖在同一段记载中出现。",
	"s_shadow":"南疆一处地沟，以暗道猛兽和大量影怪闻名。",
	"s_bride":"南疆湖泊，与归空天坑在同一段记载中出现。",
	"n_yin":"北原阴流巨城与地沟有关，城外落脚点为游戏设置。",
	"c_moon":"中洲资源地月华丘。图中外形及位置为推演。",
	"c_gate":"驱邪派与中洲安祖地沟相连。此处记录派门外的山道。",
	"c_trench":"驱邪派所在的中洲地沟。此处只到沟沿。",
	"w_mine":"石家掌控的西漠矿产地，矿物种类多，储量丰富。",
	"e_rainbow":"彩虹岛周围的海水色彩各异，彼此分明。附属小岛为游戏安排。",
	"e_forest":"海树从海底长到水面，连成广阔的海底森林。",
	"e_brocade":"东海一处具名海域，与颠簸海域、诗情海域一同出现。",

	"s_woods":"商队西行途经魂木山，沿途采买木材。",
	"s_trade":"巨雨山常降暴雨，童家山寨建在山洞中。",
	"s_brick":"方砖山上的山石平整如砖，有大方家的山寨。",
	"s_wolf":"商队走过的荒山，山上没有人烟。",
	"s_tear":"商队将近商量山时经过的山地。",
	"n_light":"北原的资源点之一，后文中曾有劫掠。",
	"n_bone":"北原的资源点，与璇光坑同在一段行程中。",
	"w_firefly":"西漠戈壁，后文查案时提及这处地名。",
	"w_evil":"西漠的沙漠，巨灵绿洲位于其中心。",
	"w_juling":"位于邪灵沙漠中心的绿洲。",
	"e_rose":"后文的东海航行途中途经彩霞海。",
}
const CAMP := ["c_linghu","w_tianlu","e_shen"]
const TIMBER := ["c_beifeng","c_guan","c_huxin","c_maojiao","w_gaosong","w_shajing","e_grill","e_tang","e_fish"]
const RUBBLE := ["c_diyuan","c_changlang","c_wugong","c_zhenyang","c_xuanyu","c_shangui","w_jueyin","w_wanxiang","w_zhendang","e_strait","e_field","e_xie"]
const PREFIX := {"n":"north","c":"central","s":"south","w":"west","e":"east"}
const HINTS := {
	"c_tianti":"天梯山拔地而起。东去帝君城，往北越悲风山脉便是北原。这里只开放山麓。",
	"c_diyuan":"中洲极西，深谷边可见古魂门一带的山道。南下是灵浒泉，往西到狂炎界壁。",
	"c_luotian":"飞瀑从天垂落，扑面的雾里是辽阔的内陆海，河道斜贯中洲流向东海。",
	"c_outlet":"落天河越过中洲东界流入海中，东侧的白鹭津留有行旅补给。",
	"c_longhu":"万龙坞坐落在湖心岛上。东南方可以遥望飞鹤山。",
	"c_feihe":"悬山投下长影，仙鹤门山下的石道通向西北龙湖。",
	"c_huxin":"灵缘斋所在的峰峦环湖而起，西南隔着落天河便是天梯山。",
	"c_guan":"两岸杨柳垂到水面，西南是帝君城。罐草藏在河湾浅水里。",
	"c_linghu":"泉水涌出石缝，行脚人在岸上支起帐篷，北路沿地渊而行。",
	"w_zendu":"风把沙脊吹成一条弯带，迁徙带上只有黄沙。向北可进韩家村。",
	"w_tianlu":"针灸树围住湖泊，沿东路走能到沙井绿洲。",
	"e_qi":"西去颠簸海域，东去烧烤群岛。南面淡蓝的涡心是气流，没有水。沿北侧浮标绕行。",
	"e_wall":"西岸通白鹭津，东行到乱流海域。苍水界壁会让过路人的脚步变慢。",
	"e_merfolk":"王庭在水下，地表只到外海。西邻沈家，东面是夏家外港。",
	"e_shen":"往东横渡可到鲛人王庭外海，西行可见乱流海域的涡纹。",
	"e_yellow":"附近水色发黄，朝海心看去已难见生灵。北边的礁滩可落脚。",
	"e_poem":"海底有通往渔村小岛的潜流。沿海面往东南航行也可抵岛。",
}

static func region_at(cell:Vector2i) -> String:
	if not GameData.MAP_RECT.has_point(cell): return ""
	if cell.x<GameData.SOUTH_RECT.position.x: return "west"
	if cell.x>=GameData.SOUTH_RECT.end.x: return "east"
	if cell.y<GameData.NORTH_RECT.end.y: return "north"
	if cell.y<GameData.SOUTH_RECT.position.y: return "central"
	return "south"

static func wall_at(cell:Vector2i) -> String:
	if absi(cell.x-GameData.WEST_RECT.end.x)<=2 or absi(cell.x-GameData.EAST_RECT.position.x)<=2:
		return region_at(cell)
	if cell.x>=GameData.SOUTH_RECT.position.x and cell.x<GameData.SOUTH_RECT.end.x:
		return NorthTerrain.wall_region(cell.y)
	return ""

static func central_cell(p:Vector2) -> Vector2i:
	return GameData.CENTRAL_RECT.position+Vector2i((p*Vector2(GameData.CENTRAL_RECT.size)/CENTRAL.EXTENT).round())

static func western_cell(p:Vector2i) -> Vector2i:
	return WEST_ORIGIN+Vector2i(p.x,p.y*3)

static func eastern_cell(p:Vector2) -> Vector2i:
	return GameData.EAST_RECT.position+Vector2i((p*Vector2(GameData.EAST_RECT.size)).round())

static func destination(id:String) -> Vector2i:
	if EXTRA.has(id): return EXTRA[id][1]
	var key:=id.substr(2)
	if id.begins_with("c_"):
		var record:Dictionary=CENTRAL.SITES.get(key,{})
		return central_cell(record.pos) if record.has("pos") else Vector2i.MAX
	if id.begins_with("w_"):
		return western_cell(WEST.SITES[key].pos) if WEST.SITES.has(key) else Vector2i.MAX
	if id.begins_with("e_"):
		if key=="wall": return Vector2i(769,-520)
		var pos:Variant=EAST.ENTRIES.get(key,{}).get("pos",SEA_POINTS.get(key))
		return eastern_cell(pos) if pos is Vector2 else Vector2i.MAX
	if NorthernPlainsData.SITES.has(id): return NorthernPlainsData.destination(id)
	return SouthTerrain.destination(id)

static func sites() -> Array:
	var all:=[]
	for prefix:String in ["c_","w_","e_"]:
		var table:Dictionary={"c_":CENTRAL.SITES,"w_":WEST.SITES,"e_":EAST.ENTRIES}[prefix]
		for key:String in table:
			var id:=prefix+key
			var pos:=destination(id)
			if pos==Vector2i.MAX: continue
			var row:Dictionary=table[key]
			var label:String=COASTS.get(key,row.name) if prefix=="e_" else row.name
			var kind:="camp" if id in CAMP else ("timber" if id in TIMBER else ("rubble" if id in RUBBLE else "lookout"))
			var hint:String=TOWNS[id][2] if TOWNS.has(id) else HINTS.get(id,row.fact.get_slice("。",0)+"。")
			all.append({"id":id,"name":label,"pos":pos,"kind":kind,"text":hint,"region":PREFIX[prefix.left(1)],"key":key})
	for id:String in EXTRA:
		var row:Array=EXTRA[id]
		all.append({"id":id,"name":row[0],"pos":row[1],"kind":row[2],"text":row[3],"region":PREFIX[id.left(1)],
			"source":row[4] if row.size()>4 else "游戏原创","game_only":row.size()<5})
	return all

# 图上点选、街市筛选和地标搜索共用同一条出处。
# 正文支持地名和列明的相对关系，坐标、门口、营地和浮标都属于游戏安排。
static func provenance(site:Dictionary) -> Array:
	var id:String=site.id
	if EXTRA.has(id): return [site.source,NOTES.get(id,"")]
	if NorthernPlainsData.SITES.has(id):
		var north:Dictionary=NorthernPlainsData.SITES[id]
		return [north.source,north.fact]
	if SouthTerrain.STOPS.has(id):
		var south:=SouthernBorderData.site(id)
		var record:Dictionary=SouthernBorderData.SOURCES[south.sources[0]]
		return [record.title,south.fact]
	if not site.has("key"): return ["游戏地点 · 青茅山与南疆山路",""]
	var key:String=site.key
	match site.region:
		"central":
			var row:Dictionary=CENTRAL.SITES[key]
			return [CENTRAL.SOURCES[row.sources[0]][0],row.fact]
		"west":
			var row:Dictionary=WEST.SITES[key]
			return [WEST.SOURCES[row.source][0],row.fact]
		"east":
			var row:Dictionary=EAST.ENTRIES[key]
			return [EAST.SOURCES[row.sources[0]],row.fact]
	return ["行旅记录",""]
