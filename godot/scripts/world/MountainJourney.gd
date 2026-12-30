class_name MountainJourney
extends RefCounted

## 独立角色的青茅纪事。时间单位为实际游玩秒，原著事件间隔经过压缩。
const GROTTO := "希望蛊 · 地下溶洞"
const SECRET := "酒香 · 巨石缝隙"
const YUAN := "canon_fang_yuan"
const ZHENG := "canon_fang_zheng"
const BAI := "canon_bai_ning_bing"
const SHU := "canon_qing_shu"
const TIMES := [0,90,210,330,480,540,660,780,830,840]
const TITLES := ["花海分途","后山酒香","遗藏易主","狼潮将至","山道相逢","青木余声","血幕天华","生死绝境","寒意凝结","冰封青茅"]
const EAST := Vector2(816,1008)
const HILL := Vector2(1008,2448)
const PASS := Vector2(1520,1008)
const CAVE := Vector2(1200,336)
const REFUGE := Vector2(400,1776)
const INTERVENTIONS := {
	SHU:["示警 · 请青书带队避开东路","我会带人从药堂后面绕行。若在林间遇上白凝冰，别去追。"],
	BAI:["透露南麓近路 · 引他离开寨子","南麓还有一条道？有意思，就去竹坡看看。"],
	ZHENG:["告知寒潮 · 请方正疏散寨民","我去挨家敲门。让大家往西南走，避开竹坡！"]
}
var game:Node
var clock:=0.0
var dawn:=60.0
var stage:=0
var wine:="" # player / yuan / 空，原有 cave_gu_claimed 仍是唯一领取锁。
var choices:Dictionary={}
var duel:="" # clash / avoided / absent
var outcome:="" # ice / quiet
var center:=Vector2.ZERO
var trapped:=false
var records:Array[String]=[]
var orders:Dictionary={}
var incidents:Array=[]
var tide:=WolfTide.new()

static func house(id:String) -> Dictionary:
	for h in World.HOUSE_DATA:
		if h.id==id: return h
	return {}

static func surface_point(site:Dictionary) -> Vector2:
	return (Vector2(site.pos)+Vector2.ONE*0.5)*GameData.TILE

static func cave_target(main:Node) -> String:
	if not main.world.in_interior or main.waypoint_layer!=0: return ""
	var id:String=main.current_house_id
	if id=="spring_cave" and main.waypoint_name==GROTTO and not main.player.aperture.is_open():
		if main.waypoint==house(id).pos: return "月兰花海"
	if id=="flower_cave" and main.waypoint_name in [SECRET,house(id).name] and not main.cave_gu_claimed:
		if main.waypoint in [house(id).pos,house(id).pos+Vector2(0,40)]: return "枯藤酒香"
	return ""

static func stamp(value:float) -> String:
	var t:=maxi(0,int(value))
	return "%02d:%02d"%[t/60,t%60]

# 青茅历以开局日为元年正月初一，每月三十日。计时与天色、村民作息共用。
const DAY := 180.0
const START := 60.0
const MINUTES_PER_SECOND := 1440.0/DAY
const PERIODS := ["早晨","中午","傍晚","深夜"]
const PERIOD_STARTS := [6,11,17,22]
const SEASONS := ["春","夏","秋","冬"]

static func minute_of_day(absolute:float) -> float:
	return fposmod(absolute*MINUTES_PER_SECOND,1440.0)

static func period(absolute:float) -> String:
	var hour:=minute_of_day(absolute)/60.0
	for i in range(PERIODS.size()-1,-1,-1):
		if hour>=PERIOD_STARTS[i]: return PERIODS[i]
	return PERIODS[-1]

static func season(absolute:float) -> String:
	return SEASONS[floori(absolute/DAY/90.0)%4]

static func daylight_loss(absolute:float) -> float:
	var hour:=minute_of_day(absolute)/60.0
	return 1.0-smoothstep(4.75,7.75,hour)+smoothstep(17.0,21.0,hour)

static func village_awake(minutes:float) -> bool:
	return minutes>=360.0 and minutes<1080.0

static func moon_up(absolute:float) -> bool:
	var minute:=minute_of_day(absolute)
	return minute<360.0 or minute>=1080.0

