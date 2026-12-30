class_name CentralContinentData
extends RefCounted

## 专题图坐标按 FiveRegions.central_cell 投影到地表；书中关系和缩尺布局分开。
const EXTENT := Vector2(1200,780)
const LUOTIAN := [Vector2(222,185),Vector2(288,184),Vector2(367,219),Vector2(440,211),Vector2(500,258),Vector2(602,268),Vector2(654,357),Vector2(635,444),Vector2(706,502),Vector2(787,515),Vector2(863,546),Vector2(1005,523),Vector2(1070,552),Vector2(1210,570)]
const GUAN := [Vector2(883,202),Vector2(959,243),Vector2(947,318),Vector2(940,375),Vector2(982,405),Vector2(1047,432)]
const SOURCE_ROOT := "https://www.wkzw.org/book/1489/"
# 卷内章名、正文页、能核实的范围。镜像章序不尽相同，优先按章名查找。
const SOURCES := {
	"center":["第三卷《方正的痛苦》","1135987","天梯山在中洲正中央。书中还讲到此山在古时通往天庭。"],
	"fox":["第四卷《愧疚的太白云生》","1136670","狐仙福地落在天梯山，汲取中洲地气。"],
	"west":["第四卷《星象福地》","1136931","地渊在中洲极西，古魂门的大本营在地渊上方。"],
	"north":["第六卷《中计》","1140446","回顾行进方向时点明悲风山脉在中洲北部，起初向东南突围。"],
	"ridge":["第六卷《悲风山脉王小二》","1140429","悲风山脉绵长平缓，处于黑天寺势力边缘（本章作“黑寺”），曾有风云府修士在此潜修。"],
	"pass":["第六卷《悄然撤离》","1140442","越过悲风山脉后进入肠廊，黑天寺曾在此设伏。"],
	"light":["第四卷《风云滚荡》","1137468","剑光惊动多地，正文分别交代蜈蚣峡谷在中部、飞霜阁在东边。"],
	"frost":["第四卷《依旧第一》","1137177","飞霜阁承办一场炼蛊比试。关于玄冰来自何处，书中有多种说法。"],
	"sects":["第六卷《元始复活大计》","1141266","列举十大古派。从飞鹤山原址转向西北到万龙坞，龙湖中心岛是其大本营所在。"],
	"border":["第四卷《仙鹤门，蛊仙会》","1136806","仙鹤门与万龙坞的势力相接。钧天剑派关系到仙鹤门西北一带。"],
	"lake":["第六卷《凤赵之争》","1140222","湖心山是灵缘斋大本营所在。静雨谷在其公共福地内。"],
	"river":["第六卷《方源大掠中洲！》","1141269","落天河从高空跌入内陆海，斜贯中洲，从东部流向东海。罐河也在东部，后文记载由风云府掌管。"],
	"places":["第六卷《方源大掠中洲！》","1141269","交代玄玉蛇窟、灵浒泉的归属，湖心山诸峰以及毛脚山与不败福地的联系。只取地理线索。"],
	"city":["第五卷《沈伤的破解》","1140098","帝君城是五域最大的凡人城池，历经迁址，一直是中洲人脉汇聚之处。风满楼、角连营分属风云府和战仙宗。"],
	"contest":["第五卷《帝君城战场》","1139479","帝君城是炼蛊大会最后大比的场地。"],
	"wude":["第四卷《五德山上五德门》","1137169","五德山在中洲东部，是五德门驻地。青玉石阶从山门向上延伸。"],
	"pair":["第四卷《血魔解体，破钟得臂》","1137218","真阳山脉边缘有一处靠近鸳鸯城的地方，常有蛊师活动。"],
	"secret":["第五卷《杀八！》","1139461","藏龙窟的具体位置此前一直保密。山龟谷岩壁陡峭，谷中大规模豢养山龟。"],
	"meeting":["第五卷《中洲蛊仙集结》","1138084","天莲派的创派者是元莲仙尊。灵蝶谷擅长信道。此处没有两派的驻山方位。"],
}

