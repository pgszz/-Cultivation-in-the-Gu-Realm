class_name RegionArt
extends RefCounted

## 原始图集保持透明。相邻格的屋檐和地基各有边界，不在运行时处理底色。
const WAYSIDE := preload("res://assets/regions/wayside.png")
const LANDMARKS := preload("res://assets/regions/landmarks.png")
const SCENERY := preload("res://assets/regions/scenery.png")
const INTERIORS := preload("res://assets/regions/interiors.png")
const RUGS := {"north":27,"west":28,"east":29,"central":30,"south":31}
const FURNITURE := {"clinic":32,"shop":33,"inn":34}
const STREET := preload("res://assets/regions/street.png")
const WONDERS := preload("res://assets/regions/wonders.png")
const PROVINCE := preload("res://assets/regions/province.png")
const FIELD := preload("res://assets/regions/field.png")
const TRAIL := preload("res://assets/regions/trail.png")
const SUMMITS := preload("res://assets/regions/summits.png")
const TIDES := preload("res://assets/regions/tides.png")
const EXPANSE := preload("res://assets/regions/expanse.png")
const OUTPOSTS := preload("res://assets/regions/outposts.png")
const COUNTERS := preload("res://assets/regions/counters.png")
const PRAIRIE := preload("res://assets/regions/prairie.png")
const PRAIRIE_START := 188
const CENTRAL_HOUSES := preload("res://assets/regions/central_houses.png")
const WEST_HOUSES := preload("res://assets/regions/west_houses.png")
const EAST_HOUSES := preload("res://assets/regions/east_houses.png")
const NORTH_HOUSES := preload("res://assets/regions/north_houses.png")
const BAI_HOUSES := preload("res://assets/regions/bai_houses.png")
const XIONG_HOUSES := preload("res://assets/regions/xiong_houses.png")
const SHANG_HOUSES := preload("res://assets/regions/shang_houses.png")
const HORIZONS := preload("res://assets/regions/horizons.png")
const CURRENTS := preload("res://assets/regions/currents.png")
const RANGES := preload("res://assets/regions/ranges.png")
const FORESTS := preload("res://assets/regions/forests.png")
const QUARRIES := preload("res://assets/regions/quarries.png")
const SHELTERS := preload("res://assets/regions/shelters.png")
const LANDSCAPES := [HORIZONS,CURRENTS,RANGES,FORESTS,QUARRIES,SHELTERS]
const FIRST_LANDSCAPE := 267
const CLAN_FLAGS := {"bai":361,"xiong":362}
const FLAG_OFFSETS := [Vector2(-160,160),Vector2(160,480)]
const TETHER := 237
const FISH_RACK := 238
const SLED := 239
# 同一行依次为茶桌、货柜、药柜。三寨沿用 interiors 图集中的柜台。
const COUNTER_ROWS := {"south":173,"north":176,"central":179,"west":182,"east":185}
const SANDSTONE:=84
const SALT:=85
const GOBI:=86
const HORNS:=87
const POPLAR:=88
const DATE_PALM:=89
const FIR:=90
const SNOW_PINE:=91
const ICE:=92
const SLATE:=93
const PINE:=94
const BLOSSOM:=95
const THORN:=96
const DAGGER:=97
const COTTON:=98
const CONCH:=99
const LOGS:=100
const BAMBOO:=101
const QUARRY:=102
const OCHRE:=103
const SHELTER:=104
const TENT:=105
const SHACK:=106
const AWNING:=107
const FERRY:=108
const STELE:=109
const SIGN:=110
const BANNER:=111
const CAIRN:=112
const CARAVAN:=113
const BEACON:=114
const BUOY:=115
const TOWN_VIEWS := {
	"ge_camp":267,"yueya":268,"tianchuan":269,"shangliang":270,
	"c_dijun":271,"c_yuanyang":272,"c_feishuang":273,"c_wude":274,
	"w_han":275,"w_shalang":276,"w_baoyue":277,"w_juling":278,
	"e_lantern":279,"e_xia":280,"e_sail":281,"e_village":282,
	"s_trade":21,
}
# 地面识别图与绘制宽度。街市只在行图和问路面板画远景，实地保留独立房屋。
const VIEWS := {
	"wanshe":[116,210],"dapeng":[117,216],"jiuyou":[118,212],"guishou":[119,193],
	"huangguo":[120,199],"wuyi":[121,210],"xuanming":[122,203],"guibei":[123,200],
	"renyan":[124,203],"dazhai":[125,211],"yanshou":[126,187],"shihuang":[127,174],
	"yitian":[128,208],"leici":[129,198],"huangjin":[130,222],"wancheng":[131,221],
	"e_bumpy":[132,165],"e_current":[133,185],"e_strait":[134,206],"e_field":[135,177],
	"e_yellow":[136,170],"e_poem":[137,172],"e_mirror":[138,170],"e_light":[139,154],
	"e_fish":[140,137],"e_shark":[141,165],"e_rose":[142,184],"c_beifeng":[143,211],
	"c_changlang":[144,202],"c_guan":[145,183],"c_zhenyang":[146,212],"c_maojiao":[147,193],
	"w_shajing":[148,187],"w_fengsun":[149,176],"w_gaosong":[150,195],"w_fantian":[151,203],
	"w_zendu":[152,184],"w_zhendang":[153,168],"w_langmo":[154,190],"w_yiwei":[155,197],
	"w_firefly":[156,179],"nuanzhao":[157,171],"hongyan":[158,198],"dufu":[159,186],
	"stone_forest":[160,183],"cong_valley":[161,196],"longxiang":[162,162],"taiqiu":[163,178],
	"feihou":[164,177],"mubei":[165,195],"lengzhan":[166,196],"feilai":[167,201],
	"mengqiu":[168,164],"yutian":[169,176],"caofu":[170,158],"w_drum":[171,178],
	"w_moon":[172,184],"s_ziyou":[68,228],"s_blood":[69,226],"s_shadow":[70,222],
	"n_yin":[71,247],"c_moon":[72,177],"c_gate":[73,225],"c_trench":[74,203],
	"e_qi":[75,216],"w_mine":[76,189],"w_red":[77,170],"w_glimmer":[78,211],
	"e_rainbow":[79,217],"e_forest":[80,227],"e_honey":[81,166],"e_brocade":[82,210],
	"e_flower":[83,179],"c_diyuan":[52,234],"c_xuanyu":[54,216],"c_linghu":[55,158],
	"n_light":[57,221],"icefield":[58,236],"royal_plain":[59,149],"w_tianlu":[60,201],
	"w_wanxiang":[61,218],"w_qinggui":[62,208],"w_jueyin":[63,213],"e_merfolk":[64,166],
	"e_horn":[65,177],"e_xie":[66,184],"e_grill":[67,199],"w_bell":[41,142],
	"e_drift":[45,142],"s_brick":[51,137],"s_wolf":[16,159],"c_luotian":[18,228],
	"c_tianti":[19,208],"c_longhu":[20,222],"s_trade":[21,302],"n_bone":[22,223],
	"e_coral":[24,172],"c_feihe":[26,217],
	# currents
	"red_blue":[283,159],"blue_river":[284,160],"red_yellow":[285,159],"red_river":[286,160],
	"c_outlet":[287,165],"e_tang":[288,157],"e_wall":[289,177],"s_bride":[290,165],
	"cedar_pool":[291,117],"east_cold_spring":[292,126],"moon_shadow_marsh":[293,125],"south_islet":[294,121],
	"upper_ford":[295,122],"cloud_bridge":[296,138],"white_stream":[297,132],"long_bridge":[298,129],
	# ranges
	"c_wugong":[299,188],"c_shangui":[300,203],"w_evil":[301,159],"s_void":[302,178],
	"w_glass":[303,172],"w_dawn":[304,144],"s_tear":[305,170],"snow":[306,157],
	"cloud_pass":[307,155],"eagle_pass":[308,158],"stone_saddle":[309,146],"central_south_camp":[310,136],
	"southland_overlook":[311,137],"southern_border_camp":[312,147],"north_mist_camp":[313,132],"far_east_camp":[314,134],
	# forests
	"south_bamboo":[315,95],"south_grove":[316,132],"lowland_bamboo":[317,132],"north_bamboo_gate":[318,118],
	"far_south_bamboo":[319,118],"far_pine":[320,123],"cloud_outside_pines":[321,141],"southland_drift":[322,124],
	"southland_willow":[323,131],"southland_fir":[324,132],"willow":[325,138],"w_oak":[326,133],
	"c_wood":[327,151],"southland_isle":[328,120],"south_watch":[329,112],"southwest_old_post":[330,104],
	# quarries
	"south_pass":[331,93],"south_stone":[332,103],"gravel_valley":[333,110],"east_scree":[334,110],
	"southland_shoal":[335,105],"southland_scree":[336,128],"southland_talus":[337,125],"west_broken_cliff":[338,118],
	"red_earth_foothill":[339,112],"southeast_broken_stage":[340,110],"southland_gate":[341,140],"southern_stone_gate":[342,142],
	"southeast_sky_gate":[343,153],"c_bell":[344,166],"s_woods":[345,166],"w_fan":[346,168],
	# shelters
	"far_camp":[347,135],"switchback_camp":[348,139],"cedar_station":[349,144],"reed_camp":[350,136],
	"southland_ferry":[351,140],"southland_ledge":[352,139],"southland_hollow":[353,139],"foothill_camp":[354,143],
	"n_wind":[355,149],"c_reed":[356,146],"w_salt":[357,144],"s_tide":[358,157],
	"c_anchor":[359,158],"e_shen":[360,164],
}
const FRAMES := [
	Rect2(11,19,395,385),Rect2(446,38,358,365),Rect2(858,15,376,389),
	Rect2(14,420,394,390),Rect2(442,424,373,385),Rect2(836,427,412,381),
	Rect2(12,831,393,395),Rect2(423,827,401,399),Rect2(855,839,371,389),
	Rect2(41,0,369,379),Rect2(431,66,395,312),Rect2(848,77,383,295),
	Rect2(4,398,426,411),Rect2(433,398,395,409),Rect2(830,406,422,393),
	Rect2(41,821,351,411),Rect2(394,829,432,396),Rect2(831,823,416,361),
	Rect2(25,3,371,405),Rect2(438,0,376,415),Rect2(831,9,422,401),
	Rect2(0,416,415,415),Rect2(417,432,417,380),Rect2(837,416,417,411),
	Rect2(0,835,413,419),Rect2(418,837,409,414),Rect2(835,832,419,422),
	Rect2(36,25,377,379),Rect2(485,4,282,406),Rect2(883,16,300,386),
	Rect2(63,413,318,416),Rect2(485,415,284,413),Rect2(844,428,376,393),
	Rect2(9,878,402,335),Rect2(416,906,422,303),Rect2(846,839,389,392),
	Rect2(28,0,257,313),Rect2(311,16,311,296),Rect2(624,0,331,309),Rect2(978,4,256,306),
	Rect2(0,322,308,298),Rect2(314,316,309,303),Rect2(627,339,321,274),Rect2(974,313,280,309),
	Rect2(2,627,307,296),Rect2(313,672,310,243),Rect2(632,632,312,271),Rect2(946,633,308,287),
	Rect2(0,936,312,318),Rect2(315,936,305,318),Rect2(623,935,319,319),Rect2(949,934,305,320),
	Rect2(3,5,307,300),Rect2(316,0,303,313),Rect2(627,4,311,300),Rect2(944,5,310,300),
	Rect2(1,317,315,292),Rect2(319,351,307,239),Rect2(631,318,303,304),Rect2(941,325,313,283),
	Rect2(4,632,304,298),Rect2(315,632,308,298),Rect2(626,636,309,294),Rect2(940,632,314,297),
	Rect2(0,941,311,310),Rect2(314,935,300,319),Rect2(617,940,323,314),Rect2(942,940,312,314),
	Rect2(0,0,312,313),Rect2(314,10,312,303),Rect2(629,0,309,313),Rect2(942,2,312,313),
	Rect2(1,333,311,292),Rect2(315,317,310,306),Rect2(630,317,310,307),Rect2(944,325,310,301),
	Rect2(0,629,312,307),Rect2(314,637,312,300),Rect2(630,653,307,272),Rect2(942,638,312,293),
	Rect2(0,940,313,314),Rect2(315,940,311,314),Rect2(627,945,312,305),Rect2(944,942,310,312),
	Rect2(20,42,282,239),Rect2(326,52,289,229),Rect2(638,39,287,244),Rect2(963,55,270,223),
	Rect2(22,327,289,291),Rect2(327,319,285,301),Rect2(685,319,194,298),Rect2(991,314,236,303),
	Rect2(8,650,301,273),Rect2(311,668,307,245),Rect2(634,641,302,286),Rect2(942,639,308,287),
	Rect2(22,989,269,216),Rect2(318,975,298,233),Rect2(650,974,262,235),Rect2(959,974,272,238),
	Rect2(5,19,306,286),Rect2(321,24,304,275),Rect2(630,27,307,272),Rect2(943,25,301,267),
	Rect2(2,317,311,296),Rect2(315,317,311,295),Rect2(627,322,305,285),Rect2(941,317,309,292),
	Rect2(17,623,296,309),Rect2(329,623,272,303),Rect2(630,621,304,304),Rect2(946,611,296,320),
	Rect2(8,943,305,293),Rect2(320,942,297,298),Rect2(628,936,305,306),Rect2(966,941,279,293),
	Rect2(0,0,310,312),Rect2(314,0,307,313),Rect2(622,0,317,310),Rect2(944,0,310,314),
	Rect2(0,313,311,309),Rect2(313,314,309,313),Rect2(622,315,317,305),Rect2(939,317,315,305),
	Rect2(0,624,312,314),Rect2(313,627,312,305),Rect2(625,621,315,317),Rect2(941,624,313,314),
	Rect2(0,941,310,313),Rect2(311,937,314,317),Rect2(625,939,317,315),Rect2(942,940,312,314),
	Rect2(0,0,312,314),Rect2(315,0,314,313),Rect2(630,0,309,312),Rect2(941,0,313,314),
	Rect2(0,314,313,312),Rect2(313,314,315,312),Rect2(628,315,312,311),Rect2(941,314,313,312),
	Rect2(0,627,311,303),Rect2(312,627,314,301),Rect2(627,627,314,303),Rect2(941,627,313,303),
	Rect2(0,931,312,323),Rect2(313,931,315,323),Rect2(628,931,309,323),Rect2(938,931,316,323),
	Rect2(0,0,313,310),Rect2(314,0,314,310),Rect2(629,0,309,310),Rect2(941,0,313,310),
	Rect2(0,313,309,304),Rect2(311,313,316,304),Rect2(627,313,313,304),Rect2(941,313,313,304),
	Rect2(0,618,311,315),Rect2(314,619,312,315),Rect2(627,619,313,315),Rect2(942,619,312,315),
	Rect2(0,935,311,319),Rect2(314,935,314,319),Rect2(628,935,312,319),Rect2(941,935,313,319),
	Rect2(0,0,424,409),Rect2(426,0,417,413),Rect2(844,0,434,420),
	Rect2(0,410,415,401),Rect2(415,415,428,385),Rect2(843,429,435,372),
	Rect2(0,812,421,418),Rect2(421,814,420,416),Rect2(841,814,437,416),
	Rect2(15,13,373,241),Rect2(432,20,382,232),Rect2(850,8,389,243),
	Rect2(23,264,356,233),Rect2(414,281,409,214),Rect2(849,269,391,225),
	Rect2(17,512,368,235),Rect2(420,519,398,227),Rect2(846,517,393,231),
	Rect2(44,761,314,238),Rect2(415,762,397,234),Rect2(847,769,387,223),
	Rect2(8,1029,381,209),Rect2(417,1029,398,208),Rect2(847,1015,394,219),
	Rect2(56,67,229,204),Rect2(351,60,221,210),Rect2(653,75,263,196),Rect2(1004,40,169,231),
	Rect2(61,359,234,217),Rect2(345,365,233,211),Rect2(643,388,274,188),Rect2(1008,358,184,218),
	Rect2(39,670,256,213),Rect2(341,671,244,213),Rect2(642,693,281,191),Rect2(994,655,181,229),
	Rect2(25,977,284,229),Rect2(336,961,260,246),Rect2(617,999,318,207),Rect2(985,945,224,262),
	Rect2(18,13,400,389),Rect2(437,47,380,350),Rect2(840,25,401,374),
	Rect2(25,415,395,398),Rect2(436,451,379,362),Rect2(854,438,386,370),
	Rect2(21,835,398,394),Rect2(435,862,383,362),Rect2(834,862,402,359),
	Rect2(31,36,369,336),Rect2(448,41,362,332),Rect2(854,42,360,331),
	Rect2(23,418,388,388),Rect2(442,457,369,344),Rect2(844,441,382,362),
	Rect2(24,867,387,338),Rect2(432,868,387,338),Rect2(836,857,398,354),
	Rect2(5,9,400,391),Rect2(425,66,393,333),Rect2(843,54,394,344),
	Rect2(5,419,418,390),Rect2(433,435,392,376),Rect2(841,439,413,370),
	Rect2(3,849,413,372),Rect2(423,849,399,370),Rect2(841,840,401,386),
	Rect2(39,24,348,352),Rect2(438,25,378,348),Rect2(859,25,367,350),
	Rect2(28,440,369,358),Rect2(445,440,372,351),Rect2(853,440,380,358),
	Rect2(26,856,356,364),Rect2(430,900,384,303),Rect2(845,871,380,331),
	Rect2(44,36,387,346),Rect2(449,60,357,315),Rect2(845,70,365,303),
	Rect2(62,430,342,366),Rect2(436,440,382,349),Rect2(830,466,390,318),
	Rect2(56,835,364,361),Rect2(436,859,382,327),Rect2(831,836,389,350),
	Rect2(11,7,422,383),Rect2(441,60,377,332),Rect2(831,64,415,328),
	Rect2(26,434,385,365),Rect2(415,429,421,364),Rect2(836,481,405,308),
	Rect2(8,849,412,373),Rect2(420,840,420,354),Rect2(840,852,404,363),
	Rect2(31,41,362,353),Rect2(421,23,415,374),Rect2(848,8,404,385),
	Rect2(29,429,362,394),Rect2(405,503,443,270),Rect2(848,427,400,372),
	Rect2(35,881,362,324),Rect2(449,877,356,310),Rect2(914,851,267,357),
	# horizons · 267–282
	Rect2(9,55,292,224),Rect2(327,53,288,218),Rect2(638,24,287,253),Rect2(951,12,294,279),
	Rect2(4,338,306,263),Rect2(318,343,301,255),Rect2(632,319,301,278),Rect2(943,325,308,277),
	Rect2(5,634,303,277),Rect2(318,639,301,276),Rect2(632,647,301,266),Rect2(943,637,302,273),
	Rect2(1,945,306,291),Rect2(317,959,304,280),Rect2(633,960,306,273),Rect2(948,957,297,275),
	# currents · 283–298
	Rect2(7,12,297,287),Rect2(318,23,302,275),Rect2(634,29,300,268),Rect2(948,13,300,285),
	Rect2(7,327,300,283),Rect2(314,327,309,282),Rect2(629,352,310,256),Rect2(944,329,307,286),
	Rect2(5,637,306,292),Rect2(319,638,304,285),Rect2(631,635,307,286),Rect2(943,642,306,279),
	Rect2(4,962,308,275),Rect2(315,960,307,281),Rect2(633,959,303,275),Rect2(942,965,309,277),
	# ranges · 299–314
	Rect2(5,34,296,260),Rect2(323,31,294,262),Rect2(636,34,294,263),Rect2(950,31,293,263),
	Rect2(6,335,295,266),Rect2(319,337,295,266),Rect2(631,333,303,267),Rect2(950,340,294,263),
	Rect2(9,652,293,264),Rect2(321,646,297,268),Rect2(630,651,308,263),Rect2(949,644,297,270),
	Rect2(5,969,299,261),Rect2(315,962,300,265),Rect2(633,963,300,267),Rect2(949,952,295,279),
	# forests · 315–330
	Rect2(18,20,272,276),Rect2(326,18,282,276),Rect2(637,13,292,282),Rect2(951,30,291,265),
	Rect2(9,325,288,285),Rect2(322,326,291,283),Rect2(637,329,286,278),Rect2(960,336,279,271),
	Rect2(11,633,289,292),Rect2(325,627,291,293),Rect2(634,634,298,283),Rect2(948,637,296,281),
	Rect2(9,946,292,288),Rect2(326,966,290,265),Rect2(637,945,292,291),Rect2(949,963,293,271),
	# quarries · 331–346
	Rect2(11,31,293,260),Rect2(322,21,295,275),Rect2(640,73,286,211),Rect2(948,41,300,242),
	Rect2(12,348,294,253),Rect2(318,333,299,276),Rect2(633,335,301,269),Rect2(951,324,296,285),
	Rect2(7,650,300,260),Rect2(316,664,304,236),Rect2(636,638,297,277),Rect2(945,649,303,259),
	Rect2(8,940,298,293),Rect2(314,960,312,260),Rect2(629,946,310,280),Rect2(940,959,311,271),
	# shelters · 347–362
	Rect2(12,11,298,288),Rect2(323,23,289,275),Rect2(636,9,293,288),Rect2(951,37,290,245),
	Rect2(12,333,295,267),Rect2(322,322,298,289),Rect2(633,343,300,261),Rect2(944,320,302,287),
	Rect2(3,637,305,279),Rect2(320,651,301,263),Rect2(632,657,301,256),Rect2(944,634,305,280),
	Rect2(12,970,297,270),Rect2(321,953,291,277),Rect2(713,944,137,294),Rect2(1019,947,155,293),
]
const PALM := 15
const STONE := 16
const SHIP := 17
const GATES := {"c_dijun":12,"c_yuanyang":12,"c_wude":13,"c_feishuang":13,"c_tianti":13,
	"c_feihe":13,"c_huxin":13,"c_longhu":13,"w_shalang":14,"w_juling":14,"shangliang":263}
