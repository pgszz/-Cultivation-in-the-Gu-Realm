class_name WesternDesertData
extends RefCounted

## 专题图和西漠腹地共享沙区与商路。书中相对关系见 fact，落点取舍见 layout。
const SIZE := Vector2i(640,320)
const SOURCES := {
	"sandwell":["第四卷《磐石气运》","https://www.95kxs.net/reader/41/41972/17789956.html"],
	"ghost":["第五卷《路遇贵人》","https://www.95kxs.net/reader/41/41972/23247045.html"],
	"dew":["第五卷《方房互算》","https://www.95kxs.net/reader/41/41972/24952303.html"],
	"pine":["第六卷《弯光台》","https://www.95kxs.net/reader/41/41972/27280008.html"],
	"moon":["第五卷《杀招偷道》","https://www.95kxs.net/reader/41/41972/24952304.html"],
	"silence":["第五卷《影宗群仙战九歌》","https://www.95kxs.net/reader/41/41972/22159809.html"],
	"ridge":["第四卷《生意做到西漠去》","https://www.95kxs.net/reader/41/41972/18571397.html"],
	"statues":["第五卷《千变老祖》","https://www.95kxs.net/reader/41/41972/22055899.html"],
	"tremor":["第五卷《阵道仙蛊和真传》","https://www.95kxs.net/reader/41/41972/22102898.html"],
	"wolf":["第六卷《通缉方源》","https://www.95kxs.net/reader/41/41972/26391983.html"],
	"shift":["第五卷《收取西漠僵盟遗藏》","https://www.95kxs.net/reader/41/41972/22039259.html"],
}
const SITES := {
	"shajing":{"relative":true,"name":"沙井绿洲","pos":Vector2i(278,137),"kind":"绿洲","source":"sandwell",
		"fact":"黄家占据沙井绿洲中心，外围分布附庸势力，韩家村在绿洲边缘。","layout":"以黄家所在的中心标示绿洲，韩家村画在东南缘。东南方位是推演。"},
	"han":{"relative":true,"name":"韩家村","pos":Vector2i(314,149),"kind":"城村","source":"sandwell",
		"fact":"韩家村地处沙井绿洲边缘。村边有一片红色匕首草，村西头有种钢丝棉花的农田。","layout":"村西画出条状棉田，东边的红草标出绿洲边缘。草场朝向为推演。"},
	"qinggui":{"name":"青鬼沙漠","pos":Vector2i(72,58),"kind":"沙漠","source":"ghost",
		"fact":"西漠超级家族中，房家离青鬼沙漠最近。这片沙漠中常有魂兽出没。","layout":"与房家资源地天露绿洲放在同一侧。两地相邻是推演，房家大本营未定位。"},
	"tianlu":{"name":"天露绿洲","pos":Vector2i(139,125),"kind":"绿洲","source":"dew",
		"fact":"房家的资源地。天露绿洲是西漠的大绿洲之一，针灸树林环绕着湖泊。","layout":"标在湖岸，商路绕开水面。后文中的战事不在开局发生。"},
	"fengsun":{"name":"风隼沙漠","pos":Vector2i(242,40),"kind":"沙漠","source":"pine",
		"fact":"风隼在这里栖息。高松绿洲遇袭时，万豪光要赶往风隼沙漠驰援万逍。","layout":"据驰援目的地推定绿洲在这片沙漠内，具体方位按图幅安排。"},
	"gaosong":{"name":"高松绿洲","pos":Vector2i(336,67),"kind":"绿洲","source":"pine",
		"fact":"万家的高松绿洲有大片林木，风隼在这一带栖息。","layout":"据万家驰援行程置于风隼沙漠内。深绿表示林地。"},
	"fantian":{"relative":true,"name":"翻天沙海","pos":Vector2i(488,49),"kind":"沙漠","source":"moon",
		"fact":"董家宝月绿洲周围是翻天沙海，沙浪如潮。","layout":"以浅色起伏沙带环绕宝月，图上取沙浪起伏的一瞬。"},
	"baoyue":{"relative":true,"name":"宝月绿洲","pos":Vector2i(554,95),"kind":"绿洲","source":"moon",
		"fact":"这处董家资源地坐落在翻天沙海里。绿洲与周围的沙海相连。","layout":"白沙环着绿洲。与风隼沙漠的东西次序和路程是缩尺安排。"},
	"jueyin":{"name":"绝音戈壁","pos":Vector2i(444,139),"kind":"戈壁","source":"silence",
		"fact":"西漠的绝音戈壁与南疆寂静岭齐名，两地都能压制音道。","layout":"褐色岩脊和浅色谷道相间。通往宝月的砾石道是推演。"},
	"zendu":{"name":"怎渡丘","pos":Vector2i(288,188),"kind":"沙丘","source":"ridge",
		"fact":"巨大的沙丘群沿固定曲线迁徙，扫过大半个西漠。沿途只有黄沙，没有绿洲和山石。","layout":"金色弧带示意迁徙范围。朝向和越丘点为推演，商路只表示路线。"},
	"wanxiang":{"name":"万像沙漠","pos":Vector2i(96,255),"kind":"沙漠","source":"statues",
		"fact":"沙粒自行凝结，渐渐长成人与兽的巨像，密集如林。凡人蛊师难以深入。","layout":"以密集尖峰示意沙雕林。商路仅作地理推演，不代表能安全通过。"},
	"zhendang":{"name":"震荡沙漠","pos":Vector2i(249,261),"kind":"沙漠","source":"tremor",
		"fact":"这片沙海每隔一段时间就会剧烈震荡。","layout":"弧形沙纹示意震荡。地底的后期事件不在图上设点。"},
	"langmo":{"name":"狼漠","pos":Vector2i(477,282),"kind":"沙漠","source":"wolf",
		"fact":"狼漠是莫家领地。肥娘子在这里察觉荒植失窃，再度启程后看见沙狼城所在的绿洲。","layout":"把狼漠与沙狼城放在同一片沙区，城与沙漠边界的关系有待考证。"},
	"shalang":{"relative":true,"name":"沙狼城","pos":Vector2i(394,249),"kind":"城村","source":"wolf",
		"fact":"莫家的沙狼城位于广阔绿洲中央。城池以石头建造，城墙低矮。","layout":"从狼漠飞往城池的行程提示两者相近。城在绿洲中心，后来的灾变未发生。"},
	"yiwei":{"name":"易位沙漠","pos":Vector2i(556,261),"kind":"沙漠","source":"shift",
		"fact":"沙漠下方分布着大量移动的洞穴，后文提到的尸地城曾藏在其中。","layout":"错开的沙纹只示意地下变化。开局不标出后期才迁入的尸地城。"},
}

# 各边仅为游戏推演。端点按地理志索引，生成时结合地势寻路。
const LINKS := [
	["qinggui","fengsun"],["fengsun","gaosong"],["gaosong","fantian"],["fantian","baoyue"],
	["qinggui","tianlu"],["tianlu","shajing"],["shajing","gaosong"],["shajing","han"],
	["han","jueyin"],["jueyin","baoyue"],["han","zendu"],["tianlu","wanxiang"],
	["wanxiang","zhendang"],["zhendang","zendu"],["zhendang","shalang"],["zendu","shalang"],
	["shalang","langmo"],["langmo","yiwei"],["jueyin","yiwei"],
]
