class_name DestructionSystem
extends Node

var world: Node
var objects: Dictionary = {}
var structures: Dictionary = {}
# 树石按格注册，其他固定物件按室内 ID 分组。保持原有的先树石后建筑顺序。
var _fixtures:Dictionary={}
# 地表注册了大量远处的树、竹和岩块。所有受击、修缮和读档都走 _sync_visual。
# 这里只保留受损编号，具体耐久仍从物件本身取，快照绝不持有可变对象。
var _damaged:Dictionary={}

var wood_impacts: Dictionary = {}
var changed := false
var salvaged: Dictionary = {}

const REACH := 88.0
const STRUCTURE_VERSION := 2
# 墙面按段计耐久，避免长墙反而更薄。旧档中墙面总耐久固定为 200。
const BUILDINGS := {
	"house":{"hp":720,"hardness":3.0,"former":320},
	"hall":{"hp":900,"hardness":3.5,"former":320},
	"city":{"hp":1080,"hardness":4.0,"former":360},
	"cave":{"hp":960,"hardness":4.0,"former":320},
	"cave_wall":{"hp":840,"hardness":4.0,"former":200},
	"wall":{"hp":84,"hardness":3.0,"former":200},
	"furniture":{"hp":108,"hardness":1.5,"former":60},
	"plank":{"hp":72,"hardness":1.5,"former":36},
	"bonfire":{"hp":90,"hardness":1.5,"former":70},
	"furnace":{"hp":360,"hardness":3.5,"former":240},
	"landmark":{"hp":320,"hardness":3.0,"former":180},
}
const REPAIR_COSTS := {
	"plank":{"timber":1}, "house":{"timber":12,"rubble":8}, "wall":{"timber":2,"rubble":6},
	"furniture":{"timber":4}, "bonfire":{"timber":3}, "furnace":{"timber":2,"rubble":6},
}
const SALVAGE := {
	"tree":{"timber":2}, "bamboo":{"timber":2}, "rock":{"rubble":3},
	"house":{"timber":4,"rubble":2}, "wall":{"rubble":2}, "furniture":{"timber":2},
	"bonfire":{"timber":1}, "furnace":{"rubble":3}, "landmark":{"rubble":1},
	"cave":{"rubble":4}, "mountain":{"rubble":8},
}

func register_building(id: String, kind: String, rect: Rect2, visual: Node = null, house: String = "") -> void:
	var key:=kind
	if id.begins_with("shang:"): key="city"
	elif id in ["house:ancestral","house:bai","house:xiong"]: key="hall"
	elif kind=="wall" and SettlementData.is_cave(house): key="cave_wall"
	var values:Dictionary=BUILDINGS[key]
	var count:=HouseStructure.section_count(rect) if key=="wall" else 1
	register(id,kind,rect,values.hp*count,values.hardness,visual,Vector2i(-1,-1),house)
	objects[id].former_hp=values.former

func register(id: String, kind: String, rect: Rect2, hp: float, hardness: float, visual: Node = null, tile: Vector2i = Vector2i(-1,-1), house: String = "") -> void:
	if not _damaged.is_empty(): _damaged.erase(id)
	if not id.begins_with("tile:") and not objects.has(id):
		if not _fixtures.has(house): _fixtures[house]=[]
		_fixtures[house].append(id)
	objects[id]={"id":id,"kind":kind,"rect":rect,"hp":hp,"max_hp":hp,"hardness":hardness,"visual":visual,"tile":tile,"house":house}
	if kind=="house" or (kind=="wall" and not SettlementData.is_cave(house)):
		objects[id].structure=HouseStructure.new(hp,rect if kind=="wall" else Rect2())
		structures[id]=objects[id].structure
	if visual != null:
		if kind=="house": visual.structure=objects[id].structure
		visual.object_id=id
		visual.hp=hp
		visual.max_hp=hp

func broken(id: String) -> bool:
	return objects.has(id) and float(objects[id].hp)<=0.0

func structure_blocks(id: String, rect: Rect2, point: Vector2, radius: float) -> bool:
	if not rect.grow(radius).has_point(point): return false
	var obj:Dictionary=objects[id]
	return obj.hp>0 and (not obj.has("structure") or obj.structure.blocks(rect,point,radius))