static var _cache:Dictionary={}

static func counter(region:String,service:String) -> AtlasTexture:
	if StreetArt.WORK.has(service): return StreetArt.sprite(StreetArt.TABLES+StreetArt.REGION_ROW[region]*3+StreetArt.WORK[service])
	if COUNTER_ROWS.has(region):
		return sprite(COUNTER_ROWS[region]+TravelSettlements.ROLES.find(service))
	return sprite(FURNITURE[service])

static func sprite(index:int) -> AtlasTexture:
	if index>=StreetArt.BASE: return StreetArt.sprite(index)
	if not _cache.has(index):
		var tex:=AtlasTexture.new()
		if index>=FIRST_LANDSCAPE: tex.atlas=LANDSCAPES[(index-FIRST_LANDSCAPE)/16]
		elif index>=258: tex.atlas=SHANG_HOUSES
		elif index>=249: tex.atlas=XIONG_HOUSES
		elif index>=240: tex.atlas=BAI_HOUSES
		elif index>=231: tex.atlas=NORTH_HOUSES
		elif index>=222: tex.atlas=EAST_HOUSES
		elif index>=213: tex.atlas=WEST_HOUSES
		elif index>=204: tex.atlas=CENTRAL_HOUSES
		elif index>=PRAIRIE_START: tex.atlas=PRAIRIE
		elif index>=173: tex.atlas=COUNTERS
		elif index>=164: tex.atlas=OUTPOSTS
		elif index>=148: tex.atlas=EXPANSE
		elif index>=132: tex.atlas=TIDES
		elif index>=116: tex.atlas=SUMMITS
		elif index>=100: tex.atlas=TRAIL
		elif index>=84: tex.atlas=FIELD
		elif index>=68: tex.atlas=PROVINCE
		elif index>=52: tex.atlas=WONDERS
		elif index>=36: tex.atlas=STREET
		else: tex.atlas=[WAYSIDE,LANDMARKS,SCENERY,INTERIORS][index/9]
		tex.region=FRAMES[index]
		tex.filter_clip=true
		_cache[index]=tex
	return _cache[index]