static func calendar(value:float,origin:float=START) -> String:
	var minute:=floori((origin+maxf(value,0))*MINUTES_PER_SECOND)
	var day:=minute/1440
	return "%d年%02d月%02d日  %02d:%02d"%[day/360+1,day/30%12+1,day%30+1,minute/60%24,minute%60]

func date_at(value:float) -> String:
	return calendar(value,dawn)

func sync_clock() -> void:
	game.day_time=dawn+clock
	game.population.day_clock=minute_of_day(game.day_time)
	game.weather.sync(game)

func due(index:int) -> float:
	return TIMES[index]+(60 if wine=="player" and index>=3 else 0)

func alive(id:String) -> bool:
	var p:WorldPerson=game.population.actors.get(id)
	return is_instance_valid(p) and not p.dead

func destination() -> Vector2:
	return HILL if choices.has(BAI) else EAST

func line_name() -> String:
	if outcome=="quiet" or (outcome=="" and not alive(BAI)): return "雪止"
	if outcome=="ice" and center.distance_to(destination())>=IceBloom.RADIUS: return "风雪改道"
	if choices.has(BAI): return "南麓飞雪"
	if choices.has(ZHENG): return "空巷"
	if choices.has(SHU) and alive(SHU): return "青木犹在"
	if tide.count("breach")>0: return "山口失守"
	if not alive(YUAN) and stage<3: return "后山断踪"
	if not alive(ZHENG) and stage>=6: return "音讯断绝"
	if not alive(SHU) and duel!="clash" and stage<6: return "巡队失首"
	if tide.count("player")>0: return "并肩守寨"
	if wine=="player": return "酒香断处"
	if not alive(YUAN) or not alive(ZHENG) or (not alive(SHU) and duel!="clash") or duel=="absent": return "人事已非"
	return "青茅旧事"

func title_at(i:int) -> String:
	if i<=stage:
		if i==9: return headline()
		if i==5 and duel in ["avoided","absent"]: return "巡队回山"
		if i==4 and (choices.has(SHU) or _lost_before(SHU,i) or _lost_before(BAI,i)): return "山道无战"
		if i==7 and _lost_before(BAI,i): return "血幕余波"
		if i==8 and _lost_before(BAI,i): return "寒意消散"
		if i==2 and wine in ["","late"]: return "遗藏未取"
		return TITLES[i]
	if i==2 and wine=="" and not alive(YUAN): return "遗藏未取"
	if not alive(BAI) and outcome!="ice":
		if i==7: return "血幕余波"
		if i==8: return "寒意消散"
		if i==9: return "风雪未至"
	if i in [4,5] and (not alive(BAI) or not alive(SHU) or choices.has(SHU)): return "山道无战" if i==4 else "巡队回山"
	if i==9 and choices.has(BAI) and (outcome=="" or center.distance_to(HILL)<IceBloom.RADIUS): return "南麓冰川"
	return TITLES[i]

func _lost_before(id:String,i:int) -> bool:
	for item in incidents:
		if item.id==id: return int(item.stage)<i
	return false

func forecast(i:int) -> String:
	if i in [1,2] and not alive(YUAN): return "方源已经身故，无法再去后山取酒虫。"
	if i in [4,5] and (not alive(BAI) or not alive(SHU)): return "交手的一方已经身故，山道对决取消。"
	if i in [4,5] and choices.has(SHU): return "青书接到示警，会带队绕过东山道。"
	if i>=7 and not alive(BAI): return "白凝冰已经身故。没有寒潮和冰川，山中人的行程会继续。"
	if i==9 and not alive(YUAN): return "若寒潮照常到来，方源也不会再困在冰隙中。"
	if i==9 and choices.has(BAI): return "白凝冰已得知南路，寒潮可能转往南麓。"
	return "按眼下的行程推算。山中人的去向、生死和你的行动，都会影响届时的结果。"

func headline() -> String:
	if stage==9: return "风雪未至" if outcome=="quiet" else ("南麓冰川" if center.distance_to(HILL)<IceBloom.RADIUS else TITLES[9])
	return title_at(stage)

