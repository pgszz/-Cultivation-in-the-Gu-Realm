class_name EnvironmentInteractions
extends RefCounted

## 有限沙盒反应：具体蛊声明 water/fire/frost，不按道途自动推断。
var cells: Dictionary = {}
var save_delay := 0.0
var dirty := false

func key(cell: Vector2i, layer: int) -> String:
	return "%d:%d:%d" % [layer,cell.x,cell.y]

func state(cell: Vector2i, layer: int) -> Dictionary:
	return cells.get(key(cell,layer),{})

func frozen(cell: Vector2i, layer: int) -> bool:
	return float(state(cell,layer).get("frost",0))>0

func label(cell: Vector2i, layer: int, block_id: String = "") -> String:
	var s:=state(cell,layer)
	if s.get("rock","")!="":
		if block_id!="" and s.rock!=block_id: return ""
		if s.heat>0: return "灼热 %.1fs · 用水或霜急冷" % s.heat
		if s.split: return "冻裂 %.1fs · 用火崩岩或下钻" % s.frost
		if s.frost>0: return "结霜 %.1fs · 用火或凿岩蛊击碎" % s.frost
		if s.wet>0: return "岩隙渗水 %.1fs · 用霜冻裂" % s.wet
	if float(s.get("frost",0))>0: return "结霜 %.1fs" % s.frost
	if float(s.get("burn",0))>0: return "燃烧 %.1fs" % s.burn
	if float(s.get("wet",0))>0: return "潮湿 %.1fs" % s.wet
	return ""

func reaction_kind(projectile: Dictionary) -> String:
	var id:=String(projectile.get("gu_id",""))
	var legacy:Dictionary={"stream_gu":"water","ember_moth":"fire","frost_midge":"frost"}
	return String(legacy.get(id,projectile.get("reaction","")))

func _fresh(cell: Vector2i, layer: int) -> Dictionary:
	return {"layer":layer,"x":cell.x,"y":cell.y,"wet":0.0,"frost":0.0,"burn":0.0,"heat":0.0,"split":false,"rock":"","tick":0.0,"object":""}

func _store(k: String, s: Dictionary) -> void:
	if cells.size()>=192 and not cells.has(k): cells.erase(cells.keys()[0])
	cells[k]=s

func clear_rock(cell: Vector2i, layer: int) -> void:
	if state(cell,layer).get("rock","")!="": cells.erase(key(cell,layer))

# 相邻水面只冻结一圈，不能越岸或跨过洞壁。
func _freeze_pool(game: Node, cell: Vector2i) -> void:
	var layer:int=game.world.layer
	for dir:Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
		var next:=cell+dir
		if not game.world.water_at(TerrainLayers.center(next)): continue
		var ice:=_fresh(next,layer)
		ice.frost=6.0
		_store(key(next,layer),ice)

