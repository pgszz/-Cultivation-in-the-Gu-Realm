extends "res://tests/CombatBalanceTests.gd"

var flow:CombatFlow
var foe:WorldPerson
var spot:Vector2

func run(main: Node) -> void:
	game=main
	game.set_process(false)
	game.start_game()
	WildlifeTests.initial_population(game)
	t.game=game
	p=game.player
	pop=game.population
	flow=game.combat
	foe=pop.actors.east_bandit_0
	spot=_lane(foe.home)
	t.expect(spot.is_finite(),"clear lane")
	if spot.is_finite():
		game.fog.reveal(spot,500)
		game.set_camera_zoom(1.6)
		foe.show()
		_reset()
		var start:Dictionary=game._snapshot()
		_duel(false)
		game._load_save(start.duplicate(true))
		foe=pop.actors.east_bandit_0
		game.logs.clear()
		game.fog.reveal(spot,500)
		game.set_camera_zoom(1.6)
		foe.show()
		_reset()
		await _parry()
		_limits()
		_desperate()
		game._load_save(start.duplicate(true))
		foe=pop.actors.east_bandit_0
		game.fog.reveal(spot,500)
		game.set_camera_zoom(1.6)
		foe.show()
		await _spoils()
		_hunt()
		_care()
		game._load_save(start.duplicate(true))
		foe=pop.actors.east_bandit_0
		await _bandit_jet()
	var state:int=game._rng.state
	for id in CombatSounds.LENGTH:
		var wav:=CombatSounds.clip(id)
		t.expect(wav==CombatSounds.clip(id) and wav.data.size()>2000 and wav.mix_rate==22050,"cached sound "+id)
	t.expect(game._rng.state==state,"sound leaves gameplay RNG alone")
	print("COMBATTEST checked=%d failures=%s"%[t.checked,str(t.failures)])
	game.get_tree().quit(0 if t.failures.is_empty() else 1)

func _reset() -> void:
	game.clear_impacts()
	p.body.reset_full()
	p.gu_effects.stamina=100
	p.hp=100
	p.iframes=0
	p.atk_cd=0
	p.dash_t=0
	p.position=spot+Vector2.RIGHT*40
	foe.position=spot
	foe.hp=foe.max_hp
	foe.target=p
	foe.attack_timer=0
	foe.hurt_timer=0
	foe.rush_cd=0
	foe.gu_arts.next_cast=9999

# 同一只满血强盗。仅隔开同伙，用固定步长推进正式主循环，不改动交手中的数值。
func _duel(guard:bool) -> void:
	_reset()
	var companion:WorldPerson=pop.actors.east_bandit_1
	companion.wait_left=60
	companion.scan_left=60
	companion.target=null
	foe.gu_arts.next_cast=0
	p.body._rng.seed=607
	var elapsed:=0.0
	var hits:=0
	var initial:=p.hp
	var first_loss:=0.0
	while elapsed<30 and not foe.dead and not p.dead and p.hp>32:
		var gap:=p.position.distance_to(foe.position)
		if guard and flow.guard_cd<=0 and (foe.rush_left>0 and foe.rush_left<=0.26 or foe.strike_left>0.27 and foe.strike_left<0.41):
			flow.begin_guard(foe.position)
		if gap<53 and game._can_act():
			var before:=foe.hp
			game.basic_attack(foe.position)
			if foe.hp<before: hits+=1
		game._process(1.0/30)
		elapsed+=1.0/30
		if p.hp<initial and first_loss==0: first_loss=elapsed
	print("DUEL guard=%s time=%.2f hits=%d counters=%d hp=%.1f enemy=%.1f first_loss=%.2f stamina=%.1f"%[guard,elapsed,hits,flow.counters,p.hp,foe.hp,first_loss,p.gu_effects.stamina])
	t.expect(elapsed>4 and hits>3,"no instant win")
	if guard: t.expect(foe.dead and flow.counters>=3 and p.hp>32,"timed mortal counters can defeat a full-health bandit")
	else: t.expect(not foe.dead and p.hp<=32 and first_loss>0,"standing and punching becomes dangerous")

func _mouse(button:MouseButton) -> void:
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=game.get_viewport().get_canvas_transform()*foe.position
		e.button_index=button
		e.pressed=pressed
		game.get_viewport().push_input(e,true)

func _key(code:Key) -> void:
	for pressed in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.pressed=pressed
		game.get_viewport().push_input(e,true)

