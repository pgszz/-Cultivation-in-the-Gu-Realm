class_name WolfTide
extends RefCounted

## 纪事的三批野狼走寨外山路，不借用栖息地槽，也不会因玩家换图而重新生成。
const WAVES := [20,115,225]
const SIZE := [2,3,3]
const GUARDS := ["guyue_patrol_0","guyue_patrol_1"]
const GATE := Vector2(912,1136)
const RETREAT_HP := 40.0
const RANGE := 164.0
const FRONT := "古月寨外 · 狼潮防线"
const STATUS_KEYS := ["burn","poison","wet","shock","slow","bleed","bind","frozen","poison_tick"]
const RESOLVED := ["guard","player","breach","gone","legacy"]
var post:=Vector2(1168,1232)
var game:Node
var actors:Dictionary={}
var resolved:Dictionary={}
var paths:Dictionary={}
var bites:Dictionary={}
var recovery:Dictionary={}
var wave:=0
var howl:AudioStreamWAV
const SQUARE := Vector2(528,880)
const SUPPLIES := {
	"bandage":{"name":"绷带 × 2","cost":5,"limit":6,"amount":2},
	"vitality_leaf":{"name":"生机叶","cost":20,"limit":3},
	"far_sight":{"name":"远睛蛊","cost":40,"limit":1}
}
var sentries:Dictionary={}
var purchases:Dictionary={}
var repairs:=0
var turned_in:=0
var kit_wave:=0

func fort_active() -> bool:
	return game.timeline.stage in [3,4,5] and not game.world.destruction.broken("house:home")

func kit_blocker() -> String:
	if not game.running or game.player.dead or game.player.body.unconscious: return "此刻无法领料。"
	if not game.world.in_interior or game.current_house_id!="home" or not fort_active(): return "请到守寨竹楼领料。"
	if game.world.interior.interaction_at(game.player.position)!="home" or game.world.interior.broken("desk"): return "请到完好的案桌前领料。"
	if wave==0: return "首批野狼还未出现，工料尚未送来。"
	if kit_wave>=wave: return "这批工料已领过。"
	var inv:Inventory=game.get_node("/root/Inv")
	if inv.room_for("timber")<1 or inv.room_for("rubble")<1: return "背包装不下一整份工料。"
	return ""

func claim_kit() -> String:
	var why:=kit_blocker()
	if why!="": return why
	var inv:Inventory=game.get_node("/root/Inv")
	var previous:=kit_wave
	var stock:=inv.items.duplicate()
	kit_wave=wave
	inv.add_item("timber")
	inv.add_item("rubble")
	if game.save_game(): return "领得木料、碎石各 1。靠近东门按 F 修缮。"
	kit_wave=previous
	inv.items=stock
	return "领取未能保存，工料已退回。"

func at_post() -> bool:
	return game!=null and game.timeline.stage>=3 and game.world.on_surface() and game.player.position.distance_to(SQUARE)<=70 and game.world.conversation_clear(game.player.position,SQUARE)

func credit_repair(amount:float) -> void:
	if game.timeline.stage in [3,4,5] and wave>0:
		repairs=mini(240,repairs+maxi(0,roundi(amount)))

func balance() -> int:
	var points:=turned_in*20+repairs/6
	for id in purchases: points-=int(purchases[id])*int(SUPPLIES[id].cost)
	return points

func standings() -> Array:
	var rows:=[{"who":"你","score":turned_in*20+repairs/6,"kills":count("player"),"order":0}]
	for i in GUARDS.size():
		var p:WorldPerson=game.population.actors[GUARDS[i]]
		var credit:=sentries.values().count(GUARDS[i])
		rows.append({"who":p.npc_name+(" · 故" if p.dead else ""),"score":credit*20,"kills":credit,"order":i+1})
	rows.sort_custom(func(a,b): return a.score>b.score if a.score!=b.score else a.order<b.order)
	return rows

