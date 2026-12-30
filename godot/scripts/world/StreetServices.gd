class_name StreetServices
extends RefCounted

## 街市服务使用同一份随身行囊、NPC、地点和人物存档。字典键取自实际店铺与街坊。
const PROJECTS := [
	["缝护腕",{"rabbit_skin":2},{"bandage":2}],
	["磨角扣",{"deer_horn":1,"wolf_fang":1},{"bandage":2,"bamboo_wine":1}],
	["扎羽扇",{"pheasant_feather":3},{"timber":1,"bandage":1}],
	["鞣皮衬",{"fox_pelt":1},{"timber":2}],
	["镶骨柄",{"boar_tusk":1},{"bamboo_wine":1,"bandage":1}]
]
const TEAS := {"south":"青竹露","central":"松针茶","east":"海盐茶","west":"枣花茶","north":"咸奶茶"}
const COST:=1
const REFILL:=40
const RELIEF:=20
const BREWS:=[
	["house","常沏",REFILL,RELIEF],
	["light","清饮",55,5],
	["strong","浓煎",25,35],
]
const DEALINGS:=["drink","craft","collect","give_back"]

static func familiar_brew(keeper:Npc) -> int:
	for i in BREWS.size():
		if BREWS[i][0]==keeper.social.tea_style: return i
	return 0

static func benefit(effects:GuEffects,index:int) -> Vector2:
	var brew:Array=BREWS[index]
	return Vector2(clampf(100-effects.stamina,0,brew[2]),clampf(effects.strain,0,brew[3]))

static func tea_hint(effects:GuEffects,keeper:Npc) -> String:
	var familiar:=familiar_brew(keeper)
	var best:=familiar
	var score:=0.0
	for i:int in [familiar,0,1,2]:
		var change:=benefit(effects,i)
		if change.x+change.y>score:
			score=change.x+change.y
			best=i
	if score<=0: return "脚力正足。坐一坐，听点街坊的事也好。"
	var old:="" if keeper.social.tea_style.is_empty() else "上回是%s。"%BREWS[familiar][1]
	if keeper.social.affinity<0: return "茶钱先付。想喝哪碗，自己挑。"
	if best==familiar and old!="": return old+"还照老样子来一碗？"
	return old+["路上歇歇，常沏的就好。","走得腿软了吧？清饮最解乏。","用力过了头？浓煎更能缓一缓。"][best]

# 和钱物、信件共用一次写盘，失败时连首次相识和被挤出的老记录一同还原。
static func remember(keeper:Npc,kind:String,detail:String) -> Dictionary:
	var before:=keeper.social.save_data(keeper)
	keeper.social.meet(keeper)
	keeper.social.record(keeper,kind,detail,"player")
	return before

static func blocker(game:Node,id:String,job:String) -> String:
	var site:=TravelSettlements.by_id().get(id,{}) as Dictionary
	if site.get("service","")!=job or not game.world.in_interior or game.current_house_id!=id or game.world.interior==null or game.world.interior.house_id!=id:
		return "请到本店柜前办理。"
	if game.player.dead or not game.service_available(id): return "这里已经停业。"
	if game.world.interior.broken("desk"): return "柜台损毁，请先修好再来。"
	if game.player.position.distance_to(HouseInterior.ORIGIN+HouseInterior.DESK_FOCUS)>=105: return "请走近柜台。"
	return ""

static func tea(game:Node,id:String,choice:int=-1) -> String:
	var why:=blocker(game,id,"tea")
	if why!="": return why
	var body:GuEffects=game.player.gu_effects
	var energy:=body.stamina
	var strain:=body.strain
	if energy>=100 and strain<=0: return "脚力正足，不必破费。"
	if game.player.crystals<COST: return "茶钱还差一块元石。"
	var keeper:Npc=game.residents[id]
	if choice==-1: choice=familiar_brew(keeper)
	if choice<0 or choice>=BREWS.size(): return "这儿没有这种沏法。"
	var brew:Array=BREWS[choice]
	var served:=benefit(body,choice)
	var tea_name:String=TEAS[TravelSettlements.by_id()[id].region]
	var history:=remember(keeper,"drink","替你沏了一碗%s，选的是%s。"%[tea_name,brew[1]])
	keeper.social.tea_style=brew[0]
	keeper.ensure_possessions()
	game.player.crystals-=COST
	keeper.carried_crystals+=COST
	body.stamina=minf(100,energy+served.x)
	body.strain=maxf(0,strain-served.y)
	if not game.save_game():
		game.player.crystals+=COST
		keeper.carried_crystals-=COST
		body.stamina=energy
		body.strain=strain
		keeper.social.load_data(keeper,history)
		return "保存失败，茶钱和体力已还原。"
	return "%s · %s。体力 +%.1f，蛮力负担 −%.1f。"%[tea_name,brew[1],body.stamina-energy,strain-body.strain]