static func ship(actor:Node2D,time:float,moving:bool,dir:float) -> void:
	var side:=-1.0 if cos(dir)<-0.05 else 1.0
	var step:=Vector2.from_angle(dir)
	actor.draw_set_transform(Vector2(0,7),0,Vector2(1.0,0.32))
	actor.draw_circle(Vector2.ZERO,48,Color("06283575"))
	for i in 3:
		var wave:=fposmod(time*(0.88 if moving else 0.3)+i*0.333,1.0)
		var wake:=-step*(wave*52 if moving else 0.0)
		actor.draw_arc(wake,43+wave*22,0,TAU,36,Color(0.82,1.0,0.99,(1.0-wave)*0.85),2.3,true)
	actor.draw_set_transform(Vector2(-side*17,8+sin(time*2.3)*1.3),sin(time*2.3)*0.018,Vector2(side,1))
	actor.draw_texture_rect(sprite(SHIP),Rect2(-52,-82,106,92),false)
	actor.draw_set_transform(Vector2.ZERO)

static func draw(w:Node2D,view:Rect2,t:float) -> void:
	var cell:=TerrainLayers.cell_at(view.position)-Vector2i(2,2)
	var area:=Rect2i(cell,Vector2i((view.size/32).ceil())+Vector2i(5,6)).intersection(GameData.MAP_RECT.grow(-1))
	_walls(w,area,t)
	if GameData.SOUTH_RECT.encloses(area) or GameData.NORTH_RECT.encloses(area): return
	var info:RegionalTerrain=w.regions
	var tiles:PackedByteArray=w.map
	for marker:Vector3i in w.details.animated:
		var x:=marker.x
		var y:=marker.y
		if not area.has_point(Vector2i(x,y)): continue
		var v:=marker.z
		var i:=GameData.surface_index(x,y)
		var p:=Vector2(x*32+16,y*32+16)
		var kind:=info.biome[i]
		if tiles[i]==GameData.T_GALE:
			if v%33==0: _eddy(w,p,t*1.35+v,34+v%59)
			if v%8==0:
				var offset:=Vector2(14*sin(t*1.4+v),8*cos(t*1.7+v))
				w.draw_arc(p+offset,19+v%23,t+v,t+v+1.45,16,Color("f3ffff9c"),1.7,true)
			continue
		if tiles[i]==GameData.T_WATER:
			if kind in [RegionalTerrain.FLOWERS,RegionalTerrain.HONEY,RegionalTerrain.BROCADE]:
				if v%15==0 and kind==RegionalTerrain.FLOWERS: _prop(w,83,p+Vector2(0,3*sin(t+v)),22+v%16)
				if v%8==0 and kind==RegionalTerrain.HONEY:
					w.draw_arc(p,7+v%12,t,t+PI*0.61,10,Color("ffd461ad"),1.6,true)
				if v%23==0 and kind==RegionalTerrain.BROCADE:
					for j in 3:
						var fish:=p+Vector2(sin(t+v)*14-j*7,j*6+sin(3*t+j)*1.5)
						w.draw_line(fish,fish+Vector2(6+sin(t),-3),Color("ffce91b7") if j%2 else Color("f08362c2"),2.6,true)
			if kind==RegionalTerrain.REEF and v%109==0 and x>790 and not _next_to_pier(w,i) and not info.buoys.get(Vector2i(x>>5,y>>5),[]).has(Vector2i(x,y)):
				_prop(w,47,p,36+v%35)
			if kind in [RegionalTerrain.SURF,RegionalTerrain.CLOUD] and v%83==0:
				_eddy(w,p,t+v,18+v%31)
			continue
		if w.road_tiles.has(i) or tiles[i] in [GameData.T_TREE,GameData.T_ROCK] or w.blocks.walk_height(Vector2i(x,y))>0: continue
		p+=Vector2(v%17-8,v%13-6)
		if kind in [RegionalTerrain.GLASS,RegionalTerrain.GLOW,RegionalTerrain.RED_BANK]:
			if kind==RegionalTerrain.RED_BANK and v%4==0:
				for j in 4: w.draw_line(p+Vector2(j*3,4),p+Vector2(j*4-4,-7-(j*v)%8),Color("b22c15b3"),1.5,true)
			elif v%6==0:
				var glint:=p+Vector2(sin(t*0.48+v)*3,sin(t*0.65+v)*6)
				var light:=Color("cdf4ed") if kind==RegionalTerrain.GLASS else Color("ffe177")
				w.draw_circle(glint,5.0,Color(light,0.15+0.08*sin(t*2+v)))
				w.draw_circle(glint,1.6,Color(light,0.7+0.25*sin(t*2+v)))
	if not area.intersects(GameData.EAST_RECT): return
	for cy in range(floori(area.position.y/32.0),ceili(area.end.y/32.0)):
		for cx in range(floori(area.position.x/32.0),ceili(area.end.x/32.0)):
			for q:Vector2i in info.buoys.get(Vector2i(cx,cy),[]):
				if not area.has_point(q): continue
				var p:=TerrainLayers.center(q)+Vector2(0,sin(t*2.4+q.x)*1.7)
				w.draw_arc(p,13,0,PI,12,Color("d4f4e4ae"),1.4,true)
				w.draw_texture_rect(sprite(BUOY),Rect2(p-Vector2(16,29),Vector2(32,34)),false)

