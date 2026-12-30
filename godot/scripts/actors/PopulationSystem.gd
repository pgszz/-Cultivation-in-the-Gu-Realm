class_name PopulationSystem
extends RefCounted

## Routes, schedules and trade values are sandbox parameters. CanonPeople holds sourced identities.
const ROLE_NAMES := {"villager":"寨民","guard":"巡寨守卫","gatherer":"采集山民","traveler":"行脚人","merchant":"行商","porter":"挑夫","escort":"护商镖师","bandit":"山路强盗","cultivator":"寨中修行人"}
const GOODS := {"bandage":{"name":"绷带","price":2,"cap":8},"bamboo_wine":{"name":"青竹酒","price":3,"cap":6},"timber":{"name":"木料","price":2,"cap":10},"rubble":{"name":"碎石","price":2,"cap":8}}
const SOUTH_TRADER := "southland_peddler"
var game: Node
var actors: Dictionary = {}
# 南疆商道共用连续寻路区，其余街区各有局部寻路区，不给海面分配陆路导航。
var streets:=StreetLife.new()
var bandits:Array[WorldPerson]=[]
var locals:Array[WorldPerson]=[]
var local_budget:=0
const ROUTE_BOUNDS := GameData.SOUTH_RECT
var navigation := AStarGrid2D.new()
var initialized := false
var day_clock := 480.0
var stock: Dictionary:
	get:
		var merchant:WorldPerson=actors.get("caravan_merchant")
		if merchant==null: return {}
		merchant.ensure_possessions()
		return merchant.carried_items
var restock_left := 600.0
var path_budget := 0
var caravan_ids: Array[String] = ["caravan_merchant","caravan_porter","caravan_guard_a","caravan_guard_b"]

func setup(main: Node) -> void:
	game=main
	streets.game=main

static func site(id: String) -> Vector2:
	for data in World.EXPLORATION_SITES:
		if data.id==id: return Vector2(data.pos)*32+Vector2(16,16)
	return Vector2(720,1008)

func definitions() -> Array[Dictionary]:
	var result:Array[Dictionary]=[]
	var settlements:=[{"id":"guyue","name":"古月","base":Vector2(512,1040),"route":[Vector2(336,1264),Vector2(720,1264),Vector2(816,1008),Vector2(336,944)]},
		{"id":"bai","name":"白家","base":GameData.BAI_VILLAGE,"route":[GameData.BAI_VILLAGE+Vector2(-160,672),GameData.BAI_VILLAGE+Vector2(160,384),GameData.BAI_VILLAGE+Vector2(160,64),GameData.BAI_VILLAGE+Vector2(-160,-256)]},
		{"id":"xiong","name":"熊家","base":GameData.XIONG_VILLAGE,"route":[GameData.XIONG_VILLAGE+Vector2(160,672),GameData.XIONG_VILLAGE+Vector2(-160,384),GameData.XIONG_VILLAGE+Vector2(-160,64),GameData.XIONG_VILLAGE+Vector2(160,-256)]}]
	for settlement in settlements:
		for i in 4:
			var route:Array=settlement.route.duplicate()
			route.append(route.pop_front())
			for unused in i: route.append(route.pop_front())
			result.append({"id":settlement.id+"_civil_"+str(i),"name":settlement.name+["寨民","挑水人","赶集人","织户"][i],"role":"villager","faction":settlement.name+"山寨","clan":settlement.id,"route":route,"wait":2.0+i*2.0})
		for i in 2:
			result.append({"id":settlement.id+"_patrol_"+str(i),"name":settlement.name+"巡卫"+("甲" if i==0 else "乙"),"role":"guard","faction":settlement.name+"山寨","clan":settlement.id,"route":settlement.route,"index":i*2,"wait":i*4.0})
	result.append({"id":"bamboo_gatherer","name":"采竹山民","role":"gatherer","route":[Vector2(752,1328),site("south_bamboo"),site("old_camp")],"stops":["寨外住处","南麓竹坡","山民歇脚棚"]})
	result.append({"id":"stone_gatherer","name":"采石山民","role":"gatherer","route":[site("old_camp"),site("south_pass"),site("central_camp")],"stops":["山民歇脚棚","南山石径","溪边营地"]})
	result.append({"id":"east_traveler","name":"东路行脚人","role":"traveler","route":[site("bamboo_hollow"),site("river_ford"),site("central_camp")],"stops":["东麓竹坳","溪谷渡口","溪边营地"]})
	result.append({"id":"south_traveler","name":"南路行脚人","role":"traveler","route":[site("reed_camp"),site("trail_camp"),site("old_camp")],"stops":["芦岸歇脚地","古道行脚营","山民歇脚棚"]})
	var caravan_route:=[Vector2(816,1008),site("bamboo_hollow"),site("switchback_camp"),GameData.BAI_VILLAGE+Vector2(160,64),site("cedar_station"),GameData.XIONG_VILLAGE+Vector2(-160,64),site("trail_camp"),site("old_camp")]
	var stops:=["古月寨外集市","东麓竹坳","盘山歇脚棚","白家商街","杉林驿棚","熊家商街","古道行脚营","山民歇脚棚"]
	for i in caravan_ids.size():
		result.append({"id":caravan_ids[i],"name":["山路行商","商队挑夫","护商镖师甲","护商镖师乙"][i],"role":["merchant","porter","escort","escort"][i],"faction":"青茅行商队","caravan":true,"route":caravan_route,"stops":stops,"wait":18.0})
	for camp in [{"id":"east","pos":site("bamboo_hollow")+Vector2(256,96)},{"id":"south","pos":site("south_pass")+Vector2(192,96)}]:
		for i in 2:
			result.append({"id":camp.id+"_bandit_"+str(i),"name":("东路" if camp.id=="east" else "南路")+"强盗"+("甲" if i==0 else "乙"),"role":"bandit","faction":"山路劫匪","route":[camp.pos+Vector2(i*64,0),camp.pos+Vector2(-96,64),camp.pos+Vector2(96,128)],"wait":3.0+i})
	result.append_array(CanonPeople.definitions())
	# 原创散商沿驿路独行。停在营地路口，给帐篷中心留出 E 交互距离。
	# 使用行脚人的随身买卖入口，商队专用的快捷货架只属于原领队。
	var roadside:=Vector2.RIGHT*3*GameData.TILE
	result.append({"id":SOUTH_TRADER,"name":"行商柳禾","role":"traveler","faction":"南境散商",
		"route":[site("southland_ledge")+roadside,site("southland_hollow")-roadside],
		"stops":["白骨山崖下营","三叉山谷底营"],"wait":18.0})
	result.append_array(streets.definitions())
	return result