func trade_blocker(id:String) -> String:
	if not at_post(): return "请到古月寨广场的双幡下办理。"
	if not game.running or game.player.dead or game.player.body.unconscious: return "此刻无法办理。"
	var inv:Inventory=game.get_node("/root/Inv")
	if id=="tide_eyes":
		if not inv.has_item(id) or turned_in>=count("player"): return "没有可交验的山道狼眼。"
		return ""
	if not SUPPLIES.has(id): return "物资未在榜上。"
	var spec:Dictionary=SUPPLIES[id]
	if int(purchases.get(id,0))>=spec.limit: return "这项物资已兑完。"
	if balance()<int(spec.cost): return "战功不足。"
	if spec.has("amount") and inv.room_for(id)<spec.amount: return "行囊已满。"
	return ""

func trade(id:String) -> String:
	var why:=trade_blocker(id)
	if why!="": return why
	var inv:Inventory=game.get_node("/root/Inv")
	var old_stock:=inv.items.duplicate()
	var old_purchases:=purchases.duplicate()
	var old_count:=turned_in
	var p:Player=game.player
	var new_discovery:=not p.discovered.has(id)
	var result:String
	if id=="tide_eyes":
		var amount:=mini(inv.get_item_count(id),count("player")-turned_in)
		if not inv.remove_item(id,amount): return "狼眼数目有误，请再清点。"
		turned_in+=amount
		result="交验 %d 对狼眼，记战功 %d。"%[amount,amount*20]
	else:
		var spec:Dictionary=SUPPLIES[id]
		purchases[id]=int(purchases.get(id,0))+1
		if spec.has("amount"):
			inv.add_item(id,spec.amount)
			result=spec.name+" 已放入背包。"
		else:
			p.captured.append({"id":id,"rank":int(GameData.GU[id].rank),"quality":"normal","progress":0.0})
			if new_discovery: p.discovered.append(id)
			result=spec.name+" 已收入外部行囊，尚未炼化。"
	if game.save_game(): return result
	inv.items=old_stock
	turned_in=old_count
	purchases=old_purchases
	if GameData.GU.has(id):
		p.captured.pop_back()
		if new_discovery: p.discovered.erase(id)
	return "记账失败，战功和物资已退回。"

# 用同一条相位连续的滑音叠加较远的回应，整场共用一份音频。
static func make_howl() -> AudioStreamWAV:
	const RATE:=16000
	var audio:=AudioStreamWAV.new()
	audio.format=AudioStreamWAV.FORMAT_16_BITS
	audio.mix_rate=RATE
	var pcm:=PackedByteArray()
	pcm.resize(RATE*4)
	var phase:=0.0
	for i in RATE*2:
		var t:=float(i)/RATE
		var pitch:=305.0+167.0*smoothstep(0,0.35,t)-121.0*smoothstep(0.46,1.42,t)+5.5*sin(t*24.0)
		phase+=pitch*TAU/RATE
		var wavelet:=sin(phase)+0.28*sin(2*phase)+0.09*sin(3*phase)
		var level:=smoothstep(0,0.2,t)*(1.0-smoothstep(0.55,1.46,t))
		var echo:=pcm.decode_s16((i-7600)*2)*0.32 if i>=7600 else 0.0
		pcm.encode_s16(i*2,int(3300*wavelet*level+echo))
	audio.data=pcm
	return audio

func running() -> bool:
	return game.timeline.stage in [3,4,5] and (wave<WAVES.size() or not actors.is_empty())

func count(kind:String) -> int:
	return resolved.values().count(kind)

func next_in() -> float:
	if wave>=WAVES.size(): return INF
	return game.timeline.due(3)+WAVES[wave]-game.timeline.clock

func summary() -> String:
	var breaches:=count("breach")
	var summary_text:="山口失守" if breaches>0 else "守住山口"
	if running(): summary_text="狼群逼近" if actors.is_empty() else "山道交战"
	if wave==0: return "山口已设防。野狼将沿东南山道下山。"
	if count("legacy")==resolved.size() and actors.is_empty(): return "早先的狼群已经散去，未留下战报。"
	if count("gone")>0 and breaches==0 and not running(): summary_text="狼群退散"
	var line:="%s  ·  巡卫击退 %d  ·  你击倒 %d  ·  越过山口 %d"%[summary_text,count("guard"),count("player"),breaches]
	if breaches>0: line+="\n警哨响过，寨中幸存的街坊沿西巷避走。"
	elif count("player")>0 and not running(): line+="\n你和守寨的人拦下了狼群，西巷没有响起撤离的哨声。"
	return line