static func materials(inv:Inventory,items:Dictionary) -> String:
	var list:=PackedStringArray()
	for key in items: list.append("%s ×%d"%[inv.get_item_name(key),items[key]])
	return "、".join(list)

static func forge(game:Node,id:String,index:int) -> String:
	var why:=blocker(game,id,"atelier")
	if why!="": return why
	if index<0 or index>=PROJECTS.size(): return "这桩活不在工单里。"
	var inv:Inventory=game.get_node("/root/Inv")
	var task:Array=PROJECTS[index]
	var use:Dictionary=task[1]
	var get_back:Dictionary=task[2]
	for key in use:
		if not inv.has_item(key,use[key]): return "还缺%s ×%d。"%[inv.get_item_name(key),use[key]-inv.get_item_count(key)]
	for key in get_back:
		if inv.room_for(key)<get_back[key]: return "行囊装不下%s，材料请先收好。"%inv.get_item_name(key)
	var before:=inv.items.duplicate()
	for key in use:
		if not inv.remove_item(key,use[key]):
			inv.items=before
			return "材料有变，工单已撤回。"
	for key in get_back:
		if not inv.add_item(key,get_back[key]):
			inv.items=before
			return "补给放不下，工单已撤回。"
	var keeper:Npc=game.residents[id]
	var history:=remember(keeper,"craft","与你一道%s，付给你%s。"%[task[0],materials(inv,get_back)])
	if not game.save_game():
		inv.items=before
		keeper.social.load_data(keeper,history)
		return "保存失败，材料和补给已还原。"
	return "%s已交给作坊，收到%s。"%[task[0],materials(inv,get_back)]

static func availability(game:Node,id:String) -> String:
	var p:WorldPerson=game.population.actors.get(id)
	if p==null or p.neighbor.is_empty(): return "不在册"
	if p.dead: return "已故"
	if p.hostile: return "与你敌对"
	if p.ice_trapped(): return "冰隙封闭"
	if not game.population.graph_for(p).is_in_boundsv(TerrainLayers.cell_at(p.position)): return "行踪未明"
	return ""

static func mark(game:Node,id:String) -> String:
	var why:=availability(game,id)
	if why!="": return why+"，暂时无法寻访。"
	var p:WorldPerson=game.population.actors[id]
	if not game.set_waypoint(p.position,p.npc_name+" · 行踪"): return game.last_action_message
	return "已标记%s的行踪，靠近后按 E 交谈。"%p.npc_name

static func return_desk(game:Node) -> Dictionary:
	if game.population.streets.mail.is_empty(): return {}
	var origin:=MapPlaces.origin(game)
	if game.shang_city.active: origin=game.shang_city.return_pos
	elif game.world.layer>0: origin=TravelSettlements.near_service(game.population.streets.mail.town,"post").pos
	var nearest:={}
	var best:=INF
	for town:String in StreetFolk.LIST:
		var station:=TravelSettlements.near_service(town,"post")
		if not game.service_available(station.id) or game.world.destruction.broken("interior:"+station.id+":desk"): continue
		var distance:=origin.distance_squared_to(station.pos)
		if distance>=best: continue
		best=distance
		nearest=station
	return nearest

static func mark_letter(game:Node) -> String:
	var note:Dictionary=game.population.streets.mail
	if note.is_empty(): return "没有待送的信。"
	var why:=availability(game,note.to)
	if why=="": return mark(game,note.to)
	var station:=return_desk(game)
	if station.is_empty(): return "收信人%s，驿站都已停业。信仍由你保管。"%why
	if not game.set_waypoint(station.pos+Vector2(0,40),"还信 · "+station.name): return game.last_action_message
	return "收信人%s，已标记%s。到柜台可交还信件。"%[why,station.name]

static func letter_blocker(game:Node,id:String,sender:String) -> String:
	var why:=blocker(game,id,"post")
	if why!="": return why
	var streets:StreetLife=game.population.streets
	var info:=StreetFolk.profile(sender)
	if info.is_empty() or info.resident or info.town!=TravelSettlements.by_id()[id].clan: return "本站没有这封信。"
	if not streets.mail.is_empty(): return "身上另有一封信。"
	if streets.delivered.has(sender): return "此信已经送达。"
	for who:String in [sender,info.friend]:
		why=availability(game,who)
		if why!="": return StreetFolk.profile(who).name+why
	return ""

