class_name WildlifeData
extends RefCounted

## 正式物种基础属性与猎获。成长、栖息地及实例由 WildlifeSystem 管理。
const ANIMALS := {
	"boar": {"name":"野猪","type":"omnivore","hp":85,"atk":24,"drops":["boar_meat","boar_tusk"]},
	"fox": {"name":"赤狐","type":"carnivore","hp":28,"atk":8,"drops":["fox_pelt"]},
	"pheasant": {"name":"山雉","type":"herbivore","hp":16,"atk":3,"drops":["pheasant_meat","pheasant_feather"]},
	# 普通动物
	"rabbit": {"name": "野兔", "type": "herbivore", "hp": 20, "atk": 5, "meat_restore": 15, "drops": ["rabbit_meat", "rabbit_skin"]},
	"deer": {"name": "野鹿", "type": "herbivore", "hp": 40, "atk": 10, "meat_restore": 25, "drops": ["deer_meat", "deer_horn"]},
	"wolf": {"name": "野狼", "type": "carnivore", "hp": 60, "atk": 30, "meat_restore": 35, "drops": ["wolf_meat", "wolf_fang"], "tameable": true},
	"bear": {"name": "黑熊", "type": "carnivore", "hp": 150, "atk": 50, "meat_restore": 60, "drops": ["bear_meat", "bear_gall"]},
}

const MONSTERS := {
	"green_wolf":{"name":"青狼妖","hp":130,"atk":22,"drops":["wolf_meat","green_wolf_fur"]},
	"iron_bear":{"name":"铁背妖熊","hp":210,"atk":30,"drops":["bear_meat","iron_back"]},
}
