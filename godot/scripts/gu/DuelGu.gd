class_name DuelGu
extends RefCounted

## 切磋使用名录中的招式、颜色、射速和散射角。统一真元尺度，避免跨转数值碾压。
const SETS:={
	"月刃守势":["moon_blade","little_light","gravel_shell"],
	"凝霜碎玉":["ice_lance","frost_midge","stream_gu"],
	"风卷流焰":["wind_shear","ember_moth","brute_longhorn"],
	"荆风缠刃":["wind_shear","thorn_seed","venom_gnat"],
	"叠岩崩拳":["brute_longhorn","stone_pellet","iron_skin"],
	"湿身追冻":["stream_gu","ice_lance","rain_pearl"],
	"破甲突袭":["iron_drill","quick_cricket","vigor_grub"],
	"雷毒消耗":["thunder_pupa","venom_gnat","wind_moth"],
	"解控回春":["purifying_lacewing","spring_cocoon","moon_blade"],
	"截浪反攻":["stone_pellet","frost_ward","wind_shear"]
}
# 单发伤害，耗元，起手拍数。多弹沿用原有散射，贴身全中也不超过 20 点基础伤害。
const SHOTS:={
	"moon_blade":[14,15,24],"moon_glow":[19,24,33],
	"stream_gu":[10,12,20],"ember_moth":[11,15,24],"frost_midge":[9,12,18],
	"vine_spider":[6,12,20],"golden_splinter":[6,16,22],"stone_pellet":[18,17,30],
	"wind_shear":[10,12,16],"venom_gnat":[6,14,20],"red_lotus_moth":[3,19,28],
	"ice_lance":[14,18,26],"thunder_pupa":[12,15,23],"thorn_seed":[3,16,25],
	"iron_drill":[13,16,25],"rime_wing":[5,17,25],"burrow_grub":[7,10,18],
	"copper_fletch":[8,15,21],"sand_fang":[15,17,29],"rain_needle":[5,14,23],
	"obsidian_mantis":[16,20,28],"storm_hornet":[4,18,25],"sun_ember_scarab":[4,4,32],
	"glacier_centipede":[4,20,28],"mountain_borer":[10,13,21]
}
const DRILLS:=["iron_drill","obsidian_mantis","burrow_grub","mountain_borer"]
const FROST:=["frost_midge","ice_lance","rime_wing","glacier_centipede"]
const SKINS:={"beast_skin":25,"stone_skin":30,"copper_skin":35,"iron_skin":40,"jade_skin":35,"white_jade":50,"moon_raiment":45}
const SHELLS:={"reed_armor":9,"gravel_shell":13,"mirror_scale":17,"bark_bastion":14,"quartz_tortoise":16,"basalt_heart":19,"prism_aegis":20}
const HASTE:={"wind_moth":35,"quick_cricket":65,"grass_skipper":55,"cloud_locust":45,"gale_kite_moth":50,"feather_marrow":25}
const RESIST:={"cinder_coat":"fire","frost_ward":"water","thunder_insulator":"thunder"}
const CLEAN:={"rain_pearl":["burn"],"dew_moth":["poison"],"warm_pupa":["slow","bind","frozen"],"purifying_lacewing":["slow","bind","burn","poison","frozen"]}
const HEALS:={"vitality_leaf":12,"mending_silk":8,"scar_stitch":6}
const REGEN:={"spring_cocoon":3,"self_reliance":4,"return_spring_silk":5}
const BUFFS:={
	"little_light":[7,180,"下发月刃合催，伤害 +6"],
	"brute_longhorn":[15,240,"拳伤 +4，可合催崩石"],
	"yellow_camel":[10,300,"拳法与疾步体耗减半"],
	"vigor_grub":[8,0,"立即回复 30 体力"],
	"lung_bell":[8,360,"游走时每秒多回 10 体力"],
	"dragon_cricket":[10,0,"沿朝向跃进 108，不免伤"],
	"bitter_liver":[8,300,"毒伤持续时间加速消退"],
	"warm_muscle":[8,300,"迟缓持续时间加速消退"],
	"nerve_lantern":[8,300,"束缚持续时间加速消退"],
	"sinew_spring":[12,240,"拳法收势缩短 5 拍"]
}
const STATES:={"burn":"灼烧","poison":"中毒","wet":"湿身","slow":"迟缓","bind":"束缚","frozen":"冻足"}
const GROUPS:=["攻势","护体","身法","调息"]
static var book:=_build()

