class_name NorthernPlainsData
extends RefCounted

## 北原图志和步行地表共用西北角起算的格坐标。章节只约束有依据的关系，格距和补给均为游戏设计。
const SIZE := Vector2i(1152,448)
const SITES := {
	"icefield":{"relative":true,"name":"北部大冰原","at":Vector2i(533,29),"kind":"lookout",
		"source":"第五卷 32 节 · 后文地理","fact":"北原北部有辽阔的冰原。这里只取其地貌。","text":"雪线以南有两条车辙。西南回湖岸，向东沿雪脊去天川。"},
	"snow":{"game_only":true,"name":"北原雪脊","at":Vector2i(769,55),"kind":"rubble",
		"source":"游戏地点","fact":"冰原东段的山口，方便辨认通往天川的路。","text":"风刮走了山脊上的积雪，露出灰白碎石。西去冰原，东南下天川。"},
	"tianchuan":{"relative":true,"name":"天川行营","at":Vector2i(930,111),"kind":"camp",
		"source":"第三卷 84、115、140 节","fact":"天川是英雄大会会地之一，暖沼谷在天川一带。马家曾从天川向西南进军。","text":"东面谷中有大片暖泥，往西南穿过开阔草甸可到王庭地区。"},
	"nuanzhao":{"relative":true,"name":"暖沼谷","at":Vector2i(1064,164),"kind":"lookout",
		"source":"第三卷 84、140 节","fact":"暖泥遍布谷内，谷中有元泉，风雪时可供部族避难。","text":"泥塘间有窄路通行。西北回天川行营，向南可出谷去龙象原。"},
	"mengqiu":{"name":"猛丘","at":Vector2i(102,84),"kind":"lookout",
		"source":"第三卷 84、91 节","fact":"与天川、玉田、草府并列的大会会地。西北落点为推演。","text":"向东沿山脚可上大冰原。向南越过几道缓坡，就是红炎谷。"},
	"hongyan":{"relative":true,"name":"红炎谷","at":Vector2i(108,182),"kind":"rubble",
		"source":"第三卷 35、91 节","fact":"谷中有地火，能躲避风雪。葛家曾在附近扎营。","text":"岩缝里透出暗红的光。东南去葛家营地，往北走是猛丘。"},
	"ge_camp":{"relative":true,"name":"葛家营地","at":Vector2i(178,251),"kind":"camp",
		"source":"第三卷 34、35、91 节","fact":"出腐毒草原后随葛光西行至葛家，附近有红炎谷。图中标出一次驻地，部族会迁徙。","text":"西北有地火映红谷口，往东走近雪柳，向东北可抵月牙湖。"},
	"dufu":{"relative":true,"name":"腐毒草原柳坡","at":Vector2i(337,283),"kind":"timber",
		"source":"第三卷 21、28、34 节","fact":"草原深处紫雾浓重，生有雪柳。柳坡是便于踏查的游戏落脚处。","text":"雾中雪柳枝条泛白。往西回葛家营地，南路通向风柳滩。"},
	"yueya":{"relative":true,"name":"月牙湖行营","at":Vector2i(360,179),"kind":"camp",
		"source":"第三卷 54、56、65 节","fact":"湖身中段较宽，两端弯尖。葛家依湖边稀疏的马蹄树林扎营，沿岸向东能到石林。","text":"沿湖东行可到石林。向西南去葛家营地，南下可绕过柳坡去葱谷。"},
	"stone_forest":{"relative":true,"name":"湖东石林","at":Vector2i(478,149),"kind":"rubble",
		"source":"第三卷 56 节","fact":"月牙湖畔有多片石林。从营地往东可见灰白、紫黑、青黄的石柱。","text":"西沿湖岸可回行营，东南去王庭外原。石林只供踏查和拾石。"},
	"royal_plain":{"relative":true,"name":"王庭外原","at":Vector2i(576,224),"kind":"lookout",
		"source":"第三卷 141–143 节","fact":"王庭地区在北原中央。王庭福地另有门户，圣宫和真阳楼位于福地内。","text":"站在北原腹地，西北望湖东石林，东北通天川。地表可自由踏查，福地未开放。"},
	"cong_valley":{"name":"葱谷","at":Vector2i(503,347),"kind":"timber",
		"source":"第三卷 91、92 节","fact":"山谷宽阔，青葱遍地。月牙湖畔议定先去葱谷，再去玉田。图中按行程连路。","text":"谷口散着枯枝。西北沿草坡往月牙湖，东行可见玉田的旌旗。"},
	"yutian":{"name":"玉田草场","at":Vector2i(669,370),"kind":"lookout",
		"source":"第三卷 92、95、96 节","fact":"玉田牧草丰美，曾有各部赴会。结合黑家向东进军和前往草府的记载，将草府置于东面。","text":"向东顺着车辙去草府，向西进葱谷。南路过界壁，经中洲驿路回碧龙江。"},
	"caofu":{"name":"草府","at":Vector2i(931,371),"kind":"lookout",
		"source":"第三卷 84、95、96 节","fact":"草府是英雄大会会地，黑家从玉田一带向此进军。东西关系据行军记载推断。","text":"西行回玉田，北上经龙象原可去暖沼谷。"},
	"longxiang":{"name":"龙象原","at":Vector2i(1014,272),"kind":"lookout",
		"source":"第五卷 64 节 · 后文地理","fact":"龙象原水草丰茂，龙象群栖息于此。它和太丘在图上的间距和朝向属游戏布置。","text":"北路穿谷进暖沼，西行穿过长草便是太丘。"},
	"taiqiu":{"name":"太丘","at":Vector2i(785,241),"kind":"timber",
		"source":"第五卷 64 节 · 后文地理","fact":"巨人草是太丘的显著地貌。这里只取高草意象，未模拟荒兽。","text":"草茎高耸，根间散着断枝。西向王庭外原，东向龙象原。"},
	"willow":{"game_only":true,"name":"北原风柳滩","at":Vector2i(208,396),"kind":"timber",
		"source":"游戏地点","fact":"在北原南缘设置的浅滩，供行旅辨路、歇脚。","text":"北行可寻葛家营地，东北去腐毒草原。向南经中洲驿路回人烟山。"},
}

# 折点也使用图内坐标，入境的两段连接由地表生成器补齐。
const TRAILS := [
	["willow","ge_camp","hongyan","mengqiu",Vector2i(279,41),"icefield","snow","tianchuan","nuanzhao","longxiang","caofu","yutian","cong_valley","willow"],
	["willow","dufu","ge_camp",Vector2i(275,182),"yueya",Vector2i(420,177),"stone_forest","royal_plain","taiqiu","longxiang"],
	["icefield",Vector2i(498,91),"stone_forest"],
	["yueya",Vector2i(403,245),"cong_valley","royal_plain","tianchuan"],
	["dufu",Vector2i(403,245)],["royal_plain","yutian"],
]

static func destination(id:String) -> Vector2i:
	return GameData.NORTH_RECT.position+SITES[id].at if SITES.has(id) else Vector2i.MAX

static func sites() -> Array:
	var entries:=[]
	for id:String in SITES:
		var row:Dictionary=SITES[id]
		entries.append({"id":id,"name":row.name,"kind":row.kind,"pos":destination(id),"text":row.text})
	return entries

static func point(step:Variant) -> Vector2i:
	return step if step is Vector2i else SITES[step].at