func ice_place() -> String:
	var point:=ice_center() if stage>=8 else destination()
	if point.distance_to(HILL)<240: return "南麓竹坡"
	if point.distance_to(EAST)<240: return "古月东街"
	return "山道途中"

func save_data() -> Dictionary:
	return {"clock":floorf(clock*1000.0)/1000.0,"dawn":dawn,"stage":stage,"wine":wine,"choices":choices.duplicate(),"duel":duel,
		"outcome":outcome,"center":[center.x,center.y],"trapped":trapped,"records":records.duplicate(),"tide":tide.save_data(),
		"incidents":incidents.duplicate(true),"walls":game.world.walls.save_data()}

static func valid(data:Variant) -> bool:
	if not data is Dictionary: return false
	for key in ["clock","stage"]:
		if typeof(data.get(key)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(data[key]): return false
	if data.stage!=int(data.stage) or data.stage<0 or data.stage>=TIMES.size(): return false
	if data.get("wine") not in ["","yuan","player","late"] or data.get("duel") not in ["","clash","avoided","absent"]: return false
	if data.get("outcome") not in ["","ice","quiet"] or not data.get("trapped") is bool: return false
	if (data.stage==9)!=(data.outcome!="") or (data.trapped and data.outcome!="ice"): return false
	if (data.stage>=5)!=(data.duel!="") or (data.wine=="yuan" and data.stage<2): return false
	var index:=int(data.stage)
	var shift:=60 if data.wine=="player" else 0
	if data.clock>1.0e11 or not WolfTide._number(data.get("dawn",START),DAY): return false
	if data.has("walls") and not SettlementWalls.valid(data.walls): return false
	var seen:Dictionary={}
	var last_time:=-1.0
	if not data.get("incidents",[]) is Array: return false
	for entry in data.get("incidents",[]):
		if not entry is Dictionary or not entry.get("id") is String or not event_person(entry.id) or seen.has(entry.id): return false
		if entry.get("cause") not in ["player","other","duel","ice"]: return false
		if not WolfTide._number(entry.get("time"),data.clock,last_time) or entry.time<0: return false
		if not WolfTide._number(entry.get("stage"),index) or int(entry.stage)!=entry.stage: return false
		var n:=int(entry.stage)
		if entry.time<TIMES[n]+(shift if n>=3 else 0): return false
		if n<9 and entry.time>=TIMES[n+1]+(shift if n>=2 else 0): return false
		if entry.cause=="duel" and (entry.id!=SHU or n!=5 or data.duel!="clash"): return false
		if entry.cause=="ice" and (entry.id!=BAI or n!=9 or data.outcome!="ice"): return false
		if entry.id==BAI and data.outcome=="ice" and entry.cause!="ice": return false
		if entry.id==SHU and data.duel=="clash" and entry.cause!="duel": return false
		if entry.id==YUAN and (data.trapped or (data.wine=="yuan" and n<2)): return false
		seen[entry.id]=true
		last_time=entry.time
	if data.has("tide") and not WolfTide.valid(data.tide,data.clock-TIMES[3]-shift): return false
	if data.clock<TIMES[index]+(shift if index>=3 else 0): return false
	if index<9 and data.clock>=TIMES[index+1]+(shift if index>=2 else 0): return false
	if data.wine=="late" and index<2: return false
	if not data.get("choices") is Dictionary or not data.get("records") is Array or data.records.size()!=index+1: return false
	for key in data.choices:
		if not INTERVENTIONS.has(key) or data.choices[key]!=true or index<(3 if key==SHU else 6): return false
	for entry in data.records:
		if not entry is String or entry.length()>512: return false
	if not data.get("center") is Array or data.center.size()!=2: return false
	for value in data.center:
		if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(value): return false
	if data.outcome=="ice" and not TerrainLayers.bounds(0).has_point(Vector2(data.center[0],data.center[1])): return false
	return true

func restore(main:Node,data:Dictionary,legacy_time:float=START) -> void:
	game=main
	# 无纪事旧档沿用原先的日内时刻，既有纪事统一以开局日 08:00 为起点。
	dawn=float(data.get("dawn",fposmod(legacy_time,DAY) if data.is_empty() else START))
	clock=float(data.get("clock",0))
	stage=int(data.get("stage",0))
	wine=data.get("wine","player" if game.cave_gu_claimed else "")
	if wine!="": game.cave_gu_claimed=true
	choices=data.get("choices",{}).duplicate()
	duel=data.get("duel","")
	outcome=data.get("outcome","")
	trapped=data.get("trapped",false)
	var point:Array=data.get("center",[0,0])
	center=Vector2(point[0],point[1])
	records.assign(data.get("records",["古月一族举行开窍大典。方源和方正自此走上不同的路。你的资质与际遇，另有来处。"]))
	incidents=data.get("incidents",[]).duplicate(true)
	sync_clock()
	game.world.walls.restore(data.get("walls",{}))
	tide.restore(game,data.get("tide",{}),clock-due(3))
	plan()

func intervention(person:Npc) -> String:
	var id:=person.resident_id
	if not INTERVENTIONS.has(id) or choices.has(id) or not alive(BAI): return ""
	if (id==SHU and stage==3) or (id!=SHU and stage==6):
		if game.population.actors.get(id)==person and game.person_talk_blocker(person)=="": return INTERVENTIONS[id][0]
	return ""

func intervene(person:Npc) -> String:
	if not game.running or game.player.dead or intervention(person)=="": return "此刻已无法改变这段行程。"
	var id:=person.resident_id
	var history:=person.social.history.duplicate(true)
	choices[id]=true
	person.social.record(person,"chronicle",INTERVENTIONS[id][0],"player")
	if not game.save_game():
		person.social.history.assign(history)
		choices.erase(id)
		return "消息没能送出，稍后再试。"
	plan()
	game.add_log("世界线 · "+line_name()+"　按 L 查看变化。",UIStyle.JADE)
	return INTERVENTIONS[id][1]

func _send(id:String,point:Vector2,place:String,act:String,speech:String) -> void:
	if not alive(id): return
	orders[id]={"point":game.population.walkable_position(point),"place":place,"act":act,"speech":speech}
	var p:WorldPerson=game.population.actors[id]
	if p.path_goal!=orders[id].point:
		p.path.clear()
		p.replan_left=0
	if not game.population.valid_target(p,p.target) and not p.impact.active: p.activity=act

static func event_person(id:Variant) -> bool:
	return id in [YUAN,ZHENG,BAI,SHU] or id in WolfTide.GUARDS or id in ["guyue_civil_0","guyue_civil_1","guyue_civil_2","guyue_civil_3"]

func record_loss(id:String,cause:String) -> void:
	if not event_person(id) or alive(id): return
	for item in incidents:
		if item.id==id: return
	var entry:={"id":id,"cause":cause,"time":floorf(clock*1000.0)/1000.0,"stage":stage}
	incidents.append(entry)
	if cause in ["duel","ice"]: return
	plan()
	game.add_log("变故 · "+loss_title(entry)+"　按 L 查看影响。",UIStyle.RED)

func loss_title(entry:Dictionary) -> String:
	var person:WorldPerson=game.population.actors[entry.id]
	var who:=person.npc_name
	match entry.cause:
		"duel": return "青书化树"
		"ice": return "绝体自爆"
		"player": return "你击杀了"+who
	return who+"身亡"

func loss_detail(entry:Dictionary) -> String:
	var n:=int(entry.stage)
	if entry.cause=="ice": return "北冥冰魄体爆发，山中留下冰川。"
	if entry.cause=="duel": return "木魅蛊反噬，巡队失去领队。白凝冰重伤退去。"
	if n>=9: return "本卷山事已了。此人不再出行或交易，已发生的事仍留在纪事中。"
	match entry.id:
		YUAN:
			return ("后山断踪。方源再也无法取得酒虫。若方正还在，他会去洞口查访，直至狼潮。 " if n<2 else "旧日遗藏的归属不变。")+"冰隙中将少一个人。"
		BAI:
			return ("山道约战取消，青书若还在便改往药堂。 " if n<5 else "先前的山道战果保留。")+"寒潮止息，冰爆与冰隙囚困都不会发生。"
		SHU:
			return ("巡队失首。方正若还在，狼潮期间会折返药堂，东路不再发生木魅之战。" if n<5 else "西南山道失去接应伤者的人。")
		ZHENG:
			if choices.has(ZHENG): return "口信已经送出，寨民会自行前往西南山道避寒。"
			return "传讯中断。若寒潮逼近，仅西巷两户中还活着的寨民会自发撤离。"
	if entry.id in WolfTide.GUARDS: return "东门少了一名巡卫，已记战功保留，无人顶替。" if n<6 else "巡卫不会再归队，守寨的旧战功仍留在榜上。"
	return "避难的队伍里少了一名乡亲，撤离和冻伤都只计在世的寨民。"

func plan() -> void:
	orders.clear()
	if not game.population.initialized: return
	var safe:bool=choices.has(SHU) or not alive(BAI)
	var south:bool=choices.has(BAI)
	var spot:=destination()
	var place:="南麓竹坡" if south else "古月东街"
	if not alive(YUAN) and stage<3:
		_send(ZHENG,CAVE,"巨石缝隙","查访兄长行踪","洞里的脚印断了。还有谁见过他？")
	if stage==0:
		_send(YUAN,Vector2(736,656),"溶洞口","独自离开花海","大典已过，旁人的评语，听过也就罢了。")
		if alive(YUAN): _send(ZHENG,Vector2(720,1296),"学堂外","等候入学","族长叫我过去。我还没想好，该怎么跟哥哥说。")
		return
	if stage<6:
		if stage==1 and wine=="":
			_send(YUAN,CAVE,"巨石缝隙","循酒香进山","这阵风从瀑布那边来。借过。")
		elif stage<=2:
			if wine=="player":
				_send(YUAN,Vector2(704,944),"古月商铺","另寻酒虫消息","枯藤下只剩一只空坛。看来有人比我早。")
			else:
				_send(YUAN,Vector2(400,1168),"竹楼外","闭门潜修","今夜还有些事，恕不奉陪。")
		else:
			_send(YUAN,Vector2(1184,784),"后山岔口","避开狼群","风里有血腥气。再迟些，连这条路也走不通了。")
		_send(BAI,PASS if stage<5 else EAST,"东山道" if stage<5 else "古月东街","循声寻战" if stage<5 else "退离山道","山下的动静，隔着整条山岭都听得见。")
		if stage>=3:
			tide.orders()
			if safe or stage==5:
				_send(SHU,Vector2(336,944),"古月药堂","引队绕行" if safe else "收拢队伍","让伤员走在中间。我留下来照应。")
			else:
				_send(SHU,PASS+Vector2(-48,0),"东山道","以木魅迎战" if stage==4 else "领队巡山","有人从白家方向过来。我带队去东路，你当心。")
			if not alive(SHU) and duel!="clash":
				_send(ZHENG,Vector2(336,976),"古月药堂","接回伤员","青书没能回来，我得先把人送回药堂。")
			else: _send(ZHENG,Vector2(480,784) if safe or stage==5 else Vector2(1232,1008),"祠堂外" if safe or stage==5 else "山道哨口","守望归人" if stage==5 else "远处警戒","我在路口守着。组里的人还没有全回来。")
		return
	if not alive(ZHENG) and not choices.has(ZHENG) and stage>=7 and (alive(BAI) or outcome=="ice"):
		for i in 2:
			_send("guyue_civil_"+str(i),REFUGE+Vector2(i*48,0),"西南山道","结伴避寒","没等到传信的人。隔壁的，快跟紧了！")
	if choices.has(ZHENG):
		for i in 4:
			_send("guyue_civil_"+str(i),REFUGE+Vector2(i*48,0),"西南山道","随方正避寒" if alive(ZHENG) else "依口信避寒","寨子里起了白霜，先走为好。")
	if stage==9:
		if trapped and alive(YUAN): _send(YUAN,game.population.actors[YUAN].position,"冰隙","困在冰隙中","头顶的冰还在开裂。留给我的时间不多了。")
		if choices.has(ZHENG): _send(ZHENG,REFUGE+Vector2(48,64),"西南山道","清点避难者","还有谁没出来？再数一遍。")
		if alive(SHU): _send(SHU,REFUGE+Vector2(-48,0),"西南山道","照料伤者","把干布递给我。还有人冻伤了手。")
		return
	_send(BAI,spot,place,"凝聚寒气" if stage==8 else ("赶赴竹坡" if south else "身陷血幕"),"这股寒意，从骨头里往外透。也好，终于有点意思了。")
	_send(YUAN,spot+Vector2(-64,32),place,"寻找血幕破绽" if stage==6 else "寻求脱身之机","血幕封住了山路。总得先找个能容身的地方。")
	_send(ZHENG,REFUGE if choices.has(ZHENG) else Vector2(400,1584),"西南山道" if choices.has(ZHENG) else "寨外荒坡","引寨民撤离" if choices.has(ZHENG) else "流落寨外","若还有人留在寨里，现在就得通知他们。")
	_send(SHU,REFUGE+Vector2(-48,0),"西南山道","接应伤员","我在这里接应，你也小心。")

func _fall(id:String,reason:String) -> void:
	if not alive(id): return
	var p:WorldPerson=game.population.actors[id]
	p.ensure_possessions()
	p.take_wound(p.max_hp)
	p.dead=true
	p.impact.clear()
	p.target=null
	p.cancel_attack()
	p.activity="已死亡"
	p.animation.play("death",p.facing)
	p.social.record(p,"death",reason)
	record_loss(id,"duel" if id==SHU else "ice")
	p.queue_redraw()

func _event() -> String:
	match stage:
		1:
			if not alive(YUAN): return "巨石支瀑旁传来酒香。方源已经身故，山道上空无一人。"
			return "方源动身往后山寻酒虫。支瀑下的巨石被水流冲出一道窄缝。" if wine=="" else "枯藤间的酒虫早已被你取走。方源转向古月商铺打听消息。"
		2:
			if wine=="player": return "你先一步取走酒虫。狼潮及以后的山事推迟四个时辰（游玩一分钟）。"
			if not alive(YUAN): return "方源已经身故。密洞里的遗藏仍然无人问津。"
			if game.population.actors[YUAN].position.distance_to(CAVE)>128: return "方源未能如期抵达密洞。枯藤间的酒香仍未散去。"
			wine="yuan"
			game.cave_gu_claimed=true
			if game.current_house_id=="flower_cave": game.world.interior.queue_redraw()
			game.population.actors[YUAN].social.record(game.population.actors[YUAN],"chronicle","在后山寻得酒虫。")
			return "方源循着酒香寻得酒虫。雨水冲淡了枯藤旁的足印，密洞的机缘已有归属。"
		3: return "狼潮逼近，巡山队开始封路。东路来人，哨声一声急过一声。" if alive(BAI) else "狼潮逼近，白家天才已经身故，东路没有传来他的消息。"
		4:
			if choices.has(SHU) and alive(SHU): return "听过你的示警，青书带队改走药堂后路，东山道只剩风声。"
			if not alive(BAI) or not alive(SHU): return "山道上少了一人，原本的对决没有发生。"
			return "两队在东路逼近。青书准备催动木魅蛊，树林里传来枝节拔高的声音。"
		5:
			if alive(SHU) and alive(BAI) and not choices.has(SHU) and game.population.actors[SHU].position.distance_to(game.population.actors[BAI].position)<180:
				duel="clash"
				_fall(SHU,"催动木魅过度，化树而亡。")
				var bai:WorldPerson=game.population.actors[BAI]
				bai.take_wound(minf(56,bai.hp-1))
				bai.social.record(bai,"chronicle","与青书交手，重伤退去。")
				return "青书过度催动木魅蛊，身躯化树，没能归寨。白凝冰身负重伤，退出山道。"
			duel="avoided" if choices.has(SHU) and alive(SHU) else "absent"
			return "药堂传来报平安的口信，青书仍在照应伤员。" if duel=="avoided" else "双方没能在山道交锋。巡山队收拢人手，陆续撤回古月寨。"
		6: return "血幕笼罩山头，天鹤上人与古月一代的争斗波及山寨。东街有人开始往外逃。"
		7:
			if not alive(BAI): return "血幕下的争斗还在继续，白凝冰早已身故。"
			return "竹坡上的草叶开始结霜。白凝冰循你指出的南路而去。" if choices.has(BAI) else "古月寨的风声忽然静了。白凝冰的北冥冰魄体已逼近极限。"
		8: return "白凝冰周身的水汽凝成细小的冰棱。十息之内，寒潮将至。" if alive(BAI) else "身负绝体之人已不在，风里没有一丝寒气。"
		9:
			if not alive(BAI):
				outcome="quiet"
				return "白凝冰早已身故，冰爆没有发生。山中仍能听见溪水声。"
			center=game.population.actors[BAI].position
			outcome="ice"
			trapped=alive(YUAN) and game.population.actors[YUAN].position.distance_to(center)<IceBloom.RADIUS
			_fall(BAI,"北冥冰魄体自爆，意识消散。")
			if game.world.on_surface() and game.player.position.distance_to(center)<860:
				game.shake=maxf(game.shake,8.0)
				game._play_tone(88,0.6,0.17)
			var text:="白凝冰自爆，意识消散。寒潮沿山势铺开，凝作冰川。"
			if trapped: text+="方源被困在留给他的冰隙里。"
			elif alive(YUAN): text+="方源身在冰川之外。"
			var hurt:=0
			for i in 4:
				var civilian:WorldPerson=game.population.actors.get("guyue_civil_"+str(i))
				if civilian==null or civilian.dead or civilian.position.distance_to(center)>IceBloom.RADIUS: continue
				civilian.take_wound(minf(24.0,civilian.hp-1.0))
				civilian.social.record(civilian,"chronicle","撤离不及，被山中寒潮冻伤。")
				hurt+=1
			if choices.has(ZHENG): text+="寨民已接到方正的撤离消息。"
			elif not alive(ZHENG):
				text+="方正的口信没能送达。"
				if alive("guyue_civil_0") or alive("guyue_civil_1"): text+="西巷幸存的寨民自行避寒。"
			if hurt>0: text+="有 %d 名寨民未及撤出，被寒潮冻伤。"%hurt
			elif choices.has(ZHENG): text+="无人冻伤。"
			return text
	return ""

func tick(delta:float) -> void:
	if not game.running or game.paused or game.player.dead or not is_finite(delta) or delta<=0: return
	# 每个节点先走完上一段路，再按实际位置结算。跨帧时人物和山闻共用同一时钟。
	var end:=clock+delta
	var changed:=false
	while clock<end:
		if stage<9 and orders.has(BAI) and not alive(BAI): plan()
		var until:=minf(end,clock+0.25)
		if stage<9: until=minf(until,due(stage+1))
		if tide.running() and tide.next_in()>0: until=minf(until,clock+tide.next_in())
		var dt:=until-clock
		game.population.day_clock=minute_of_day(dawn+until)
		game.population.tick(dt)
		if tide.tick(dt): changed=true
		if game.player.dead: return
		clock=until
		sync_clock()
		if stage<9 and clock>=due(stage+1):
			stage+=1
			var message:=_event()
			records.append(message)
			plan()
			game.add_log(date_at(clock)+" · "+headline()+"　"+message,UIStyle.GOLD)
			if stage==8 and alive(BAI) and game.world.on_surface() and game.fog.can_see(game.population.actors[BAI].position):
				game._play_tone(680,0.35,0.08)
			changed=true
		if tide.dispatch(): changed=true
	if changed: game.save_game()

func ice_age() -> float:
	if outcome=="ice" or (stage==8 and alive(BAI)): return clock-due(9)
	return -INF

func ice_center() -> Vector2:
	if stage==8 and alive(BAI): return game.population.actors[BAI].position
	return center

func ice_speed(point:Vector2) -> float:
	if outcome!="ice" or not game.world.on_surface(): return 1.0
	var age:=ice_age()
	var radius:=IceBloom.RADIUS*(1.0-pow(1.0-clampf(age/1.6,0.0,1.0),2.4))
	if point.distance_squared_to(center)>radius*radius: return 1.0
	return 0.55 if age<8 else 0.85