static func _build() -> Dictionary:
	var result:={}
	for id in GameData.GU_ORDER:
		var sk:Dictionary=GameData.GU[id].skill
		var item:={"id":id,"group":3,"cost":3,"wind":10,"recover":11,"cd":240,"duration":0,"damage":0,"reach":0,"step":0,"arc":0.0,"shot":false,"color":sk.color}
		var price:=10
		var detail:=""
		if id in SHOTS:
			var shot:Array=SHOTS[id]
			price=shot[1]
			item.merge({"group":0,"shot":true,"cost":6,"wind":shot[2],"recover":18,"damage":shot[0],"reach":540,"cd":clampi(roundi(float(sk.cd)*60),108,210)},true)
			var count:=int(sk.get("count",1))
			detail="%d 伤"%shot[0] if count==1 else "%d × %d 伤"%[shot[0],count]
			if id in DRILLS: detail+=" · 穿护体"
			elif id in FROST: detail+=" · 迟缓，湿身冻足"
			elif id in ["rain_needle","stream_gu"]: detail+=" · 湿身灭火"
			elif sk.get("bind",0)>0: detail+=" · 束缚"
			elif sk.get("burn",0)>0: detail+=" · 灼烧"
			elif sk.get("poison",0)>0: detail+=" · 中毒"
			elif sk.get("slow",0)>0: detail+=" · 迟缓"
			elif id=="wind_shear": detail+=" · 可引风合催"
			if ElementJet.only(id): detail="仅长按 · 每段 %d 伤，耗元 %d"%[sk.jet.duel_damage,sk.jet.duel_cost]
			elif ElementJet.supports(id): detail+=" · 可长按"
			elif id=="red_lotus_moth": detail+=" · 仅点喷"
		elif id in SKINS:
			item.group=1
			item.duration=240
			price=6+int(SKINS[id]/5.0)
			detail="减伤 %d%%，钻刺可穿透"%SKINS[id]
		elif id in SHELLS:
			item.group=1
			item.duration=300
			price=3+int(SHELLS[id])
			detail="吸收 %d 伤，钻刺可穿透"%SHELLS[id]
		elif id in RESIST:
			item.group=1
			item.duration=360
			price=8
			detail="%s系减伤 60%%，仍受控制"%GuClash.LABEL[RESIST[id]]
		elif id in HASTE:
			item.group=2
			item.duration=180 if HASTE[id]>50 else 270
			price=6+int(HASTE[id]/10.0)
			detail="游走提速 %d%%"%HASTE[id]
		elif id in CLEAN:
			price=11 if id=="purifying_lacewing" else 5
			item.wind=5
			item.cost=0
			detail={"rain_pearl":"熄灭灼烧","dew_moth":"解毒","warm_pupa":"解除迟缓、束缚与冻足","purifying_lacewing":"解除毒、火、迟缓与束缚冻足"}[id]
		elif id in HEALS:
			price=5+int(HEALS[id])
			item.wind=26
			item.cd=420
			detail="恢复 %d 气血，起手可打断"%HEALS[id]
		elif id in REGEN:
			price=10+int(REGEN[id])*2
			item.wind=22
			item.duration=240
			item.cd=420
			detail="每秒回 %d 气血，受伤中断"%REGEN[id]
		elif id in BUFFS:
			price=BUFFS[id][0]
			item.duration=BUFFS[id][1]
			detail=BUFFS[id][2]
			if id=="vigor_grub": item.cost=0
			if id in ["dragon_cricket","sinew_spring","yellow_camel","brute_longhorn"]: item.group=2
		else: continue
		item["price"]=price
		item["detail"]=detail
		result[id]=item
	return result

static func row(ids:Array) -> Array:
	var result:=ids.duplicate()
	while result.size()<GuBar.WIDTH: result.append("")
	return result

static func key(id:String) -> String:
	return "moon" if id=="moon_blade" else id

static func template(action:String) -> String:
	return "moon_blade" if action=="moon" else action

static func name_of(id:String) -> String:
	return GameData.GU[id].name if book.has(id) else "空位"

static func combo(slots:Array,focus:="") -> String:
	var result:=PackedStringArray()
	for pair in NpcGuArts.ARTS.values():
		if pair.main in slots and pair.support in slots and (focus=="" or focus in [pair.main,pair.support]):
			result.append("%d → %d  %s"%[slots.find(pair.support)+1,slots.find(pair.main)+1,pair.name])
	for water in ["stream_gu","rain_needle"]:
		if water in slots:
			for ice in FROST:
				if ice in slots and (focus=="" or focus in [water,ice]):
					result.append("%d → %d  湿身冻足"%[slots.find(water)+1,slots.find(ice)+1])
					return "    ".join(result.slice(0,2))
	return "    ".join(result.slice(0,2))
