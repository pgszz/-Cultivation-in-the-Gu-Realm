class_name ShangOpponent
extends Npc

var city: Node
var profile: Dictionary
var windup := 0.0
var aim := Vector2.ZERO
var defeated := false

func cancel_attack() -> void:
	super.cancel_attack()
	windup=0

func preparing_attack() -> bool:
	return windup>0

func inspection_profile() -> Dictionary:
	return {"role":"演武蛊师","place":"商家城 · 第五内城","duty":"擂台对战","faction":"演武场","text":"本场对手，基础伤害 %.0f；蓄势 0.55 秒，可移动躲避。"%float(profile.get("damage",0))}

func inspection_data() -> Dictionary:
	var data:=super.inspection_data()
	data.relationship="演武对手"
	data.relationship_reason="已登记的演武对局；本场结束后离场。"
	return data

func take_damage(amount: float, main: Node, element: String = "none", limb: String = "", blade: bool = false) -> void:
	if defeated or not city.bout or amount<=0: return
	take_wound(amount,limb,blade)
	if not resists_hit(amount) or hp<=0:
		cancel_attack()
		animation.play("hurt",facing,0.22)
	main.fx.text(position.x-60,visual_position().y-60,"-%.0f"%amount,GameData.el_color(element))
	if hp<=0:
		defeated=true
		impact.clear()
		animation.play("death",facing)
		# Deferred: projectile iteration must finish before clearing transients.
		city.finish_bout.call_deferred(true)

func social_tick(_delta: float) -> void:
	pass

func tick(delta: float, main: Node) -> void:
	if defeated or not city.bout or main.player.dead: return
	if (int(profile.style)!=2 and arm_speed()<=0) or float(main.player.utility_gu.person_status.get(resident_id,{}).get("frozen",0))>0:
		cancel_attack()
		return
	hurt_timer=maxf(0,hurt_timer-delta)
	if hurt_timer>0: return
	attack_timer=maxf(0,attack_timer-delta)
	var offset:Vector2=main.player.position-position
	facing=offset.angle()
	if windup>0:
		windup=maxf(0,windup-delta)
		if windup<=0:
			animation.play("strike",facing,0.3)
			if int(profile.style)==2:
				main.spawn_projectile(position,(aim-position).normalized()*270,damage,"moon","enemy",{"color":Color("92dcf4"),"gu_id":"moon_blade"})
			elif main.player.position.distance_to(aim)<48 and position.distance_to(main.player.position)<90:
				main.combat.receive(self,damage,"none",offset)
		return
	var reach:=210.0 if int(profile.style)==2 else 48.0
	if offset.length()>reach:
		var step:Vector2=offset.normalized()*combat_speed*delta*main.player.utility_gu.person_speed(self)
		main.world.move_body(self,step.x,step.y,radius)
	elif attack_timer<=0:
		attack_timer=interval if int(profile.style)==2 else interval/arm_speed()
		if int(profile.style)!=2: main.combat.engage()
		windup=0.55
		aim=main.player.position
		main.fx.ring(aim.x,aim.y,UIStyle.RED,12,46,0.55)
		main.fx.text(position.x,position.y-90,"月刃 · 侧闪或对波" if int(profile.style)==2 else "蓄势 · 架招或闪避",UIStyle.RED,12)
