class_name StreetLife
extends RefCounted

## 行程只引用真实的街巷、门前空地与同伴。与旧商队共用碰撞和全局时钟。
const ROAD:=[["atelier","post","tea","atelier","post","tea"],["post","tea","tea","atelier","atelier","post"],
	["tea","post","tea","tea","post","atelier"],["post","atelier","tea","post","atelier","tea"]]
const MASTER:="neighbor_guyue_0"
const PUPIL:="neighbor_guyue_1"
const LESSON_TIME:=14.0
const OUTING:=["送货到驿舍","帮工收尾","到驿站取信","沿街巡守"]
const DAY:=[300,445,690,920,1100,1250]
var game:Node
var grids:Dictionary={}
var districts:Dictionary={}
var stations:Dictionary={}
var elapsed:Dictionary={}
var mail:Dictionary={}
var lesson:=0.0
var advice:=""
var orders:=BasketOrders.new()
var keepsakes:=Keepsakes.new()
var people_by_name:Dictionary={}
var delivered:Dictionary={}
## 送达记录属于驿站，寄件人只有见到收件人或听玩家捎回口信才会知道。
var confirmed:Dictionary={}

func reset() -> void:
	grids.clear()
	districts.clear()
	stations.clear()
	elapsed.clear()
	mail.clear()
	delivered.clear()
	confirmed.clear()
	people_by_name.clear()
	lesson=0
	advice=""
	orders=BasketOrders.new()
	keepsakes=Keepsakes.new()

func definitions() -> Array[Dictionary]:
	var list:Array[Dictionary]=[]
	for town:String in StreetFolk.LIST:
		var base:=StreetFolk.district(town)
		var anchor:Vector2i=TravelSettlements.VILLAGE_STREETS[town][1] if TravelSettlements.VILLAGE_STREETS.has(town) else FiveRegions.destination(town)
		districts[town]=Rect2i(anchor-Vector2i(26,24),Vector2i(53,52))
		for i in 4:
			var id:=StreetFolk.key(town,i)
			var data:=StreetFolk.profile(id)
			people_by_name[data.name]=id
			var route:Array[Vector2]=[]
			var names:Array[String]=[]
			var stops:Array[String]=[]
			for j in ROAD[i].size():
				var door:=TravelSettlements.near_service(town,ROAD[i][j])
				var shift:=Vector2(32*(i-2),96 if i<2 else 128)
				if j==3 and i<2:
					# 古月作坊紧挨河岸，给玩家留出工位前的一整格干地。
					shift=Vector2(-64 if i==0 else 64,32 if town=="guyue" else 64)
				if j==2: shift=Vector2([-64,-32,32,64][i],96 if i<2 else 128)
				# 古月药堂的飞檐伸到茶楼门前。两桌挪到东边空场，避开药堂屋顶和茶楼的进出路。
				if j==2 and town=="guyue": shift+=Vector2(192,0)
				if j==0: shift=Vector2(64 if i%2 else -64,96 if i<2 else 128)
				# 听潮港的鱼市在茶楼正南。把两桌留在檐下，避开鱼市屋脊和门前进出路。
				if town=="e_lantern":
					if j==2: shift=Vector2([-96,-64,64,96][i],64)
					if j==0 and i==1: shift=Vector2(128,0) # 回到鱼市东边的空地，不站在晾网和摊棚后
				# 给出入口让道。街中心的老客栈和老商铺也参与日常行程。
				if not door.village and j in [0,5]:
					door=TravelSettlements.near_service(town,["inn","shop","clinic","inn"][(i+int(j==5))%4])
				route.append(door.pos+shift)
				names.append(String(door.name).get_slice(" · ",1))
				stops.append(door.id)
			stations[id]=stops
			list.append({"id":id,"name":data.name,"clan":town,"faction":base,"role":"guard" if i==3 else "villager",
				"appearance":data.look,"route":route,"stops":names,"index":0,"wait":0})
	return list

# 南疆的商路网格已包含三寨和山货街。其余街区只建立覆盖本地连续道路的网格。
func grid(town:String) -> AStarGrid2D:
	if grids.has(town): return grids[town]
	var pop:PopulationSystem=game.population
	if not districts.has(town) or pop.ROUTE_BOUNDS.encloses(districts[town]): return pop.navigation
	var local:=AStarGrid2D.new()
	local.region=districts[town]
	local.cell_size=Vector2(32,32)
	local.offset=Vector2(16,16)
	local.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
	local.update()
	var region:=local.region
	var world:World=game.world
	for y in range(region.position.y,region.end.y):
		for x in range(region.position.x,region.end.x):
			var cell:=Vector2i(x,y)
			var idx:=GameData.surface_index(x,y)
			local.set_point_solid(cell,world.is_solid_tile(world.map[idx]))
			if not world.road_tiles.has(idx): local.set_point_weight_scale(cell,2.1)
	grids[town]=local
	for h in World.HOUSE_DATA:
		if region.grow(4).has_point(TerrainLayers.cell_at(h.pos)):
			refresh(local,Rect2(h.pos-Vector2(96,96),Vector2(192,192)))
	return local

