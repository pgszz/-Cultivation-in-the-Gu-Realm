class_name Npc
extends Node2D

## 山寨人物；查看页读取这里的实时状态和实际战斗参数。

var damage := 5.0
var interval := 1.3
var combat_speed := 108.0
var combat_rank := 0
const ATTACK_RANGE := 44.0
const NOTICE_RANGE := 340.0
const PROFILES := {
	"aqing":{"role":"寨中蛊师","place":"古月山寨","duty":"修行指点","text":"常在寨中停留，可向他请教温养空窍与供养蛊虫的常识。"},
	"clinic":{"role":"药堂医者","place":"古月药堂","duty":"包扎与药品","text":"在药堂为来访者包扎伤口，并出售绷带。"},
	"shop":{"role":"商铺伙计","place":"古月商铺","duty":"买卖与委托","text":"照看商铺的蛊虫、蛊食与补给，也受理山寨委托。"},
	"archive":{"role":"学堂执事","place":"古月学堂","duty":"地理与委托","text":"在学堂讲解青茅山地理与修行常识，并受理山寨委托。"}
}

var hp := 100.0
var max_hp := 100.0
var bandaged := false
var limbs: Dictionary = {}
var wounds := NpcInjuries.new()
var hostile := false
var dead := false
var attack_timer := 0.0
var hurt_timer := 0.0
var attack_target: Node2D
var attack_direction := Vector2.RIGHT
var strike_left := 0.0
var resident_id := "aqing"
var outdoors := false
var settlement_id := ""
var radius := 14.0
var npc_name := "寨中蛊师"
var player_pos := Vector2.ZERO
var _t := 0.0
var game: Node
var animation := ActorAnimation.new()
var impact := ActorImpact.new()
var facing := 0.0
var _last_position := Vector2.ZERO
var carried_items: Dictionary = {}
var carried_crystals := 0
var possessions_initialized := false
var appearance_id := ""
var conversation: Dictionary = {}
var social := NpcSocial.new()
var gu_arts := NpcGuArts.new()
var speech := ""
var speech_left := 0.0

func _init() -> void:
	_restore_limbs({})

func _restore_limbs(raw: Variant) -> void:
	for id in BodyComponent.LIMBS:
		limbs[id]=BodyComponent.make_part(id)
		if raw is Dictionary and raw.get(id) is Dictionary:
			BodyComponent.restore_part(limbs[id],raw[id])

func limb_snapshot() -> Dictionary:
	var injuries:={}
	for id in limbs:
		if limbs[id].hp<limbs[id].max_hp: injuries[id]=BodyComponent.save_part(limbs[id])
	return injuries

func arm_speed() -> float:
	return BodyComponent.arm_speed(limbs)

func leg_speed() -> float:
	return BodyComponent.leg_speed(limbs)

func limb_bleeding() -> bool:
	for part in limbs.values():
		if not part.bandaged and BodyComponent.heavy_wound(part): return true
	return false

func configure_combat(role: String = "") -> void:
	var profile:=CombatBalance.person(resident_id,role)
	max_hp=profile.hp
	hp=max_hp
	damage=profile.attack
	interval=profile.interval
	combat_speed=profile.speed
	combat_rank=profile.rank

func resists_hit(amount: float) -> bool:
	return combat_rank>0 and amount<CombatBalance.INTERRUPT

func cancel_attack() -> void:
	strike_left=0
	attack_target=null

func preparing_attack() -> bool:
	return strike_left>CombatBalance.STRIKE_RECOVERY

func start_strike(victim: Node2D) -> void:
	if arm_speed()<=0: return
	if game!=null and victim==game.player: game.combat.engage()
	attack_timer=interval/arm_speed()
	attack_target=victim
	attack_direction=Vector2.from_angle(facing)
	strike_left=CombatBalance.STRIKE_TIME
	play_strike(strike_left)

func advance_strike(delta: float) -> bool:
	var before:=strike_left
	strike_left=maxf(0,strike_left-delta)
	return before>CombatBalance.STRIKE_RECOVERY and strike_left<=CombatBalance.STRIKE_RECOVERY

func in_strike_arc(offset: Vector2) -> bool:
	return offset.length()<=CombatBalance.STRIKE_REACH and (offset.length()<=1 or offset.normalized().dot(attack_direction)>=CombatBalance.STRIKE_DOT)

