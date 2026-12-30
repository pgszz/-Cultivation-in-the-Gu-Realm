class_name CombatFlow
extends RefCounted

# 仅保存这次交手的临时状态，物品与战绩仍由原有存档事务结算。
var game: Node
var guard_left := 0.0
var guard_cd := 0.0
var facing := Vector2.RIGHT
var counter_left := 0.0
var opponent: Node2D
var flash := 0.0
var heartbeat := 0.0
var alert_left := 0.0
var quiet := 0.0
var losses := 0
var counters := 0
var defeats := 0
var last_foe := ""
var spoils := ""
var receipt := PackedStringArray()
var received := {}
var money := 0
var receipt_left := 0.0

func reset() -> void:
	guard_left=0
	guard_cd=0
	flash=0
	heartbeat=0
	clear_counter()
	_end_fight()
	receipt.clear()
	received.clear()
	money=0
	receipt_left=0

func clear_counter() -> void:
	opponent=null
	counter_left=0

func _end_fight() -> void:
	alert_left=0
	quiet=0
	losses=0
	counters=0
	defeats=0
	last_foe=""
	spoils=""

func danger() -> bool:
	var p:Player=game.player
	return p.hp<=p.max_hp*0.30 or p.body.blood<=35 or p.body.neck_timer>=0

func tick(delta: float) -> void:
	guard_cd=maxf(0,guard_cd-delta)
	guard_left=maxf(0,guard_left-delta)
	counter_left=maxf(0,counter_left-delta)
	flash=maxf(0,flash-delta)
	receipt_left=maxf(0,receipt_left-delta)
	if not game._can_act():
		guard_left=0
		clear_counter()
	elif counter_left<=0 or not is_instance_valid(opponent) or opponent.dead or opponent.hp<=0:
		clear_counter()
	if alert_left>0:
		quiet+=delta
		alert_left=maxf(0,alert_left-delta)
		if alert_left<=0: _end_fight()
	if danger():
		heartbeat-=delta
		if heartbeat<=0:
			heartbeat=0.66 if game.player.body.neck_timer>=0 or game.player.hp<=game.player.max_hp*0.15 else 0.94
			sound("pulse")
	else: heartbeat=0

func sound(id: String) -> void:
	if DisplayServer.get_name()!="headless": game._play_sfx(CombatSounds.clip(id))

func engage() -> void:
	alert_left=6.0
	quiet=0

# 定点只修正出手方向。弹道仍逐步检测墙和拦路者，不跟踪移动目标。
func limb_aim(point: Vector2) -> Dictionary:
	var person:Npc=game.person_at_screen(game.get_viewport().get_canvas_transform()*point)
	if person==null or person.dead or person.hp<=0 or (person is WorldPerson and person.ice_trapped()): return {}
	var offset:=point-person.visual_position()
	var left:bool=(offset.x>=0)!=LimbArt.reversed_sides(person)
	var part:=("hand" if offset.y< -17 else "leg")+("_l" if left else "_r")
	return {"who":person.get_instance_id(),"limb":part,"target":person.position,"part":person.limbs[part]}

static func exposed_arm(person: Npc, incoming: Vector2) -> String:
	return "hand_l" if Vector2.from_angle(person.facing).cross(incoming)>=0 else "hand_r"

func begin_guard(aim: Vector2) -> bool:
	var p:Player=game.player
	if not game._can_act() or guard_cd>0 or p.dash_t>0: return false
	if not p.body.has_arm():
		game._action_message("双臂毁损，无法架招。")
		return false
	if not p.gu_effects.spend_stamina(CombatBalance.GUARD_COST):
		game._action_message("体力不足，无法架招。")
		return false
	game.stop_meditation("")
	game.stop_gu_training("")
	p.body_gu.interrupt()
	p.utility_gu.break_veil()
	clear_counter()
	facing=(aim-p.position).normalized()
	if facing.is_zero_approx(): facing=Vector2.from_angle(p.dir)
	p.dir=facing.angle()
	p.animation.play("brace",p.dir,CombatBalance.GUARD_TIME)
	p.animation.form="guard"
	p.queue_redraw()
	guard_left=CombatBalance.GUARD_TIME
	guard_cd=CombatBalance.GUARD_CD
	engage()
	sound("swing")
	return true