# relative 表示有方位或邻接依据。关系明确的两点作为一组时，整组在图上的位置仍可能是推定。
const SITES := {
	"tianti":{"name":"天梯山","kind":"名山","pos":EXTENT*0.5,"relative":true,"major":true,"sources":["center","fox"],
		"fact":"天梯山高耸入云，居中洲正中央。古时由此可上达天庭。狐仙福地也坐落在这座山上。",
		"note":"以此峰为全图中心。狐仙福地随山记载，图上不另设入口。"},
	"diyuan":{"name":"地渊","kind":"地下","pos":Vector2(90,377),"relative":true,"major":true,"sources":["west"],
		"fact":"中洲极西的地底有广袤的多层世界。古魂门的大本营正位于地渊上方。",
		"note":"深色裂谷标示地渊所在的大致范围。地表门派与地下空间共用一处标记。"},
	"beifeng":{"name":"悲风山脉","kind":"山脉","pos":Vector2(523,106),"relative":true,"major":true,"sources":["north","ridge"],
		"fact":"悲风山脉横亘中洲北部，山势较缓，地处黑天寺势力边缘。当地资源不多，以风道为主。",
		"note":"以长岭表示连绵的山势。山脊走向及黑天寺一侧的边界都没有精确坐标。"},
	"changlang":{"name":"肠廊","kind":"山间通道","pos":Vector2(700,186),"relative":true,"sources":["pass","north"],
		"fact":"从悲风山脉突围，越岭后进入肠廊。黑天寺曾在这里设伏。",
		"note":"依行进次序放在北岭东南侧。两地的间距和山口形状为推演。"},
	"wugong":{"name":"蜈蚣峡谷","kind":"峡谷","pos":Vector2(455,338),"relative":true,"major":true,"sources":["light"],
		"fact":"蜈蚣峡谷在中洲中部。书中将它与东边的飞霜阁并举，写出剑光所及之广。",
		"note":"峡谷和天梯山都在中部，两者的左右位置为绘图推定。"},
	"feishuang":{"name":"飞霜阁","kind":"门派","pos":Vector2(1048,297),"relative":true,"major":true,"sources":["light","frost"],
		"fact":"飞霜阁在中洲东部，曾承办炼蛊大会的比试。它的兴起与一块漂来的玄冰有关。",
		"note":"绘在东部沿海一带。阁址与河口的距离无确数。"},
	"luotian":{"name":"落天河源头","kind":"内陆海","pos":Vector2(222,185),"major":true,"sources":["river"],
		"fact":"河水从万丈高空落下，冲出一片内陆海。水雾弥漫，奔流由此开道，形成中洲第一长河。",
		"note":"河源放在西北是推定。沿蓝色河道可看到它如何横过中洲。","links":["outlet"]},
	"outlet":{"name":"落天河东流处","kind":"河流","pos":Vector2(1070,552),"relative":true,"major":true,"sources":["river"],
		"fact":"落天河斜贯中洲，流出东部，去往东海。",
		"note":"这是图上对河流去向的说明。河湾、宽度及出境点的南北位置均为示意。","links":["luotian"]},
	"guan":{"name":"罐河","kind":"河流","pos":Vector2(940,375),"relative":true,"major":true,"sources":["river"],
		"fact":"中洲东部另有罐河，水流舒缓，两岸多杨柳，河中生长罐草。后文记载风云府在这里举办罐河祭典。",
		"note":"只画一段河道，源头、下游以及与落天河的关系留待考证。"},
	"longhu":{"name":"龙湖","kind":"湖岛","pos":Vector2(343,279),"relative":true,"major":true,"sources":["sects","border"],
		"fact":"从飞鹤山原址往西北去万龙坞。万龙坞的大本营在龙湖中心的岛上。",
		"note":"湖与山的相对方向有据。点选飞鹤山可对照两派的位置。","links":["feihe"]},
	"feihe":{"name":"飞鹤山","kind":"悬山","pos":Vector2(535,554),"relative":true,"major":true,"sources":["sects","border"],
		"fact":"飞鹤山是一座悬空的山，是仙鹤门根基所在。该派与万龙坞接壤。",
		"note":"与龙湖合看，保留西北和东南关系。两地在全洲的落点及相距里程为推定。","links":["longhu"]},
	"huxin":{"name":"湖心山","kind":"名山","pos":Vector2(812,300),"major":true,"sources":["lake","places"],
		"fact":"灵缘斋大本营在湖心山。山中有秘传峰、小寒峰、含情峰等，公共福地中另有静雨谷。",
		"note":"湖心山在全洲的方位待考。这里与万龙坞的龙湖分开标示。"},
	"dijun":{"name":"帝君城","kind":"城池","pos":Vector2(723,419),"major":true,"sources":["city","contest"],
		"fact":"五域最大的凡人城池，历经迁址，始终是中洲人脉汇聚之处。炼蛊大会最后的大比曾在这里举行。",
		"note":"暂绘于中部平地。与天梯山的距离和相对方位未核实，沿用前期城名。"},
	"wude":{"name":"五德山","kind":"名山","pos":Vector2(883,610),"relative":true,"sources":["wude"],
		"fact":"五德山在中洲东部，是五德门驻地。过山门后，青玉石阶沿山势铺开。",
		"note":"东部有据，图中把五德山放在河流南侧，具体距离待考。"},
	"zhenyang":{"name":"真阳山脉","kind":"山脉","pos":Vector2(207,566),"relative":true,"major":true,"sources":["pair"],
		"fact":"真阳山脉边缘靠近鸳鸯城，附近能见到蛊师活动。",
		"note":"西南整片山势为示意。鸳鸯城依相邻关系落在岭外。","links":["yuanyang"]},
	"yuanyang":{"name":"鸳鸯城","kind":"城池","pos":Vector2(346,613),"relative":true,"sources":["pair"],
		"fact":"鸳鸯城靠近真阳山脉边缘。方源前世曾在城中生活。",
		"note":"取城与山相邻的关系，城在山脉哪一侧仍待考。","links":["zhenyang"]},
	"maojiao":{"name":"毛脚山","kind":"名山","pos":Vector2(658,666),"sources":["places"],
		"fact":"毛脚山上有不败福地。山名和福地名指向同一处地理线索。",
		"note":"具体方位待考。图上保留山体，后期变故不提前发生。"},
	"linghu":{"name":"灵浒泉","kind":"泉眼","pos":Vector2(243,425),"sources":["places"],
		"fact":"后文将灵浒泉列为古魂门掌控的资源点。",
		"note":"泉眼在西部是推定。归属不足以证明泉眼紧邻山门。"},
	"xuanyu":{"name":"玄玉蛇窟","kind":"洞窟","pos":Vector2(846,119),"sources":["places"],
		"fact":"玄玉蛇窟洞室层层相套，出产玄玉蛇。后文中这里归天妒楼掌管。",
		"note":"图示位置待考。蛇窟只表示资源地，天妒楼山门的位置另待核实。"},
	"shangui":{"name":"山龟谷","kind":"山谷","pos":Vector2(935,475),"sources":["secret"],
		"fact":"山谷两侧石壁陡直。这里是中洲饲养山龟规模最大的地方。",
		"note":"图上的谷地位于东部，方向为绘图推定。"},
	"canglong":{"name":"藏龙窟","kind":"秘地","sources":["secret"],
		"fact":"藏龙窟囚禁帝藏生，具体位置长期保密。",
		"note":"只收录地点，不在图上指定洞口。"},
}

