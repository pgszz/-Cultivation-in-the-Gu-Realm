class_name NpcConversation
extends RefCounted

const TOPICS := {"life":"近来在忙什么？","road":"附近怎么走？","terrain":"山里有什么要留心的？","cultivation":"请教修行与真元"}

static func greeting(game: Node, person: Npc) -> String:
	if person is WorldPerson and person.ice_trapped(): return "隔着厚冰，听不见回应。"
	if CanonPeople.has(person.resident_id): return CanonPeople.greeting(person)
	if person.hp<person.max_hp*0.5: return "先容我歇口气……这伤还没好。你是来问路，还是有事找我？"
	person.social.ensure(person)
	if game.timeline.orders.has(person.resident_id): return game.timeline.orders[person.resident_id].speech
	if person is WorldPerson and not person.neighbor.is_empty(): return game.population.streets.greeting(person)
	var desk:=StreetFolk.profile(person.resident_id)
	if desk.get("resident",false):
		if person.social.affinity<0: return "先说要办什么。别再把手伸过柜台了。"
		var previous:=StreetLife.last_memory(person,StreetServices.DEALINGS+["care","gift","theft"],"player")
		if not previous.is_empty():
			match previous.kind:
				"drink": return StreetServices.tea_hint(game.player.gu_effects,person)
				"craft": return "上回我"+previous.text+"这趟带了什么来？"
				"collect": return "上回我"+previous.text+"路上可还顺当？"
				"give_back": return "上回我"+previous.text+"歇会儿吧，赶路总有不凑巧的时候。"
				"care": return "柜台下面那卷绷带，是照着你上回的绑法卷的。进来歇会儿？"
				"gift": return "上回承你的情。我"+previous.text+"今天想聊点什么？"
		return ("又见面了。" if person.conversation.has("life") else "")+desk.line
	if person.social.affinity>=30: return "是你来了，快来歇歇脚。承蒙一路照应，有什么事尽管说。"
	if person.social.affinity<0: return "先把话说清楚。先前的事我还记着，没那么容易放下戒心。"
	if game.player.swimming: return "水里走得慢，先上岸再慢慢说。"
	if game.player.hp<game.player.max_hp*0.5: return "你脸色不太好。伤口包扎过了吗？别硬撑着走山路。"
	var building:=SettlementData.building(person.resident_id)
	if building.get("travel",false):
		return "到了%s就歇歇脚吧。%s"%[building.district,{"shop":"要添置行路用的东西，还是卖些猎获？","clinic":"伤口还在流血的话，得赶紧包扎。","inn":"客房就在里面，要去哪里也可以问我。","tea":"新沏的茶，趁热喝。想听听街坊近来的事么？","atelier":"手上若有用不上的猎获，拿来我帮你收拾。","post":"想找谁？我替你打听。顺路的话，捎封信可好？"}[building.service]]
	var familiar:=not person.conversation.is_empty()
	var night:=not MountainJourney.village_awake(MountainJourney.minute_of_day(game.day_time))
	if person is WorldPerson:
		if person.role=="merchant": return "又见面了，货还在车上。要补给，还是聊聊路上的事？" if familiar else "这一路可不近。货物都带着呢，你想买东西，还是问路？"
		if person.role in ["guard","escort"]: return "我还得看着这条路，有事尽管问，别走散了。"
		if person.activity.contains("休"): return "正好歇歇脚，坐一会儿？山路走久了，腿脚也吃不消。"
	if game.weather.exposed() and game.weather.dangerous():
		return "眼下是%s，%s"%[game.weather.title(),WeatherData.TYPES[game.weather.kind].tip]
	return ("又碰面了。" if familiar else "这位道友，且慢些走。")+("夜里视线差，有事就在这里说。" if night else "趁着天亮，你要往哪里去？")