func react_cell(game: Node, cell: Vector2i, projectile: Dictionary, obstacle: Dictionary = {}) -> float:
	var kind:=reaction_kind(projectile)
	var drill:=String(projectile.get("gu_id","")) in ["burrow_grub","mountain_borer"]
	if game.world.in_interior or game.shang_city.active or (not drill and kind not in ["water","fire","frost"]): return 0
	var layer:int=game.world.layer
	if not game.world.blocks.valid(cell,layer): return 0
	var block:Dictionary={}
	if obstacle.is_empty() or obstacle.get("block",false):
		block=game.world.blocks.info(cell,layer,obstacle.get("lateral",false))
	var rock:String=block.id if block.get("kind",0) in [1,3,4] else ""
	var k:=key(cell,layer)
	var s:=state(cell,layer)
	if s.is_empty() or s.get("rock","")!=rock:
		s=_fresh(cell,layer)
		s.rock=rock
	var pos:=TerrainLayers.center(cell)
	var water:bool=game.world.water_at(pos)
	var bonus:=0.0
	if drill:
		if rock=="" or s.frost<=0: return 0
		cells.erase(k)
		reaction(game,pos,"碎冰破岩",Color("9ce5f4"))
		return 60.0
	match kind:
		"water":
			if s.heat>0:
				s.heat=0.0
				bonus=60.0
				reaction(game,pos,"急冷碎岩",Color("f0d6be"))
			elif s.burn>0: reaction(game,pos,"浇熄",Color("9cdae2"))
			s.burn=0.0
			s.wet=6.0
		"frost":
			if s.burn>0:
				s.burn=0.0
				reaction(game,pos,"冷却灭火",Color("a8dfed"))
			s.frost=6.0
			if s.heat>0:
				s.heat=0.0
				bonus=72.0
				reaction(game,pos,"骤寒崩岩",Color("b9ebef"))
			elif rock!="" and s.wet>0:
				s.wet=0.0
				s.split=true
				bonus=48.0
				reaction(game,pos,"岩隙冻裂",Color("98e5f2"))
			elif water or s.wet>0:
				s.wet=0.0
				if water: _freeze_pool(game,cell)
				reaction(game,pos,"水面结冰" if water else "湿地凝霜",Color("c1e9f3"))
		"fire":
			if s.frost>0:
				s.frost=0.0
				s.wet=4.0
				if not water:
					bonus=60.0 if s.split else 24.0
					reaction(game,pos,"冻岩爆裂" if s.split else "冷热崩裂",Color("edc3a1"))
					s.split=false
				else: reaction(game,pos,"融冰",Color("b8dce4"))
			elif water or s.wet>0 or (rock=="" and game.weather.rains_at(game.world,cell)):
				s.wet=3.0 if water else 0.0
				s.burn=0.0
				reaction(game,pos,"蒸汽 · 火焰熄灭",Color("c9dedd"))
			elif rock!="":
				s.heat=6.0
				reaction(game,pos,"岩面灼热",Color("ffac6d"))
			else:
				var object_id:=String(obstacle.get("id",""))
				if game.world.destruction.objects.has(object_id):
					var obj:Dictionary=game.world.destruction.objects[object_id]
					if obj.kind in ["tree","bamboo","house","furniture","bonfire"]:
						s.object=object_id
						s.burn=4.0
						reaction(game,pos,"木质引燃",Color("efaa64"))
	_store(k,s)
	game.world.queue_redraw()
	return bonus

func react_actor(game: Node, actor: Node2D, projectile: Dictionary) -> void:
	if actor.dead: return
	var s:Dictionary=actor.status if actor is Enemy else game.player.utility_gu.person_status.get(actor.resident_id,{})
	for effect in ["wet","frozen","burn","slow","bind","poison"]:
		if not s.has(effect): s[effect]=0.0
	game.weather.soak(game.world,actor.position,s)
	var kind:=reaction_kind(projectile)
	if kind=="water":
		if s.burn>0: reaction(game,actor.position,"浇熄",Color("9cdae2"))
		s.burn=0.0
		s.wet=6.0
	elif kind=="fire":
		if s.wet>0 or s.frozen>0:
			s.wet=0.0
			s.frozen=0.0
			s.burn=0.0
			reaction(game,actor.position,"蒸汽 · 燃烧抵消",Color("c9dedd"))
		else:
			s.burn=maxf(s.burn,float(projectile.get("burn",0)))
			if s.bind>0:
				s.bind=0.0
				reaction(game,actor.position,"藤蔓燃断",Color("efaa64"))
	elif kind=="frost":
		s.burn=0.0
		if s.wet>0:
			s.wet=0.0
			s.frozen=2.0
			reaction(game,actor.position,"湿身冻结",Color("b8e5f5"))
	else: s.burn=maxf(s.burn,float(projectile.get("burn",0)))
	for effect in ["wet","slow","bind","poison"]: s[effect]=maxf(s[effect],float(projectile.get(effect,0)))
	if actor is Npc: game.player.utility_gu.person_status[actor.resident_id]=s

func reaction(game: Node, pos: Vector2, title: String, color: Color) -> void:
	game.fx.text(pos.x,pos.y-38,title,color,14)
	game.fx.ring(pos.x,pos.y,color,5,36,0.65)
	game.fx.burst(pos.x,pos.y-4,color,12,75,0.7)
	game.record_reaction(title)