func health(id: String) -> float:
	return float(objects[id].hp) if objects.has(id) else 0.0

func object_name(id: String) -> String:
	if id.begins_with("shang:"):
		return String(ShangCityData.building(id.trim_prefix("shang:")).get("name","商家城建筑"))
	if not objects.has(id): return "未知物件"
	if id.begins_with("house:"):
		for h in World.HOUSE_DATA:
			if id=="house:"+h.id: return h.name
	if id.begins_with("interior:"):
		if objects[id].kind=="plank": return "木地板 %d行%d列"%[int(id.get_slice(":",4))+1,int(id.get_slice(":",3))+1]
		return {"bed":"床榻 / 置物架","desk":"桌案","storage":"储物箱","wall_n":"北墙","wall_w":"西墙","wall_e":"东墙","wall_s_left":"南墙左段","wall_s_right":"南墙右段"}.get(id.get_slice(":",2),"室内陈设")
	if id.begins_with("landmark:"):
		for lm in World.LANDMARKS:
			if id=="landmark:"+lm.type: return lm.name
	return {"tree":"树木","bamboo":"青矛竹","rock":"岩石","mountain":"山体","bonfire":"篝火架","furnace":"旧炉"}.get(objects[id].kind,"地物")

func state_text(id: String) -> String:
	var obj: Dictionary=objects[id]
	if float(obj.hp)<=0: return "已毁损"
	if float(obj.hp)<=float(obj.max_hp)*0.3: return "濒临倒塌"
	if obj.has("structure") and obj.structure.breached(): return "局部坍塌"
	if float(obj.hp)<float(obj.max_hp): return "已受损"
	return "完好"

func required_attack(id: String, power: float = 1.0) -> float:
	if not objects.has(id) or power<=0: return INF
	var hardness:float=objects[id].hardness
	return hardness*maxf(1.0,hardness)/power

func damage_amount(id: String, damage: float, power: float = 1.0, element: String = "none") -> float:
	if not objects.has(id) or damage<=0 or power<=0: return 0.0
	var hardness: float=objects[id].hardness
	var amount:=damage*power/maxf(1.0,hardness)
	# 木屋起火后每半秒结算，分次灼烧不重复过冲击门槛。
	if element=="fire" and objects[id].kind=="house": return amount
	return amount if damage>=required_attack(id,power) else 0.0

func within_reach(id: String, pos: Vector2, house: String) -> bool:
	if world.layer>0: return false
	if not objects.has(id) or objects[id].house!=house: return false
	var rect: Rect2=objects[id].rect
	return pos.distance_to(pos.clamp(rect.position,rect.end))<=REACH

func _candidates(pos:Vector2,radius:float,house:String) -> Array:
	if house!="": return _fixtures.get(house,[])
	# 距离判定包含矩形右、下边界，查询下限恰在格线时也要检查前一格。
	var lo:=TerrainLayers.cell_at(pos-Vector2.ONE*radius)-Vector2i.ONE
	var hi:=TerrainLayers.cell_at(pos+Vector2.ONE*radius)
	var ids:Array=[]
	for y in range(maxi(GameData.MAP_MIN.y,lo.y),mini(GameData.MAP_END.y,hi.y+1)):
		for x in range(maxi(GameData.MAP_MIN.x,lo.x),mini(GameData.MAP_END.x,hi.x+1)):
			var id:="tile:%d:%d"%[x,y]
			if objects.has(id): ids.append(id)
	ids.append_array(_fixtures.get("",[]))
	return ids

func nearby(pos: Vector2, house: String) -> Array:
	var found: Array=[]
	for id in _candidates(pos,REACH,house):
		if not within_reach(id,pos,house): continue
		if objects[id].kind=="plank" and objects[id].hp>=objects[id].max_hp: continue
		var rect: Rect2=objects[id].rect
		found.append({"id":id,"distance":pos.distance_to(pos.clamp(rect.position,rect.end))})
	found.sort_custom(func(a: Dictionary,b: Dictionary):
		if is_equal_approx(a.distance,b.distance): return String(a.id)<String(b.id)
		return a.distance<b.distance
	)
	return found

