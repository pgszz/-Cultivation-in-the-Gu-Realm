class_name Keepsakes
extends RefCounted

## 一对亲友共用一条制作进度。只有制作者知道手上的活，亲友见面以前不能谈论成品。
## 不放进通用物品栏，不能拿来交易或反复刷好感。
const SECONDS:=8.0
const PREFERENCE:={
	"guyue":[0,1],"bai":[0,1],"xiong":[1,0],"s_trade":[0,1],
	"c_dijun":[1,0],"c_yuanyang":[0,1],"c_feishuang":[0,1],"c_wude":[1,0],
	"ge_camp":[0,1],"tianchuan":[0,1],"yueya":[0,0],
	"w_shalang":[1,0],"w_han":[0,1],"w_baoyue":[0,1],"w_juling":[1,0],
	"e_village":[0,1],"e_sail":[0,0],"e_xia":[1,0],"e_lantern":[0,1]
}
var plans:Dictionary={}
# 物件已经交接，只在眼前回放递出和接住。与日程共用暂停时钟，读档不重放。
var handovers:Dictionary={}

static func maker(p:WorldPerson) -> String:
	return p.resident_id if p.neighbor.slot%2==0 else p.neighbor.friend

static func is_maker(p:WorldPerson) -> bool:
	return not p.neighbor.is_empty() and p.neighbor.slot%2==0 and p.resident_id!=StreetLife.MASTER

func can_offer(p:WorldPerson) -> bool:
	if not is_maker(p) or plans.has(p.resident_id) or not p.conversation.has("keepsake"): return false
	if p.dead or p.hostile or p.social.affinity<0 or p.hp<p.max_hp*0.4: return false
	var other:WorldPerson=p.game.population.streets.friend_of(p)
	return other!=null and not StreetLife.knows_loss(p,other)

# 旧友来信里写过的要求，比原先的偏好更重要。只读本人实际收过的信。
func preference(p:WorldPerson) -> int:
	if p.game.population.streets.delivered.has(p.neighbor.friend):
		match p.resident_id:
			"neighbor_e_village_2": return 0
			"neighbor_ge_camp_0": return 1
			"neighbor_c_feishuang_2": return 0
			"neighbor_e_sail_0": return 1
			"neighbor_e_xia_2": return 1
	return PREFERENCE[p.neighbor.town][p.neighbor.slot/2]

func _begin(p:WorldPerson,choice:int,asked:bool) -> Array:
	var own:=choice==-1
	if own: choice=preference(p)
	var plan:={"choice":choice,"own":own,"progress":0.0,"day":-1}
	plans[p.resident_id]=plan
	var design:Array=KeepsakeStories.pair(p.neighbor)[choice+2]
	var friend:String=StreetFolk.profile(p.neighbor.friend).name
	var thought:="我想好了，给%s做%s。"%[friend,design[1]] if own else "听了你的主意，打算给%s做%s。"%[friend,design[1]]
	if not asked and not StreetLife.last_memory(p,["share"],p.neighbor.friend).is_empty():
		plan["thanks"]=true
		thought="%s上回拆了自己的绷带帮我。我想做%s，亲手送过去。"%[friend,design[1]]
	p.social.record(p,"promise",thought,"player" if asked else p.resident_id)
	return design

func suggest(p:WorldPerson,choice:int) -> String:
	var why:String=p.game.person_talk_blocker(p)
	if why!="": return why
	if not can_offer(p) or choice not in [-1,0,1]: return "我已经有主意了。"
	var old:=p.social.save_data(p)
	var design:=_begin(p,choice,true)
	if not p.game.save_game():
		plans.erase(p.resident_id)
		p.social.load_data(p,old)
		return "没能保存，刚才的主意先不作数。"
	var friend:String=StreetFolk.profile(p.neighbor.friend).name
	var prefix:="我倒是一直想试试做" if choice==-1 else "听你的，就做"
	return prefix+design[1]+"。做好以后，午后喝茶时我亲手交给"+friend+"。"

func design_for(p:WorldPerson) -> Array:
	if p.neighbor.is_empty() or plans.is_empty(): return []
	var id:=maker(p)
	if not plans.has(id): return []
	var state:Dictionary=plans[id]
	if id!=p.resident_id and state.day<0: return []
	return KeepsakeStories.pair(p.neighbor)[2+int(state.choice)]