func _parry() -> void:
	p.hp=26
	t.expect(p.rank==0 and flow.danger(),"mortal in danger")
	p.dir=PI
	pop.update_person(foe,0.01)
	pop.update_person(foe,0.16)
	game._update_camera(0)
	game.camera.reset_smoothing()
	game.camera.force_update_scroll()
	await game.get_tree().process_frame
	_mouse(MOUSE_BUTTON_RIGHT)
	t.expect(flow.guard_left>0 and p.gu_effects.stamina==82 and flow.facing.x< -0.99,"world right click guards toward cursor")
	t.expect(p.animation.action=="brace" and p.animation.facing_row()==1 and p.animation.extra_pose()==2,"hero braces facing the attacker")
	t.expect(not flow.begin_guard(spot) and p.gu_effects.stamina==82,"cooldown does not spend twice")
	game.do_dash()
	_mouse(MOUSE_BUTTON_LEFT)
	t.expect(foe.hp==foe.max_hp and p.dash_t==0,"no simultaneous attack or dash")
	game.paused=true
	game._process(0.9)
	t.expect(flow.guard_left==CombatBalance.GUARD_TIME,"pause freezes timing")
	game.paused=false
	flow.tick(0.13)
	pop.update_person(foe,0.13)
	t.expect(p.hp==26 and flow.opponent==foe and foe.hurt_timer>0 and foe.strike_left==0,"perfect guard stops the real strike")
	t.expect(game.fx.gu.events.any(func(e): return e.kind=="block" and e.perfect),"precise guard emits contact flash")
	await _capture("counter")
	_mouse(MOUSE_BUTTON_LEFT)
	t.expect(foe.hp==foe.max_hp-18 and foe.impact.active and flow.counters==1 and flow.counter_left==0,"one aimed riposte launches the attacker")
	t.expect(game.fx.gu.events.any(func(e): return e.kind=="punch" and e.strong),"riposte gets a heavy hit")
	p.atk_cd=0
	game.basic_attack(spot)
	t.expect(foe.hp==foe.max_hp-22,"cannot reuse riposte")
	t.expect(game.fx.gu.events.any(func(e): return e.kind=="punch" and not e.strong),"ordinary follow-up gets a light hit")
	_reset()
	p.position=spot+Vector2.RIGHT*144
	pop.update_person(foe,0.01)
	pop.update_person(foe,0.48)
	flow.begin_guard(spot)
	pop.update_person(foe,0.16)
	t.expect(foe.rush_left==0 and foe.strike_left==0 and foe.hurt_timer>0 and flow.opponent==foe,"rush recovery cannot overwrite parry")

func _limits() -> void:
	_reset()
	p.gu_effects.stamina=17
	t.expect(not flow.begin_guard(spot) and flow.guard_cd==0,"insufficient stamina")
	p.gu_effects.stamina=90
	p.body.parts.hand_l.destroyed=true
	p.body.parts.hand_r.destroyed=true
	t.expect(not flow.begin_guard(spot),"no functioning arms")
	_reset()
	flow.begin_guard(spot)
	flow.tick(0.25)
	flow.receive(foe,10,"none",Vector2.RIGHT)
	t.expect(p.hp==96 and flow.opponent==null and flow.guard_left==0,"early guard only reduces damage")
	t.expect(game.fx.gu.events.any(func(e): return e.kind=="block" and not e.perfect),"ordinary guard uses its own flash")
	_reset()
	flow.begin_guard(spot)
	flow.tick(0.43)
	flow.receive(foe,10,"none",Vector2.RIGHT)
	t.expect(p.hp==90,"expired guard")
	_reset()
	flow.begin_guard(p.position+Vector2.RIGHT)
	flow.receive(foe,10,"none",Vector2.RIGHT)
	t.expect(p.hp==90 and flow.counter_left==0,"rear strike bypasses guard")
	_reset()
	flow.begin_guard(spot)
	game.spawn_projectile(p.position-Vector2(10,0),Vector2.RIGHT*100,10,"moon","enemy",{"color":UIStyle.JADE})
	game._update_projectiles(0.1)
	t.expect(p.hp==90 and flow.counter_left==0,"projectile bypasses guard")
	_reset()
	flow.begin_guard(spot)
	p.iframes=0.2
	flow.receive(foe,10,"none",Vector2.RIGHT)
	t.expect(flow.counter_left==0 and flow.guard_left>0,"invulnerability cannot grant a counter")
	p.iframes=0
	flow.receive(foe,10,"none",Vector2.RIGHT)
	flow.tick(0.86)
	t.expect(flow.counter_left==0 and flow.opponent==null,"riposte expires")
	_reset()
	flow.begin_guard(spot)
	flow.receive(foe,10,"none",Vector2.RIGHT)
	game.fx.gu.clear()
	game.basic_attack(p.position+Vector2.RIGHT)
	t.expect(not game.fx.gu.events.any(func(e): return e.kind=="punch"),"a miss cannot emit a contact flash")
	t.expect(flow.counter_left==0 and foe.hp==foe.max_hp,"miss loses riposte")
	_reset()
	flow.begin_guard(spot)
	flow.receive(foe,10,"none",Vector2.RIGHT)
	var other:WorldPerson=pop.actors.east_bandit_1
	var old:=other.position
	other.position=spot+Vector2.DOWN*10
	game.basic_attack(spot)
	t.expect(other.hp==other.max_hp-4 and foe.hp==foe.max_hp-18,"bonus only on the attacker")
	other.position=old
	game.clear_impacts()
	t.expect(flow.guard_cd==0 and flow.counter_left==0 and flow.alert_left==0,"transition clears combat state")

