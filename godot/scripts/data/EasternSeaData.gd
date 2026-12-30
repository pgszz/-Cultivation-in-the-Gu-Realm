class_name EasternSeaData
extends RefCounted

## 海图按比例投影到东海地表。只在同组内比较有据的方位，码头、岸礁与航线均为游戏安排。
const SOURCES := {
	"east":"第六卷 · 你真是好样的",
	"xia":"第六卷 · 夏家厄难",
	"qi":"第五卷 · 开端布阵",
	"wall":"第五卷 · 隔空交锋",
	"poem":"第四卷 · 故意被发现",
	"strait":"第四卷 · 双极海峡宋甲丹",
	"yellow":"第四卷 · 黄泉海域不死国",
	"field":"第四卷 · 方源一探登天野",
	"clans":"第六卷 · 群仙束手",
}
const RELATIVE := "方位有据"
const SKETCH := "位置示意"
const INDEX := "位置待考"
# 线段只表示方位或相邻，各组之间没有测得的距离或航线。
const RELATIONS := [
	["wall","current"],["bumpy","qi"],["qi","grill"],
	["shen","merfolk"],["merfolk","xia"],["xia","xie"],["xia","tang"],
]
const ENTRIES := {
	"xia":{"name":"东海夏家","type":"势力","pos":Vector2(0.81,0.42),"sources":["east","xia"],
		"fact":"夏家地处东海极东。西邻鲛人王庭，东北接谢家，东南接汤家。三家都与夏家接壤。",
		"note":"标记表示势力方向。温泉福地与三处资源地另见索引。","links":["merfolk","xie","tang","spring","mirror","light","fish"]},
	"merfolk":{"name":"鲛人王庭","type":"势力","pos":Vector2(0.60,0.42),"sources":["east"],
		"fact":"鲛人王庭与东海夏家接壤。从夏家向西看，近邻便是鲛人王庭。",
		"note":"王庭以西还有沈家。海底城址与疆界未定。","links":["xia","shen"]},
	"shen":{"name":"沈家","type":"势力","pos":Vector2(0.415,0.42),"sources":["east"],
		"fact":"沈家在鲛人王庭西面。由西向东，依次为沈家、鲛人王庭与夏家。",
		"note":"仅标相对方向，未推定三方间距或沈家大本营。","links":["merfolk","xia"]},
	"xie":{"name":"谢家","type":"势力","pos":Vector2(0.93,0.16),"sources":["east"],
		"fact":"东海谢家与夏家接壤，位于夏家的东北方向。",
		"note":"以夏家为参照，未推定谢家大本营。","links":["xia","tang"]},
	"tang":{"name":"汤家","type":"势力","pos":Vector2(0.93,0.68),"sources":["east"],
		"fact":"东海汤家在夏家东南，与夏家接壤。循图向西北看可见夏家。",
		"note":"图中只标邻接关系，未划定海上疆界。","links":["xia","xie"]},
	"qi":{"name":"气海","type":"海域","pos":Vector2(0.36,0.76),"sources":["qi"],
		"fact":"气海西面是颠簸海域，东面是烧烤群岛。淡蓝的气浪远看像海水，近处却尽是气流交织的漩涡。",
		"note":"这组三地的东西次序有据，整组在图中的南北位置为示意。","links":["bumpy","grill"]},
	"bumpy":{"name":"颠簸海域","type":"海域","pos":Vector2(0.15,0.76),"sources":["qi"],
		"fact":"颠簸海域在气海以西。往东依次是气海和烧烤群岛。",
		"note":"三地间的距离、海域大小均未定。","links":["qi","grill"]},
	"grill":{"name":"烧烤群岛","type":"岛屿","pos":Vector2(0.57,0.76),"sources":["qi"],
		"fact":"烧烤群岛在气海以东。越过气海再向西是颠簸海域。",
		"note":"群岛轮廓和岛屿数量为示意。","links":["qi","bumpy"]},
	"wall":{"name":"苍水界壁","type":"界壁","pos":Vector2(0.063,0.43),"sources":["wall"],
		"fact":"深蓝的苍水界壁护卫东海。乱流海域离这道界壁较近。",
		"note":"图中只截取界壁一段。青茅山前期仍保留五域界壁。","links":["current"]},
	"current":{"name":"乱流海域","type":"海域","pos":Vector2(0.225,0.43),"sources":["wall"],
		"fact":"乱流海域靠近苍水界壁。从南疆赶往北原的途中，方源曾经过它附近。",
		"note":"可确认临近界壁，具体靠近哪一段及距离待考。","links":["wall"]},
	"strait":{"name":"双极海峡","type":"海峡","pos":Vector2(0.24,0.145),"sources":["strait"],
		"fact":"浓雾常年笼罩双极海峡，宋甲丹居于峡中悬崖。宋亦诗曾持宋启元的手令前往。",
		"note":"雾中两崖为地貌示意，海峡与宋家其他地点的方位未定。","links":["song","poem"]},
	"field":{"name":"登天野","type":"地标","pos":Vector2(0.445,0.255),"sources":["field","clans"],
		"fact":"宋家、蔡家、若来家都靠近登天野。三家角逐此地，天难老怪的传承也在这里。",
		"note":"只记录三家与登天野的关系，不据此排定三家方向。","links":["song","cai","ruolai"]},
	"yellow":{"name":"黄泉海域","type":"海域","pos":Vector2(0.66,0.13),"sources":["yellow"],
		"fact":"海水本就泛着淡黄，越靠近中央越少有活物。海域中心坐落着东海僵盟的公共福地不死国。",
		"note":"图中以淡黄水纹辨识，位置与范围为示意。","links":["undying","alliance","shark"]},
	"poem":{"name":"诗情海","type":"海域","pos":Vector2(0.69,0.60),"sources":["poem"],
		"fact":"宋亦诗的私人海域，盛产诗情蛊。海底有火山，行宫建在火山顶上。",
		"note":"也称诗情海域。海图中虚线只示潜流联系，走向和长度未定。","links":["village","volcano","song","strait"]},
	"village":{"name":"渔村小岛","type":"岛屿","pos":Vector2(0.79,0.84),"sources":["poem"],
		"fact":"岛上有三处渔村。沿海崖洞窟深入，可借海底潜流抵达诗情海一带。",
		"note":"小岛用描述名。李家村是方源前世记忆中的后称，未作开局村名。","links":["poem","volcano"]},
	"mirror":{"name":"照影海域","type":"海域","sources":["xia"],
		"fact":"风起时海面仍如镜子般平静。东海夏家在这里经营暗道和律道资源。","links":["xia","light","fish"]},
	"light":{"name":"光波海","type":"海域","sources":["xia"],
		"fact":"夏家镇守的资源地之一，与射鱼海在同一段记载中出现。","links":["xia","mirror","fish"]},
	"fish":{"name":"射鱼海","type":"海域","sources":["xia"],
		"fact":"东海夏家的资源地。与光波海同属夏家，彼此的方向和距离尚未核实。","links":["xia","mirror","light"]},
	"song":{"name":"宋家","type":"势力","sources":["clans","strait","poem"],
		"fact":"东海宋家靠近登天野。宋甲丹与双极海峡、宋亦诗与诗情海各有联系。","links":["field","heavy","strait","poem"]},
	"cai":{"name":"蔡家","type":"势力","sources":["field","clans"],
		"fact":"东海蔡家靠近登天野。蔡雄曾代表蔡家，与宋家、若来家的代表一同出面。","links":["field","song","ruolai"]},
	"ruolai":{"name":"若来家","type":"势力","sources":["field","clans"],
		"fact":"若来家是登天野附近的三家势力之一，若来归一曾在此代表家族出面。","links":["field","song","cai"]},
	"alliance":{"name":"东海僵盟","type":"势力","sources":["yellow"],
		"fact":"黄泉海域是东海僵盟总部所在。第四卷记载了它与其余四域分部的关系。","links":["yellow","undying"]},
	"undying":{"name":"不死国","type":"地标","sources":["yellow"],
		"fact":"东海僵盟的公共福地，坐落在黄泉海域中央。福地内部生机盎然，与外面的海水形成反差。",
		"note":"随黄泉海域标示，未设独立的海面坐标。","links":["yellow","alliance"]},
	"shark":{"name":"鲨海","type":"海域","sources":["yellow"],
		"fact":"鲨魔与苏白曼在此设宴。由此到黄泉海域的行程曾借助四道海底潜流，途中经过十多片海域。",
		"note":"无法据此确定航向与潜流轨迹。","links":["yellow"]},
	"spring":{"name":"温泉福地","type":"地标","sources":["xia"],
		"fact":"东海夏家的大本营。书中将它与夏家镇守的三处海上资源地分开记述。","links":["xia","mirror","light","fish"]},
	"heavy":{"name":"重水福地","type":"地标","sources":["strait"],
		"fact":"宋家大本营。宋亦诗从这里领了手令，前往双极海峡。","links":["song","strait"]},
	"volcano":{"name":"海底火山行宫","type":"地标","sources":["poem"],
		"fact":"位于诗情海内部的海底火山顶端。行宫临温泉，属宋亦诗。","links":["poem","village"]},
}

static func placement(id:String) -> String:
	if not ENTRIES[id].has("pos"): return INDEX
	for pair in RELATIONS:
		if id in pair: return RELATIVE
	return SKETCH

static func matches(id:String,query:String,category:String) -> bool:
	var entry:Dictionary=ENTRIES[id]
	if category!="全部" and category!=placement(id) and category!=entry.type: return false
	if query.is_empty(): return true
	var terms:String=entry.name+entry.type+entry.fact+entry.get("note","")
	for key in entry.sources: terms+=SOURCES[key]
	return terms.contains(query)