func orders() -> void:
	var t:MountainJourney=game.timeline
	if count("breach")>0:
		for i in 4:
			t._send("guyue_civil_"+str(i),Vector2(336,976+i*64),"古月西巷","躲避狼群","山口的哨子响了三遍。先往西走，等巡卫报平安。")
	for i in GUARDS.size():
		var guard:WorldPerson=game.population.actors.get(GUARDS[i])
		if guard==null or guard.dead: continue
		if guard.hp<=RETREAT_HP:
			t._send(GUARDS[i],Vector2(304+i*64,976),"药堂外","退回药堂","伤口又裂了……若有绷带，劳你搭把手，我还能赶回去。")
		elif running():
			t._send(GUARDS[i],post+Vector2(0,-32 if i==0 else 32),"东南山口","守住山口","山路拐弯处最窄。等狼群退开，再替伤员包扎。")
		else:
			t._send(GUARDS[i],GATE+Vector2(0,i*64),"古月寨口","清查山道","哨声停了。我再去看一眼山道。")

func _ready_guard(p:WorldPerson) -> bool:
	return p!=null and not p.dead and p.arm_speed()>0 and p.hp>RETREAT_HP and not p.impact.active and p.hurt_timer<=0 and p.strike_left<=0 and p.rush_left<=0 and not game.population.valid_target(p,p.target) and game.player.utility_gu.person_speed(p)>0

func _nearest(p:WorldPerson) -> Enemy:
	var enemy:Enemy
	var best:=RANGE*RANGE
	for wolf:Enemy in actors.values():
		var d:=p.position.distance_squared_to(wolf.position)
		if d>=best or not _clear(p.position,wolf.position): continue
		best=d
		enemy=wolf
	return enemy

func _clear(a:Vector2,b:Vector2) -> bool:
	return game.population.clear_line(a,b) and (not game.world.on_surface() or game.world.attack_clear(a,b))

func guard_busy(p:WorldPerson) -> bool:
	return not actors.is_empty() and p.resident_id in GUARDS and _ready_guard(p) and _nearest(p)!=null

func _guard_tick(p:WorldPerson,dt:float) -> void:
	if p==null or p.dead: return
	var id:=p.resident_id
	recovery[id]=maxf(0,float(recovery.get(id,0))-dt)
	var order:Dictionary=game.timeline.orders.get(id,{})
	if (p.hp<=RETREAT_HP)!=(order.get("act")=="退回药堂"): game.timeline.plan()
	if actors.is_empty() or not _ready_guard(p): return
	var wolf:=_nearest(p)
	if wolf==null: return
	p.facing=(wolf.position-p.position).angle()
	p.activity="拦截狼群"
	if recovery[id]>0: return
	recovery[id]=1.4/p.arm_speed()
	p.play_strike(0.48)
	game.wolf_signs.strike_guard(p.position,wolf.position)
	var hit:=p.gu_arts.strike(p,p.damage,wolf.position)
	wolf.hp-=hit.damage
	if wolf.hp<=0:
		sentries[wolf.tide_id]=id
		_remove(wolf,"guard")
	else:
		wolf.wildlife_animation.play_hurt(wolf.position-p.position)

func _make(id:String,point:Vector2) -> Enemy:
	var e:Enemy=game._make_host("wolf",point)
	e.tide_id=id
	e.display_name="山道野狼"
	e.age_seconds=e.data.mature
	e.refresh_growth()
	e.radius=14 # 与山道单格通行宽度相容。
	e.atk_cd=0.0
	e.dir=PI
	e.visible=game.world.on_surface() and game.fog.can_see(point)
	game.enemies_root.add_child(e)
	game.enemies.append(e)
	actors[id]=e
	return e