func _desperate() -> void:
	_reset()
	foe.hp=44
	pop.update_person(foe,0.01)
	t.expect(foe.follow_up and foe.preparing_attack(),"low bandit commits to two strikes")
	pop.update_person(foe,0.30)
	t.expect(p.hp==89,"first strike")
	pop.update_person(foe,0.26)
	t.expect(foe.preparing_attack() and not foe.follow_up,"second has its own windup")
	p.iframes=0
	p.impact.clear()
	p.position+=Vector2.RIGHT*50
	pop.update_person(foe,0.3)
	t.expect(p.hp==89,"leaving the arc avoids the second")
	_reset()
	foe.hp=44
	pop.update_person(foe,0.01)
	flow.begin_guard(spot)
	pop.update_person(foe,0.30)
	t.expect(flow.opponent==foe and not foe.follow_up and foe.strike_left==0,"parry cancels follow-up")

func _spoils() -> void:
	var cash:=p.crystals
	var inv:Inventory=game.get_node("/root/Inv")
	var initial:=inv.get_item_count("bandage")
	_duel(true)
	flow.tick(0.7)
	t.expect(foe.dead and flow.defeats==1 and flow.counters>=3 and flow.nearby_bandit()==foe,"kill leaves searchable remains")
	t.expect(p.crystals==cash and foe.carried_crystals==12 and p.rank==0,"no automatic award or cultivation")
	var end:=p.position
	p.position=foe.position+Vector2.RIGHT*100
	_key(KEY_G)
	t.expect(p.crystals==cash and flow.nearby_bandit()==null,"cannot search from a distance")
	p.position=end
	game.ground_drops.place(p.position,{"timber":1})
	var timber:=inv.get_item_count("timber")
	_key(KEY_G)
	t.expect(inv.get_item_count("timber")==timber+1 and p.crystals==cash,"loose items take precedence")
	flow.tick(4.1)
	var id:String=game.character_id
	game.character_id="missing_profile"
	_key(KEY_G)
	game.character_id=id
	t.expect(p.crystals==cash and foe.carried_crystals==12 and flow.receipt_left==0 and inv.get_item_count("bandage")==initial,"failed save rolls loot back")
	inv.items.bandage=Inventory.MAX_STACK*10
	_key(KEY_G)
	t.expect(p.crystals==cash+12 and foe.carried_items=={"bandage":2} and flow.receipt_left>0 and not flow.received.has("bandage"),"partial pickup leaves full stack behind")
	inv.items.bandage=initial
	_key(KEY_G)
	t.expect(flow.nearby_bandit()==null and p.crystals==cash+12 and inv.get_item_count("bandage")==initial+2,"remainder collected once")
	t.expect(flow.receipt.size()==4 and flow.money==12 and flow.received.bandage==2,"consecutive pickups share one exact receipt")
	foe.animation.advance(0.75,false,foe.facing)
	foe.queue_redraw()
	p.animation.advance(0.75,false,p.dir)
	p.reset_combo()
	p.queue_redraw()
	await _capture("spoils")
	_key(KEY_G)
	t.expect(game._load_save(),"reload loot")
	foe=pop.actors.east_bandit_0
	t.expect(flow.receipt_left==0 and flow.defeats==0 and foe.dead and foe.carried_items.is_empty() and foe.carried_crystals==0 and p.crystals==cash+12,"no refill or stale display on reload")