func work(p:WorldPerson,other:WorldPerson,dt:float) -> void:
	if not is_maker(p) or other==null or not is_finite(dt) or dt<=0: return
	if p.dead or p.hostile or p.target!=null or p.flee_left>0 or p.impact.active or p.hurt_timer>0 or p.ice_trapped(): return
	if p.hp<p.max_hp*0.4 or p.arm_speed()<1 or StreetLife.knows_loss(p,other): return
	if StreetLife.period(p.game.population.day_clock)!=3 or p.route_index!=3 or p.position.distance_squared_to(p.route[3])>36: return
	var stops:Array=p.game.population.streets.stations[p.resident_id]
	if not p.game.service_available(stops[3]): return
	# 同伴亲自替我包扎过，即使从没遇见过玩家，也可以在上工后独自备一份谢礼。
	if not plans.has(p.resident_id):
		if not can_offer(p) and StreetLife.last_memory(p,["share"],other.resident_id).is_empty(): return
		_begin(p,-1,false)
	var state:Dictionary=plans[p.resident_id]
	if state.day>=0 or state.progress>=SECONDS: return
	var design:=design_for(p)
	p.activity=design[2]
	state.progress=minf(SECONDS,float(state.progress)+minf(dt,0.25))
	if state.progress>=SECONDS:
		p.social.record(p,"made","给%s的%s做好了，等见面交给对方。"%[other.npc_name,design[1]],other.resident_id)

func working(p:WorldPerson) -> bool:
	if not plans.has(p.resident_id): return false
	var state:Dictionary=plans[p.resident_id]
	return state.day<0 and state.progress<SECONDS and p.activity==design_for(p)[2]

func exchange(a:WorldPerson,b:WorldPerson) -> bool:
	if plans.is_empty() or not StreetLife.can_meet(a,b): return false
	var p:=a if a.neighbor.slot%2==0 else b
	var other:=b if p==a else a
	var status:Dictionary=plans.get(p.resident_id,{})
	if status.is_empty() or status.day>=0 or status.progress<SECONDS: return false
	if p.hostile or other.hostile or StreetLife.period(p.game.population.day_clock)!=2: return false
	if not p.game.service_available(StreetFolk.key(p.neighbor.town,4)): return false
	var design:=design_for(p)
	status.day=BasketOrders.today(p.game)
	if p.visible and other.visible and p.game.world.on_surface() and p.game.fog.can_see(p.position) and p.game.fog.can_see(other.position):
		handovers[p.resident_id]=NpcSocial.now(p)
	p.social.record(p,"given","亲手把%s交给%s。对方说「%s」"%[design[1],other.npc_name,design[4]],other.resident_id)
	other.social.record(other,"received","收下%s给的%s。对方说「%s」"%[p.npc_name,design[1],design[3]],p.resident_id)
	p.queue_redraw()
	other.queue_redraw()
	if p.visible and other.visible and p.game.bubbles.can_hear(p.game,p,other):
		p.game.add_log("%s把%s递给了%s。"%[p.npc_name,design[1],other.npc_name],UIStyle.GOLD)
	return true

# 见过下一面，制作者才会听到礼物后来派了什么用场。跳过几天也不会隔空补写回话。
func revisit(a:WorldPerson,b:WorldPerson) -> bool:
	if plans.is_empty() or not StreetLife.can_meet(a,b): return false
	var p:=a if a.neighbor.slot%2==0 else b
	var other:=b if p==a else a
	var status:Dictionary=plans.get(p.resident_id,{})
	if status.is_empty() or status.day<0 or status.has("return_day"): return false
	var today:=BasketOrders.today(p.game)
	if today<=status.day or p.hostile or other.hostile or StreetLife.period(p.game.population.day_clock)!=2: return false
	if not p.game.service_available(StreetFolk.key(p.neighbor.town,4)): return false
	var item:String=design_for(p)[1]
	var lines:Array=KeepsakeStories.LATER[item]
	status["return_day"]=today
	p.social.record(p,"revisit","又聊起了%s。%s说「%s」"%[item,other.npc_name,lines[1]],other.resident_id)
	other.social.record(other,"revisit","%s还惦记着%s。问我「%s」"%[p.npc_name,item,lines[0]],p.resident_id)
	return true

func later(p:WorldPerson) -> String:
	if plans.is_empty() or p.neighbor.is_empty(): return ""
	var status:Dictionary=plans.get(maker(p),{})
	if not status.has("return_day"): return ""
	var item:String=design_for(p)[1]
	var lines:Array=KeepsakeStories.LATER[item]
	if is_maker(p):
		return "后来又碰到%s，我问起%s。你猜怎么答的？『%s』"%[StreetFolk.profile(p.neighbor.friend).name,item,lines[1]]
	return lines[1]