func initialize(navigation_ready:bool=false) -> void:
	if initialized: return
	if not navigation_ready: rebuild_navigation()
	for config in definitions():
		var person:=WorldPerson.new()
		person.configure(config,game)
		var graph:=graph_for(person)
		for i in person.route.size(): person.route[i]=walkable_position(person.route[i],graph)
		if person.role=="bandit": bandits.append(person)
		if not person.neighbor.is_empty(): locals.append(person)
		person.home=person.route[0]
		person.position=person.route[person.route_index]
		person.route_index=(person.route_index+1)%person.route.size()
		person.activity="停驻交易" if person.caravan or person.resident_id==SOUTH_TRADER else "驻足歇息"
		# Establish initial separation without moving existing people later.
		for attempt in 16:
			var occupied:=false
			for other in actors.values():
				if person.position.distance_to(other.position)<28: occupied=true
			if not occupied: break
			person.position=walkable_position(person.position+Vector2.from_angle(attempt*2.4)*48,graph)
		person.trail=PackedVector2Array([person.position])
		# 加入场景前应用实际视野，避免首帧为远处行人合成整套动作图。
		person.visible=game.world.on_surface() and game.fog.can_see(person.position)
		game.add_child(person)
		actors[person.resident_id]=person
	initialized=true

func clear() -> void:
	for person in actors.values():
		if is_instance_valid(person): person.queue_free()
	actors.clear()
	bandits.clear()
	locals.clear()
	streets.reset()
	initialized=false

func rebuild_navigation() -> void:
	_begin_navigation()
	for y in range(ROUTE_BOUNDS.position.y,ROUTE_BOUNDS.end.y): _navigation_row(y)
	_finish_navigation()

func prepare_navigation() -> void:
	# 角色进场前分帧预备寻路。全图完成前不生成居民，也不推进日程。
	_begin_navigation()
	var until:=Time.get_ticks_usec()+10000
	for y in range(ROUTE_BOUNDS.position.y,ROUTE_BOUNDS.end.y):
		_navigation_row(y)
		if Time.get_ticks_usec()>=until:
			await game.get_tree().process_frame
			until=Time.get_ticks_usec()+10000
	_finish_navigation()

func _begin_navigation() -> void:
	navigation.region=ROUTE_BOUNDS
	navigation.cell_size=Vector2(32,32)
	navigation.offset=Vector2(16,16)
	navigation.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
	navigation.update()