static func reply(game: Node, person: Npc, topic: String) -> String:
	var blocker:String=game.person_talk_blocker(person,topic!="care")
	if blocker!="": return blocker
	if not TOPICS.has(topic) and topic!="care": return ""
	var repeated:=person.conversation.has(topic)
	var building:=SettlementData.building(person.resident_id)
	var result:=""
	var snapshot:Dictionary={}
	var local_chat:bool=topic!="care" and not StreetFolk.profile(person.resident_id).is_empty()
	if local_chat: snapshot={"social":person.social.save_data(person),"conversation":person.conversation.duplicate()}
	var observer:Dictionary={}
	var before_inv:Dictionary={}
	if topic=="life" and game.timeline.orders.has(person.resident_id):
		var order:Dictionary=game.timeline.orders[person.resident_id]
		result="%s\n眼下%s，去处是%s。"%[order.speech,order.act,order.place]
	elif person is WorldPerson and not person.neighbor.is_empty() and topic in ["life","terrain","road"]:
		var events:Dictionary={}
		result=game.population.streets.answer(person,topic,repeated,events)
		if events.get("wish_shared",false): person.conversation.keepsake=true
	elif topic=="life" and StreetFolk.profile(person.resident_id).get("resident",false):
		var keeper:=StreetFolk.profile(person.resident_id)
		if person.conversation.has("shop_story"):
			result=CounterVoices.story(keeper,false)+CounterVoices.story(keeper,true)
		else:
			result=CounterVoices.story(keeper,repeated)
			if repeated: person.conversation.shop_story=true
	elif building.get("travel",false) and topic=="road":
		result=(FiveRegions.TOWNS[building.clan][2] if FiveRegions.TOWNS.has(building.clan) else "茶楼、作坊和驿舍都在山志的街巷里。")+" 想记下来，可以到柜台问路。"
	elif building.get("travel",false) and topic=="terrain":
		result={"east":"出海沿浮标辨认航向。水面起帆，登岸收船，冰面上得下来走。","north":"遇到连片的水就沿湖岸找路，逢界壁脚程会慢。","west":"沿车辙走能找到绿洲。沙漠里缺木料，进城记得看看行囊。","central":"顺落天河往东能走到海边。桥上好走，山里认准谷口。","south":"巨雨山的寨子藏在洞里。往东南走还可回黄金山。"}[building.region]
	elif CanonPeople.has(person.resident_id) and topic!="care":
		result=CanonPeople.reply(game,person,topic)
	else:
		match topic:
			"life":
				if person is WorldPerson:
					var destination:String=person.route_names[person.route_index] if not person.route_names.is_empty() else "前面的歇脚处"
					result={"merchant":"把补给运到下一处寨子。路上得靠护卫照看，买卖也要留足周转的元石。","guard":"沿寨边巡看，遇上劫道的便拦住。你若有伤，先回药堂。","escort":"照看商队。有人落后就得等，可不能只顾自己走。","villager":"在寨中办些日常杂事。赶路累了，也会停下来歇脚。"}.get(person.role,"走一趟山路，讨个生活。")
					result+="\n眼下%s，下一站是%s。" % [person.activity,destination]
				else:
					var profile:=person.inspection_profile()
					result="平日就在%s，负责%s。来往的人多了，自然也能记住几张面孔。" % [profile.place,profile.duty]
				if person.hp<person.max_hp: result+="\n只是这阵子带着伤，做事慢了些。"
			"road":
				var target:Dictionary={}
				var best:=INF
				for entrance in TerrainLayers.ENTRANCES:
					var distance:float=person.position.distance_to(entrance.pos)
					if distance<best:
						best=distance
						target=entrance
				game.set_waypoint(target.pos,target.name,false,0)
				result="离这一带较近的是%s。我给你记在山志上了；沿标记走，到入口按 E 下去。地下石阶还能通往更深处。" % target.name
			"terrain": result="爬山别着急，高处一格格上，走得慢些。岩块可以用月刃或蛊术开凿，瞄准脚下附近的地面也能打。\n河里能游，但深水费脚程。溪流可灭火，霜针能冻住水面；焰星会融冰，也会点着木头。"
			"cultivation": result="蓝条看的是你自己的元海装满了多少。比如 44 / 44 就是满真元；四成四说的是资质决定的空窍容量。\n催蛊看每次耗多少点，元海不足便收手。养窍靠打坐温养，可不是靠杀多少野物。"
			"care":
				if person.hp>=person.max_hp: return "多谢好意，我没受伤。绷带留着路上用吧。"
				var inv:Inventory=game.get_node("/root/Inv")
				if not inv.has_item("bandage",1): return "你身上也没有绷带，别勉强。去药堂或商铺补一些吧。"
				snapshot=person.save_data()
				before_inv=inv.items.duplicate()
				observer=game.population.streets.observer(person)
				inv.remove_item("bandage",1)
				person.dress_wound()
				game.population.streets.witness(person,"care")
				result="这绷带来得及时，多谢了。我记着你这份心意。"
	if topic=="care" and CanonPeople.has(person.resident_id): result=CanonPeople.PEOPLE[person.resident_id].care
	person.social.conversation_event(person,topic)
	person.conversation[topic]=true
	person.facing=(game.player.position-person.position).angle()
	if not game.save_game() and not snapshot.is_empty():
		if local_chat:
			person.load_conversation(snapshot)
			person.social.load_data(person,snapshot.social)
			return "没能保存这次交谈，话题和交情已恢复。"
		game.get_node("/root/Inv").items=before_inv
		person.hp=snapshot.hp
		person.bandaged=snapshot.bandaged
		person._restore_limbs(snapshot.limbs)
		person.social.load_data(person,snapshot.social)
		person.load_conversation(snapshot)
		StreetLife.restore_observer(observer)
		return "保存失败，绷带、伤势和好感已恢复。"
	if topic=="care" and not snapshot.is_empty(): game.fx.text(person.position.x,person.position.y-30,"包扎 +%.0f"%(person.hp-float(snapshot.hp)),UIStyle.JADE)
	game.bubbles.reply(game,person,topic)
	var neighbor:=not StreetFolk.profile(person.resident_id).is_empty()
	return ("上回也说起过这事。\n" if repeated and topic!="care" and not neighbor else "")+result
