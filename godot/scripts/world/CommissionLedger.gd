class_name CommissionLedger
extends RefCounted

# Optional sandbox economy; these are game arrangements, not novel plot events.
const COUNTERS := ["shop","archive"]
const ORDERS := {
	"timber":{"name":"竹楼修缮","desc":"交付木料，帮助寨民修补竹楼。","items":{"timber":6},"stones":10,"reward":{"moon_petals":10},"cooldown":300.0},
	"rubble":{"name":"山路补石","desc":"为寨外山路筹集石料。","items":{"rubble":6},"stones":10,"reward":{"bandage":2},"cooldown":300.0},
	"east_trail":{"name":"东麓踏查","desc":"亲自到三处地点按 E，带回山路见闻。","sites":["bamboo_hollow","river_ford","central_camp"],"stones":45,"reward":{"bamboo_wine":2},"cooldown":0.0},
	"south_trail":{"name":"南麓访踪","desc":"踏查南麓竹坡、歇脚棚与南山石径。","sites":["south_bamboo","old_camp","south_pass"],"stones":50,"reward":{"bandage":3},"cooldown":0.0},
	"mountain_notes":{"name":"青茅山行记","desc":"记录原山路的九处探索点，东岭与南荒新地点不计入本项。","sites":["bamboo_hollow","river_ford","high_ridge","stone_gully","south_bamboo","old_camp","cedar_pool","south_pass","central_camp"],"stones":120,"reward":{"jade":2},"cooldown":0.0},
	"southland_banks":{
		"name":"黄龙江两岸","desc":"商队担心江水上涨，想摸清三条过江路。",
		"sites":["southland_willow","southland_ferry","southland_isle","southland_shoal"],
		"stones":60,"reward":{"bamboo_wine":2},"cooldown":0.0},
	"southland_gorge":{
		"name":"白骨山绕峡","desc":"为避开峡口落石，脚夫想经枯松坳绕到东石门。",
		"sites":["southland_scree","southland_ledge","southland_drift","southland_gate"],
		"stones":60,"reward":{"bandage":4},"cooldown":0.0},
	"southland_ridges":{
		"name":"三叉山归路","desc":"三脊环谷，请替采药人认清东西两条回营路。",
		"sites":["southland_fir","southland_talus","southland_hollow","southland_overlook"],
		"stones":60,"reward":{"jade":1},"cooldown":0.0},
}
var states: Dictionary = {}

func state(id: String) -> Dictionary:
	if not states.has(id): states[id]={"accepted":false,"completed":0,"remaining":0.0}
	return states[id]

func at_counter(game: Node) -> bool:
	return game.world.in_interior and game.current_house_id in COUNTERS and game.service_available(game.current_house_id)

func _distance(game: Node, target: Vector2) -> float:
	var origin:=MapPlaces.origin(game)
	var distance:=0.0
	# 只比较同一层的坐标，跨层时沿用山志指向的石阶和地穴。
	for layer in range(game.world.layer,0,-1):
		var portal:Dictionary=game.world.blocks.navigation_portal(origin,layer,0,target)
		if portal.is_empty(): return INF
		distance+=origin.distance_to(portal.pos)
		origin=portal.to_pos
	return distance+origin.distance_to(target)

func next_counter(game: Node) -> Dictionary:
	var closest:Dictionary={}
	var distance:=INF
	for id in COUNTERS:
		if not game.service_available(id): continue
		var house:=MountainJourney.house(id)
		var door:Vector2=house.pos+Vector2(0,40)
		var steps:=_distance(game,door)
		if steps<distance:
			distance=steps
			closest={"id":id,"name":house.name,"pos":door,"kind":"counter"}
	return closest

func accept(id: String, game: Node) -> bool:
	if not ORDERS.has(id) or not at_counter(game):
		game._action_message("到古月商铺或学堂的委托处接取。")
		return false
	var s:=state(id)
	if s.accepted or s.remaining>0 or (s.completed>0 and ORDERS[id].cooldown==0): return false
	s.accepted=true
	if not game.save_game():
		s.accepted=false
		game._action_message("保存失败，委托尚未接取，请重试。")
		return false
	var hint:="可随时游历，完成后回来交付。"
	if ready(id,game):
		hint=reward_blocker(id,game)
		if hint.is_empty(): hint="条件已齐，可直接交付。"
	game._action_message("已接取「"+ORDERS[id].name+"」。"+hint)
	return true

func _missing(id: String, game: Node) -> Dictionary:
	var d:Dictionary=ORDERS[id]
	var inv:Inventory=game.get_node("/root/Inv")
	var missing:Dictionary={"items":{},"sites":[]}
	for item in d.get("items",{}):
		var deficit:=int(d.items[item])-inv.get_item_count(item)
		if deficit>0: missing.items[item]=deficit
	for site in d.get("sites",[]):
		if not game.visited_sites.has(site): missing.sites.append(site)
	return missing