func _navigation_row(y:int) -> void:
	for x in range(ROUTE_BOUNDS.position.x,ROUTE_BOUNDS.end.x):
		var point:=Vector2i(x,y)
		var index:=GameData.surface_index(x,y)
		navigation.set_point_solid(point,game.world.is_solid_tile(game.world.map[index]))
		navigation.set_point_weight_scale(point,1.0 if game.world.road_tiles.has(index) else 2.8)

func _finish_navigation() -> void:
	for cell:Vector2i in game.world.walls.cells: navigation.set_point_solid(cell,true)
	for h in World.HOUSE_DATA: refresh_navigation(Rect2(h.pos-Vector2(70,56),Vector2(140,88)))
	for mountain in World.MOUNTAINS: refresh_navigation(World.mountain_footprint(mountain).grow(16))
	refresh_navigation(Rect2(GameData.BONFIRE-Vector2(32,32),Vector2(64,64)))
	refresh_navigation(Rect2(GameData.FURNACE-Vector2(32,32),Vector2(64,64)))

func outdoor_blocked(pos: Vector2, radius: float = 12.0) -> bool:
	if game.world.walls.blocks(pos,radius): return true
	for offset in [Vector2(-radius,-radius),Vector2(radius,-radius),Vector2(-radius,radius),Vector2(radius,radius),Vector2.ZERO]:
		var p:Vector2=pos+offset
		var tile:=Vector2i(floori(p.x/32),floori(p.y/32))
		if not game.world._in_map(tile.x,tile.y) or game.world.is_solid_tile(game.world.map[GameData.surface_index(tile.x,tile.y)]): return true
	if game.world.obstacles.blocking_house(game.world.destruction,pos,radius)!="": return true
	if game.world.obstacles.blocks_mountain(game.world.destruction,pos,radius): return true
	if not game.world.destruction.broken("bonfire") and pos.distance_to(GameData.BONFIRE)<14+radius: return true
	if not game.world.destruction.broken("furnace") and pos.distance_to(GameData.FURNACE)<16+radius: return true
	return false

func refresh_navigation(rect: Rect2) -> void:
	if navigation.is_dirty(): return
	streets.refresh(navigation,rect)
	for local:AStarGrid2D in streets.grids.values(): streets.refresh(local,rect)

func graph_for(person:WorldPerson) -> AStarGrid2D:
	if person.neighbor.is_empty(): return navigation
	return streets.grid(person.settlement_id)

func walkable_position(pos: Vector2,graph:AStarGrid2D=null) -> Vector2:
	if graph==null: graph=navigation
	var base:=TerrainLayers.cell_at(pos)
	for ring in range(0,13):
		for y in range(-ring,ring+1):
			for x in range(-ring,ring+1):
				if ring>0 and absi(x)!=ring and absi(y)!=ring: continue
				var point:=base+Vector2i(x,y)
				if graph.is_in_boundsv(point) and not graph.is_point_solid(point): return TerrainLayers.center(point)
	return pos

func set_visible(value: bool) -> void:
	for person in actors.values(): person.visible=value and game.fog.can_see(person.position)

func tick(delta: float) -> void:
	if not initialized or not game.running or game.paused or game.player.dead: return
	local_budget=6
	if not game.world.on_surface():
		# 进屋或下洞后沿已有地表路网走。禁止把室内玩家当作攻击目标，也不跨层结算战斗。
		for p in locals:
			if p.dead or p.impact.active or p.target!=null or p.flee_left>0 or p.ice_trapped() or game.timeline.orders.has(p.resident_id): continue
			var step:=streets.time_step(p,delta)
			if step<=0: continue
			p.replan_left=maxf(0,p.replan_left-step)
			p.hurt_timer=maxf(0,p.hurt_timer-step)
			if p.hurt_timer<=0 and game.player.utility_gu.person_speed(p)>0: streets.follow(p,step)
		# 纪事人物也沿缓存的地表寻路网格走。
		path_budget=3
		for id in game.timeline.orders:
			var walker:WorldPerson=actors.get(id)
			if walker==null or walker.dead: continue
			game.player.utility_gu.tick_distant_movement(id,delta)
			if walker.ice_trapped():
				walker.hold_in_ice()
				continue
			if walker.impact.active: continue
			walker.hurt_timer=maxf(0,walker.hurt_timer-delta)
			walker.strike_left=maxf(0,walker.strike_left-delta)
			walker.replan_left=maxf(0,walker.replan_left-delta)
			if game.timeline.tide.guard_busy(walker): continue
			_follow_order(walker,delta)
		return
	# 青茅历在每段行程开始前给出目标分钟，避免日程又多走一套时钟。
	restock_left=maxf(0,restock_left-delta)
	path_budget=3
	var frame_delta:=delta
	for person:WorldPerson in actors.values():
		delta=frame_delta
		if not person.neighbor.is_empty():
			if person.dead and not person.visible: continue
			delta=streets.time_step(person,frame_delta)
			if delta<=0: continue
		person.player_pos=game.player.position
		if person.ice_trapped():
			person.hold_in_ice()
			continue
		var previous:=person.position
		person.replan_left=maxf(0,person.replan_left-delta)
		person.attack_timer=maxf(0,person.attack_timer-delta)
		person.rush_cd=maxf(0,person.rush_cd-delta)
		person.flee_left=maxf(0,person.flee_left-delta)
		person.scan_left-=delta
		if person.impact.active:
			person.impact.advance(person,game,delta)
			person.activity="受击后退" if person.impact.height<3 else "被击飞"
		elif not person.dead:
			if person.scan_left<=0:
				person.scan_left=0.5
				find_target(person)
			update_person(person,delta)
		var distance:=person.position.distance_to(previous)
		if person.visible: person.advance_wounds(delta,distance)
		person.animation.advance(delta,not person.impact.active and distance>0.001,person.facing,distance)
		person.hurt_timer=maxf(0,person.hurt_timer-delta)
		if person.caravan:
			# Fixed distance samples keep queue spacing independent of frame duration.
			while person.position.distance_to(person.trail[-1])>=16:
				person.trail.append(person.trail[-1].move_toward(person.position,16))
				if person.trail.size()>120: person.trail.remove_at(0)