static func draw_ground(w:Node2D,view:Rect2) -> void:
	var cell:=TerrainLayers.cell_at(view.position)-Vector2i(2,2)
	var area:=Rect2i(cell,Vector2i((view.size/32).ceil())+Vector2i(5,6)).intersection(GameData.MAP_RECT.grow(-1))
	if GameData.SOUTH_RECT.encloses(area) or GameData.NORTH_RECT.encloses(area): return
	var info:RegionalTerrain=w.regions
	var tiles:PackedByteArray=w.map
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			if not RegionalTerrain.covers(x,y): continue
			var i:=GameData.surface_index(x,y)
			var v:=posmod(x*3121 ^ y*2207 ^ x*y*13,1009)
			var p:=Vector2(x*32+16,y*32+16)
			var kind:=info.biome[i]
			if tiles[i] in [GameData.T_WATER,GameData.T_GALE] or kind in [RegionalTerrain.GLASS,RegionalTerrain.GLOW,RegionalTerrain.RED_BANK]: continue
			if w.road_tiles.has(i) or tiles[i] in [GameData.T_TREE,GameData.T_ROCK] or w.blocks.walk_height(Vector2i(x,y))>0: continue
			p+=Vector2(v%17-8,v%13-6)
			if kind<=WesternDesertTerrain.RIDGE or kind in [RegionalTerrain.SALT,RegionalTerrain.CLIFF]:
				if v%5==0:
					var span:=8+v%16
					for dy in range(0,12,4):
						var a:=p+Vector2(dy*0.4,dy-6)
						var ink:=Color("fff0bd73") if dy==0 else Color("73482636")
						w.draw_polyline(PackedVector2Array([a+Vector2(-span,1),a+Vector2(-6,-1),a+Vector2(7,-5),a+Vector2(span,-5)]),ink,1.3,true)
				elif v%167==0: _prop(w,HORNS,p,25+v%17)
				elif v%51==0: _prop(w,THORN,p,21+v%21)
				elif v%19==0: w.draw_circle(p,2,Color("f3d2a36e"))
			elif kind==WesternDesertTerrain.COTTON:
				_prop(w,COTTON,p+Vector2(v%9-4,8+v%6),19+v%13)
			elif kind==WesternDesertTerrain.GRASS:
				_prop(w,DAGGER,p+Vector2(v%9-4,7+v%6),17+v%17)
			elif kind==RegionalTerrain.BEACH:
				if v%29==0: _prop(w,CONCH if v%2 else 46,p,16+v%18)
				elif v%9==0:
					for j in 5: w.draw_circle(p+Vector2(j*2-3,(v*j)%9),0.6+j*0.24,Color("8d674e70"))
			elif v%13==0:
				var ink:=Color("efd89f") if v%2 else Color("d0d996")
				for j in 2+v%3:
					var foot:=p+Vector2(j*4,(j*v)%9-4)
					var tip:=foot+Vector2(j*2-3,-5-(j*v)%9)
					w.draw_line(foot,tip,Color("374e3a91"),1.4,true)
					if v%3!=1: w.draw_circle(tip,1.3,ink)