# 只由已通过距离、方向和遮挡判断的近战调用。毒火、弹道、碰撞不经过此处。
func receive(source: Node2D, damage: float, element: String, push: Vector2, blade: bool = false) -> bool:
	var p:Player=game.player
	if game.paused or p.dead or p.iframes>0 or damage<=0: return false
	engage()
	var offset:=source.position-p.position
	var toward:=offset.normalized() if offset.length_squared()>0.01 else -push.normalized()
	if guard_left>0 and game._can_act() and facing.dot(toward)>=cos(CombatBalance.GUARD_ARC):
		var perfect:=guard_left>=CombatBalance.GUARD_TIME-CombatBalance.PARRY_TIME
		guard_left=0
		var contact:=p.position+toward*21+Vector2.UP*19
		game.fx.gu.emit("block",contact,"",0.26,{"angle":toward.angle(),"perfect":perfect})
		if perfect:
			if source is Enemy:
				source.stun=maxf(source.stun,CombatBalance.STAGGER)
				if source.wildlife_animation!=null: source.wildlife_animation.play_hurt(toward)
			else:
				source.cancel_attack()
				source.hurt_timer=CombatBalance.STAGGER
				source.attack_timer=maxf(source.attack_timer,CombatBalance.STAGGER)
				source.animation.play("hurt",source.facing,CombatBalance.STAGGER)
			source.queue_redraw()
			opponent=source
			counter_left=CombatBalance.COUNTER_TIME
			p.atk_cd=0
			flash=0.23
			game.shake=minf(9,game.shake+4)
			game.fx.impact_mark(contact,toward,false)
			sound("parry")
			return false
		damage*=CombatBalance.GUARD_DAMAGE
		game.fx.text(p.position.x-18,p.position.y-72,"卸力",UIStyle.JADE,15)
	else:
		game.fx.gu.emit("punch",p.position+GuVfx.CAST_HEIGHT,"",0.23,{"angle":push.angle(),"strong":damage>=12.0})
	game.damage_player(damage,element,push,blade)
	return true

func hurt(amount: float) -> void:
	guard_left=0
	clear_counter()
	engage()
	losses+=roundi(amount)
	sound("hurt")

func wounded_person(person:Npc) -> void:
	if person.dead: defeat(person.npc_name,"")
	else: engage()

func hit(counter: bool, heavy: bool) -> void:
	engage()
	if counter: counters+=1
	sound("heavy" if counter or heavy else "punch")

func defeat(target_name: String, items: String) -> void:
	if game.player.dead: return
	engage()
	defeats+=1
	receipt_left=0
	last_foe=target_name
	spoils=items
	sound("victory")

func collected(items: Dictionary, crystals: int = 0) -> void:
	if receipt_left<=0:
		received.clear()
		money=0
	money+=crystals
	for id in items: received[id]=int(received.get(id,0))+int(items[id])
	receipt.clear()
	if money>0: receipt.append("元石 ×%d"%money)
	var inv:Inventory=game.get_node("/root/Inv")
	for id in received: receipt.append("%s ×%d"%[inv.get_item_name(id),received[id]])
	receipt_left=4.0
	spoils=""
	sound("loot")

# 普通地面物优先，遗物只对强盗开放快捷拾取，沿用人物页的交易保护。
func nearby_bandit() -> WorldPerson:
	if not game.world.on_surface() or game.shang_city.active or game.player.body.unconscious or game.player.impact.active: return null
	var nearest:WorldPerson
	var best:=80.0
	for person:WorldPerson in game.population.actors.values():
		if not person.dead or person.role!="bandit": continue
		var distance:float=game.player.position.distance_to(person.position)
		if distance>=best or (person.carried_crystals<=0 and person.carried_items.is_empty()): continue
		if PersonExchange.blocker(game,person,true)!="": continue
		best=distance
		nearest=person
	return nearest

func pickup() -> void:
	if not game._can_act() or game.shang_city.bout: return
	if game.ground_drops.nearby().is_empty():
		var bandit:=nearby_bandit()
		if bandit!=null:
			PersonExchange.loot(game,bandit,"",1,true)
			game._action_message(game.last_action_message)
			return
	game.ground_drops.pick_up()