func _spawn(index:int) -> void:
	for n in SIZE[index]:
		var id:="%d.%d"%[index,n]
		# 从更远的上游岔路入场，避免直接出现在玩家脚边。
		var point:=Vector2(1872,1040)+Vector2(n*64,-n*32)
		if game.world.on_surface() and game.player.position.distance_to(point)<maxf(680,game.fog.radius_world()+96):
			point=Vector2(2768,880)+Vector2(n*64,32*n)
		_make(id,game.population.walkable_position(point))
	game.add_log("山口急报 · 第%d批野狼沿东南山道逼近。按 L 可标记防线。"%(index+1),UIStyle.GOLD)
	if game.world.on_surface() and game.player.position.distance_to(post)<1000:
		if DisplayServer.get_name()!="headless":
			if howl==null: howl=make_howl()
			game._play_sfx(howl)

func player_kill(e:Enemy) -> void:
	if actors.get(e.tide_id)!=e: return
	_forget(e,"player")
	# 身亡、掉落和角色击倒数由 Main.kill_enemy 一起写入。

func _forget(e:Enemy,result:String) -> void:
	actors.erase(e.tide_id)
	paths.erase(e.tide_id)
	bites.erase(e.tide_id)
	resolved[e.tide_id]=result
	if result=="breach" and count("breach")==1:
		game.add_log("山口失守 · 寨民正沿西巷避走。",UIStyle.RED)
		game.timeline.plan()
	if not running() and game.timeline.stage in [3,4,5]:
		game.timeline.plan()
		game.add_log("狼潮已过 · "+summary().get_slice("\n",0),UIStyle.JADE)

func _remove(e:Enemy,result:String) -> void:
	_forget(e,result)
	e.dead=true
	game.enemies.erase(e)
	if game.target_hint==e: game.target_hint=null
	if game.player.capture_target==e: game.player.capture_target=null
	if result=="guard" and e.is_visible_in_tree(): game.wildlife.retire(e)
	else: e.queue_free()

func _target(e:Enemy) -> Node2D:
	var target:Node2D
	var best:=146.0
	if game.world.on_surface() and not game.player.dead:
		var d:float=e.position.distance_to(game.player.position)
		var notice:float=1.0 if e.threat_time>0 else game.player.utility_gu.detection_multiplier()
		if d<180*notice and not game.wildlife.is_safe_area(game.player.position) and _clear(e.position,game.player.position):
			best=d*0.65 if e.threat_time>0 else d
			target=game.player
	for id in GUARDS:
		var guard:WorldPerson=game.population.actors.get(id)
		if guard==null or guard.dead or guard.hp<=RETREAT_HP: continue
		var distance:=e.position.distance_to(guard.position)
		if distance<best and not game.wildlife.is_safe_area(guard.position) and _clear(e.position,guard.position):
			best=distance
			target=guard
	return target

func _bite(e:Enemy) -> void:
	var victim:Node2D=bites.get(e.tide_id)
	bites.erase(e.tide_id)
	if not is_instance_valid(victim) or victim.dead: return
	if victim==game.player:
		game.wildlife.resolve_attack(e)
		return
	var offset:=victim.position-e.position
	if victim.hp<=RETREAT_HP or offset.length()>52 or not _clear(e.position,victim.position): return
	if offset.length()>1 and offset.normalized().dot(e.wildlife_animation.attack_direction)<0.35: return
	# 巡卫结阵减伤，低血量时撤走。野狼造成的伤不记为玩家仇恨。
	victim.take_wound(10)
	victim.animation.play("hurt",offset.angle()+PI,0.24)
	if victim.hp<=RETREAT_HP:
		victim.social.record(victim,"chronicle","负伤撤出山口，前往药堂。")
		game.timeline.plan()

func _move(e:Enemy,point:Vector2,amount:float) -> bool:
	var dest:=e.position.move_toward(point,amount)
	if not game.world.blocks.can_cross(TerrainLayers.cell_at(e.position),TerrainLayers.cell_at(dest)): return false
	if game.population.outdoor_blocked(dest,e.radius) or game.wildlife.is_safe_area(dest): return false
	e.dir=(dest-e.position).angle()
	e.position=dest
	return true

