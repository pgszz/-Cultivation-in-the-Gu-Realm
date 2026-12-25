class_name GuClash
extends RefCounted

## 只比较真正相撞的弹道，不给人物、建筑或近战套用元素倍率。
const LABEL:={"moon":"月","water":"水","fire":"火","wood":"木","earth":"土","thunder":"雷","metal":"金","wind":"风","none":"无"}
const BEATS:={
	"moon":["water","wood"], "water":["fire","metal"],
	"fire":["wood","moon"], "wood":["earth","thunder"],
	"earth":["thunder","water"], "thunder":["metal","wind"],
	"metal":["wind","earth"], "wind":["moon","fire"]
}

static func school(id:String, fallback:String="none") -> String:
	if id in ["moon_blade","moon_glow"]: return "moon"
	return GameData.GU[id].skill.get("element",fallback) if GameData.GU.has(id) else fallback

static func edge(a:String,b:String) -> int:
	return int(b in BEATS.get(a,[]))-int(a in BEATS.get(b,[]))

# 正数表示第一发胜，负数表示第二发胜。克制可以压制高一档的弹道。
static func outcome(a:String,force_a:int,b:String,force_b:int) -> int:
	return signi(force_a-force_b+2*edge(a,b))

static func force(id:String, boosted:bool) -> int:
	var skill:Dictionary=GameData.GU.get(id,{}).get("skill",{})
	return (0 if int(skill.get("count",1))>1 else 1)+int(boosted or id=="moon_glow")

# 相对运动线段上第一次进入半径的时刻。已相离的弹道不产生补撞。
static func contact(offset:Vector2, delta:Vector2, radius:float) -> float:
	var c:=offset.length_squared()-radius*radius
	if c<=0: return 0.0
	var a:=delta.length_squared()
	var b:=offset.dot(delta)
	var discriminant:=b*b-a*c
	if b>=0 or a<=0 or discriminant<0: return INF
	var t:=(-b-sqrt(discriminant))/a
	return t if t<=1.0 else INF

static func crossing(offset:Vector2, a:Vector2,b:Vector2,radius:float) -> float:
	if a.dot(b)>=0 or offset.dot(a-b)>=0: return INF
	return contact(offset,a-b,radius)

static func title(a:String,b:String,result:int) -> String:
	if result==0: return "对波  ·  相消"
	var winner:=a if result>0 else b
	var loser:=b if result>0 else a
	if edge(winner,loser)>0: return "%s克%s  ·  破势"%[LABEL[winner],LABEL[loser]]
	return "%s势胜  ·  破势"%LABEL.get(winner,"强")

static func art(main:String,support:String) -> String:
	for pair in NpcGuArts.ARTS.values():
		if pair.main==main and pair.support==support: return pair.name
	return ""