static func _next_to_pier(w:Node2D,index:int) -> bool:
	for delta:int in ShoreArt.OFFSETS:
		if w.road_tiles.has(index+delta): return true
	return false

static func _eddy(w:Node2D,p:Vector2,t:float,r:float) -> void:
	for i in 3:
		var points:=PackedVector2Array()
		for k in 16:
			var u:=float(k)/15
			points.append(p+Vector2.from_angle(t*0.55+TAU*i/3.0+3*u)*Vector2(1,0.68)*r*(0.18+u*0.82))
		w.draw_polyline(points,Color("0e537351"),4,true)
		w.draw_polyline(points,Color("dcfff5a8"),1.5,true)

static func _walls(w:Node2D,area:Rect2i,t:float) -> void:
	var border:=area.grow(2)
	var side:bool=border.position.x<=GameData.WEST_RECT.end.x and border.end.x>GameData.WEST_RECT.end.x or border.position.x<=GameData.EAST_RECT.position.x and border.end.x>GameData.EAST_RECT.position.x
	if not side and not (border.position.y<=NorthTerrain.PASS and border.end.y>NorthTerrain.PASS or border.position.y<=NorthTerrain.SOUTH and border.end.y>NorthTerrain.SOUTH): return
	for y in range(area.position.y,area.end.y):
		var middle:=absi(y-NorthTerrain.PASS)<=2 or absi(y-NorthTerrain.SOUTH)<=2
		if not side and not middle: continue
		for x in range(area.position.x,area.end.x):
			var vertical:=absi(x-GameData.WEST_RECT.end.x)<=2 or absi(x-GameData.EAST_RECT.position.x)<=2
			if not middle and not vertical: continue
			var region:=FiveRegions.wall_at(Vector2i(x,y))
			if region=="": continue
			var tint:Color=WorldLore.REGIONS[region].color
			var p:=Vector2(x*32,y*32)
			var d:=Vector2.DOWN if vertical else Vector2.RIGHT
			var normal:=Vector2.RIGHT if vertical else Vector2.DOWN
			w.draw_rect(Rect2(p,Vector2(32,32)),Color(tint,0.32))
			for j in 3:
				var z:float=(x if not vertical else y)*0.52+j+t
				var a:=p+normal*(6+j*10+sin(z)*3)
				var b:=p+d*32+normal*(6+j*10+sin(z+0.52)*3)
				w.draw_line(a,b,Color(tint.lightened(0.3),0.56),2,true)