func _march(e:Enemy,distance:float) -> void:
	if not paths.has(e.tide_id):
		var start:=Vector2i(game.population.walkable_position(e.position)/32)
		var nav:AStarGrid2D=game.population.navigation
		paths[e.tide_id]={"route":nav.get_point_path(start,Vector2i(GATE/32)),"index":0}
	var path:Dictionary=paths[e.tide_id]
	while distance>0 and path.index<path.route.size():
		var point:Vector2=path.route[path.index]
		var left:=e.position.distance_to(point)
		if left<0.1:
			path.index+=1
			continue
		var step:=minf(minf(distance,6),left)
		if not _move(e,point,step): break
		distance-=step

func _advance(e:Enemy,dt:float) -> void:
	game.tick_enemy_status(e,dt)
	if e.dead or e.status.frozen>0: return
	e.threat_time=maxf(0,e.threat_time-dt)
	var a:=e.wildlife_animation
	var old:=e.position
	e._t+=dt
	if a.advance(dt): _bite(e)
	if not a.locked() and e.stun<=0:
		var distance:=e.spd*UtilityGuEffects.status_speed(e.status)*dt
		var target:=_target(e)
		if target==null:
			e.state="march"
			_march(e,distance*0.72)
		else:
			var offset:=target.position-e.position
			e.dir=offset.angle()
			e.state="chase"
			if offset.length()>40:
				paths.erase(e.tide_id)
				# 后到的狼绕向身侧，避免整群挤在同一个扑咬点。
				var aim:Vector2=target.position
				for other:Enemy in actors.values():
					if other==e or other.position.distance_to(target.position)>46: continue
					if other.position.distance_to(e.position)>76: continue
					aim+=offset.normalized().orthogonal()*(32.0 if e.tide_id.ends_with(".1") else -32.0)
					break
				while distance>0:
					if not _move(e,aim,minf(6,distance)): break
					distance-=6
			elif e.atk_cd<=0 and a.play_attack(offset):
				e.atk_cd=1.9
				e.state="attack"
				bites[e.tide_id]=target
	a.locomotion(dt,e.position-old,e.radius,e.spd,e.dir,false)
	if e.is_visible_in_tree(): a.sync_pose(e.radius)
	if e.position.distance_to(GATE)>=22: return
	var wall:SettlementWalls=game.world.walls
	if wall.hp>0 and e.atk_cd<=0 and not a.locked() and e.stun<=0:
		e.atk_cd=1.8
		e.state="attack"
		e.dir=PI
		a.play_attack(Vector2.LEFT)
		var previous:=wall.hp
		wall.hit_gate(CombatBalance.GATE_HIT)
		if previous==SettlementWalls.MAX_HP: game.add_log("东门告急 · 靠近按 F，用木料、碎石修补。",UIStyle.RED)
		if game.world.on_surface() and game.fog.can_see(GATE):
			game.fx.burst(GATE.x,GATE.y,Color("d09764"),7,70,0.35)
			game.fx.text(GATE.x-50,GATE.y-40,"东门  %d / %d"%[int(wall.hp),int(SettlementWalls.MAX_HP)],UIStyle.RED)
	if wall.hp<=0: _remove(e,"breach")

func tick(dt:float) -> bool:
	if not running(): return false
	var before:=resolved.size()
	var hp:float=game.world.walls.hp
	for id in GUARDS: _guard_tick(game.population.actors.get(id),dt)
	for e:Enemy in actors.values():
		_advance(e,dt)
		if game.player.dead: return false
	return resolved.size()!=before or game.world.walls.hp!=hp

func dispatch() -> bool:
	if game.timeline.stage==6 and not actors.is_empty():
		for e:Enemy in actors.values(): _remove(e,"gone")
		return false
	if not running() or next_in()>0: return false
	_spawn(wave)
	wave+=1
	return true

func save_data() -> Dictionary:
	var entries:=resolved.duplicate()
	for e:Enemy in actors.values():
		entries[e.tide_id]={"x":e.position.x,"y":e.position.y,"hp":e.hp,"dir":e.dir,"cd":maxf(0,e.atk_cd),
			"stun":e.stun,"status":e.status.duplicate(),"threat":e.threat_time}
	return {"wave":wave,"entries":entries,"recovery":recovery.duplicate(),"sentries":sentries.duplicate(),
		"kit_wave":kit_wave,"repairs":repairs,"turned_in":turned_in,"purchases":purchases.duplicate()}