func requirements_met(id: String, game: Node) -> bool:
	if not ORDERS.has(id): return false
	var missing:=_missing(id,game)
	return missing.items.is_empty() and missing.sites.is_empty()

func progress(id: String, game: Node) -> String:
	if not ORDERS.has(id): return ""
	var d:Dictionary=ORDERS[id]
	var missing:=_missing(id,game)
	var lines:Array[String]=[]
	var inv:Inventory=game.get_node("/root/Inv")
	for item in d.get("items",{}):
		var note:="还缺 %d 份"%missing.items[item] if missing.items.has(item) else "已备齐"
		lines.append("%s %d/%d · %s"%[inv.get_item_name(item),inv.get_item_count(item),d.items[item],note])
	if d.has("sites"):
		var names:Array[String]=[]
		for site in World.EXPLORATION_SITES:
			if site.id in missing.sites: names.append(site.name)
		lines.append("已踏查 %d/%d 处"%[d.sites.size()-missing.sites.size(),d.sites.size()])
		if not names.is_empty(): lines.append("尚缺 "+"、".join(names))
		# 南境委托直接展示缘由，缺少的地名另起一行，接取后也能查看。
		if id.begins_with("southland_"): return d.desc+"  "+"\n".join(lines)
	return " · ".join(lines)

# 交付资格只看接取和条件。柜台和背包容量不足都不丢失资格。
func ready(id: String, game: Node) -> bool:
	return ORDERS.has(id) and state(id).accepted and requirements_met(id,game)

func reward_blocker(id: String, game: Node) -> String:
	var inv:Inventory=game.get_node("/root/Inv")
	var reward:Dictionary=ORDERS[id].reward
	for item in reward:
		var missing:=int(reward[item])-inv.room_for(item)
		if missing>0: return "请先为%s腾出 %d 份容量。"%[inv.get_item_name(item),missing]
	return ""

func submit(id: String, game: Node) -> bool:
	if not at_counter(game) or not ready(id,game):
		game._action_message("需完成委托条件，并回到商铺或学堂交付。")
		return false
	var d:Dictionary=ORDERS[id]
	var s:=state(id)
	var inv:Inventory=game.get_node("/root/Inv")
	var blocker:=reward_blocker(id,game)
	if not blocker.is_empty():
		game._action_message(blocker+"委托和材料都已保留。")
		return false
	var old_bag:=inv.items.duplicate()
	var old_state:=s.duplicate()
	# Close the transaction before inventory signals refresh other interfaces.
	s.accepted=false
	s.completed+=1
	s.remaining=d.cooldown
	for item in d.get("items",{}): inv.remove_item(item,int(d.items[item]))
	game.player.crystals+=int(d.stones)
	for item in d.reward: inv.add_item(item,int(d.reward[item]))
	if not game.save_game():
		s.clear()
		s.merge(old_state)
		inv.items=old_bag
		game.player.crystals-=int(d.stones)
		game.inventory_ui.refresh_inventory()
		game._action_message("保存失败，委托和材料已恢复，可重新交付。")
		return false
	game._action_message("交付「%s」：元石 +%d，补给已放入背包。"%[d.name,d.stones])
	return true

func tick(delta: float) -> void:
	for s in states.values(): s.remaining=maxf(0,float(s.remaining)-delta)

func save_data() -> Dictionary:
	return states.duplicate(true)

func load_data(data: Dictionary) -> void:
	states.clear()
	for id in data:
		if not ORDERS.has(id) or not data[id] is Dictionary: continue
		var raw:Dictionary=data[id]
		var completed:=maxi(0,int(raw.get("completed",0)))
		var cooldown:=float(ORDERS[id].cooldown)
		var finished:=completed>0 and cooldown==0
		states[id]={"accepted":not finished and bool(raw.get("accepted",false)),"completed":completed,"remaining":clampf(float(raw.get("remaining",0)),0,cooldown)}

func next_site(id: String, game: Node) -> Dictionary:
	if not ORDERS.has(id): return {}
	var s:=state(id)
	if s.remaining>0 or (s.completed>0 and ORDERS[id].cooldown==0): return {}
	var missing:=_missing(id,game)
	var next:Dictionary={}
	var best_wait:=INF
	var best_distance:=INF
	for site in World.EXPLORATION_SITES:
		# 采集点优先选已刷新的。踏查只需按 E，采集冷却不妨碍记录。
		if site.id not in missing.sites and not missing.items.has(site.kind): continue
		var wait:=float(game.poi_cd.get(site.id,0)) if missing.items.has(site.kind) else 0.0
		var distance:=_distance(game,MountainJourney.surface_point(site))
		if wait<best_wait or (wait==best_wait and distance<best_distance):
			best_wait=wait
			best_distance=distance
			next=site
	return next