static func take_letter(game:Node,id:String,sender:String) -> String:
	var why:=letter_blocker(game,id,sender)
	if why!="": return why
	var streets:StreetLife=game.population.streets
	var info:=StreetFolk.profile(sender)
	var recipient:WorldPerson=game.population.actors[info.friend]
	var keeper:Npc=game.residents[id]
	var history:=remember(keeper,"collect","把%s写给%s的信交给你捎带。"%[info.name,recipient.npc_name])
	streets.mail={"sender":sender,"to":info.friend,"town":info.town}
	if not game.set_waypoint(recipient.position,recipient.npc_name+" · 行踪"):
		streets.mail={}
		keeper.social.load_data(keeper,history)
		return "保存失败，信件留在驿站。"
	return "已接下%s的信。靠近%s按 E 递信，C 页可重新寻人。"%[info.name,recipient.npc_name]

static func give_back(game:Node,id:String) -> String:
	var why:=blocker(game,id,"post")
	if why!="": return why
	var streets:StreetLife=game.population.streets
	if streets.mail.is_empty(): return "身上没有信件。"
	var old:=streets.mail
	var keeper:Npc=game.residents[id]
	var history:=remember(keeper,"give_back","替你收下退回的信，信上写着%s的名字。"%StreetFolk.profile(old.to).name)
	streets.mail={}
	if not _commit_letter(game,old.to):
		streets.mail=old
		keeper.social.load_data(keeper,history)
		return "保存失败，信件仍在身上。"
	return "信交还驿站了。若两人仍在，可回原驿站重新托领。"

static func _commit_letter(game:Node,to:String) -> bool:
	var title:String=StreetFolk.profile(to).name
	if game.waypoint_name in [title+" · 行踪",title+" · 遗体"] or game.waypoint_name.begins_with("还信 · "): return game.clear_waypoint()
	return game.save_game()

static func hand_over(game:Node,p:WorldPerson) -> String:
	var streets:StreetLife=game.population.streets
	var letter:=streets.mail
	var why:String=game.person_talk_blocker(p)
	if not why.is_empty(): return why
	if letter.is_empty() or p.resident_id!=letter.to or streets.delivered.has(letter.sender): return "你身上没有给我的信。"
	var source:=StreetFolk.profile(letter.sender)
	if source.is_empty() or source.friend!=p.resident_id: return "信封上的名字不对。"
	var before:=p.social.save_data(p)
	p.ensure_possessions()
	# 回礼只取实际有的元石。囊空时仍可交付，人情照记。
	var tip:=mini(1,p.carried_crystals)
	p.carried_crystals-=tip
	game.player.crystals+=tip
	var gain:=p.social.reward(p,"post",6,true)
	p.social.record(p,"post","你捎来了%s的亲笔信。"%source.name,letter.sender,gain)
	streets.mail={}
	streets.delivered[letter.sender]=true
	if not _commit_letter(game,p.resident_id):
		p.social.load_data(p,before)
		game.player.crystals-=tip
		p.carried_crystals+=tip
		streets.mail=letter
		streets.delivered.erase(letter.sender)
		return "保存失败，信件、元石和人情已还原。"
	var sender:WorldPerson=game.population.actors[letter.sender]
	var thanks:=StreetVoices.reply(p)
	if StreetLife.knows_loss(p,sender): thanks="我还以为，再也看不见这笔字了。这封信能留给我吗？"
	return "%s写道「%s」\n「%s」\n好感 %+d%s"%[source.name,source.note,thanks,gain,"  ·  回礼 1 元石" if tip else ""]

static func news(game:Node,town:String,slot:int) -> String:
	if not StreetFolk.LIST.has(town) or slot<0 or slot>=4: return "这阵子没见着人。"
	var id:=StreetFolk.key(town,slot)
	var host:Npc=game.residents[StreetFolk.key(town,4)]
	var info:=StreetFolk.profile(id)
	var event:=StreetLife.last_memory(host,["served"],StreetFolk.key(town,slot-(slot%2)))
	if event.is_empty():
		return "%s是这条街上的%s。和%s%s常约在午后，今天我还没给他们上过茶。"%[info.name,info.job,info.bond,StreetFolk.profile(info.friend).name]
	# 记下真正上茶的青茅历日期。缺日期的旧记录不猜今天还是昨天。
	var today:=floori(game.day_time/MountainJourney.DAY)
	var days:=today-int(event.get("served_day",-1))
	var time:="先前"
	if event.has("served_day") and days>=0:
		time="今天午后" if days==0 else ("昨天午后" if days==1 else "前些日子")
	return time+"我"+event.text+"他们的私房话，你得问本人。"
