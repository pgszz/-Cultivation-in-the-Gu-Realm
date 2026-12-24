class_name CharacterLibrary
extends RefCounted

## NPC recipes only. Slot numbers are persistent: append new artwork, never reorder it.
const SLOTS := ["person","costume","headdress","pendant","manner"]
const PREFIX := "parts1/"
# Face and costume are paired for proportion. Hair ornaments and belt pieces are independent.
const POOLS := {
	"villager":{"pairs":[[4,5],[1,5],[0,1],[2,3],[5,1],[3,6],[6,7],[8,8],[10,5],[11,8]],"hats":[0,1,6,7,8,9,10,14,15,16,20],"belts":[0,2,3,4,5,7,8,10,12,13]},
	"guard":{"pairs":[[0,1],[1,2],[5,4],[0,9],[5,9]],"hats":[0,4,6,8,10,18],"belts":[0,1,3,6,9]},
	"escort":{"pairs":[[1,2],[0,4],[5,1],[1,9]],"hats":[1,4,6,9,10,19],"belts":[0,3,4,6,9,11]},
	"bandit":{"pairs":[[1,0],[0,4],[1,2],[5,4],[6,7],[9,0]],"hats":[0,1,4,8,10],"belts":[0,2,4,5,13]},
	"merchant":{"pairs":[[2,6],[4,1],[0,4],[7,4],[11,8]],"hats":[6,7,8,9,17],"belts":[1,3,5,11,13]},
	"traveler":{"pairs":[[4,1],[5,4],[3,3],[0,0],[6,7],[11,1]],"hats":[0,1,6,8,9,14],"belts":[1,2,4,6,8,12]},
	"clinic":{"pairs":[[3,3],[2,3],[4,0],[10,3]],"hats":[0,3,5,14,16],"belts":[2]},
	"inn":{"pairs":[[2,1],[1,5],[5,6],[8,8],[7,5]],"hats":[0,4,8,14,20],"belts":[0,3,5,7,10,13]}
}
# Neighbours share local dress, but never the same face within a group of four.
const CLANS := {
	"guyue":{"villager":[[4,1],[6,7],[8,8],[2,3]],"guard":[[0,1],[1,4]]},
	"bai":{"villager":[[3,3],[10,5],[7,4],[11,8]],"guard":[[5,9],[0,4]]},
	"xiong":{"villager":[[1,5],[5,0],[4,4],[2,6]],"guard":[[1,2],[9,9]]}
}
# Authored details take precedence over pool picks. Other slots still use the generator.
const INDIVIDUALS := {
	"guyue_civil_0":{"headdress":7,"pendant":6},"guyue_civil_1":{"headdress":1,"pendant":12},
	"guyue_civil_2":{"headdress":15,"pendant":10},"guyue_civil_3":{"headdress":3,"pendant":7},
	"bai_civil_0":{"headdress":13,"pendant":1},"bai_civil_1":{"headdress":16,"pendant":8},
	"bai_civil_2":{"headdress":17,"pendant":13},"bai_civil_3":{"headdress":20,"pendant":3},
	"xiong_civil_0":{"headdress":8,"pendant":2},"xiong_civil_1":{"headdress":5},
	"xiong_civil_2":{"headdress":10,"pendant":5},"xiong_civil_3":{"headdress":11},
	"guyue_patrol_0":{"headdress":6,"pendant":1},"guyue_patrol_1":{"headdress":8,"pendant":6},
	"bai_patrol_0":{"headdress":2,"pendant":9},"bai_patrol_1":{"headdress":9,"pendant":11},
	"xiong_patrol_0":{"headdress":18,"pendant":9},"xiong_patrol_1":{"headdress":0},
	"caravan_merchant":{"person":2,"costume":6,"headdress":12,"pendant":5},
	"caravan_guard_a":{"person":1,"costume":2,"headdress":10,"manner":1},
	"caravan_guard_b":{"person":5,"costume":1,"headdress":19,"pendant":11,"manner":2},
	"east_traveler":{"person":11,"costume":1,"headdress":14,"pendant":8},
	"south_traveler":{"person":4,"costume":7,"headdress":1,"pendant":4},
	"east_bandit_0":{"person":6,"costume":4,"headdress":4,"manner":1},
	"east_bandit_1":{"person":0,"costume":0,"headdress":4,"manner":0},
	"south_bandit_0":{"person":5,"costume":4,"headdress":8,"manner":2},
	"south_bandit_1":{"person":9,"costume":0,"headdress":1,"manner":1},
	"bai_clinic":{"person":3,"costume":3,"headdress":3},
	"xiong_clinic":{"person":4,"costume":0,"headdress":0}
}
const DEFAULT_MANNERS := [0,1,2,2,1,2,1,0,2,1,2,2]
static var _recipes:Dictionary={}

static func _pick(id: String, slot: String, options: Array) -> int:
	return options[(id+"/"+slot).hash()%options.size()]

static func generate(id: String, role: String, clan: String) -> String:
	if not POOLS.has(role): return ""
	var pool:Dictionary=POOLS[role]
	var local:Dictionary=CLANS.get(clan,{})
	var pairs:Array=local.get(role,pool.pairs)
	var suffix:=id.get_slice("_",id.get_slice_count("_")-1)
	var index:=int(suffix) if local.has(role) and suffix.is_valid_int() else (clan+"/"+id).hash()
	var pair:Array=pairs[posmod(index,pairs.size())]
	var d:={"person":pair[0],"costume":pair[1],"headdress":_pick(id,"hat",pool.hats),"pendant":_pick(id,"belt",pool.belts)}
	d.merge(INDIVIDUALS.get(id,{}),true)
	if not d.has("manner"): d.manner=DEFAULT_MANNERS[d.person]
	return encode(d)

static func encode(d: Dictionary) -> String:
	var values:=PackedStringArray()
	for slot in SLOTS:
		var limit:int=SkillLibrary.STANCES.size() if slot=="manner" else LayeredActor.LABELS[slot].size()
		if not d.get(slot) is int or d[slot]<0 or d[slot]>=limit: return ""
		values.append(str(d[slot]))
	var key:=PREFIX+"/".join(values)
	if not _recipes.has(key):
		var recipe:Dictionary=d.duplicate()
		recipe.make_read_only()
		_recipes[key]=recipe
	return key

static func parts(key: String) -> Dictionary:
	if _recipes.has(key): return _recipes[key]
	if not key.begins_with(PREFIX) or key.length()>32: return {}
	var fields:=key.trim_prefix(PREFIX).split("/")
	if fields.size()!=SLOTS.size(): return {}
	var d:={}
	for i in SLOTS.size():
		if not fields[i].is_valid_int(): return {}
		d[SLOTS[i]]=int(fields[i])
	if encode(d)!=key: return {}
	return _recipes[key]