func peaceful_area(pos: Vector2) -> bool:
	return game.wildlife.is_safe_area(pos)

func clear_line(from: Vector2, to: Vector2) -> bool:
	var steps:=maxi(1,ceili(from.distance_to(to)/12))
	for i in range(1,steps):
		if outdoor_blocked(from.lerp(to,float(i)/steps),2): return false
	return true

func valid_target(person: WorldPerson, candidate: Node2D) -> bool:
	if not is_instance_valid(candidate) or candidate.dead: return false
	if person.ice_trapped() or (candidate is WorldPerson and candidate.ice_trapped()): return false
	if person.role=="bandit" and (peaceful_area(candidate.position) or person.home.distance_to(candidate.position)>540): return false
	return person.position.distance_to(candidate.position)<360

func find_target(person: WorldPerson) -> void:
	if valid_target(person,person.target): return
	person.target=null
	if person.hostile and not game.player.dead and person.position.distance_to(game.player.position)<210*game.player.utility_gu.detection_multiplier() and (person.role!="bandit" or not peaceful_area(game.player.position)) and clear_line(person.position,game.player.position):
		person.target=game.player
		return
	# Named people defend themselves; do not make Fang Yuan or Bai Ning Bing volunteer escorts.
	if person.role=="cultivator": return
	# 商队相邻成员可以互相示警。镖师不能因敌人刚越过自己的巡查距离，就抛下正在交战的同伴。
	if person.caravan and person.role=="escort":
		for id in caravan_ids:
			var ally:WorldPerson=actors.get(id)
			if ally==null or ally==person or ally.dead or not ally.target is WorldPerson: continue
			var threat:WorldPerson=ally.target
			if threat.role!="bandit" or not valid_target(ally,threat) or not valid_target(person,threat): continue
			if person.position.distance_to(ally.position)>=230 or not clear_line(person.position,ally.position): continue
			person.target=threat
			return
	var best:=230.0
	var possible:Array=actors.values() if person.role=="bandit" else bandits
	for other:WorldPerson in possible:
		if other==person or other.dead: continue
		var opposed:=other.role!="bandit" if person.role=="bandit" else other.role=="bandit"
		if not opposed or not valid_target(person,other): continue
		var distance:=person.position.distance_to(other.position)
		if distance<best and clear_line(person.position,other.position):
			person.target=other
			best=distance

func can_fight(person: WorldPerson) -> bool:
	if person.ice_trapped() or person.arm_speed()<=0: return false
	return person.role in ["guard","escort","bandit","cultivator"] or (person.hostile and person.social.theft_retaliation)