func refresh(local:AStarGrid2D,rect:Rect2) -> void:
	var corner:=TerrainLayers.cell_at(rect.position)
	var range_box:=Rect2i(corner,TerrainLayers.cell_at(rect.end)-corner+Vector2i.ONE).intersection(local.region)
	for y in range(range_box.position.y,range_box.end.y):
		for x in range(range_box.position.x,range_box.end.x):
			var cell:=Vector2i(x,y)
			local.set_point_solid(cell,game.population.outdoor_blocked(TerrainLayers.center(cell)))

func time_step(p:WorldPerson,dt:float) -> float:
	if game.world.on_surface() and (p.visible or p.impact.active or p.target!=null or p.position.distance_squared_to(game.player.position)<810000):
		var accumulated:=float(elapsed.get(p.resident_id,0))
		elapsed.erase(p.resident_id)
		if dt+accumulated>0.25: elapsed[p.resident_id]=dt+accumulated-0.25
		return minf(dt+accumulated,0.25)
	var total:=float(elapsed.get(p.resident_id,0.0))+dt
	if total<0.20:
		elapsed[p.resident_id]=total
		return 0.0
	# 旅历每次至多推进 0.25 秒，长帧多出的余数留待下一次，不能裁掉。
	if total>0.25: elapsed[p.resident_id]=total-0.25
	else: elapsed.erase(p.resident_id)
	return minf(total,0.25)

static func period(minutes:float) -> int:
	if minutes<DAY[0] or minutes>=DAY[5]: return 0
	if minutes<DAY[1]: return 1
	if minutes<DAY[2]: return 3
	if minutes<DAY[3]: return 2
	if minutes<DAY[4]: return 4
	return 5

static func last_memory(person:Npc,kinds:Array,other:String="") -> Dictionary:
	var past:=person.social.history
	for n in range(past.size()-1,-1,-1):
		var event:Dictionary=past[n]
		if event.kind in kinds and (other.is_empty() or event.actor==other): return event
	return {}

static func mood(person:Npc) -> String:
	if person.dead: return "已故"
	if person.hostile: return "愤怒"
	if person.hp<person.max_hp*0.5: return "虚弱"
	if person is WorldPerson and (person.flee_left>0 or person.target!=null): return "戒备"
	var memory:=last_memory(person,["loss","found","theft","care","gift","post","rescue","witness","visit","share","gratitude"])
	if not memory.is_empty() and NpcSocial.now(person)-float(memory.time)<MountainJourney.DAY*2:
		return {"found":"悲痛","loss":"伤怀","theft":"怀疑","care":"感激","gift":"欣喜","post":"安心","rescue":"牵挂","witness":"不安","visit":"愉快","share":"感激","gratitude":"感激"}[memory.kind]
	if person.hp<person.max_hp: return "疲倦"
	if person.social.affinity>=30: return "亲切"
	if person.social.affinity<0: return "疏离"
	return "平静"

func friend_of(person:WorldPerson) -> WorldPerson:
	return game.population.actors.get(person.neighbor.get("friend",""))

# 先找同伴所在一侧的退路。不会穿过威胁去追人，也不把隔墙的遇袭者当成已知目标。
func retreat(p:WorldPerson,away:Vector2,dt:float) -> bool:
	var friend:=friend_of(p)
	if friend==null or friend.dead or friend.ice_trapped() or friend.position.distance_to(p.position)>240: return false
	if not game.population.clear_line(p.position,friend.position): return false
	var side:=friend.position-p.position
	if side.length()>55 and side.normalized().dot(away)>0.45:
		p.activity="往"+friend.npc_name+"身边撤"
		game.population.navigate(p,friend.position,dt,1.6)
		return true
	if side.length()<=55 and p.visible and game.social_time>=game.bubbles.next_at and game.player.position.distance_to(p.position)<250:
		var line:="快走，别落下！"
		if p.resident_id==MASTER: line="阿箬，松手！篓子不要了。"
		elif p.resident_id==PUPIL: line="师父，抓住我的袖子！"
		game.bubbles._say(game,p,line)
	return false