func retell(p:WorldPerson) -> String:
	var answer:=later(p)
	if answer=="" or is_maker(p): return answer
	var question:String=KeepsakeStories.LATER[design_for(p)[1]][0]
	return "%s又问我，『%s』我说，『%s』"%[StreetFolk.profile(p.neighbor.friend).name,question,answer]

func noon(p:WorldPerson) -> String:
	if plans.is_empty() or p.neighbor.is_empty(): return ""
	var id:=maker(p)
	if not plans.has(id): return ""
	var today:=BasketOrders.today(p.game)
	if plans[id].get("return_day",-1)==today:
		return KeepsakeStories.LATER[design_for(p)[1]][0 if p.resident_id==id else 1]
	if plans[id].day!=today: return ""
	return design_for(p)[3 if p.resident_id==id else 4]

func account(p:WorldPerson) -> String:
	var design:=design_for(p)
	if design.is_empty(): return ""
	var status:Dictionary=plans[maker(p)]
	var who:String=StreetFolk.profile(p.neighbor.friend).name
	if status.day>=0:
		if is_maker(p): return "我把%s送给%s了。还记得那句话，『%s』"%[design[1],who,design[4]]
		return "%s把%s递给我时，说了句我一直记得的话。『%s』"%[who,design[1],design[3]]
	if status.progress>=SECONDS: return "%s做好了。午后见到%s再拿出来，你先替我保密。"%[design[1],who]
	if status.get("thanks",false): return "上回多亏%s停下来替我裹伤。我想亲手做%s，算是谢礼。"%[who,design[1]]
	return ("我自己拿的主意" if status.own else "上回听你的")+"，给"+who+"做"+design[1]+"。"+("还差几道工夫呢。" if status.progress>0 else "到"+p.route_names[3]+"就开工。")

# 带出门的包袱只跟着当前持有人，收礼之后不会同时出现在两人身上。
func carried(p:WorldPerson) -> String:
	if plans.is_empty() or p.neighbor.is_empty() or p.dead or p.hostile or p.impact.active or p.flee_left>0 or p.target!=null: return ""
	if p.animation.action!="idle" or p.ice_trapped() or LimbArt.missing(p.limbs): return ""
	var id:=maker(p)
	if not plans.has(id): return ""
	var state:Dictionary=plans[id]
	if state.progress<SECONDS or (p.resident_id==id)!=(state.day<0): return ""
	if state.day>=0 and BasketOrders.today(p.game)>state.day and not id.begins_with("neighbor_e_lantern_"): return ""
	return design_for(p)[1]

func restore(data:Variant) -> void:
	plans.clear()
	handovers.clear()
	if not data is Dictionary: return
	for id in data:
		if not id is String: continue
		var info:=StreetFolk.profile(id)
		if info.is_empty() or info.resident or info.slot%2!=0 or KeepsakeStories.pair(info).is_empty(): continue
		var raw:Variant=data[id]
		if not raw is Dictionary or typeof(raw.get("choice")) not in [TYPE_INT,TYPE_FLOAT]: continue
		# JSON 中整数也按浮点数读入。先统一数值类型，仍须拒绝小数与非法编号。
		if float(raw.choice) not in [0.0,1.0]: continue
		if typeof(raw.get("progress")) not in [TYPE_INT,TYPE_FLOAT] or typeof(raw.get("day")) not in [TYPE_INT,TYPE_FLOAT]: continue
		var progress:=float(raw.progress)
		var day:=float(raw.day)
		if not is_finite(progress) or progress<0 or progress>SECONDS or not is_finite(day) or day< -1 or day>=2147483647 or floor(day)!=day: continue
		if day>=0 and progress<SECONDS: continue
		plans[id]={"choice":int(raw.choice),"own":raw.get("own") is bool and raw.own,"progress":progress,"day":int(day)}
		if plans[id].own and raw.get("thanks") is bool and raw.thanks: plans[id]["thanks"]=true
		if day>=0 and typeof(raw.get("return_day")) in [TYPE_INT,TYPE_FLOAT]:
			var later_day:=float(raw.return_day)
			if is_finite(later_day) and later_day>day and later_day<2147483647 and floor(later_day)==later_day:
				plans[id]["return_day"]=int(later_day)