func update_person(person: WorldPerson, delta: float) -> void:
	if person.ice_trapped():
		person.hold_in_ice()
		return
	if float(game.player.utility_gu.person_status.get(person.resident_id,{}).get("frozen",0))>0:
		person.activity="冻结中"
		person.cancel_attack()
		return
	if person.hurt_timer>0:
		person.cancel_attack()
		person.activity="受伤后退"
		return
	if person.rush_left>0:
		_advance_rush(person,delta)
		return
	if person.strike_left>0:
		if person.advance_strike(delta): resolve_strike(person)
		# 残血强盗收招后重新瞄准一次。两击各有起手，离开范围、破招或阻挡均可脱身。
		if person.strike_left<=0 and person.follow_up:
			person.follow_up=false
			var gap:Vector2=game.player.position-person.position
			if (person.arm_speed()==1.0 and person.attack_target==game.player and person.target==game.player and valid_target(person,game.player)
					and gap.length()<=CombatBalance.STRIKE_REACH and clear_line(person.position,game.player.position)
					and game.world.attack_clear(person.position,game.player.position)):
				person.facing=gap.angle()
				person.start_strike(game.player)
				person.activity="拼死追打"
				game.fx.text(person.position.x-16,person.position.y-84,"追打",UIStyle.RED,15)
		return
	if valid_target(person,person.target):
		if not can_fight(person):
			person.activity="避险逃离"
			person.flee_left=4
			person.attacker_position=person.target.position
			flee(person,delta)
		else:
			person.activity="因失窃反击" if person.social.theft_retaliation and person.target==game.player else ("近身自卫" if person.role=="cultivator" else ("劫道追击" if person.role=="bandit" else "迎敌护卫"))
			var offset:Vector2=person.target.position-person.position
			person.facing=offset.angle()
			var distance:=offset.length()
			var sight:=clear_line(person.position,person.target.position)
			if sight and game.streams.prepare(game,person,distance): return
			if (person.target==game.player and person.combat_rank>0 and sight and person.leg_speed()==1.0
					and distance>=CombatBalance.RUSH_MIN and distance<=CombatBalance.RUSH_RANGE
					and person.rush_cd<=0 and person.attack_timer<=0
					and game.player.utility_gu.person_speed(person)>0
					and game.world.attack_clear(person.position,game.player.position)):
				person.rush_left=CombatBalance.RUSH_WINDUP+CombatBalance.RUSH_TIME
				person.rush_cd=CombatBalance.RUSH_COOLDOWN
				person.attack_direction=offset.normalized()
				person.rush_distance=distance-32.0
				game.combat.engage()
				person.activity="蓄势突进"
				person.path.clear()
			elif distance>42 or not sight:
				# 有视野时在对手身前停稳，防止拿上一次的寻路终点追穿近战目标。
				var closed:=false
				if sight and distance<140 and person.target is WorldPerson:
					var advance:=minf(distance-33.0,minf(delta,0.25)*person.combat_speed*game.player.utility_gu.person_speed(person))
					if game.timeline.outcome=="ice": advance*=game.timeline.ice_speed(person.position)
					var step:=offset.normalized()*advance
					if person.role!="bandit" or not peaceful_area(person.position+step):
						var previous:=person.position
						game.world.move_body(person,step.x,step.y,person.radius)
						closed=person.position.distance_squared_to(previous)>0.01
						if closed:
							person.path.clear()
							person.replan_left=0
				if not closed: navigate(person,person.target.position,delta,person.combat_speed/person.speed)
			elif person.attack_timer<=0:
				person.start_strike(person.target)
				person.follow_up=person.target==game.player and person.role=="bandit" and person.arm_speed()==1.0 and person.hp<=person.max_hp*CombatBalance.DESPERATE_HP
				if person.follow_up:
					game.combat.sound("warn")
					game.fx.text(person.position.x-30,person.position.y-84,"拼死连击",UIStyle.RED,15)
		return
	person.target=null
	if person.flee_left>0 and not can_fight(person):
		person.activity="避险逃离"
		flee(person,delta)
		return
	if game.timeline.tide.guard_busy(person): return
	if game.timeline.orders.has(person.resident_id):
		_follow_order(person,delta)
		return
	if not person.neighbor.is_empty():
		streets.follow(person,delta)
		return
	if person.caravan:
		var leader:=caravan_leader()
		if leader!=null and leader!=person:
			person.route_index=leader.route_index
			person.wait_left=leader.wait_left
			person.activity="随队护送" if person.role=="escort" else "挑担随行"
			var order:=caravan_ids.find(person.resident_id)
			if leader.trail.size()<=order*4 and person.position.distance_to(leader.position)<250: return
			var follow:Vector2=leader.trail[maxi(0,leader.trail.size()-1-order*4)]
			if person.position.distance_to(follow)>24: navigate(person,follow,delta,1.25 if person.position.distance_to(leader.position)>160 else 1.0)
			return
		for member:WorldPerson in actors.values():
			if member.caravan and not member.dead and member.position.distance_to(person.position)>280:
				person.activity="等候队伍"
				return
	if person.role in ["villager","gatherer"] and not MountainJourney.village_awake(day_clock):
		person.activity="归家歇息"
		navigate(person,person.home,delta)
		return
	var trading_stop:=person.caravan or person.resident_id==SOUTH_TRADER
	if person.wait_left>0:
		person.wait_left=maxf(0,person.wait_left-delta)
		person.activity="停驻交易" if trading_stop else ("采集歇脚" if person.role=="gatherer" else ("驻足思量" if person.role=="cultivator" else "驻足歇息"))
		return
	person.activity="巡寨" if person.role=="guard" else ("结队赶路" if person.caravan else ("路边游荡" if person.role=="bandit" else "日常行走"))
	if person.resident_id==SOUTH_TRADER: person.activity="沿驿路行商"
	if navigate(person,person.route[person.route_index],delta):
		if not person.route_names.is_empty(): person.social.record(person,"journey","抵达%s。" % person.route_names[person.route_index])
		if person.caravan and person.route_index in [0,3,5] and restock_left<=0 and not actors.caravan_merchant.dead:
			for item in GOODS: stock[item]=maxi(int(stock.get(item,0)),int(GOODS[item].cap))
			restock_left=600
		person.route_index=(person.route_index+1)%person.route.size()
		person.wait_left=18.0 if trading_stop else (12.0 if person.role=="cultivator" else (10.0 if person.role=="gatherer" else (2.0 if person.role in ["guard","bandit"] else 6.0)))
		person.path_goal=Vector2.INF