func _aid(person:WorldPerson,friend:WorldPerson,dt:float) -> bool:
	if friend==null or friend.dead or friend.hp>=friend.max_hp: return false
	if not friend.is_bleeding() and friend.hp>friend.max_hp*0.7: return false
	if person.arm_speed()<=0 or person.hp<person.max_hp*0.4 or friend.target!=null or friend.flee_left>0: return false
	if person.position.distance_squared_to(friend.position)>580.0*580.0: return false
	person.ensure_possessions()
	if int(person.carried_items.get("bandage",0))<=0: return false
	var memory:=last_memory(person,["rescue"],friend.resident_id)
	if not memory.is_empty() and NpcSocial.now(person)-float(memory.time)<90: return false
	if not game.population.clear_line(person.position,friend.position): return false
	person.activity="赶去照应"+friend.npc_name
	if person.position.distance_to(friend.position)>50:
		game.population.navigate(person,friend.position,dt,1.45)
		return true
	person.facing=(friend.position-person.position).angle()
	var healed:=friend.dress_wound()
	if healed<=0: return false
	person.carried_items.bandage-=1
	if person.carried_items.bandage<=0: person.carried_items.erase("bandage")
	person.social.record(person,"rescue","用了随身的一条绷带，替%s包扎。"%friend.npc_name,friend.resident_id)
	friend.social.record(friend,"share","%s替我包扎了伤口，恢复 %.0f 气血。"%[person.npc_name,healed],person.resident_id)
	if person.visible:
		game.fx.text(friend.position.x-50,friend.position.y-54,"包扎 +%.0f"%healed,UIStyle.JADE)
		game.add_log("%s拆开随身绷带，替%s裹好伤口。"%[person.npc_name,friend.npc_name],UIStyle.JADE)
	return true

static func can_meet(person:WorldPerson,other:WorldPerson) -> bool:
	if other==null or person.neighbor.get("friend","")!=other.resident_id: return false
	if person.route_index!=2 or other.route_index!=2 or person.position.distance_squared_to(other.position)>58*58: return false
	for who:WorldPerson in [person,other]:
		if who.dead or who.flee_left>0 or who.target!=null or who.impact.active or who.ice_trapped() or who.hurt_timer>0 or who.hp<who.max_hp*0.4: return false
		if who.position.distance_squared_to(who.route[2])>36: return false
	return person.game.population.clear_line(person.position,other.position)

func waiting_for_word(person:WorldPerson) -> bool:
	return delivered.has(person.resident_id) and not confirmed.has(person.resident_id)

func _report(person:WorldPerson,friend:WorldPerson,by_player:bool) -> void:
	confirmed[person.resident_id]=true
	var line:="你带回了%s的口信。"%friend.npc_name if by_player else "%s在茶馆告诉我，信已经收到了。"%friend.npc_name
	person.social.record(person,"answer",line,"player" if by_player else friend.resident_id)

func report_back(person:WorldPerson) -> String:
	var why:String=game.person_talk_blocker(person)
	if why!="": return why
	var friend:=friend_of(person)
	if friend==null or not waiting_for_word(person): return "已经听说了。有劳你记挂。"
	var before:=person.social.save_data(person)
	_report(person,friend,true)
	if not game.save_game():
		confirmed.erase(person.resident_id)
		person.social.load_data(person,before)
		return "保存失败，口信还留着，下次再说吧。"
	if friend.dead and knows_loss(person,friend): return "原来那封信还是赶上了。谢谢你，我想把这句话再听一遍。"
	if person.resident_id==MASTER: return "她还记着那只歪篓子啊。你且等着，我找出来给你瞧。"
	if person.resident_id==PUPIL: return "就知道他会心疼钱。鞋我自己补，刀还是要买的。"
	return "原来%s已经读过了。多谢你还特意折回来一趟。"%friend.npc_name

# 当面转述只留下带来源的见闻。听说的事不能算作亲见，不增减好感，也不会再传给下一人。
func _listen(person:WorldPerson,other:WorldPerson) -> void:
	var event:=last_memory(other,["theft","care","beast","gift"])
	if event.is_empty() or NpcSocial.now(other)-float(event.time)>=MountainJourney.DAY: return
	var known:=last_memory(person,["heard","gratitude","witness"],other.resident_id)
	if not known.is_empty() and float(known.time)>=float(event.time): return
	var line:String={"theft":"说有东西丢了，问我有没有看见。","care":"说你停下来帮忙包扎了伤口。","beast":"说在外头见到猛兽，嘱我当心。","gift":"提起你送去的那份心意。"}[event.kind]
	person.social.record(person,"heard",other.npc_name+line,other.resident_id)