func _hunt() -> void:
	var beast:Enemy=game.wildlife.actors["spirit_wolf:0"]
	var inv:Inventory=game.get_node("/root/Inv")
	var meat:=inv.get_item_count("wolf_meat")
	var fur:=inv.get_item_count("green_wolf_fur")
	beast.age_seconds=2000
	beast.cultivation_seconds=900
	beast.refresh_growth()
	beast.hp=beast.max_hp*0.35
	p.position=beast.position+Vector2.RIGHT*15
	game.fog.reveal(beast.position,500)
	t.expect(beast.furious() and beast.cultivation_stage==3,"mature wounded monster enters fury")
	p.gu_effects.stamina=100
	beast.atk_cd=0
	game.wildlife.update_ai(beast,0.02)
	t.expect(beast.state=="attack" and is_equal_approx(beast.atk_cd,1.15),"furious wolf closes the attack interval without skipping windup")
	game.wildlife.animate_actor(beast,0.22)
	flow.begin_guard(beast.position)
	game.wildlife.animate_actor(beast,0.13)
	t.expect(flow.opponent==beast and beast.stun>0,"animated beast melee is parryable")
	game.kill_enemy(beast)
	game.kill_enemy(beast)
	t.expect(inv.get_item_count("wolf_meat")==meat and flow.defeats==1 and flow.spoils!="","trophy on ground once")
	_key(KEY_G)
	t.expect(inv.get_item_count("wolf_meat")==meat+5 and inv.get_item_count("green_wolf_fur")==fur+2 and flow.receipt_left>0,"real max-stage trophies in bag")
	_key(KEY_G)
	t.expect(inv.get_item_count("wolf_meat")==meat+5,"cannot farm the same pile")

func _care() -> void:
	p.body.reset_full()
	p.hp=76
	p.body.neck_timer=1.6
	p.body.parts.neck.destroyed=true
	p.body.parts.hand_l.destroyed=true
	t.expect(flow.danger(),"neck timer forces alert despite high HP")
	_key(KEY_H)
	t.expect(p.body.neck_timer<0 and not flow.danger(),"H prioritizes emergency neck treatment")

func _bandit_jet() -> void:
	_reset()
	CanonTests.prepare_cultivator(game)
	var start:=Vector2.INF
	var fallback:=Vector2.INF
	for y in range(-8,9):
		for x in range(-6,7):
			var at:=foe.home+Vector2(32*x,32*y)
			var end:=at+Vector2(192,0)
			if pop.peaceful_area(at) or pop.peaceful_area(end) or not pop.clear_line(at,end): continue
			if not game.world.attack_trace(at,end,ElementJet.RADIUS).is_empty(): continue
			var clear:=true
			for actor in game.active_npcs()+game.active_enemies():
				if actor==foe or actor.dead: continue
				if actor.position.distance_to(Geometry2D.get_closest_point_to_segment(actor.position,at,end))<32: clear=false
			if clear: fallback=at
			for dx in range(0,215,24):
				for dy in [24,56,88]:
					if game.world.collides(at.x+dx,at.y+dy,18): clear=false
			if clear:
				start=at
				break
		if start.is_finite(): break
	if not start.is_finite(): start=fallback
	t.expect(start.is_finite(),"bandit stream lane")
	if not start.is_finite(): return
	p.position=start
	foe.position=start+Vector2(192,0)
	foe.gu_arts.next_cast=0
	foe.show()
	game.set_camera_zoom(1.7)
	game.fog.reveal(start,500)
	var water:GuVirtual=game.get_node("/root/Gus").add_gu("stream_gu")
	p.skill_slots[0]=water.id
	p.yuan=44
	var s:StreamCombat=game.streams
	pop.update_person(foe,0.01)
	t.expect(s.bandit==foe and s.rival==null and foe.activity=="蓄势喷火","actual bandit AI telegraphs before dealing damage")
	if s.bandit==null: return
	s.tick(game,StreamCombat.WINDUP-ElementJet.HOLD)
	s.press(game,0)
	var hp:=foe.hp
	s.tick(game,0.35,foe.position)
	t.expect(s.clash_time>0 and s.hero!=null and s.rival!=null,"player water meets enemy flame on surface")
	if s.hero==null or s.rival==null: return
	var point:=s.hero.tip
	s.tick(game,0.8,foe.position)
	t.expect(s.hero.tip.x>point.x+18 and s.hero.tip==s.rival.tip and p.hp==100 and foe.hp==hp,"neither side leaks damage past a moving collision")
	p.queue_redraw()
	foe.queue_redraw()
	game.logs.clear()
	game.top._process(0)
	await _capture("stream_world")
	game.low_quality=true
	game.top._process(0)
	t.expect(game.top.attacks.layers.jet.quads.size()==2 and game.top.attacks.layers.steam.visible,"low quality keeps both sides and contact")
	game.low_quality=false
	s.release(game,0)
	s.tick(game,0.3)
	t.expect(s.hero==null and s.rival!=null and p.hp<100 and p.status.burn>0,"releasing water leaves the real player exposed to enemy fire")
	s.tick(game,1)
	t.expect(s.rival==null and s.bandit==null and foe.gu_arts.next_cast>game.social_time,"bandit stops on schedule with cooldown")
	_reset()
	foe.position=start+Vector2(192,0)
	p.position=start
	foe.gu_arts.next_cast=0
	pop.update_person(foe,0.01)
	s.tick(game,StreamCombat.WINDUP+0.03)
	t.expect(p.hp<100 and s.rival!=null,"an undefended opening pulse hits before any later clash")
	game.clear_impacts()