func social_tick(delta: float) -> void:
	if speech_left<=0: return
	speech_left=maxf(0,speech_left-delta)
	if self is WorldPerson and game.bubbles.speaker==self and game.bubbles.at_tea:
		if not game.bubbles.can_hear(game,self,game.population.streets.friend_of(self)):
			speech_left=0
			game.bubbles.answering=null
		return
	if dead or hostile or game.person_talk_blocker(self)!="": speech_left=0

func load_conversation(data: Dictionary) -> void:
	conversation.clear()
	var raw:Variant=data.get("conversation",{})
	if raw is Dictionary:
		for topic in raw:
			if NpcConversation.TOPICS.has(topic) or topic=="care": conversation[topic]=true
		if conversation.has("life") and raw.get("shop_story") is bool and raw.shop_story and StreetFolk.profile(resident_id).get("resident",false):
			conversation.shop_story=true
		if conversation.has("life") and raw.get("keepsake") is bool and raw.keepsake and self is WorldPerson and Keepsakes.is_maker(self):
			conversation.keepsake=true
	speech_left=0
	speech=""

func appearance_role() -> String:
	return ""

func get_appearance() -> String:
	appearance_id=NpcAppearance.restore(appearance_id,resident_id,appearance_role(),settlement_id)
	return appearance_id


func play_strike(seconds: float) -> void:
	animation.play("strike",facing,seconds,ActorMotion.npc_manner(get_appearance()))

func is_bleeding() -> bool:
	return not dead and hp>0 and ((not bandaged and hp<=max_hp*0.5) or limb_bleeding())

func health_label() -> String:
	if dead: return "已死亡"
	if hp<=max_hp*0.25: return "濒危"
	if arm_speed()<1 or leg_speed()<1: return "肢伤"
	return "受伤" if hp<max_hp else "健康"

func wound_label() -> String:
	if dead or hp<=0 or hp>=max_hp: return ""
	if bandaged: return "已包扎"
	return "出血" if is_bleeding() else "擦伤"

func take_wound(amount: float, limb: String = "", blade: bool = false) -> void:
	if dead or amount<=0: return
	hp=maxf(0.0,hp-amount)
	bandaged=false
	queue_redraw()
	if not limbs.has(limb) or limbs[limb].destroyed: return
	var part:Dictionary=limbs[limb]
	var broken:=BodyComponent.damage_part(part,BodyComponent.armored_damage(part,amount),blade)
	if broken or (self is WorldPerson and self.rush_left>0 and leg_speed()<1):
		cancel_attack()
	if game!=null and is_visible_in_tree() and game.fog.can_see(position):
		var label:String=BodyComponent.LIMB_NAMES[limb]
		if broken:
			if part.severed: game.fx.sever(self,limb)
			label+=BodyComponent.status_of(part)
			game.add_log(npc_name+"的"+label+"。",UIStyle.RED)
		else: label+=" %.1f/%d"%[part.hp,part.max_hp]
		game.fx.text(position.x-30,visual_position().y-97,label,UIStyle.RED if broken else UIStyle.GOLD,14)

func dress_wound() -> float:
	if dead or hp<=0 or hp>=max_hp: return 0.0
	var before:=hp
	hp=minf(max_hp,hp+18.0)
	bandaged=hp<max_hp
	for part in limbs.values():
		if part.hp>=part.max_hp: continue
		if not part.destroyed: part.hp=minf(part.max_hp,part.hp+18.0)
		part.bandaged=part.hp<part.max_hp
	wounds.phase=0.0
	queue_redraw()
	return hp-before

func advance_wounds(delta: float, distance: float) -> void:
	if distance>64: wounds.clear()
	var bleeding:=is_bleeding()
	if not bleeding and wounds.spots.is_empty(): return
	var frequency:=lerpf(1.0,2.1,maxf(0,1.0-2.0*hp/max_hp)) if bleeding else 0.0
	wounds.advance_trail(delta,position,frequency)

func _notification(what: int) -> void:
	if what==NOTIFICATION_VISIBILITY_CHANGED and not visible:
		wounds.clear()