func _reunion(person:WorldPerson,other:WorldPerson) -> void:
	if not can_meet(person,other): return
	person.facing=(other.position-person.position).angle()
	# 先到的人可能已经走完本帧。另一人入座时同时转身，避免用来路朝向递出东西。
	if other.animation.action=="idle" and person.animation.action=="idle":
		other.facing=(person.position-other.position).angle()
		other.animation.direction=other.facing
		person.animation.direction=person.facing
	person.activity="和%s说话"%other.npc_name
	if waiting_for_word(person): _report(person,other,false)
	if not keepsakes.exchange(person,other): keepsakes.revisit(person,other)
	var old:=last_memory(person,["visit"],other.resident_id)
	if not old.is_empty() and NpcSocial.now(person)-float(old.time)<MountainJourney.DAY*0.65: return
	person.social.record(person,"visit","午后碰见%s%s。%s说「%s」"%[person.neighbor.bond,other.npc_name,other.npc_name,StreetVoices.noon(other)],other.resident_id)
	# 赴约时到店取茶。店主只记得招待过谁，不知道两人在桌边说了什么。
	var desk:=StreetFolk.key(person.neighbor.town,4)
	if person.neighbor.slot%2==0 and game.service_available(desk) and not game.world.destruction.broken("interior:"+desk+":desk"):
		var host:Npc=game.residents[desk]
		host.social.record(host,"served","给%s和%s上过茶。"%[person.npc_name,other.npc_name],person.resident_id)
	_listen(person,other)
	if person.neighbor.slot%2==0 and game.world.on_surface():
		game.bubbles.talk_at_tea(game,person,other)

func follow(person:WorldPerson,dt:float) -> void:
	var info:=person.neighbor
	var friend:=friend_of(person)
	if friend!=null and friend.dead and not knows_loss(person,friend) and person.position.distance_squared_to(friend.position)<190*190 and game.population.clear_line(person.position,friend.position):
		person.social.record(person,"found","在街边发现了%s的遗体，不知道是谁下的手。"%friend.npc_name,friend.resident_id)
	if friend!=null and not friend.dead and friend.flee_left>1 and friend.target!=null and friend.target!=game.player and person.position.distance_to(friend.position)<160 and game.population.clear_line(person.position,friend.position):
		if person.role!="guard":
			person.attacker_position=friend.attacker_position
			person.flee_left=3.0
			person.activity="听见"+friend.npc_name+"示警"
			game.population.flee(person,dt)
			return
	if _aid(person,friend,dt): return
	var time:float=game.population.day_clock
	var slot:=period(time)
	var activity:String=["归家歇息","赶早市","到茶馆候友",info.work,OUTING[info.slot],"沿街收摊"][slot]
	var region:String=TravelSettlements.near_service(info.town,"tea").region
	var weather:String=game.weather.forecast(region)
	if slot==0 and person.role=="guard":
		slot=[1,4,3][floori(time/70.0)%3]
		activity="值夜巡街"
	if person.hp<person.max_hp*0.4:
		slot=0
		activity="带伤休养"
	elif WeatherData.TYPES[weather].get("danger",false) and weather!="tsunami" and person.role!="guard":
		slot=0
		activity="回檐下避风雨"
	elif slot==2 and friend!=null and friend.dead and knows_loss(person,friend):
		slot=0
		activity="独坐思念"+friend.npc_name
	var stops:Array=stations[person.resident_id]
	if not game.service_available(stops[slot]):
		activity="改道歇脚"
		slot=-1
		for alt in [0,4,1,2,3,5]:
			if game.service_available(stops[alt]):
				slot=alt
				break
		if slot<0:
			person.activity="街巷停业，原地等候"
			person.path.clear()
			return
	if person.route_index!=slot:
		person.route_index=slot
		person.path.clear()
		person.replan_left=0
	person.activity=activity
	if game.population.navigate(person,person.route[slot],dt):
		if activity=="到茶馆候友":
			if friend!=null and not friend.dead and friend.route_index==2 and friend.position.distance_squared_to(person.position)<96*96:
				person.facing=(friend.position-person.position).angle()
			_reunion(person,friend)
			if person.resident_id==PUPIL: orders.exchange(person)
		elif activity==info.work:
			if person.arm_speed()<1.0 and info.slot!=3: person.activity="伤着手，停下歇息"
			else: _work(person,friend,dt)
		elif activity=="归家歇息": person.facing=PI/2
		elif activity=="值夜巡街": person.facing=cos(person.animation.clock*0.85)*1.5+PI/2
	elif activity not in ["值夜巡街","改道歇脚","回檐下避风雨","带伤休养"] and person.activity!="等候通路":
		person.activity="去"+person.route_names[slot]

static func knows_loss(p:WorldPerson,other:WorldPerson) -> bool:
	return other.dead and p.neighbor.get("friend","")==other.resident_id and p.social.loss_memory!=""

