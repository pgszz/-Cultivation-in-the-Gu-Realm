extends RefCounted

var game: Node
var t:=CanonTests.new()
var p: Player
var pop: PopulationSystem

func run(main: Node) -> void:
	game=main
	game.set_process(false)
	game.start_game()
	t.game=game
	p=game.player
	pop=game.population
	t.expect(p.rank==0 and p.melee_attack()==4 and p.melee_interval()==0.58,"real mortal start")
	for person:Npc in game.active_npcs():
		var info:=person.inspection_data()
		t.expect(info.max_hp>GameData.GU.moon_glow.skill.dmg and info.attack==person.damage and info.interval==person.interval,"actual base stats and survival against one rank-two crescent "+person.resident_id)
	await _fight()
	_buildings()
	_old_save()
	print("BALANCETEST checked=%d failures=%s"%[t.checked,str(t.failures)])
	game.get_tree().quit(0 if t.failures.is_empty() else 1)

func _lane(origin:Vector2) -> Vector2:
	for y in range(-8,9):
		for x in range(0,9):
			var start:=origin+Vector2(32*x,32*y)
			var clear:=true
			for i in range(0,161,4):
				var point:=start+Vector2(i,0)
				if game.world.collides(point.x,point.y,14) or pop.peaceful_area(point) or game.world.blocks.walk_height(TerrainLayers.cell_at(point))>0:
					clear=false
					break
			if not clear: continue
			# 前景树冠可能遮挡视野，即使脚下可走。
			for dy in range(24,96,16):
				if game.world.collides(start.x,start.y+dy,28):
					clear=false
					break
			if clear: return start
	return Vector2.INF

func _capture(label:String) -> void:
	game.shake=0
	game._update_camera(0)
	game.camera.reset_smoothing()
	game.camera.force_update_scroll()
	game.fx.clear_transients()
	game.paused=true
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	t.expect(game.get_viewport().get_texture().get_image().save_png("res://shot_"+label+".png")==OK,"capture "+label)
	game.paused=false

func _fight() -> void:
	var bandit:WorldPerson=pop.actors.east_bandit_0
	var start:=_lane(bandit.home)
	t.expect(start.is_finite(),"find walkable combat lane")
	if not start.is_finite(): return
	bandit.position=start
	p.position=start+Vector2.RIGHT*36
	bandit.target=p
	pop.update_person(bandit,0.01)
	game.basic_attack(start)
	t.expect(bandit.hp==128 and not bandit.impact.active and bandit.strike_left>0,"one punch cannot cancel the counter")
	game.basic_attack(start)
	t.expect(bandit.hp==128,"held input respects cooldown")
	pop.update_person(bandit,0.30)
	t.expect(p.hp<100 and p.combo_hits==0,"counter inflicts real damage and breaks combo")
	p.impact.clear()
	p.body.reset_full()
	p.hp=100
	p.iframes=0
	for i in 3:
		p.atk_cd=0
		game.basic_attack(start)
	t.expect(bandit.hp==112 and p.combo_hits==0,"mortal chain costs 4 + 4 + 8")
	p.position=start+Vector2.RIGHT*144
	bandit.attack_timer=0
	bandit.cancel_attack()
	pop.update_person(bandit,0.01)
	pop.update_person(bandit,0.27)
	t.expect(bandit.rush_left>0 and bandit.position==start and p.hp==100,"rush warns before moving")
	game.fog.reveal(start,500)
	game.set_camera_zoom(1.6)
	bandit.show()
	var left:=bandit.rush_left
	game.paused=true
	pop.tick(0.5)
	t.expect(bandit.rush_left==left,"pause freezes warning")
	game.paused=false
	await _capture("rush")
	p.position+=Vector2.UP*65
	pop.update_person(bandit,0.40)
	t.expect(bandit.position.x>start.x+100 and bandit.position.y==start.y and p.hp==100 and bandit.rush_left==0,"side step avoids a committed rush")
	for interrupt in [false,true]:
		p.position=start+Vector2.RIGHT*144
		bandit.position=start
		bandit.cancel_attack()
		bandit.attack_timer=0
		bandit.rush_cd=0
		pop.update_person(bandit,0.01)
		if interrupt:
			game.hit_person(bandit,26,"none",Vector2.LEFT)
			t.expect(bandit.rush_left==0 and bandit.impact.active,"crescent interrupts wind-up")
			break
		for i in 45: pop.update_person(bandit,1.0/60.0)
		t.expect(p.hp==86 and bandit.rush_left==0 and bandit.rush_cd>0,"one rush lands one hit during Gu recovery")
		p.impact.clear()
		p.iframes=0
		p.hp=100
	t.expect(p.aperture.awaken() and p.melee_attack()==6 and p.melee_interval()==0.46,"awakening updates the live stats")
	for rank in range(1,6):
		p.rank=rank
		t.expect(p.melee_attack()==6,"rank alone never replaces strength Gu")
	p.rank=1
	p.body.reset_full()
	p.position=start+Vector2.RIGHT*100
	var civilian:WorldPerson=pop.actors.guyue_civil_0
	civilian.position=start
	bandit.position=start+Vector2.LEFT*90
	for id in ["moon_blade","moon_glow"]:
		var gu:GuVirtual=game.get_node("/root/Gus").add_gu(id)
		p.owned.append(id)
		p.rank=gu.rank
		p.yuan=p.max_yuan
		p.skill_slots[0]=gu.id
		gu.cast_left=0
		civilian.hp=civilian.max_hp
		civilian.impact.clear()
		game.cast_skill(0,start)
		game._update_projectiles(0.4)
		t.expect(not civilian.dead and civilian.hp==civilian.max_hp-GameData.GU[id].skill.dmg and game.projectiles.is_empty(),"one real projectile wounds but does not kill a civilian "+id)
	civilian.position=start+Vector2.LEFT*140
	var fixed:Npc=game.npc
	fixed.position=start
	fixed.hostile=true
	p.position=start+Vector2.RIGHT*36
	p.atk_cd=0
	p.iframes=0
	p.hp=100
	fixed.tick(0.01,game)
	game.basic_attack(start)
	t.expect(fixed.preparing_attack() and fixed.hp==144,"light fist cannot stunlock a fixed cultivator")
	p.position=start+Vector2.RIGHT*70
	fixed.tick(0.30,game)
	t.expect(p.hp==100,"stepping out of a fixed counter avoids the hit")
	p.position=start+Vector2.RIGHT*36
	fixed.tick(1.2,game)
	fixed.tick(0.01,game)
	t.expect(fixed.preparing_attack(),"fixed attacker starts another strike")
	p.atk_cd=0
	game.basic_attack(start)
	fixed.tick(0.18,game)
	fixed.show()
	t.expect(p.combo_hits==2 and fixed.hp==138 and fixed.preparing_attack(),"two hits ready the finisher while an attack is pending")
	await _capture("combo")
	p.atk_cd=0
	game.basic_attack(start)
	t.expect(not fixed.preparing_attack() and fixed.hp==126 and p.combo_hits==0,"third hit deals 12 and interrupts")
	fixed.impact.clear()
	fixed.hurt_timer=0
	fixed.attack_timer=0
	fixed.tick(0.01,game)
	game.hit_person(fixed,12,"none",Vector2.ZERO)
	t.expect(not fixed.preparing_attack(),"exact interrupt threshold cancels even without knockback")
	p.atk_cd=0
	game.basic_attack(start)
	t.expect(p.combo_hits==1,"chain starts again after the finisher")
	p.atk_cd=0
	game.basic_attack(p.position+Vector2.RIGHT*64)
	t.expect(p.combo_hits==0,"a missed swing resets the chain")

