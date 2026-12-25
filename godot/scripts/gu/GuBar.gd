class_name GuBar
extends RefCounted

## 首页由玩家绑定并存档。后续页从其余已炼化实例生成，不随空窍页的供养排序改变。
const WIDTH := 9
var page := 0
var reserve: Array[String] = []

func rebuild(p: Player, gus: GuManager) -> void:
	reserve.clear()
	for gu in gus.owned_gus:
		if gu.can_channel() and not p.skill_slots.has(gu.id):
			reserve.append(gu.id)
	page=mini(page,page_count()-1)

# 避免连续按键误用下一只蛊，等主动翻页或整理空窍时再补位。
func vacate(id: String) -> void:
	var index:=reserve.find(id)
	if index>=0: reserve[index]=""

func page_count() -> int:
	return 1+ceili(float(reserve.size())/WIDTH)

func index_of(p: Player, id: String) -> int:
	if id.is_empty(): return -1
	var index:=p.skill_slots.find(id)
	if index>=0: return index
	index=reserve.find(id)
	return WIDTH+index if index>=0 else -1

func id_at(p: Player, index: int) -> String:
	if index<0: return ""
	if index<WIDTH: return p.skill_slots[index]
	return reserve[index-WIDTH] if index-WIDTH<reserve.size() else ""

static func label(index: int) -> String:
	return "第 %d 页 · 按 %d"%[1+floori(float(index)/WIDTH),index%WIDTH+1]

static func active(p: Player, gu: GuVirtual) -> bool:
	var effects:=p.gu_effects
	if gu.id in [p.light_support_id,p.boar_cultivation.active_id,p.jade_guard_id,
			effects.guard_id,effects.ward_id,effects.brute_id,effects.endurance_id]: return true
	for group in [p.utility_gu.active,p.body_gu.active]:
		for state in group.values():
			if state.get("id","")==gu.id: return true
	return false