static func meeting_line(p:WorldPerson,friend:WorldPerson) -> String:
	return StreetVoices.noon(p) if can_meet(p,friend) else "茶还热着，再等一会儿。"

func _work(p:WorldPerson,friend:WorldPerson,dt:float) -> void:
	p.facing=PI/2 if p.neighbor.slot!=3 else PI/2+sin(p.animation.clock*0.6)*1.35
	if p.resident_id not in [MASTER,PUPIL]:
		keepsakes.work(p,friend,dt)
		return
	if lesson>=LESSON_TIME:
		if BasketOrders.today(game)<orders.start_day:
			p.activity="替新篓缠上软肩带" if p.resident_id==MASTER else "试背第一只成篓"
		elif p.resident_id==PUPIL: orders.weave(p,dt)
		return
	if friend==null or friend.dead or friend.hostile or p.hostile or friend.arm_speed()<1.0 or friend.ice_trapped(): return
	if friend.flee_left>0 or friend.target!=null or friend.hurt_timer>0 or friend.hp<friend.max_hp*0.4 or friend.impact.active: return
	if friend.route_index!=3 or friend.position.distance_squared_to(friend.route[3])>36 or not game.population.clear_line(p.position,friend.position): return
	if lesson>=7.0: p.activity="检查篓口的毛刺" if p.resident_id==MASTER else "跟师父学收口"
	# 两人都站到工位后才有进度，只由徒弟计时，听取玩家建议并非必要条件。
	if p.resident_id!=PUPIL: return
	lesson=minf(LESSON_TIME,lesson+dt*(1.35 if advice=="soft" else 1.0))
	if lesson<LESSON_TIME: return
	orders.start_day=BasketOrders.today(game)+1
	p.social.record(p,"work","头一回独自收了篓口。师父没拆，给它缠上了肩带。",MASTER)
	friend.social.record(friend,"work","阿箬编的篓子过了关。明日让她自己接活。",PUPIL)
	if p.visible: game.bubbles._say(game,p,"师父，我这回没扎手！")

func basket_reply(p:WorldPerson) -> String:
	if p.resident_id==MASTER:
		if orders.count>0: return "这几日来取篓子的人，一开口就问阿箬在不在。好得很。我正好腾出手来，给她磨把趁手的刀。"
		if lesson>=LESSON_TIME: return "她以为我不肯夸。你瞧，明日接活的牌子上，我刨掉了自己的名字，写的是阿箬。"
		if lesson>=7: return "你看那圈细篾。顺手摸着光，倒过来就扎人。等她自己摸出来，我不说。"
		return "她总催我换篾刀。刀磨几下还能使，我倒想早一天背上她编的篓。"
	if lesson>=LESSON_TIME:
		if orders.request!="": return orders.ask(p)
		if orders.count>0: return "小苓背走了我编的%s。她走了好远，回头跟我说，下次想再添个放小刀的袋子。"%orders.title(orders.receipt)
		if advice=="soft": return "听你的，篾梢往里藏了半寸。师父背着走了两趟，一句也没挑！"
		if advice=="try": return "上回你说自己背一背，我才知道哪儿磨肩。师父这两天，逢人就把这篓子往外借。"
		return "师父没说好。他把自己那只旧篓腾空，东西全装进我这只了。"
	if advice=="soft": return "藏到里边去……我再拆两道试试，先别告诉师父。"
	if advice=="try": return "我总嫌他挑剔。刚背上才知道，左边的肩带短了两指。"
	return "第三回了。他不说错在哪儿，就叫我用手往回摸。你试试，这一边是不是有点刺？"

func advise(p:WorldPerson,choice:String) -> String:
	var reason:String=game.person_talk_blocker(p)
	if not reason.is_empty(): return reason
	if choice in BasketOrders.DESIGNS: return orders.suggest(p,choice)
	if p.resident_id!=PUPIL or friend_of(p)==null or friend_of(p).dead: return "眼下不便教这门手艺。"
	if p.resident_id!=PUPIL or choice not in ["soft","try"] or lesson>=LESSON_TIME or not advice.is_empty(): return basket_reply(p)
	var snapshot:=p.social.save_data(p)
	advice=choice
	var gain:=p.social.reward(p,"lesson",3,true)
	p.social.record(p,"learn","你教我把篾梢收进篓沿。" if choice=="soft" else "你劝我亲自试背未完的篓子。","player",gain)
	if not game.save_game():
		advice=""
		p.social.load_data(p,snapshot)
		return "未能保存，建议和好感已撤回。"
	return basket_reply(p)