# 地表、山志和离线行图共用同一张识别图。实地地标优先，采集点按产物区分。
static func site_frame(entry:Dictionary) -> int:
	var id:String=entry.id
	if TOWN_VIEWS.has(id): return TOWN_VIEWS[id]
	if VIEWS.has(id): return VIEWS[id][0]
	if GATES.has(id): return GATES[id]
	var region:=FiveRegions.region_at(entry.pos)
	match entry.kind:
		"camp":
			if id in ["reed_camp","central_camp","southland_ferry"]: return SHACK
			if id in ["east_camp","southland_ledge","southland_hollow"]: return TENT
			if id in ["trail_camp","foothill_camp"] or region=="west": return AWNING
			return SHELTER
		"rubble": return OCHRE if region=="west" else QUARRY
		"timber": return BAMBOO if String(entry.name).contains("竹") else LOGS
	match region:
		"west": return CARAVAN
		"east": return BEACON
		"north": return BANNER
	if id in ["blue_river","red_river","red_blue","red_yellow","c_outlet","river_ford","white_stream","upper_ford","cloud_bridge","long_bridge","southland_isle","south_islet","cedar_pool","moon_shadow_marsh","east_cold_spring"]: return FERRY
	if SouthTerrain.STOPS.has(id): return STELE
	if id in ["stone_saddle","cloud_pass","eagle_pass","high_ridge","southern_border_camp","central_south_camp","southland_overlook"]: return CAIRN
	return SIGN