func tick(delta: float, game: Node) -> void:
	if game.paused or not game.running or game.player.dead or game.shang_city.active: return
	save_delay+=delta
	for k in cells.keys():
		var s:Dictionary=cells[k]
		# Inactive floors do not silently burn while the player is elsewhere.
		if s.layer!=game.world.layer or game.world.in_interior: continue
		if s.burn>0 and game.weather.rains_at(game.world,Vector2i(s.x,s.y)):
			s.burn=0.0
			s.wet=maxf(s.wet,1.5)
			game.world.queue_redraw()
		var burned:=minf(delta,float(s.burn))
		for effect in ["wet","frost","burn","heat"]: s[effect]=maxf(0,float(s[effect])-delta)
		if s.frost<=0: s.split=false
		s.tick+=burned
		if s.tick>=0.5 or (s.burn<=0 and s.tick>0):
			if s.object!="" and not game.world.destruction.broken(s.object):
				# A house fire is anchored inside its bay. Do not retarget a neighbouring wall after it falls.
				var radius:=0 if String(s.object).begins_with("house:") else 40
				var hits:Array=game.strike_world(TerrainLayers.center(Vector2i(s.x,s.y)),radius,s.tick*8.0,"fire",Vector2.ZERO,-1,false,s.object,false)
				if radius==0 and (hits.is_empty() or hits[0].get("breach",false)): s.burn=0.0
				dirty=dirty or hits.any(func(hit:Dictionary): return float(hit.damage)>0)
			s.tick=0.0
		if s.wet<=0 and s.frost<=0 and s.burn<=0 and s.heat<=0:
			cells.erase(k)
			game.world.queue_redraw()
	if dirty and save_delay>=0.5:
		dirty=false
		save_delay=0.0
		game.save_game()

func draw(canvas: Node2D, game: Node, view: Rect2) -> void:
	for s in cells.values():
		if s.layer!=game.world.layer: continue
		var pos:=Vector2(s.x,s.y)*32
		if not view.grow(32).has_point(pos): continue
		if s.heat>0:
			canvas.draw_rect(Rect2(pos+Vector2.ONE,Vector2(30,30)),Color(0.91,0.26,0.08,0.38))
			canvas.draw_polyline(PackedVector2Array([pos+Vector2(3,22),pos+Vector2(12,18),pos+Vector2(10,11),pos+Vector2(27,5)]),Color("ffbb61"),2,true)
		elif s.frost>0:
			if s.split:
				canvas.draw_polyline(PackedVector2Array([pos+Vector2(3,3),pos+Vector2(17,14),pos+Vector2(11,20),pos+Vector2(24,29)]),Color("134467"),5,true)
			canvas.draw_rect(Rect2(pos+Vector2(1,1),Vector2(30,30)),Color(0.65,0.88,0.96,0.65))
			canvas.draw_polyline(PackedVector2Array([pos+Vector2(4,6),pos+Vector2(18,14),pos+Vector2(7,25)]),Color("def5f4"),1.5,true)
		elif s.wet>0:
			canvas.draw_rect(Rect2(pos+Vector2(2,2),Vector2(28,28)),Color(0.18,0.48,0.59,0.3))
			canvas.draw_arc(pos+Vector2(16,16),10,0,PI,12,Color(0.6,0.85,0.92,0.6),1.2,true)
		if s.burn>0:
			for i in 3:
				var base:=pos+Vector2(7+i*8,26)
				canvas.draw_colored_polygon(PackedVector2Array([base-Vector2(5,0),base+Vector2(sin(s.burn*12+i)*4,-14-i*3),base+Vector2(5,0)]),Color("f1ac5e"))

func save_data() -> Dictionary:
	return cells.duplicate(true)

func load_data(raw: Variant) -> void:
	cells.clear()
	dirty=false
	save_delay=0.0
	if not raw is Dictionary: return
	for k in raw:
		if cells.size()>=192: break
		if not raw[k] is Dictionary: continue
		var s:Dictionary=raw[k].duplicate()
		var layer:=int(s.get("layer",-1))
		# 负坐标现在可能在地表范围内，缺失字段不能再用 -1 代替。
		if not s.has("x") or not s.has("y"): continue
		var cell:=Vector2i(int(s.x),int(s.y))
		if layer not in [0,1,2] or not TerrainLayers.cells(layer).has_point(cell) or str(k)!=key(cell,layer): continue
		for effect in ["wet","frost","burn","tick","heat"]:
			var value:=float(s.get(effect,0))
			s[effect]=clampf(value,0,6) if is_finite(value) else 0.0
		s.object=String(s.get("object",""))
		s.rock=String(s.get("rock",""))
		if not s.rock.begins_with(str(k)+":"): s.rock=""
		if s.rock=="": s.heat=0.0
		s.split=s.rock!="" and s.frost>0 and s.get("split",false)==true
		cells[k]=s
