class_name StreamCombat
extends RefCounted

## 主世界的按键和当前两条射流都只在本次战斗有效。真元和冷却仍走原有角色入口。
const WINDUP:=0.56
const DURATION:=1.8
var slot:=-1
var gu:GuVirtual
var age:=0.0
var next:=0.0
var hero:ElementJet
var bandit:WorldPerson
var rival:ElementJet
var enemy_age:=0.0
var enemy_next:=0.0
var enemy_dir:=Vector2.ZERO
var clash_time:=0.0
var terrain_dirty:=false
var windup_dir:=Vector2.ZERO

func press(game:Node,index:int,precise:bool=false) -> void:
	stop(game)
	var item:GuVirtual=game.equipped_gu(index)
	if item==null or not ElementJet.supports(item.template_id):
		game.cast_skill(index,Vector2.INF,precise)
		return
	var p:Player=game.player
	if not p.aperture.is_open() or item.rank>p.rank or item.cast_left>0 or p.utility_gu.cooldowns.get(item.template_id,0)>0:
		game.cast_skill(index)
		return
	if not game._can_act() or game.combat.guard_left>0 or not p.body.can_cast(): return
	game.stop_meditation("催蛊打断打坐。")
	game.stop_gu_training("")
	slot=index
	gu=item
	windup_dir=Vector2.from_angle(p.dir)
	age=0
	next=ElementJet.HOLD

func valid(game:Node) -> bool:
	var p:Player=game.player
	return gu!=null and game._can_act() and game.combat.guard_left<=0 and p.body.can_cast() and not game.meditating \
		and p.aperture.is_open() and p.rank>=gu.rank and p.gu_bar.page==floori(float(slot)/GuBar.WIDTH) and game.equipped_gu(slot)==gu

func release(game:Node,index:int) -> void:
	if slot<0 or slot%GuBar.WIDTH!=index: return
	var tap:=age<ElementJet.HOLD and valid(game)
	var old:=slot
	stop(game)
	if tap:
		var item:GuVirtual=game.equipped_gu(old)
		if ElementJet.only(item.template_id): game._action_message(item.name+"只能长按持续喷射。")
		else: game.cast_skill(old)

func _cooldown(p:Player) -> void:
	var id:=gu.template_id
	gu.cast_left=GameData.GU[id].skill.cd
	p.utility_gu.cooldowns[id]=gu.cast_left

func stop(game:Node,persist:bool=true) -> void:
	if hero!=null: _cooldown(game.player)
	hero=null
	gu=null
	slot=-1
	clash_time=0
	if rival!=null and rival.joined: rival=null # 下一次采样恢复敌方全长。
	var save:=terrain_dirty
	terrain_dirty=false
	if save and persist: game.save_game()

func clear(game:Node,persist:bool=true) -> void:
	stop(game,persist)
	bandit=null
	rival=null

# 只有持焰星蛊、已在野外发现玩家的山路强盗才会蓄势。预警后锁定朝向，可以横移躲开。
func prepare(game:Node,person:WorldPerson,distance:float) -> bool:
	if person==bandit: return true
	if is_instance_valid(bandit) or person.target!=game.player or NpcGuArts.style(person)!="fire": return false
	if distance<=CombatBalance.RUSH_RANGE or distance>260 or person.attack_timer>0 or game.social_time<person.gu_arts.next_cast: return false
	if not game.world.attack_trace(person.position,game.player.position,ElementJet.RADIUS).is_empty(): return false
	bandit=person
	enemy_dir=person.position.direction_to(game.player.position)
	enemy_age=0
	enemy_next=WINDUP
	person.gu_arts.next_cast=game.social_time+7.0
	person.attack_timer=WINDUP+DURATION+0.45
	person.activity="蓄势喷火"
	person.animation.cast("ember_moth",enemy_dir.angle(),WINDUP)
	game.combat.engage()
	game.fx.text(person.position.x-36,person.position.y-72,"蓄势喷火",Color("ffae5c"),15)
	return true

func _can_fire(game:Node) -> bool:
	return is_instance_valid(bandit) and not bandit.dead and not bandit.impact.active and bandit.hurt_timer<=0 \
		and game.world.on_surface() and bandit.target==game.player and game.population.valid_target(bandit,game.player) \
		and game.population.can_fight(bandit) and game.player.utility_gu.person_speed(bandit)>0

func _trace(game:Node,id:String,origin:Vector2,dir:Vector2,reach:float,hostile:bool) -> ElementJet:
	var beam:=ElementJet.new(id,origin,dir,reach)
	beam.obstacle=game.world.attack_trace(origin,beam.tip,ElementJet.RADIUS)
	if not beam.obstacle.is_empty(): beam.tip=beam.obstacle.pos
	if hostile:
		beam.clip_actor(game.player,game.player.position,game.player.radius)
	for person in game.active_npcs():
		if hostile and person==bandit: continue
		if not person.dead: beam.clip_actor(person,person.position,person.radius)
	for enemy in game.active_enemies():
		if not enemy.dead: beam.clip_actor(enemy,enemy.position,enemy.radius)
	return beam