static func site(w:Node2D,p:Vector2,entry:Dictionary) -> void:
	if VIEWS.has(entry.id):
		var view:Array=VIEWS[entry.id]
		var tex:=sprite(view[0])
		var dims:=Vector2(view[1],view[1]*tex.get_height()/tex.get_width())
		var foot:=p-Vector2(0,44)
		if RegionalTerrain.BAYS.has(entry.id):
			# 望海处在右手海湾内，中央礁岸保留踏查位和渔火。
			foot=p+Vector2(7*GameData.TILE,dims.y*0.5-24)
			_prop(w,BEACON,p-Vector2(0,26),80)
		if entry.id=="s_trade": foot-=Vector2(0,110)
		if entry.id=="c_feihe": foot.y+=sin(Time.get_ticks_msec()*0.0009)*6
		var bounds:=Rect2(foot-Vector2(dims.x*0.5,dims.y),dims)
		var fade:=0.42 if bounds.grow(8).has_point(w.player_pos) else 1.0
		w.draw_texture_rect(tex,bounds,false,Color(1,1,1,fade))
	elif GATES.has(entry.id) and not FiveRegions.TOWNS.has(entry.id):
		var frame:int=GATES[entry.id]
		var offset:=Vector2(0,-38)
		w.draw_texture_rect(sprite(frame),Rect2(p+offset-Vector2(95,166),Vector2(190,166)),false,Color(1,1,1,0.34 if w.player_pos.distance_to(p+offset-Vector2(0,80))<96 else 1.0))
	if FiveRegions.TOWNS.has(entry.id):
		_street(w,p,entry)
		return
	if VIEWS.has(entry.id) or GATES.has(entry.id):
		var region:=FiveRegions.region_at(entry.pos)
		var side:=p+Vector2(-82,-12)
		if entry.kind in ["timber","rubble"]:
			var frame:=LOGS if entry.kind=="timber" else (OCHRE if region=="west" else QUARRY)
			_prop(w,frame,side,50)
		elif entry.kind=="camp": _prop(w,35 if region=="east" else 43,side,48)
		elif region=="north" and entry.id=="royal_plain": _prop(w,BANNER,side,58)
		elif region=="west" and entry.id in ["w_langmo","w_zendu","w_moon"]: _prop(w,CARAVAN,side,58)
		elif region=="south" and SouthTerrain.STOPS.has(entry.id): _prop(w,STELE,side,47)
		return
	var width:=79.0
	if entry.kind=="camp": width=138.0
	elif entry.kind in ["timber","rubble"]: width=93.0
	_prop(w,site_frame(entry),p-Vector2(0,25),width)