# site 只登记可由正文对应到的驻地。其他活动或资源关系放在说明中。
const SECTS := {
	"he":{"name":"仙鹤门","site":"feihe","fact":"根基在飞鹤山，与万龙坞接壤。西北一带还有附庸钧天剑派。","sources":["sects","border"]},
	"dragon":{"name":"万龙坞","site":"longhu","fact":"以龙湖中心岛为大本营，从飞鹤山原址往西北可至。","sources":["sects","border"]},
	"affinity":{"name":"灵缘斋","site":"huxin","fact":"大本营在湖心山。静雨谷位于其公共福地中，故不在地表另设谷口。","sources":["lake","places"]},
	"soul":{"name":"古魂门","site":"diyuan","fact":"长期立足中洲极西，大本营在地渊上方。后文还提到古魂门管辖灵浒泉。","sources":["west","places"],"links":["linghu"]},
	"envy":{"name":"天妒楼","fact":"后文记载天妒楼掌握玄玉蛇窟。书中在这里介绍的是资源地。","sources":["sects","places"],"links":["xuanyu"]},
	"black":{"name":"黑天寺","fact":"悲风山脉处在其势力边缘。肠廊也有该派活动的记载。","sources":["sects","ridge","pass"],"links":["beifeng","changlang"]},
	"wind":{"name":"风云府","fact":"后文记载风云府掌管罐河，举办罐河祭典。该派还有修士在悲风山脉潜修。","sources":["sects","river","ridge"],"links":["guan","beifeng"]},
	"lotus":{"name":"天莲派","fact":"由元莲仙尊开创，揽雀阁为该派所有。行进中的楼阁不能确定山门方位。","sources":["sects","meeting"]},
	"butterfly":{"name":"灵蝶谷","fact":"古派之一，尤擅信道。书中提到沐凌澜出自此派。","sources":["sects","meeting"]},
	"battle":{"name":"战仙宗","fact":"该派的角连营曾出现在帝君城上空。这是仙蛊屋的活动记录。","sources":["sects","city"],"links":["dijun"]},
}

static func site_id(key:String) -> String:
	return str(SECTS[key].get("site","")) if SECTS.has(key) else key

static func home_name(id:String) -> String:
	for row in SECTS.values():
		if row.get("site","")==id: return row.name
	return ""

static func source_url(id:String) -> String:
	var page:String=SOURCES[id][1]
	return SOURCE_ROOT+page+".html"

static func matches(key:String,query:String) -> bool:
	if query.strip_edges().is_empty(): return true
	var row:Dictionary=SECTS[key] if SECTS.has(key) else SITES[key]
	var site:=site_id(key)
	var text:String=row.name+" "+row.fact
	if SITES.has(site): text+=" "+SITES[site].name+" "+home_name(site)
	var value:=query.strip_edges().replace("中州","中洲")
	return value=="中洲" or text.contains(value.trim_prefix("中洲"))