func tick(game:Node,delta:float,aim:Vector2=Vector2.INF) -> void:
	if gu==null and bandit==null and rival==null: return
	if not game.running or game.paused or game.player.dead:
		clear(game)
		return
	if gu!=null and not valid(game): stop(game)
	if not _can_fire(game):
		bandit=null
		rival=null
	# 跨越多次付款时也逐段采样，避免长帧多扣、提前扣或把蓄势时间当作接触时间。
	var remaining:=delta
	while gu!=null or bandit!=null:
		var step:=remaining
		if gu!=null: step=minf(step,maxf(0,next-age))
		if bandit!=null: step=minf(step,maxf(0,enemy_next-enemy_age))
		age+=step
		enemy_age+=step
		remaining-=step
		_sample(game,step,aim)
		if remaining<0.000001 or game.player.dead: break

func _sample(game:Node,delta:float,aim:Vector2) -> void:
	var p:Player=game.player
	if gu!=null and hero==null:
		var point:Vector2=aim if aim.is_finite() else game.skill_aim()
		if not p.position.is_equal_approx(point): windup_dir=p.position.direction_to(point)
	var paid:=false
	if gu!=null and age+0.000001>=next:
		var jet:Dictionary=GameData.GU[gu.template_id].skill.jet
		if not p.aperture.spend(jet.cost):
			game._action_message("真元不足，停止喷射。")
			stop(game)
		else:
			paid=true
			next+=ElementJet.INTERVAL
			if hero==null:
				p.body_gu.interrupt()
				p.utility_gu.break_veil()
				game._action_message(gu.name+" · 持续喷射，松键停止")
			_cooldown(p)
	if paid or hero!=null:
		var id:=gu.template_id
		var to:Vector2=(aim if aim.is_finite() else game.skill_aim())-p.position
		if to.is_zero_approx(): to=Vector2.from_angle(p.dir)*32
		p.dir=to.angle()
		p.animation.sustain(id,p.dir)
		hero=_trace(game,id,p.position,to,minf(to.length(),GameData.GU[id].skill.jet.reach),false)
	var enemy_paid:=false
	if bandit!=null and enemy_age+0.000001>=WINDUP:
		if enemy_age+0.000001>=WINDUP+DURATION:
			bandit=null
			rival=null
		else:
			if enemy_age+0.000001>=enemy_next:
				enemy_next+=ElementJet.INTERVAL
				enemy_paid=true
			bandit.activity="持续喷火"
			bandit.facing=enemy_dir.angle()
			bandit.animation.sustain("ember_moth",bandit.facing)
			if not bandit.gu_arts.seen_main and NpcGuArts.visible_to_player(bandit): bandit.gu_arts.seen_main=true
			rival=_trace(game,"ember_moth",bandit.position,enemy_dir,GameData.GU.ember_moth.skill.jet.reach,true)
	if ElementJet.meet(hero,rival,clash_time):
		if clash_time==0: game.combat.sound("parry")
		clash_time+=maxf(delta,0.000001)
		return
	clash_time=0
	if paid: _hit(game)
	if enemy_paid and rival!=null and rival.target==p and p.iframes<=0 and not p.dead:
		var hp:=p.hp
		game.damage_player(3,"fire")
		if not p.dead and p.hp<hp:
			if p.status.wet>0: p.status.wet=0
			else: p.status.burn=maxf(p.status.burn,0.6)

func _hit(game:Node) -> void:
	var sk:Dictionary=GameData.GU[hero.id].skill
	var pr:={"gu_id":hero.id,"el":hero.school,"pos":hero.tip,"vel":hero.direction,"reaction":hero.school,
		"dmg":sk.jet.damage,"burn":minf(sk.get("burn",0),1.0),"slow":minf(sk.get("slow",0),0.5)}
	var victim=hero.target
	if victim!=null:
		if victim is Enemy: game.damage_enemy(victim,pr.dmg,pr.el,false)
		else: game.hit_person(victim,pr.dmg,pr.el,pr.vel)
		if is_instance_valid(victim): game.world.environment.react_actor(game,victim,pr)
	elif not hero.obstacle.is_empty() or game.world.water_at(hero.tip) or not game.world.environment.state(TerrainLayers.cell_at(hero.tip),game.world.layer).is_empty():
		terrain_dirty=true
		game.projectile_terrain_hit(pr,hero.obstacle,false)