func _buildings() -> void:
	var d:DestructionSystem=game.world.destruction
	for id in d.structures:
		var obj:Dictionary=d.objects[id]
		t.expect(d.damage_amount(id,4)==0 and d.damage_amount(id,6)==0 and d.damage_amount(id,26)>0 and d.damage_amount(id,78)<obj.structure.capacity,"wall resists basic attacks and a single crescent "+id)
	t.expect(d.required_attack("house:bai")==12.25 and d.damage_amount("house:bai",12.24)==0 and d.damage_amount("house:bai",12.25)==3.5,"hall threshold agrees with the inspection panel")
	var gate:SettlementWalls=game.world.walls
	for i in 9: gate.hit_gate(CombatBalance.GATE_HIT)
	t.expect(gate.hp==12,"east gate endures nine wolf hits")
	gate.hit_gate(CombatBalance.GATE_HIT)
	t.expect(gate.hp==0,"tenth wolf hit brings down the gate")
	gate.restore({})
	var home:Dictionary=d.objects["house:home"]
	var left:Vector2=home.structure.section_rect(home.rect,0).get_center()
	for i in 9: game.strike_world(left,1,78,"none",Vector2.ZERO,-1,false,home.id,false)
	t.expect(not home.structure.breached(),"nine moon glow hits leave one support standing")
	game.strike_world(left,1,78,"none",Vector2.ZERO,-1,false,home.id,false)
	t.expect(home.structure.hp[0]==0 and home.structure.hp[2]==240 and home.hp==460,"tenth hit opens only a local gap")
	t.expect(d.damage_amount("interior:home:storage",4)>0 and d.damage_amount("interior:home:storage",78)<108,"furniture remains breakable without instant destruction")

func _old_save() -> void:
	var old:Dictionary=game._snapshot().duplicate(true)
	old.erase("structure_version")
	old.world_damage={"house:home":160,"interior:home:wall_n":100,"interior:home:storage":0,"shang:stones":90}
	old.house_sections={"house:home":[0,60,100]}
	old.population.people.east_bandit_0={"hp":42.5}
	old.population.people.guyue_civil_0={"hp":0,"dead":true}
	old.npcs.aqing={"hp":50,"bandaged":true}
	t.expect(game._load_save(old) and game.save_game(),"load legacy snapshot and write current version")
	for i in 2:
		var d:DestructionSystem=game.world.destruction
		t.expect(d.health("house:home")==360 and d.structures["house:home"].hp[0]==0 and d.structures["house:home"].hp[1]==135,"preserve old breach and wear without double migration")
		t.expect(d.health("interior:home:wall_n")==378 and d.health("shang:stones")==270 and d.broken("interior:home:storage") and d.salvage_yield("interior:home:storage").is_empty(),"interior, city, rubble and salvage")
		t.expect(pop.actors.east_bandit_0.hp==66 and pop.actors.guyue_civil_0.dead and game.npc.hp==75 and game.npc.bandaged,"preserve wounds, death and dressings")
		t.expect(game._load_save(),"reload current snapshot")
