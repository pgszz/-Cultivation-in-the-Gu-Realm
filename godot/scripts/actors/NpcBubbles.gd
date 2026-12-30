class_name NpcBubbles
extends RefCounted

## 只在相遇时问候。停在原地、挤在人堆里或在交谈边界来回走都不轮播台词。
const GLOBAL_GAP := 18.0
const PERSON_GAP := 90.0
const LEAVE_RADIUS := 120.0
const LINES := {
	"opening":["怎么又是你？别挡路。","你来做什么？","大典散了，去花海的路还开着。","走，一起去看看花海。","是你啊！刚才还在替你留位子。"],
	"hill":["后山的事，少来问我。","山里的路，自己看着走。","瀑布那边，好像飘来一阵酒香。","我给你指条上山的近路？","你若进山，我陪你走一段。"],
	"wolves":["狼来了也别指望我帮你。","听见狼嚎了？离我远些。","山口响哨了，先别走东路。","当心狼群，跟紧些。","可算见着你了，快往寨里走！"],
	"veil":["山路封了，各管各的吧。","天色不对，咱们分开走。","山那边一片血红，先找个藏身处。","起风了，咱们找地方避一避。","抓紧我，别在这时候走散！"],
	"ice":["冰路难走，别来拖累我。","别碰我的东西，自己去避寒。","冰面还在裂，绕开些走。","手还暖和吗？过来避避寒。","你还活着！快让我看看伤着没。"],
	"quiet":["风停了，你也该走了。","没事了，咱们各走各的。","山风小了，路上总算静下来了。","平安就好，找地方歇一歇吧。","看你平安回来，我就放心了。"]
}
var next_at := 0.0
var next_by_id: Dictionary = {}
var nearby: Dictionary = {}
var speaker: Npc
var answering:WorldPerson
var answer_at:=0.0
var at_tea:=false

static func line(game: Node, person: Npc) -> String:
	person.social.ensure(person)
	var affinity:=person.social.affinity
	var tier:=0 if affinity<=-30 else (1 if affinity<0 else (4 if affinity>=60 else (3 if affinity>=30 else 2)))
	if person.hp<person.max_hp*0.5:
		return ["别过来！","这点伤，我自己会治。","伤还没好，容我歇歇。","能帮我包扎一下吗？","是你就好……扶我一把。"][tier]
	if person is WorldPerson and not person.neighbor.is_empty(): return game.population.streets.chatter(person)
	var time:MountainJourney=game.timeline
	if tier==2 and time.orders.has(person.resident_id): return time.orders[person.resident_id].speech
	if tier==2 and time.stage==0:
		if CanonPeople.has(person.resident_id): return CanonPeople.PEOPLE[person.resident_id].bubble
		if person.social.met: return "又见面了，路上可好？"
		if person is WorldPerson:
			match person.role:
				"merchant": return "山路还长，带够干粮了吗？"
				"escort": return "让一让，商队要过了。"
				"guard": return "头一回进寨？别走岔了。"
		if person.resident_id=="clinic": return "受伤了就来，我替你包扎。"
		if person.resident_id=="shop": return "来挑些蛊食？"
		if person.resident_id=="aqing": return "空窍的事，尽管来问我。"
	var period:="opening"
	if time.outcome in ["quiet","ice"]: period=time.outcome
	elif time.stage>=6: period="veil"
	elif time.stage>=3: period="wolves"
	elif time.stage>=1: period="hill"
	return LINES[period][tier]

func _say(game: Node, person: Npc, words: String, talking:bool=false) -> void:
	answering=null
	at_tea=talking
	if is_instance_valid(speaker): speaker.speech_left=0
	speaker=person
	person.speech=words
	person.speech_left=clampf(words.length()*0.18,3.5,6)
	next_at=game.social_time+GLOBAL_GAP
	next_by_id[person.resident_id]=game.social_time+PERSON_GAP
	if not person is WorldPerson: person.facing=(game.player.position-person.position).angle()

func talk_at_tea(game:Node,first:WorldPerson,second:WorldPerson) -> void:
	if game.social_time<next_at or not first.visible or not second.visible: return
	if game.player.position.distance_to(first.position)>175 or not game.world.conversation_clear(game.player.position,first.position): return
	if not can_hear(game,first,second): return
	_say(game,first,StreetVoices.noon(first),true)
	answering=second
	answer_at=game.social_time+first.speech_left+0.22

func can_hear(game:Node,who:WorldPerson,other:WorldPerson) -> bool:
	if not game.world.on_surface() or not StreetLife.can_meet(who,other) or who.hostile or other.hostile: return false
	return who.visible and other.visible and game.player.position.distance_to(who.position)<=200 and game.world.conversation_clear(game.player.position,who.position)

func _respond_at_tea(game:Node,people:Array) -> void:
	if not is_instance_valid(answering) or game.social_time<answer_at: return
	var who:=answering
	answering=null
	if not is_instance_valid(speaker) or not speaker is WorldPerson or not people.has(speaker) or not people.has(who): return
	if not can_hear(game,who,speaker): return
	_say(game,who,StreetVoices.noon(who),true)

func reply(game: Node, person: Npc, topic: String) -> void:
	# 在菜单里反复点选话题不会叠加道别气泡。包扎成功只替换当前一句。
	if topic=="care": _say(game,person,"多谢照应，伤口已包好了。")
	elif game.social_time>=next_at and game.social_time>=float(next_by_id.get(person.resident_id,0)):
		_say(game,person,line(game,person))

func tick(game: Node, people: Array) -> void:
	if is_instance_valid(speaker) and not people.has(speaker): speaker.speech_left=0
	_respond_at_tea(game,people)
	var now:float=game.social_time
	var closest:Npc
	var best:=80.0
	var current:Dictionary={}
	for p:Npc in people:
		if p.dead or p.hostile or p is ShangOpponent: continue
		var distance:float=game.player.position.distance_to(p.position)
		if distance>=LEAVE_RADIUS: continue
		var id:=p.resident_id
		if nearby.has(id):
			current[id]=true
			continue
		if distance>=80 or not p.is_visible_in_tree() or not game.fog.can_see(p.position) or game.person_talk_blocker(p)!="": continue
		current[id]=true
		if distance<best and now>=next_at and now>=float(next_by_id.get(id,0)):
			best=distance
			closest=p
	nearby=current
	if closest!=null:
		if closest is WorldPerson and not closest.neighbor.is_empty() and closest.route_index==2:
			var other:WorldPerson=game.population.streets.friend_of(closest)
			if StreetLife.can_meet(closest,other):
				if closest.neighbor.slot%2==0: talk_at_tea(game,closest,other)
				else: talk_at_tea(game,other,closest)
				if now<next_at: return
		_say(game,closest,line(game,closest))