func _process(delta: float) -> void:
	var distance:=position.distance_to(_last_position)
	_last_position=position
	if not visible or (game!=null and game.paused): return
	_t += delta
	advance_wounds(delta,distance)
	animation.advance(delta,not impact.active and distance>0.001,facing,distance)
	queue_redraw()


func _draw() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if game!=null: GroundPose.align_body(self,game.world)
	if not dead and game!=null and attack_target==game.player and strike_left>CombatBalance.STRIKE_RECOVERY:
		var angle:=attack_direction.angle()
		var progress:=(CombatBalance.STRIKE_TIME-strike_left)/CombatBalance.STRIKE_WINDUP
		var arc:=acos(CombatBalance.STRIKE_DOT)
		draw_arc(Vector2.ZERO,CombatBalance.STRIKE_REACH,angle-arc,angle+arc,24,Color("ff775d",0.42),3,true)
		draw_arc(Vector2.ZERO,CombatBalance.STRIKE_REACH,angle-arc,angle-arc+2*arc*progress,24,Color("ffbc78"),3,true)
	wounds.draw_ground(self)
	animation.draw(self,true,0,false,get_appearance(),0,game!=null and game.low_quality,null,impact)

func take_damage(amount: float, game: Node, element: String = "none", limb: String = "", blade: bool = false) -> void:
	if dead or amount<=0: return
	NpcSocial.hit(self,game.player)
	ensure_possessions()
	take_wound(amount,limb,blade)
	if not resists_hit(amount) or hp<=0:
		cancel_attack()
		hurt_timer=0.25
		animation.play("hurt",facing,0.28)
	if not hostile:
		hostile=true
		game.add_log(npc_name+"遭到攻击，与你敌对。",UIStyle.RED)
	game.fx.text(position.x-60,visual_position().y-60,"-%d"%ceili(amount),GameData.el_color(element))
	if hp<=0:
		dead=true
		impact.clear()
		NpcSocial.died(self,game.player)
		animation.play("death",facing)
		game.add_log(npc_name+"已死亡，无法继续交谈或提供服务。",UIStyle.RED)
	if dead or limbs.has(limb): game.save_game()
	game.combat.wounded_person(self)
	queue_redraw()

func tick(delta: float, game: Node) -> void:
	hurt_timer=maxf(0.0,hurt_timer-delta)
	if dead or not hostile or game.player.dead or arm_speed()<=0 or float(game.player.utility_gu.person_status.get(resident_id,{}).get("frozen",0))>0:
		cancel_attack()
		return
	if hurt_timer>0: return
	attack_timer=maxf(0.0,attack_timer-delta)
	var offset: Vector2=game.player.position-position
	if strike_left>0:
		if advance_strike(delta) and in_strike_arc(offset) and game.world.attack_clear(position,game.player.position):
			var hit:=gu_arts.strike(self,damage,game.player.position)
			game.combat.receive(self,hit.damage,hit.element,offset,hit.blade)
		return
	facing=offset.angle()
	if offset.length()>NOTICE_RANGE: return
	if offset.length()>ATTACK_RANGE:
		var step:Vector2=offset.normalized()*combat_speed*delta*game.player.utility_gu.person_speed(self)
		game.world.move_body(self,step.x,step.y,radius)
	elif attack_timer<=0 and game.world.attack_clear(position,game.player.position):
		start_strike(game.player)

func inspection_data() -> Dictionary:
	var profile:=inspection_profile()
	var activity:="停留" if resident_id=="aqing" or outdoors else "当值"
	if hostile:
		var distance:float=position.distance_to(game.player.position) if game!=null else INF
		activity="警戒" if distance>NOTICE_RANGE else ("近身交战" if distance<=ATTACK_RANGE else "追击你")
	if hurt_timer>0: activity="刚刚受击"
	if hostile and arm_speed()<=0: activity="双臂失用，无法近战"
	if dead: activity="已死亡"
	return {"attack":damage,"speed":combat_speed,"interval":interval,"name":npc_name,"role":profile.role,"place":profile.place,"duty":profile.duty,"description":profile.text,
		"faction":profile.faction,"relationship":"敌对" if hostile else "中立",
		"relationship_reason":("因你盗窃随身物品而反击，已与你敌对。" if social.theft_retaliation else "曾遭到你的攻击，已与你敌对。") if hostile else "目前没有与你发生敌对冲突。",
		"health":health_label(),"wound":wound_label(),"activity":activity,"hp":hp,"max_hp":max_hp,"dead":dead,"hostile":hostile,"appearance":get_appearance()}