# 沿摊位、码头和道路布置陈设。入口仍只有具有门牌的房屋，街边陈设让行。
const MARKETS := {
	"north":[[42,-139,110,118],[43,105,-82,81],[43,-170,-91,70],[34,222,116,78],[42,337,137,90]],
	"central":[[36,-110,-63,56],[36,110,-63,56],[37,-205,123,106],[39,218,137,95],[38,-348,160,132],[38,350,168,135],[36,-86,187,44],[36,86,187,44]],
	"west":[[40,-142,136,118],[41,128,140,110],[15,-349,151,101],[15,307,182,121],[43,73,-92,62],[40,350,76,83]],
	"east":[[44,-238,100,112],[35,-136,98,63],[35,193,88,83],[45,155,211,142],[36,-49,125,43],[36,49,125,43],[25,-89,281,91]],
	"south":[[51,-108,-73,70],[51,118,-70,73],[39,-244,162,106],[37,205,147,118],[36,-118,97,53],[36,118,97,53]],
}

static func _prop(w:Node2D,idx:int,p:Vector2,width:float) -> void:
	var tex:=sprite(idx)
	var dim:=Vector2(width,width*tex.get_height()/tex.get_width())
	var rect:=Rect2(p-Vector2(dim.x*0.5,dim.y),dim)
	var alpha:=0.5 if rect.grow(4).has_point(w.player_pos) else 1.0
	w.draw_set_transform(p,0,Vector2(1,0.20))
	w.draw_circle(Vector2.ZERO,width*0.36,Color(0.05,0.09,0.08,0.25*alpha))
	w.draw_set_transform(Vector2.ZERO)
	w.draw_texture_rect(tex,rect,false,Color(1,1,1,alpha))

# 每个街区特有的陈设和公共摊位用同一份偏移，供实地与两种行图共用。
const ACCENTS := {
	"ge_camp":[[56,-326,182,136],[56,320,-95,103],[TETHER,163,188,88]],
	"yueya":[[45,-312,180,138],[44,8,218,116],[FISH_RACK,-138,224,115]],
	"tianchuan":[[58,-372,214,146],[59,59,164,93],[SLED,199,229,129]],
	"c_feishuang":[[53,306,299,185]],
	"c_yuanyang":[[38,295,-123,159]],
	"c_wude":[[51,-163,240,119]],
	"w_juling":[[60,-288,264,159]],
	"w_han":[[39,64,228,115]],
	"w_baoyue":[[0,-345,-92,133]],
	"e_lantern":[[65,-331,220,153]],
	"e_xia":[[66,-332,266,177]],
	"e_village":[[44,-153,14,97],[35,153,14,97],[15,-251,109,122],[15,251,109,122],[25,0,-27,117]],
}

const SILK_STALL:=-3
const OLD_WELL:=-4
const TEA_TABLE:=-5
const CAMELLIA:=-6
const BUN_STALL:=-7

static func street_sprite(frame:int) -> AtlasTexture:
	if frame==SILK_STALL: return LandscapeArt.frame(LandscapeArt.LANDMARKS,4)
	if frame==OLD_WELL: return LandscapeArt.frame(LandscapeArt.LANDMARKS,5)
	if frame in [TEA_TABLE,CAMELLIA,BUN_STALL]: return LandscapeArt.frame(LandscapeArt.FORT,-frame-2)
	return sprite(frame)

static func street_items(id:String) -> Array:
	var region:String=FiveRegions.TOWNS[id][1]
	var items:Array=[]
	if GATES.has(id): items.append([GATES[id],0,265,190])
	items.append_array(ACCENTS.get(id,[]))
	if id!="e_village": items.append_array(MARKETS[region])
	if id in ["c_dijun","w_shalang","s_trade"]: items.append([SILK_STALL,-127,204,91])
	if id in ["c_yuanyang","c_wude","w_han"]: items.append([OLD_WELL,-85,123,66])
	if id in ["c_dijun","c_yuanyang","s_trade"]:
		items.append_array([[BUN_STALL,151,211,90],[TEA_TABLE,89,112,58],[CAMELLIA,-161,-20,37]])
	elif id in ["w_han","c_feishuang","c_wude"]: items.append_array([[TEA_TABLE,78,99,52],[CAMELLIA,116,86,32]])
	return items

static func _street(w:Node2D,p:Vector2,site:Dictionary) -> void:
	var region:String=FiveRegions.TOWNS[site.id][1]
	if region=="central":
		w.draw_set_transform(p,0,Vector2(1,0.72))
		for r in [42,52,55]:
			w.draw_arc(Vector2.ZERO,r,0,TAU,64,Color("fff4c680"),1.6,true)
		for i in 8:
			var dir:=Vector2.from_angle(i*PI*0.25)
			w.draw_line(dir*7,dir*36,Color("fff4c67a"),2,true)
		w.draw_set_transform(Vector2.ZERO)
	elif region=="north":
		w.draw_texture_rect(sprite(27),Rect2(p-Vector2(57,52),Vector2(114,94)),false,Color(0.89,0.82,0.71,0.86))
	elif region=="west":
		w.draw_texture_rect(sprite(28),Rect2(p-Vector2(46,90),Vector2(92,128)),false,Color("efdcbe"))
	if region=="south":
		# 巨雨山洞寨外的局部暴雨。只影响地表观感，无战斗结算。
		var ticks:=fposmod(w.get_parent().weather.now,3600.0)
		for i in 210:
			var pt:=p+Vector2(posmod(i*223+i*i*97,1027)-514,fposmod(i*117+ticks*(295+posmod(i*67,131)),732)-405)
			w.draw_line(pt,pt+Vector2(-5,15),Color("baddf051"),1.1,true)
	if site.kind=="camp":
		_prop(w,35 if region=="east" else 43,p+Vector2(62,-13),53)