func repairable(id: String) -> bool:
	if not objects.has(id): return false
	var obj: Dictionary=objects[id]
	return REPAIR_COSTS.has(obj.kind) and not SettlementData.is_cave(obj.house)

func repair_cost(id: String) -> Dictionary:
	if not repairable(id): return {}
	var obj: Dictionary=objects[id]
	var missing:=1.0-float(obj.hp)/float(obj.max_hp)
	if missing<=0: return {}
	var cost: Dictionary={}
	for item in REPAIR_COSTS[obj.kind]:
		cost[item]=maxi(1,ceili(float(REPAIR_COSTS[obj.kind][item])*missing))
	return cost

func salvage_yield(id: String) -> Dictionary:
	if not objects.has(id) or salvaged.has(id): return {}
	return SALVAGE.get(objects[id].kind,{}).duplicate()

func repair(id: String, inv: Inventory) -> bool:
	var cost:=repair_cost(id)
	if cost.is_empty(): return false
	for item in cost:
		if not inv.has_item(item,int(cost[item])): return false
	for item in cost: inv.remove_item(item,int(cost[item]))
	objects[id].hp=objects[id].max_hp
	if objects[id].has("structure"): objects[id].structure.restore(objects[id].hp)
	wood_impacts.erase(id)
	_sync_visual(objects[id])
	changed=true
	return true

func hit_area(center: Vector2, radius: float, damage: float, power: float, house: String = "", direction: Vector2 = Vector2.ZERO, cone: float = -1.0, only_id: String = "", element: String = "none", impact_dir: Vector2 = Vector2.ZERO) -> Array:
	var hits: Array=[]
	if damage<=0 or power<=0 or radius<0: return hits
	if world.layer>0 and not world.in_interior: return hits
	# Resolve all contacts against the original cover, before opening any breaches.
	var contacts:Array=[]
	if only_id!="" and not objects.has(only_id): return hits
	for id in ([only_id] if only_id!="" else _candidates(center,radius,house)):
		if not objects.has(id): continue
		var obj:Dictionary=objects[id]
		if obj.house!=house or float(obj.hp)<=0.0: continue
		if obj.kind=="plank" and only_id=="": continue
		var r:Rect2=obj.rect
		var nearest:=center.clamp(r.position,r.end)
		var offset:=nearest-center
		if offset.length()>radius: continue
		var section:=-1
		if obj.has("structure"):
			var contact:Dictionary=obj.structure.contact(r,center,radius,direction,cone)
			if contact.is_empty(): continue
			section=contact.bay
			nearest=contact.point
		elif direction!=Vector2.ZERO and offset.length()>2 and offset.normalized().dot(direction)<cone: continue
		if direction!=Vector2.ZERO and not world.attack_clear(center,nearest,id): continue
		contacts.append({"id":id,"pos":nearest,"section":section})
	for contact in contacts:
		var id:String=contact.id
		var obj:Dictionary=objects[id]
		var nearest:Vector2=contact.pos
		var amount := minf(float(obj.hp),damage_amount(id,damage,power,element))
		if amount<=0:
			hits.append({"id":id,"pos":nearest,"damage":0.0,"hp":obj.hp,"destroyed":false,"kind":obj.kind,"blocked":true,"loot":{}})
			continue
		var breach:=false
		var opened:Array=[]
		if obj.kind in ["tree","bamboo","furniture"]:
			var push:=impact_dir if not impact_dir.is_zero_approx() else direction
			if push.is_zero_approx(): push=obj.rect.get_center()-center
			var previous:=int(wood_impacts.get(id,1))
			var side:=signi(previous) if absf(push.normalized().x)<0.12 else int(signf(push.x))
			wood_impacts[id]=side*(2 if element=="fire" or absi(previous)==2 else 1)
		if obj.has("structure"):
			var structure:HouseStructure=obj.structure
			var previous:=structure.hp.duplicate()
			structure.damage(contact.section,amount)
			for i in previous.size():
				if previous[i]>0 and structure.hp[i]<=0: opened.append(i)
			breach=not opened.is_empty()
			obj.hp=structure.remaining()
		else: obj.hp=maxf(0.0,float(obj.hp)-amount)
		_sync_visual(obj,true,opened)
		var loot: Dictionary={}
		if obj.hp<=0:
			loot=salvage_yield(id)
			salvaged[id]=true
		hits.append({"id":id,"pos":nearest,"damage":amount,"hp":obj.hp,"destroyed":obj.hp<=0.0,"kind":obj.kind,"blocked":false,"loot":loot,"section":contact.section,"breach":breach})
		changed=true
		if obj.hp<=0.0: _remove_collision(obj)
	world.flush_terrain_changes()
	return hits