static func _number(v:Variant,high:float,low:float=0) -> bool:
	return typeof(v) in [TYPE_FLOAT,TYPE_INT] and is_finite(v) and v>=low and v<=high

static func _due(elapsed:float) -> int:
	var total:=0
	for when in WAVES:
		if elapsed>=when: total+=1
	return total

static func valid(data:Variant,elapsed:float) -> bool:
	if not data is Dictionary or not data.get("entries") is Dictionary or not data.get("recovery") is Dictionary: return false
	if not _number(data.get("wave"),WAVES.size()) or data.wave!=_due(elapsed): return false
	for id in data.recovery:
		if id not in GUARDS or not _number(data.recovery[id],2): return false
	var expected:=0
	for i in int(data.wave):
		for n in SIZE[i]:
			expected+=1
			var row:Variant=data.entries.get("%d.%d"%[i,n])
			if row is String and row in RESOLVED: continue
			if elapsed>=330 or not row is Dictionary or not row.get("status") is Dictionary: return false
			if not _number(row.get("x"),GameData.MAP_END.x*32-1,GameData.MAP_MIN.x*32) or not _number(row.get("y"),GameData.MAP_END.y*32-1,GameData.MAP_MIN.y*32): return false
			if not _number(row.get("hp"),60) or row.hp<=0 or not _number(row.get("dir"),TAU,-TAU): return false
			if not _number(row.get("cd"),60) or not _number(row.get("stun"),60) or not _number(row.get("threat"),60): return false
			for key in row.status:
				if key not in STATUS_KEYS or not _number(row.status[key],600): return false
	if expected!=data.entries.size(): return false
	if not data.get("sentries",{}) is Dictionary or not data.get("purchases",{}) is Dictionary: return false
	for wolf in data.get("sentries",{}):
		if data.sentries[wolf] not in GUARDS or data.entries.get(wolf)!="guard": return false
	var claimed:Variant=data.get("kit_wave",0)
	if not _number(claimed,data.wave) or claimed!=int(claimed): return false
	for key in ["repairs","turned_in"]:
		var amount:Variant=data.get(key,0)
		if not _number(amount,240 if key=="repairs" and data.wave>0 else data.entries.values().count("player")) or int(amount)!=amount: return false
	var points:=int(data.get("turned_in",0))*20+int(data.get("repairs",0))/6
	for item in data.get("purchases",{}):
		if not SUPPLIES.has(item): return false
		var amount:Variant=data.purchases[item]
		if not _number(amount,SUPPLIES[item].limit) or amount!=int(amount): return false
		points-=int(amount)*int(SUPPLIES[item].cost)
	return points>=0

func restore(main:Node,data:Dictionary,elapsed:float) -> void:
	game=main
	game.wolf_signs.clear()
	for e:Enemy in actors.values():
		game.enemies.erase(e)
		e.hide()
		e.queue_free()
	actors.clear()
	resolved.clear()
	sentries=data.get("sentries",{}).duplicate()
	purchases=data.get("purchases",{}).duplicate()
	repairs=int(data.get("repairs",0))
	turned_in=int(data.get("turned_in",0))
	paths.clear()
	bites.clear()
	recovery=data.get("recovery",{}).duplicate()
	wave=int(data.get("wave",_due(elapsed)))
	kit_wave=int(data.get("kit_wave",wave))
	for i in wave:
		for n in SIZE[i]:
			var id:="%d.%d"%[i,n]
			var row:Variant=data.get("entries",{}).get(id,"legacy")
			if row is String:
				resolved[id]=row
				continue
			var e:=_make(id,Vector2(row.x,row.y))
			e.hp=row.hp
			e.dir=row.dir
			e.atk_cd=row.cd
			e.stun=row.stun
			e.threat_time=row.threat
			e.status.merge(row.status,true)