func _follow_order(person:WorldPerson,delta:float) -> void:
	var order:Dictionary=game.timeline.orders[person.resident_id]
	person.activity=order.act
	if person.position.distance_to(order.point)>=6:
		navigate(person,order.point,delta,1.2)
	elif person.resident_id==MountainJourney.SHU and game.timeline.stage==4 and game.timeline.alive(MountainJourney.BAI):
		person.facing=(actors[MountainJourney.BAI].position-person.position).angle()

func flee(person: WorldPerson, delta: float) -> void:
	var away:Vector2=(person.position-person.attacker_position).normalized()
	if away==Vector2.ZERO: away=Vector2.RIGHT
	if not person.neighbor.is_empty() and streets.retreat(person,away,delta): return
	# 挑夫若能沿安全方向退回行商身边，就跟随领队撤离，避免沿另一条岔路独自冲进匪巢。
	if person.caravan and person.role=="porter":
		var leader:=caravan_leader()
		if leader!=null and leader!=person:
			var retreat:=leader.position-person.position
			if retreat.length()>40 and retreat.normalized().dot(away)>=0:
				navigate(person,leader.position,delta,1.45)
				return
	for turn in [0.0,0.7,-0.7,1.4,-1.4]:
		var destination:=person.position+away.rotated(turn)*96
		if not outdoor_blocked(destination):
			navigate(person,destination,delta,1.45)
			return

func navigate(person: WorldPerson, destination: Vector2, delta: float, multiplier: float = 1.0) -> bool:
	if person.ice_trapped(): return false
	var local:=not person.neighbor.is_empty()
	var graph:=graph_for(person)
	var goal:=walkable_position(destination,graph)
	if person.position.distance_to(goal)<6: return true
	if local and not person.path.is_empty() and person.path_goal.distance_to(goal)>40 and person.flee_left>0:
		person.path.clear()
		person.replan_left=0
	if (person.path.is_empty() or person.path_goal.distance_to(goal)>40) and person.replan_left<=0 and (local_budget>0 if local else path_budget>0):
		if local: local_budget-=1
		else: path_budget-=1
		var start:=TerrainLayers.cell_at(walkable_position(person.position,graph))
		var end:=TerrainLayers.cell_at(goal)
		if not graph.is_in_boundsv(start) or not graph.is_in_boundsv(end): return false
		person.path=graph.get_point_path(start,end)
		person.path_index=0
		person.path_goal=goal
		person.replan_left=0.6
	if person.path.is_empty():
		person.activity="等候通路"
		return false
	var remaining:float=minf(delta,0.25)*person.speed*multiplier*game.player.utility_gu.person_speed(person)
	if game.timeline.outcome=="ice": remaining*=game.timeline.ice_speed(person.position)
	while remaining>0 and person.path_index<person.path.size():
		var offset:Vector2=person.path[person.path_index]-person.position
		if offset.length()<2:
			person.path_index+=1
			continue
		person.facing=offset.angle()
		var step:=offset.normalized()*minf(remaining,minf(offset.length(),6))
		var before:=person.position
		if game.world.on_surface():
			game.world.move_body(person,step.x,step.y,person.radius)
		elif not local or not outdoor_blocked(person.position+step,person.radius):
			person.position+=step
		remaining-=step.length()
		if before.distance_squared_to(person.position)<0.01:
			person.blocked_time+=delta
			if person.blocked_time>0.8:
				refresh_navigation(Rect2(person.position-Vector2(96,96),Vector2(192,192)))
				person.path.clear()
				person.replan_left=0.5
				person.blocked_time=0
			return false
		person.blocked_time=0
	if person.path_index>=person.path.size(): person.path.clear()
	return person.position.distance_to(goal)<6