func _sync_visual(obj: Dictionary, animate: bool = false, opened: Array = []) -> void:
	if obj.hp<obj.max_hp: _damaged[obj.id]=true
	else: _damaged.erase(obj.id)
	world.light_revision+=1
	if is_instance_valid(obj.visual):
		obj.visual.wood_impact=int(wood_impacts.get(obj.id,1))
		obj.visual.sync_damage(float(obj.hp),animate)
	world.queue_redraw()
	if world.interior!=null:
		world.interior.sync_fixture(obj.id,float(obj.hp),animate,opened)
		world.interior.queue_redraw()

func _remove_collision(obj: Dictionary) -> void:
	var tile: Vector2i=obj.tile
	if obj.id.begins_with("tile:"):
		world.map[GameData.surface_index(tile.x,tile.y)]=GameData.T_GRASS
		world.refresh_terrain_tile(tile)

func save_data(reconcile:bool=true) -> Dictionary:
	var data := {}
	# 离场和独立快照完整核对一次，自动存档无需每次扫完五域。
	for id in (objects if reconcile else _damaged):
		if float(objects[id].hp)<float(objects[id].max_hp): data[id]=objects[id].hp
	if reconcile:
		_damaged.clear()
		for id in data: _damaged[id]=true
	return data

func save_sections() -> Dictionary:
	var result:Dictionary={}
	for id in structures:
		var obj:Dictionary=objects[id]
		if obj.hp>0 and obj.hp<obj.max_hp: result[id]=Array(obj.structure.hp)
	return result

func load_data(data: Dictionary, salvage_ids: Array = [], sections: Variant = {}, impacts: Variant = {}, bake:bool=true, version:int=STRUCTURE_VERSION) -> void:
	_damaged.clear()
	wood_impacts.clear()
	if impacts is Dictionary:
		for id in impacts:
			if not objects.has(id) or not data.has(id) or objects[id].kind not in ["tree","bamboo","furniture"]: continue
			var value:Variant=impacts[id]
			if (value is int or value is float) and (absf(value)==1.0 or absf(value)==2.0):
				wood_impacts[id]=int(value)
	salvaged.clear()
	for id in salvage_ids:
		if id is String and objects.has(id): salvaged[id]=true
	for id in objects:
		var obj: Dictionary=objects[id]
		var split:Variant=sections.get(id) if sections is Dictionary else null
		var saved:float=float(data.get(id,obj.max_hp))
		if version<STRUCTURE_VERSION and data.has(id) and obj.has("former_hp"):
			var scale:float=float(obj.max_hp)/obj.former_hp
			saved*=scale
			if split is Array:
				split=split.map(func(value): return value*scale if value is float or value is int else null)
		obj.hp=clampf(saved,0,float(obj.max_hp))
		if obj.has("structure"): obj.structure.restore(obj.hp,split)
		var tile: Vector2i=obj.tile
		if obj.id.begins_with("tile:"):
			world.map[GameData.surface_index(tile.x,tile.y)]=GameData.T_TREE if obj.kind in ["tree","bamboo"] else GameData.T_ROCK
		_sync_visual(obj)
		if obj.hp<=0:
			# Older saves already awarded materials when these objects collapsed.
			salvaged[id]=true
			_remove_collision(obj)
	# 完整进档还要恢复山体和环境，交给主场景统一重建一次。
	if bake: world._bake_textures()
	changed=false