func describe(person:WorldPerson) -> String:
	var info:=person.neighbor
	var friend:=friend_of(person)
	var who:String="" if friend==null else "\n"+info.bond+"  ·  "+friend.npc_name+("（已故）" if friend.dead and knows_loss(person,friend) else "")
	return "%s · %s%s\n%s"%[info.nature,mood(person),who,info.line]+("" if person.dead else "\n去处  ·  "+person.route_names[person.route_index])

# 只有当面受过照料的本人肯回帮。手上有伤、忙于自救、没有绷带时仍记着这份人情。
func offered_dressing(p:WorldPerson) -> String:
	if p.neighbor.is_empty() or not p.social.bandage_due or p.social.affinity<0 or p.hostile or p.dead: return ""
	if p.hp<p.max_hp*0.5 or p.is_bleeding() or p.arm_speed()<=0 or p.impact.active or p.hurt_timer>0: return ""
	if p.target!=null or p.flee_left>0 or p.ice_trapped() or game.person_talk_blocker(p)!="": return ""
	if game.player.dead or game.player.body.dead: return ""
	p.ensure_possessions()
	if int(p.carried_items.get("bandage",0))<=0: return ""
	if game.player.body.neck_timer>=0: return "neck"
	return game.urgent_wound()

func return_care(p:WorldPerson,part:String) -> String:
	if part.is_empty() or offered_dressing(p)!=part: return "先等等，我再看看你的伤。"
	var wound:Dictionary=game.player.body.parts[part]
	var before:float=wound.hp
	if not game._save_treatment(part,p): return "保存失败，绷带和伤势已还原，下回再来找我。"
	var line:="上回你替我扎得紧，这回轮到我了。试试，还勒不勒？"
	if p.resident_id==PUPIL: line="我把结打在侧边，背篓就硌不着。你上回替我缠的那一圈，我拆开看了好几遍。"
	elif p.resident_id==MASTER: line="这结我打了半辈子。别急着走，先给我看看，松紧合不合适？"
	if wound.destroyed: line="血先止住了。这伤我能做的只有这些，往后别一个人走险路。"
	var message:="%s用随身绷带替你包扎了%s。"%[p.npc_name,wound.name]
	if wound.hp>before: message+="部位耐久 +%.0f。"%(wound.hp-before)
	game.add_log(message,UIStyle.JADE)
	return "「%s」\n%s"%[line,message]

func greeting(p:WorldPerson) -> String:
	var friend:=friend_of(p)
	var event:=last_memory(p,["loss","found","witness","care","gift","theft","post","gratitude","share","heard","answer","repaid"])
	if p.hp<p.max_hp*0.4: return "先让我缓一口气……你有绷带吗？"
	if friend!=null and knows_loss(p,friend):
		if mail.get("to","")==p.resident_id: return "那是%s的字？能让我看看吗？"%friend.npc_name
		if p.resident_id==MASTER: return "她编的篓子我放在门口了。有时候听见篾条响，还当她在那儿。"
		if p.resident_id==PUPIL: return "师父那把刀，我磨好了。往后篓口扎不扎手，得自己摸了。"
		var keepsake:=keepsakes.design_for(p)
		if not keepsake.is_empty():
			if not Keepsakes.is_maker(p): return "这是%s亲手给我的%s。我总觉得还有句话没来得及说。"%[friend.npc_name,keepsake[1]]
			if keepsakes.plans[p.resident_id].day<0: return "原打算把%s交给%s的。让我一个人坐会儿吧。"%[keepsake[1],friend.npc_name]
		return "茶先别撤。%s以前就坐这儿。"%friend.npc_name
	var part:=offered_dressing(p)
	if part!="": return "先别说我的事。你%s上还有伤！我带了绷带，这回让我来。"%game.player.body.parts[part].name
	if not event.is_empty() and NpcSocial.now(p)-float(event.time)<MountainJourney.DAY*2:
		match String(event.kind):
			"loss": return "那天我就在旁边。现在路过茶馆，还是会往旧座位看一眼。"
			"witness": return "别以为我没看见。你对%s做过什么，自己清楚。"%friend.npc_name
			"gratitude": return "谢谢你那时肯停下来，替%s包好伤口。"%friend.npc_name
			"theft": return "这回当着我的面说。手离我的行囊远些。"
			"care": return "上次要不是你那条绷带，我怕是走不回来。这份情，我一直记着。"
			"repaid": return "刚包好的伤口别沾水。等你歇够了，咱们再走。"
			"post": return "那封信我一直好好收着。上回多亏你跑这一趟。"
			"gift": return "上回你带来的东西，正合用。有什么能帮上你的？"
			"share":
				var plan:Dictionary=keepsakes.plans.get(p.resident_id,{})
				if plan.get("thanks",false):
					if plan.day>=0: return "上回%s替我裹伤，这回总算当面道了谢。"%friend.npc_name
					return "还记得%s替我裹伤那天。手上的活，我想再做得细一点。"%friend.npc_name
				return "欠%s一条绷带，等我手头宽了就还。"%friend.npc_name
			"heard": return event.text+("你可听说过什么？" if event.text.contains("丢了") else "")
			"answer": return "%s给我回话了。多亏你把信送到。"%friend.npc_name
	if not mail.is_empty() and mail.to==p.resident_id: return "你一路过来，可有%s的消息？"%friend.npc_name
	if p.resident_id in [MASTER,PUPIL] and (not advice.is_empty() or lesson>=LESSON_TIME): return basket_reply(p)
	if p.social.affinity<0: return "有话在这里说，别再靠近了。"
	if p.social.affinity>=30: return "来得正好。忙完这一阵，陪我去喝碗茶？"
	var gift_line:=keepsakes.noon(p)
	if gift_line!="":
		if not keepsakes.later(p).is_empty(): return "刚和%s聊到上回那件事，你也坐坐吧。"%friend.npc_name
		if Keepsakes.is_maker(p): return "我本来还想多说两句。见到%s一笑，就全忘了。"%friend.npc_name
		return "你瞧，%s刚把这个交到我手上，还带着手心的热气。"%friend.npc_name
	if keepsakes.working(p): return "我正"+p.activity+"。先别告诉"+friend.npc_name+"。"
	if p.activity.contains("候友"): return "给%s留了个靠窗的位子。你也坐坐？"%friend.npc_name
	if p.activity.contains("值夜"): return "轻点声，街坊都睡了。你找谁？"
	if p.activity.contains("避风雨"): return "这天色，还是到屋里等一等吧。"
	if friend!=null and not friend.dead and friend.hp<friend.max_hp*0.5 and p.position.distance_to(friend.position)<250 and game.population.clear_line(p.position,friend.position):
		return "%s伤得不轻。你若还有绷带，能帮我照看一下吗？"%friend.npc_name
	return ("又遇见你了。" if p.conversation.has("life") else "")+p.neighbor.line