func visual_position() -> Vector2:
	var at:=GroundPose.project(game.world,position) if game!=null else position
	return at+Vector2.UP*impact.height

func inspection_rect() -> Rect2:
	return Rect2(-34,-28,68,48) if dead else Rect2(-30,-54,60,68)

func inspection_profile() -> Dictionary:
	if PROFILES.has(resident_id):
		var profile:Dictionary=PROFILES[resident_id].duplicate()
		profile["faction"]="古月山寨"
		return profile
	var building:=SettlementData.building(resident_id)
	var clan:String=String(building.clan) if not building.is_empty() else settlement_id
	var faction:String={"bai":"白家寨","xiong":"熊家寨"}.get(clan,"未知")
	if not building.is_empty():
		faction=building.get("district",faction)
		var local:=StreetFolk.profile(resident_id)
		if not local.is_empty(): return {"role":local.job,"place":building.name,"duty":building.hint,"faction":faction,"text":"%s · %s\n%s"%[local.nature,building.name,building.hint]}
		return {"role":npc_name,"place":building.name,"duty":building.hint,"faction":faction,"text":"常驻%s，可向其询问此处事务。" % building.name}
	if outdoors and clan!="":
		return {"role":npc_name,"place":faction,"duty":"寨内指路","faction":faction,"text":"在寨中停留，可询问药堂、商铺等地点的方向。"}
	return {"role":npc_name,"place":"未知","duty":"未知","faction":"未知","text":"尚无更多身份资料。"}

func save_data() -> Dictionary:
	return {"hp":hp,"max_hp":max_hp,"bandaged":bandaged,"limbs":limb_snapshot(),"hostile":hostile,"dead":dead,"possessions":save_possessions(),"appearance":get_appearance(),"conversation":conversation.duplicate(),"social":social.save_data(self),"witnessed":gu_arts.save_data(self)}

func ensure_possessions() -> void:
	if possessions_initialized: return
	possessions_initialized=true
	var initial:=PersonExchange.initial_possessions(self)
	carried_items=initial.items.duplicate()
	carried_crystals=int(initial.crystals)

func save_possessions() -> Dictionary:
	ensure_possessions()
	return {"items":carried_items.duplicate(),"crystals":carried_crystals}

func load_possessions(data: Dictionary) -> void:
	possessions_initialized=false
	ensure_possessions()
	if not data.has("possessions"):
		# Old corpses have no recorded belongings; do not invent repeatable rewards.
		if dead:
			carried_items.clear()
			carried_crystals=0
		return
	carried_items.clear()
	carried_crystals=0
	var saved:Variant=data.possessions
	if not saved is Dictionary: return
	carried_crystals=clampi(int(saved.get("crystals",0)),0,1000000000)
	var items:Variant=saved.get("items",{})
	if not items is Dictionary: return
	for id in items:
		if not PersonExchange.ordinary_item(str(id)): continue
		var count:=clampi(int(items[id]),0,Inventory.MAX_STACK*10)
		if count>0: carried_items[str(id)]=count

func load_data(data: Dictionary) -> void:
	load_conversation(data)
	gu_arts.load_data(self,data.get("witnessed"))
	appearance_id=NpcAppearance.restore(data.get("appearance"),resident_id,appearance_role(),settlement_id)
	cancel_attack()
	hurt_timer=0.0
	attack_timer=0.0
	var old_max:=CombatBalance.former_hp(appearance_role())
	var saved_max:Variant=data.get("max_hp",old_max)
	if not (saved_max is float or saved_max is int) or not is_finite(saved_max) or saved_max<=0: saved_max=old_max
	hp=clampf(float(data.get("hp",saved_max))*(max_hp/float(saved_max)),0,max_hp)
	dead=bool(data.get("dead",false)) or hp<=0
	hostile=bool(data.get("hostile",false))
	if dead: hp=0
	bandaged=not dead and hp<max_hp and data.get("bandaged") is bool and data.bandaged
	_restore_limbs(data.get("limbs"))
	wounds.clear()
	social.load_data(self,data.get("social"))
	load_possessions(data)
	impact.clear()
	animation.restore_dead(dead)
	queue_redraw()
