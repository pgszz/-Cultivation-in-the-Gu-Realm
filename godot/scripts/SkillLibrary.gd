class_name SkillLibrary
extends RefCounted

## NPC motion sets. These select poses only and do not grant abilities or alter hit timing.
const STRIKES := ["直拳","拂掌","沉肩","挑拳","扫地掌","踏步推掌"]
const STANCES := [
	{"name":"进步直拳","combo":[0,1,2,3,4,5]},
	{"name":"沉肩重击","combo":[2,0,1,4,5,3]},
	{"name":"侧身拂掌","combo":[1,0,2,5,3,4]}
]
const FORMS := {"crescent":"拂月","thrust":"推掌","weave":"牵丝","guard":"架势","heal":"回春","step":"掠步","sense":"听风","power":"沉肩","focus":"凝神","work":"开山"}

static func form(id: String) -> String:
	if id in ["moon_blade","moon_glow"]: return "crescent"
	if not GameData.GU.has(id): return "focus"
	match GameData.gu_category(id):
		"攻击": return "thrust"
		"控制": return "weave"
		"防御": return "guard"
		"治疗": return "heal"
		"移动": return "step"
		"侦察": return "sense"
		"肉身","力量": return "power"
		"生计": return "work"
	return "focus"