func chatter(p:WorldPerson) -> String:
	if p.hp<p.max_hp*0.5: return "伤口疼得厉害……"
	var friend:=friend_of(p)
	if friend!=null and knows_loss(p,friend): return "那张凳子先留着。"
	if p.social.affinity<0: return "我可没忘记上回的事。"
	if not mail.is_empty() and mail.to==p.resident_id: return "是有我的信吗？"
	if p.activity.contains("值夜"): return "夜路小心，脚下有坎。"
	if p.activity.contains("歇息"): return "明天再说吧，走了一天了。"
	if p.activity.contains("候友"): return "我等个人，给你让个座。"
	if p.activity.begins_with("独坐"): return "那张凳子先留着。"
	if p.activity.begins_with("和") and p.activity.ends_with("说话"): return meeting_line(p,friend_of(p))
	if p.resident_id==MASTER and lesson>=LESSON_TIME: return "瞧，阿箬编的，不磨肩。"
	if p.resident_id==PUPIL and lesson>=LESSON_TIME: return "这回能接活了！"
	if p.activity.begins_with("去"): return "我去"+p.route_names[p.route_index]+"，顺路吗？"
	if p.social.affinity>=30: return "老朋友，坐坐再走。"
	return p.neighbor.line.get_slice("。",0)+"。"