# 只沿预告方向冲刺，落点不追踪。逐步检查障碍，命中或撞墙都结束本次冲刺。
func _advance_rush(person: WorldPerson, delta: float) -> void:
	var mobility:float=game.player.utility_gu.person_speed(person)
	if person.target!=game.player or not valid_target(person,game.player) or mobility<=0 or person.leg_speed()<1 or not can_fight(person) or not game.world.on_surface():
		person.cancel_attack()
		return
	var before:=person.rush_left
	person.rush_left=maxf(0,before-delta)
	if person.rush_left>CombatBalance.RUSH_TIME: return
	if before>CombatBalance.RUSH_TIME:
		person.play_strike(0.42)
		game.fx.burst(person.position.x,person.position.y,Color("cfb185"),8,78,0.26)
	person.activity="突进抢攻"
	var travel:=minf(person.rush_distance,(minf(before,CombatBalance.RUSH_TIME)-person.rush_left)*CombatBalance.RUSH_SPEED*mobility)
	while travel>0.001:
		var step:=minf(travel,4.0)
		var next:=person.position+person.attack_direction*step
		if not game.world.can_step(person,next,person.radius) or (person.role=="bandit" and peaceful_area(next)):
			person.rush_left=0
			break
		person.position=next
		person.rush_distance-=step
		travel-=step
		var gap:Vector2=game.player.position-next
		var ahead:=gap.dot(person.attack_direction)
		if ahead>=0 and ahead<=34 and absf(gap.cross(person.attack_direction))<=CombatBalance.RUSH_WIDTH and game.world.attack_clear(next,game.player.position):
			var hit:=person.gu_arts.strike(person,person.damage+CombatBalance.RUSH_BONUS,game.player.position)
			game.combat.receive(person,hit.damage,hit.element,person.attack_direction,hit.blade)
			person.rush_left=0
			break
	if person.rush_left<=0 or person.rush_distance<=0.001:
		person.rush_left=0
		if person.hurt_timer>0: return
		person.attack_timer=CombatBalance.RUSH_RECOVERY
		person.strike_left=CombatBalance.STRIKE_RECOVERY

func resolve_strike(person: WorldPerson) -> void:
	var victim:=person.attack_target
	if person.dead or game.paused or not can_fight(person): return
	if not valid_target(person,victim) or not game.world.on_surface() or not game.world.attack_clear(person.position,victim.position): return
	var offset:Vector2=victim.position-person.position
	if not person.in_strike_arc(offset) or not clear_line(person.position,victim.position): return
	var hit:=person.gu_arts.strike(person,person.damage,victim.position)
	if victim==game.player: game.combat.receive(person,hit.damage,hit.element,offset,hit.blade)
	elif victim is WorldPerson:
		var limb:=CombatFlow.exposed_arm(victim,offset) if hit.blade else ""
		victim.receive_hit(hit.damage,person,limb,hit.blade)

func alert_assault(victim: WorldPerson) -> void:
	if victim.role=="bandit": return
	for guard:WorldPerson in actors.values():
		if guard.dead or not guard.role in ["guard","escort"]: continue
		if (guard.role=="guard" and guard.position.distance_to(victim.position)<300) or (guard.caravan and victim.caravan):
			guard.social.player_assault(guard,"因你袭击%s而与你敌对。" % victim.npc_name)
			guard.hostile=true
			guard.target=game.player

func caravan_leader() -> WorldPerson:
	for id in caravan_ids:
		if actors.has(id) and not actors[id].dead: return actors[id]
	return null

func person_died(person: WorldPerson,source:Node2D=null) -> void:
	game.timeline.record_loss(person.resident_id,"player" if source==game.player else "other")
	if not person.caravan: return
	# The next surviving member keeps the journey's destination, not its old start.
	for id in caravan_ids:
		var member:WorldPerson=actors.get(id)
		if member==person: break
		if member!=null and not member.dead: return
	var successor:=caravan_leader()
	if successor==null: return
	successor.route_index=person.route_index
	successor.wait_left=person.wait_left
	successor.path.clear()
	successor.path_goal=Vector2.INF

