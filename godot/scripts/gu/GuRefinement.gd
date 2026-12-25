class_name GuRefinement
extends RefCounted

# 每个材料位对应一只实例，顺序同时决定产物继承哪个快捷位。
static func requirements(recipe: String) -> Array[String]:
	var result:Array[String]=[]
	if not GuProgression.RECIPES.has(recipe): return result
	var inputs:Dictionary=GuProgression.RECIPES[recipe].inputs
	for tid in inputs:
		for i in int(inputs[tid]): result.append(tid)
	return result

static func available(game: Node, recipe: String) -> Dictionary:
	var result:={}
	if not GuProgression.RECIPES.has(recipe): return result
	var gus:GuManager=game.get_node("/root/Gus")
	var hunger:HungerSystem=game.get_node("/root/Hunger")
	var seen:={}
	for gu in gus.owned_gus:
		# 异常存档中同一 ID 可能指向两只蛊，按 ID 移除会有歧义。
		if seen.has(gu.id):
			result.erase(gu.id)
			continue
		seen[gu.id]=true
		if gu.id.is_empty() or not GuProgression.RECIPES[recipe].inputs.has(gu.template_id): continue
		if gu.dead or gu.location not in ["aperture","body"]: continue
		if not hunger.gu_data.has(gu.id) or hunger.gu_data[gu.id].dead: continue
		result[gu.id]=gu
	return result

static func defaults(recipe: String, pool: Dictionary) -> Array[String]:
	var ids:Array[String]=[]
	for tid in requirements(recipe):
		var chosen:=""
		for id in pool:
			if pool[id].template_id==tid and not ids.has(id):
				chosen=id
				break
		ids.append(chosen)
	return ids

# 只有省略选材参数才沿用持有顺序。显式空数组、失效或重复的 ID 都不能自动补位。
static func materials(game: Node, recipe: String, requested: Variant = null) -> Array[GuVirtual]:
	var chosen:Array[GuVirtual]=[]
	var pool:=available(game,recipe)
	var required:=requirements(recipe)
	if requested==null: requested=defaults(recipe,pool)
	if not requested is Array or requested.size()!=required.size(): return []
	for i in required.size():
		if not requested[i] is String: return []
		var gu:GuVirtual=pool.get(requested[i])
		if gu==null or gu.template_id!=required[i] or chosen.has(gu): return []
		chosen.append(gu)
	return chosen

static func blocker(game: Node, recipe: String, requested: Variant = null) -> String:
	return _reason(game,recipe,materials(game,recipe,requested))

static func _reason(game: Node, recipe: String, inputs: Array[GuVirtual]) -> String:
	if not GuProgression.RECIPES.has(recipe): return "尚未核实这条蛊方。"
	if not game.running or game.player.dead: return "需要存活的修行角色。"
	if game.refining: return "请先结束单蛊炼化。"
	if not game.can_meditate(): return "需在安全处合炼，先处理伤势并远离敌人。"
	if game.player.aperture.rank<2: return "需先在 Q 空窍页温养、冲窍，达到二转修为。"
	if inputs.is_empty(): return "材料不足、重复或已失效，请重新选材。"
	var r:Dictionary=GuProgression.RECIPES[recipe]
	if game.player.crystals<int(r.stones): return "元石不足，需要 %d 块。" % int(r.stones)
	if not game.player.aperture.can_spend(float(r.essence)): return "真元不足，先打坐恢复或吸收元石。"
	return ""

static func inheritance(game: Node, inputs: Array[GuVirtual]) -> Dictionary:
	var p:Player=game.player
	var hunger:HungerSystem=game.get_node("/root/Hunger")
	var slots:Array[int]=[]
	var vital:=false
	var fullness:=100.0
	var starving:=0.0
	for gu in inputs:
		vital=vital or p.vital_gu_id==gu.id
		fullness=minf(fullness,hunger.get_hunger(gu.id))
		starving=maxf(starving,hunger.gu_data[gu.id].starving_seconds)
		for i in p.skill_slots.size():
			if p.skill_slots[i]==gu.id: slots.append(i)
	return {"vital":vital,"slots":slots,"fullness":fullness,"starving":starving}

static func fuse(game: Node, recipe: String, requested: Variant = null) -> bool:
	var inputs:=materials(game,recipe,requested)
	var reason:=_reason(game,recipe,inputs)
	if reason!="":
		game._action_message(reason)
		return false
	var r:Dictionary=GuProgression.RECIPES[recipe]
	var p:Player=game.player
	var gus:GuManager=game.get_node("/root/Gus")
	var hunger:HungerSystem=game.get_node("/root/Hunger")
	var carry:=inheritance(game,inputs)
	var essence:=p.aperture.essence
	var refined:=p.aperture.refined_essence
	var rng_state:int=game._rng.state
	if not p.aperture.spend(float(r.essence)): return false
	p.crystals-=int(r.stones)
	var result:GuVirtual
	# 登记只增删、不改原供养对象，浅拷贝能保留原实例及引用。
	var before:={}
	if game._rng.randf()<float(r.chance):
		before={"instances":gus.owned_gus.duplicate(),"active":gus.active_gu,"food":hunger.gu_data.duplicate(),
			"owned":p.owned.duplicate(),"discovered":p.discovered.duplicate(),"vital":p.vital_gu_id,"slots":p.skill_slots.duplicate()}
		for gu in inputs:
			p.owned.erase(gu.template_id)
			gus.remove_gu(gu.id)
		result=gus.add_gu(recipe)
		p.owned.append(recipe)
		if not p.discovered.has(recipe): p.discovered.append(recipe)
		if carry.vital: p.vital_gu_id=result.id
		for slot in carry.slots: p.skill_slots[slot]=""
		if not carry.slots.is_empty(): p.skill_slots[carry.slots[0]]=result.id
		result.hunger=carry.fullness
		hunger.gu_data[result.id].current_hunger=carry.fullness
		hunger.gu_data[result.id].starving_seconds=carry.starving
		gus.set_active_gu(result)
	if not game.save_game():
		p.aperture.essence=essence
		p.aperture.refined_essence=refined
		p.crystals+=int(r.stones)
		game._rng.state=rng_state
		if result!=null:
			gus.owned_gus.assign(before.instances)
			gus.active_gu=before.active
			hunger.gu_data=before.food
			p.owned.assign(before.owned)
			p.discovered.assign(before.discovered)
			p.vital_gu_id=before.vital
			p.skill_slots.assign(before.slots)
		game._action_message("保存失败，合炼已撤回。元石、真元和材料蛊均已恢复。")
		return false
	# 临时状态和特效只在写盘成功后处理。
	game.stop_meditation("")
	game.stop_gu_training("")
	if result==null:
		game._action_message("合炼失败，已消耗本次元石和真元，材料蛊全部保留。")
		return false
	for gu in inputs:
		p.gu_effects.cancel(gu.id)
		if gu.id==p.jade_guard_id: p.jade_guard=false
		if p.light_support_id==gu.id: p.light_support_id=""
	if not carry.slots.is_empty(): result.cast_left=0.8
	p.gu_bar.rebuild(p,gus)
	game.aperture_ui.selected_id=result.id
	game.fx.gu.emit("awaken",p.position,recipe,0.8)
	game._action_message("合炼成功，%s已收入空窍。"%result.name)
	return true