func answer(p:WorldPerson,topic:String,repeated:bool,events:Dictionary={}) -> String:
	var friend:=friend_of(p)
	var info:=p.neighbor
	if topic=="road":
		var tea:=TravelSettlements.near_service(info.town,"tea")
		var direction:=TravelSettlements.direction(tea.pos-p.position)
		return ("茶馆就在旁边。" if tea.pos.distance_to(p.position)<160 else "往%s走能找到%s。"%[direction,tea.name.get_slice(" · ",1)])+"去驿站也能问到街坊常走的路。"
	if topic=="terrain":
		var warned:=last_memory(p,["beast"])
		if not warned.is_empty() and NpcSocial.now(p)-float(warned.time)<MountainJourney.DAY:
			return warned.text+"走前先看看草丛里还有没有动静。"
		var region:=String(TravelSettlements.near_service(info.town,"tea").region)
		return {"north":"湖冰会化。过湖前，先看看风向和时辰。","central":"从山里出来认着河走，别错过桥头。","west":"风沙一起来，人在百步外就看不清了。出门先看天色。","east":"认准浮标。上岸的浅滩，可比陡崖好走。","south":"山道上留神兽迹。要是听见狼嚎，先找处落脚的屋檐。"}[region]
	if friend!=null and friend.dead and knows_loss(p,friend): return "那张空凳子先留着吧。%s坐惯了的。"%friend.npc_name
	if topic=="life":
		if p.resident_id==BasketOrders.CLIENT and orders.receipt!="" and not repeated: return orders.review()
		if p.resident_id in [MASTER,PUPIL]: return basket_reply(p)
		var account:=keepsakes.account(p)
		if not account.is_empty(): return account
		var pair:=KeepsakeStories.pair(info)
		if not pair.is_empty() and info.slot%2==0:
			# 预览台词不能改变人物。交谈提交时才记下这次透露的心事。
			if p.social.affinity>=0 and p.hp>=p.max_hp*0.4:
				events["wish_shared"]=true
				return pair[0]
			return "手里这点活还压着。等我缓过来再谈吧。"
		if not pair.is_empty() and not repeated: return pair[1]
	if not repeated: return info.line+"\n我这会儿"+p.activity+"。"
	if friend==null: return info.line
	if confirmed.has(p.resident_id): return "上回托你捎的那封信，已经有回音了。谢谢你肯跑这趟。"
	if waiting_for_word(p) or mail.get("sender","")==p.resident_id: return "我在驿站留了封信。不知道%s收到没有。"%friend.npc_name
	if can_meet(p,friend): return "这就是我的%s%s。刚才还跟我说「%s」"%[info.bond,friend.npc_name,StreetVoices.noon(friend)]
	return "%s是我的%s。午后我们常在%s见面，有话也会托驿站带过去。"%[friend.npc_name,info.bond,p.route_names[2]]

func observer(victim:Npc) -> Dictionary:
	if not victim is WorldPerson or victim.neighbor.is_empty(): return {}
	var p:=friend_of(victim)
	if p==null or p.dead: return {}
	return {"actor":p,"social":p.social.save_data(p),"flee":p.flee_left,"from":p.attacker_position}

static func restore_observer(before:Dictionary) -> void:
	if before.is_empty(): return
	var p:WorldPerson=before.actor
	p.social.load_data(p,before.social)
	p.flee_left=before.flee
	p.attacker_position=before.from

func witness(victim:Npc,kind:String) -> void:
	if not victim is WorldPerson or victim.neighbor.is_empty(): return
	var other:=friend_of(victim)
	if other==null or other.dead or other.hostile or other.ice_trapped(): return
	if not game.world.on_surface() or other.position.distance_to(victim.position)>270 or not game.population.clear_line(other.position,victim.position): return
	var before:=last_memory(other,["witness","gratitude"],victim.resident_id)
	if not before.is_empty() and (before.kind=="gratitude")==(kind=="care") and NpcSocial.now(other)-float(before.time)<60.0: return
	other.social.ensure(other)
	var gain:=kind=="care"
	var prior:=other.social.affinity
	var message:="亲眼见你替%s包扎。"%victim.npc_name if gain else ("看见你从%s身上偷东西。"%victim.npc_name if kind=="theft" else "看见你伤了%s。"%victim.npc_name)
	if gain: other.social.reward(other,"witness",3)
	else:
		other.social.bandage_due=false
		other.social.affinity=maxi(-100,other.social.affinity-9)
	other.social.record(other,"gratitude" if gain else "witness",message,victim.resident_id,other.social.affinity-prior)
	if not gain and other.role!="guard":
		other.attacker_position=game.player.position
		other.flee_left=maxf(other.flee_left,4.0)

func save_data() -> Dictionary:
	return {"mail":mail.duplicate(),"delivered":delivered.duplicate(),"confirmed":confirmed.duplicate(),"lesson":lesson,"advice":advice,"baskets":orders.save_data(),"keepsakes":keepsakes.plans.duplicate(true)}

func load_data(data:Variant) -> void:
	if not data is Dictionary: return
	keepsakes.restore(data.get("keepsakes"))
	if data.get("lesson") is float or data.get("lesson") is int:
		lesson=clampf(float(data.lesson),0,LESSON_TIME) if is_finite(float(data.lesson)) else 0.0
	if data.get("advice") in ["soft","try"]: advice=data.advice
	if lesson>=LESSON_TIME: orders.restore(data.get("baskets"))
	if data.get("delivered") is Dictionary:
		for id in data.delivered:
			if stations.has(id) and data.delivered[id]==true: delivered[id]=true
	if data.get("confirmed") is Dictionary:
		for id in delivered:
			if data.confirmed.get(id)==true: confirmed[id]=true
	if data.get("mail") is Dictionary:
		var id:String=str(data.mail.get("sender",""))
		if stations.has(id) and not delivered.has(id):
			var info:=StreetFolk.profile(id)
			mail={"sender":id,"to":info.friend,"town":info.town}