func nearest_speaker() -> WorldPerson:
	var nearest:WorldPerson=null
	var distance:=80.0
	for person:WorldPerson in actors.values():
		if person.dead or person.hostile or person.ice_trapped(): continue
		var d:float=game.player.position.distance_to(person.position)
		if d<distance:
			distance=d
			nearest=person
	return nearest

func description(person: WorldPerson) -> String:
	if not person.neighbor.is_empty(): return streets.describe(person)
	if person.resident_id==SOUTH_TRADER:
		if person.dead: return "柳禾生前独自往返白骨山与三叉山。余下的货物都在行囊里。"
		return "独自往返白骨山崖下营和三叉山谷底营，随身买卖月兰花瓣、绷带和青竹酒。货物有限，沿途不补货。\n当前："+person.activity+"\n下一站："+person.route_names[person.route_index]
	if person.ice_trapped(): return "寒冰封住了四周，只能隔着冰层看见人影。此处无法交谈、交易或接触随身物品。"
	if not person.dead and game.timeline.orders.has(person.resident_id):
		var order:Dictionary=game.timeline.orders[person.resident_id]
		return "%s · %s\n%s"%[person.activity,order.place,order.speech]
	if CanonPeople.has(person.resident_id):
		return CanonPeople.PEOPLE[person.resident_id].summary+"\n当前："+person.activity+"\n下一站："+person.route_names[person.route_index]
	var text:String={"villager":"白日在住处与寨中街巷之间走动，夜间回到住处附近歇息。","guard":"沿寨中道路巡逻，遇到强盗会迎敌，附近有人遭你袭击也会出手。","gatherer":"在住处、采集地与歇脚棚之间往返，夜间回程。采集是日常活动表现，不会替玩家领取材料。","traveler":"沿山道在几个落脚点之间步行游历。","merchant":"带着挑夫和镖师往返三寨，途中停驻可交易。货物有限，到达寨中且距上次补货至少十分钟才补满。","porter":"沿队伍走过的路线挑担随行，遇袭时避险。","escort":"跟随商队护送，遇到强盗会迎击。","bandit":"在寨外固定路段游荡，袭击附近行人；不会进入山寨或营地追杀。"}.get(person.role,"")
	text+="\n当前："+person.activity
	if not person.route_names.is_empty(): text+="\n下一站："+person.route_names[person.route_index]
	return text

func can_trade(person: WorldPerson) -> bool:
	return is_instance_valid(person) and (person.role=="merchant" or person.resident_id==SOUTH_TRADER) and PersonExchange.blocker(game,person)==""

func buy(person: WorldPerson, item: String) -> bool:
	if not can_trade(person) or (person.resident_id!=SOUTH_TRADER and not GOODS.has(item)):
		game.last_action_message="行商不在近处，或正处于危险中，无法交易。"
		return false
	return PersonExchange.trade(game,person,item,SettlementData.supply_count(item),true)

func save_data() -> Dictionary:
	var people:Dictionary={}
	for id in actors: people[id]=actors[id].save_data()
	return {"clock":day_clock,"restock":restock_left,"people":people,"streets":streets.save_data()}

func load_data(raw: Variant,navigation_ready:bool=false) -> void:
	clear()
	day_clock=480
	restock_left=600
	initialize(navigation_ready)
	if not raw is Dictionary: return
	day_clock=fposmod(float(raw.get("clock",480)),1440)
	streets.load_data(raw.get("streets"))
	restock_left=clampf(float(raw.get("restock",600)),0,600)
	var people:Variant=raw.get("people",{})
	if people is Dictionary:
		for id in actors:
			if people.get(id) is Dictionary:
				actors[id].load_data(people[id])
				var actor:WorldPerson=actors[id]
				var graph:=graph_for(actor)
				if not graph.is_in_boundsv(TerrainLayers.cell_at(actor.position)): actor.position=actor.home
				if outdoor_blocked(actor.position): actor.position=walkable_position(actor.position,graph)
	# Migrate the former shared caravan stock only when personal inventory is absent.
	var merchant_data:Dictionary=people.get("caravan_merchant",{}) if people is Dictionary else {}
	var goods:Variant=raw.get("stock")
	if not merchant_data.has("possessions") and goods is Dictionary:
		for item in GOODS:
			var count:=clampi(int(goods.get(item,GOODS[item].cap)),0,int(GOODS[item].cap))
			if count>0: stock[item]=count
			else: stock.erase(item)
	set_visible(game.world.on_surface())
