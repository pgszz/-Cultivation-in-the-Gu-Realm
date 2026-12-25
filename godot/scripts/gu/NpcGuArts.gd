class_name NpcGuArts
extends RefCounted

## 青茅山人物的近战催蛊为沙盒配置。玩家实例、普通随身物品及本人的战斗配置互相独立。
const SCOUTS := ["far_sight","horizon_owl_moth"]
const ARTS := {
	"moon":{"main":"moon_blade","support":"little_light","name":"双辉月斩"},
	"frost":{"main":"frost_midge","support":"ice_lance","name":"凝霜碎玉"},
	"briar":{"main":"thorn_seed","support":"wind_shear","name":"荆风缠刃"},
	"rock":{"main":"stone_pellet","support":"brute_longhorn","name":"叠岩崩拳"},
	"fire":{"main":"ember_moth","support":"wind_shear","name":"风卷流焰"}
}
const FIGHTERS := {
	"aqing":"moon","canon_fang_yuan":"moon","canon_fang_zheng":"moon",
	"canon_qing_shu":"briar","canon_bai_ning_bing":"frost"
}
var seen_main := false
var seen_combo := false
var combo_ready := false
var next_cast := 0.0

static func style(person: Npc) -> String:
	if person is ShangOpponent: return ""
	if FIGHTERS.has(person.resident_id): return FIGHTERS[person.resident_id]
	if person is WorldPerson:
		match person.role:
			"guard": return {"guyue":"moon","bai":"frost","xiong":"rock"}.get(person.settlement_id,"")
			"escort": return "rock"
			"bandit": return "fire"
	return ""

static func visible_to_player(person: Npc) -> bool:
	var game:=person.game
	if game==null or not game.running or game.player.dead or not person.is_visible_in_tree(): return false
	if not game.active_npcs().has(person) or not game.fog.can_see(person.position): return false
	return game.world.conversation_clear(game.player.position,person.position)

static func scout(person: Npc) -> String:
	if person.dead or person is ShangOpponent or (person is WorldPerson and person.ice_trapped()): return ""
	var game:=person.game
	if game==null or not game.player.utility_gu.has("vision"): return ""
	var state:Dictionary=game.player.utility_gu.active.vision
	if not state.get("template") in SCOUTS: return ""
	var gu:GuVirtual=game.player.gu_effects.usable(game.get_node("/root/Gus"),state.id)
	if gu==null or gu.template_id!=state.template or not visible_to_player(person): return ""
	return gu.name

func report(person: Npc) -> Dictionary:
	var source:=scout(person)
	var art:Dictionary=ARTS.get(style(person),{})
	var names:=PackedStringArray()
	if not art.is_empty():
		if source!="" or seen_main: names.append(GameData.GU[art.main].name)
		if source!="" or seen_combo: names.append(GameData.GU[art.support].name)
	if source!="" and person.resident_id==MountainJourney.YUAN and person.game.timeline.wine=="yuan":
		names.append(GameData.GU.jiu_chong.name)
	var gu_text:="未探明"
	if source!="": gu_text=("、".join(names) if not names.is_empty() else "未发现持蛊")+" · "+source+"侦察"
	elif not names.is_empty(): gu_text="、".join(names)+" · 亲眼所见"
	var combo:String=art.name+" · 亲眼所见" if seen_combo and not art.is_empty() else "未探明"
	return {"gu":gu_text,"combo":combo}

# 由有效命中帧调用。首次单蛊，下一次合催，恢复期间只结算徒手基础伤害。
func strike(person: Npc, base: float, point: Vector2) -> Dictionary:
	var game:=person.game
	var result:={"damage":base,"element":"none","blade":false}
	var key:=style(person)
	if key=="" or person.dead or game.social_time<next_cast: return result
	var art:Dictionary=ARTS[key]
	var main:Dictionary=GameData.GU[art.main]
	var combo:=combo_ready
	combo_ready=not combo
	next_cast=game.social_time+maxf(2.5,float(main.skill.cd))
	var bonus:=maxf(2,roundf(float(main.skill.dmg)*0.12))
	result.damage+=bonus*(2 if combo else 1)
	result.element=main.skill.get("element","none")
	result.blade=art.main in BodyComponent.BLADES or (combo and key=="briar")
	# 爱好探索的玩家可在旁观时辨认出招。离屏、隔墙、异层、暂停与迷雾外都不记录。
	if game.paused or not visible_to_player(person): return result
	var canvas:=person.get_viewport().get_canvas_transform()
	if not person.get_viewport_rect().has_point(canvas*person.visual_position()): return result
	var newly_seen:=not seen_combo if combo else not seen_main
	seen_main=true
	if combo: seen_combo=true
	var move:String=art.name if combo else main.name
	var tint:Color=main.skill.color
	game.fx.burst(point.x,point.y-16,tint,10 if combo else 5,65,0.25)
	if combo: game.fx.ring(point.x,point.y-16,GameData.GU[art.support].color,6,34,0.28)
	game.fx.text(person.position.x-22,person.visual_position().y-78,move,tint)
	if newly_seen:
		var detail:String="杀招「%s」 · %s、%s"%[move,main.name,GameData.GU[art.support].name] if combo else main.name
		game.add_log("目击%s催动%s。"%[person.npc_name,detail],UIStyle.GOLD)
	return result

func save_data(person: Npc) -> Dictionary:
	if not seen_main: return {}
	return {"style":style(person),"combo":seen_combo}

func load_data(person: Npc, raw: Variant) -> void:
	var key:=style(person)
	seen_main=key!="" and raw is Dictionary and raw.get("style")==key and raw.get("combo") is bool
	seen_combo=seen_main and raw.combo
	combo_ready=false
	next_cast=0
