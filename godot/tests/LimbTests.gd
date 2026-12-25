extends "res://tests/CombatBalanceTests.gd"

var foe: WorldPerson
var spot: Vector2
var inv: Inventory
var moon: GuVirtual

func run(main: Node) -> void:
	game=main
	game.set_process(false)
	t.game=game
	await t.start_character()
	p=game.player
	pop=game.population
	inv=game.get_node("/root/Inv")
	foe=pop.actors.east_bandit_0
	spot=_lane(foe.home)
	t.expect(spot.is_finite(),"open combat lane")
	if spot.is_finite():
		game.fog.reveal(spot,500)
		game.set_camera_zoom(1.65)
		foe.show()
		p.position=spot
		p.yuan=p.max_yuan
		moon=game.get_node("/root/Gus").add_gu("moon_blade")
		p.owned.append(moon.template_id)
		p.skill_slots[0]=moon.id
		game._update_camera(0)
		game.camera.reset_smoothing()
		game.camera.force_update_scroll()
		await game.get_tree().process_frame
		await _targeting()
		await _player_injuries()
		await _persistence()
	print("LIMBTEST checked=%d failures=%s"%[t.checked,str(t.failures)])
	game.get_tree().quit(0 if t.failures.is_empty() else 1)

func _face(distance: float) -> void:
	foe.position=spot+Vector2.RIGHT*distance
	foe.impact.clear()
	foe.animation.restore_dead(false)
	foe.facing=PI/2
	foe.animation.direction=foe.facing
	foe.hurt_timer=0
	foe.attack_timer=0
	foe.rush_cd=0
	foe.target=p
	p.atk_cd=0
	moon.cast_left=0
	p.yuan=p.max_yuan

func _input_at(point: Vector2, key: Key = KEY_NONE) -> void:
	var pos:Vector2=game.get_viewport().get_canvas_transform()*point
	var cursor:=InputEventMouseMotion.new()
	cursor.position=pos
	cursor.shift_pressed=true
	game.get_viewport().push_input(cursor,true)
	for pressed in [true,false]:
		if key==KEY_NONE:
			var e:=InputEventMouseButton.new()
			e.position=pos
			e.button_index=MOUSE_BUTTON_LEFT
			e.shift_pressed=true
			e.pressed=pressed
			game.get_viewport().push_input(e,true)
		else:
			var e:=InputEventKey.new()
			e.keycode=key
			e.shift_pressed=true
			e.pressed=pressed
			game.get_viewport().push_input(e,true)

func _aim_preview() -> void:
	var keys:=ControlsSettingsTests.new()
	keys.key_state(KEY_SHIFT,true)
	await game.get_tree().process_frame
	var cursor:=InputEventMouseMotion.new()
	cursor.shift_pressed=true
	cursor.position=game.get_viewport().get_canvas_transform()*(foe.position+Vector2(12,-29))
	game.get_viewport().push_input(cursor,true)
	t.expect(Input.is_key_pressed(KEY_SHIFT) and game.combat.limb_aim(game.skill_aim()).get("limb")=="hand_l","preview reads the Shift pointer in the real viewport")
	await RenderingServer.frame_post_draw
	t.expect(game.get_viewport().get_texture().get_image().save_png("res://shot_limb_aim.png")==OK,"capture aim")
	keys.key_state(KEY_SHIFT,false)

func _targeting() -> void:
	_face(42)
	for offset in [Vector2(-12,-30),Vector2(12,-30),Vector2(-7,-4),Vector2(7,-4)]:
		var expected:=("leg" if offset.y> -17 else "hand")+("_l" if offset.x>0 else "_r")
		t.expect(game.combat.limb_aim(foe.position+offset).get("limb")==expected,"front aim "+expected)
	foe.animation.direction=PI
	var side:="hand_r" if CharacterLibrary.parts(foe.get_appearance()).is_empty() else "hand_l"
	t.expect(game.combat.limb_aim(foe.position+Vector2(12,-30)).limb==side,"side aim follows the actual mirrored sprite")
	_face(42)
	_input_at(foe.position+Vector2(-12,-30))
	t.expect(foe.hp==foe.max_hp-6 and is_equal_approx(foe.limbs.hand_r.hp,18-6*0.76) and foe.limbs.hand_l.hp==18,"Shift click uses one real melee hit on the chosen arm")
	_face(125)
	var before:=foe.hp
	game.fx.clear_transients()
	await _aim_preview()
	_input_at(foe.position+Vector2(12,-29),KEY_1)
	t.expect(game.projectiles.size()==1 and p.yuan==p.max_yuan-10,"shift key casts one moon blade at regular cost")
	t.expect(game.projectiles[0].focus=={"who":foe.get_instance_id(),"limb":"hand_l"},"the shot records only identity and selected side")
	game._update_projectiles(0.4)
	t.expect(foe.hp==before-26 and foe.limbs.hand_l.severed and foe.arm_speed()==0.7 and foe.is_bleeding(),"aimed blade severs one arm above half health without double HP loss")
	t.expect(game.fx.chunks.size()==1,"one detached piece")
	_face(125)
	foe.start_strike(p)
	t.expect(is_equal_approx(foe.attack_timer,foe.interval/0.7),"arm loss slows actual strike cycle")
	foe.cancel_attack()
	_input_at(foe.position+Vector2(12,-29),KEY_1)
	game._update_projectiles(0.4)
	t.expect(game.fx.chunks.size()==1 and foe.hp==before-52 and foe.limbs.hand_r.hp>0,"repeated hit on lost limb only takes total HP")
	_face(125)
	_input_at(foe.position+Vector2(-6,-6),KEY_1)
	game._update_projectiles(0.4)
	t.expect(is_equal_approx(foe.limbs.leg_r.hp,30-26*0.73) and not foe.limbs.leg_r.severed,"one ordinary blade cannot remove a healthy leg")
	_face(125)
	_input_at(foe.position+Vector2(-6,-6),KEY_1)
	game._update_projectiles(0.4)
	t.expect(foe.limbs.leg_r.severed and foe.leg_speed()==0.6 and not foe.dead,"second targeted blade cuts the injured leg")
	_face(125)
	pop.update_person(foe,0.01)
	t.expect(foe.rush_left==0 and is_equal_approx(p.utility_gu.person_speed(foe),0.6),"injured fighter cannot initiate rush")
	_face(125)
	game.inspect_person(foe)
	game.npc_inspect_ui.select_tab("status")
	t.expect(game.paused and game.npc_inspect_ui.details.get_parsed_text().contains("离断"),"live inspection includes limb damage")
	var flight:Dictionary=game.fx.chunks[0].duplicate()
	await _shot("limb_inspect")
	t.expect(game.fx.chunks[0]==flight,"the inspection pause freezes flight")
	game.npc_inspect_ui.close()
	game.fx._process(2.5)
	t.expect(game.fx.chunks.is_empty(),"fragments expire in game time")
	var stored:=foe.save_data()
	foe.dress_wound()
	t.expect(not foe.is_bleeding() and foe.limbs.leg_r.hp==0 and foe.limbs.hand_l.severed and foe.limbs.hand_r.hp==18,"dressing stops bleeding and repairs surviving limbs only")
	foe.take_wound(25,"hand_r",true)
	t.expect(not pop.can_fight(foe) and foe.arm_speed()==0,"two lost arms prevent attacks")
	foe.load_data(stored)
	t.expect(foe.is_bleeding() and foe.limbs.leg_r.severed,"NPC snapshot retains independent limb states")
	var fixed:Npc=game.npc
	var home:=fixed.position
	fixed.position=spot+Vector2.RIGHT*65
	var target_hp:=foe.hp
	_input_at(foe.position+Vector2(8,-5),KEY_1)
	game._update_projectiles(0.4)
	t.expect(foe.hp==target_hp and fixed.hp==fixed.max_hp-26 and fixed.limbs.leg_l.hp==30 and fixed.arm_speed()<1,"interception does not copy aimed leg to the person in front")
	fixed.position=home
	fixed.impact.clear()
	_face(125)
	# 火力碰撞后才结算部位，原始 26 点不能直接打到角色身上。
	var front:WorldPerson=pop.actors.east_bandit_1
	var origin:=front.position
	front.position=spot+Vector2.RIGHT*105
	front.show()
	front.animation.direction=PI/2
	var hp:=front.hp
	_input_at(front.position+Vector2(10,-32),KEY_1)
	game.spawn_projectile(spot+Vector2.RIGHT*75,Vector2.LEFT*255,20,"water","enemy",{})
	game._update_projectiles(0.4)
	t.expect(front.hp==hp-13 and is_equal_approx(front.limbs.hand_l.hp,18-13*0.76),"weakened crescent uses reduced damage after projectile collision")
	front.position=origin
	front.impact.clear()
	_face(125)
	var gust:GuVirtual=game.get_node("/root/Gus").add_gu("wind_shear")
	p.owned.append(gust.template_id)
	p.skill_slots[1]=gust.id
	gust.cast_left=0
	_input_at(foe.position+Vector2(8,-5),KEY_2)
	game._update_projectiles(0.4)
	t.expect(is_equal_approx(foe.limbs.leg_l.hp,30-15*0.73) and foe.hp==target_hp-15,"piercing utility blade hits the selected leg exactly once")
	_face(125)
	game.fx.clear_transients()

func _player_injuries() -> void:
	var b:=p.body
	b.reset_full()
	var blunt:=p.take_body_hit(30,"none","hand_l")
	t.expect(blunt.destroyed and not blunt.severed and game.fx.chunks.is_empty(),"blunt destruction is distinct from an amputation")
	b.reset_full()
	b._rng.seed=810
	for i in 256:
		var state:=b._rng.state
		if b.pick_region()=="hand_r":
			b._rng.state=state
			break
	p.shield=30
	p.iframes=0
	game.damage_player(30,"none",Vector2.ZERO,true)
	t.expect(b.parts.hand_r.hp==18 and p.hp==100,"full shield leaves anatomy intact")
	game.spawn_projectile(spot+Vector2.RIGHT*42,Vector2.LEFT*300,26,"moon","enemy",{"gu_id":"moon_blade"})
	game._update_projectiles(0.3)
	t.expect(b.parts.hand_r.severed and b.part_bleed_rate("hand_r")==3 and p.hp==74,"real hostile blade uses player hit distribution and one HP loss")
	p.impact.clear()
	p.iframes=0
	p.dash_t=0.12
	p.take_body_hit(44,"none","leg_l",true)
	t.expect(not b.can_dash() and p.dash_t==0 and b.get_move_multiplier()==0.6 and b.total_bleed_rate()==7,"leg loss cancels ongoing dash and adds actual bleeding")
	var pieces:int=game.fx.chunks.size()
	var repeat:=p.take_body_hit(3,"none","leg_l",true)
	t.expect(repeat.part=="pelvis" and not repeat.severed and game.fx.chunks.size()==pieces,"no duplicate sever on redirected hit")
	inv.items={"bandage":3}
	await t.key(KEY_B)
	game.body_ui.select_part("leg_l")
	await _shot("limb_body")
	var diagram:BodyDiagram=game.body_ui.diagram
	t.expect(diagram.part_at(diagram.hit_regions.leg_l.get_center())=="leg_l","stump can be selected")
	var valid:String=game.character_id
	game.character_id="missing_profile"
	t.expect(not game.treat_part("leg_l") and inv.get_item_count("bandage")==3 and b.parts.leg_l.severed and b.total_bleed_rate()==7,"failed save keeps the wound and dressing")
	game.character_id=valid
	await t.key(KEY_H)
	t.expect(b.total_bleed_rate()==3 and b.parts.leg_l.severed and b.parts.leg_l.bandaged and not game.needs_bandage("leg_l"),"manual H seals selected stump once")
	await _shot("limb_dressed")
	game.journal.close()
	await t.key(KEY_H)
	t.expect(b.total_bleed_rate()==0 and inv.get_item_count("bandage")==1,"world H selects remaining bleed")
	b.heal_all(100)
	b.tick(30)
	t.expect(b.parts.hand_r.hp==0 and b.parts.leg_l.hp==0 and b.parts.leg_l.severed,"healing and rest never regenerate")
	p.animation.restore_dead(false)
	p.animation.direction=PI/2
	p.dir=PI/2
	p.cast_flash=0
	p.injury_time=0
	await _capture("limb_world")
	t.expect(game.move_gu(moon.id,"body") and moon.location=="body","one arm retains palm residence")
	var power:GuVirtual=game.get_node("/root/Gus").add_gu("brute_longhorn")
	p.owned.append(power.template_id)
	p.skill_slots[2]=power.id
	game.cast_skill(2)
	t.expect(p.gu_effects.brute_left>0 and p.melee_attack()>p.atk,"remaining arm can still use strength Gu")
	p.take_body_hit(28,"none","hand_l",true)
	t.expect(moon.location=="aperture" and game.equipped_gu(0)==moon and not game.move_gu(moon.id,"body"),"both arms lost return the same palm Gu without clearing slot")
	power.cast_left=0
	var energy:=p.yuan
	game.cast_skill(2)
	t.expect(p.gu_effects.brute_left==0 and p.yuan==energy and power.cast_left==0,"losing the second arm ends the buff and prevents wasted essence on a recast")
	var stamina:=p.gu_effects.stamina
	var previous:=foe.hp
	p.atk_cd=0
	game.basic_attack(foe.position)
	t.expect(p.melee_attack()==0 and p.atk_cd==0 and foe.hp==previous and not game.combat.begin_guard(foe.position) and p.gu_effects.stamina==stamina,"no unarmed hit, guard, cooldown or stamina spending")
	moon.cast_left=0
	p.yuan=p.max_yuan
	game.cast_skill(0,spot+Vector2.UP*24)
	t.expect(game.projectiles.size()==1,"aperture blade still available")
	game.projectiles.clear()
	p.take_body_hit(45,"none","leg_r",true)
	t.expect(b.get_move_multiplier()==0.3 and not b.can_dash(),"double leg movement cap")
	await t.key(KEY_B)
	await _shot("limb_all")
	game.journal.close()
	var keys:=ControlsSettingsTests.new()
	var start:=p.position
	var speed:float=PlayerStatus.movement(game,Vector2.RIGHT).value
	keys.key_state(KEY_D,true)
	game._update_player(0.1)
	keys.key_state(KEY_D,false)
	t.expect(p.position.x>start.x and absf(p.position.x-start.x-speed*0.1)<0.01,"both legs lost still allow reduced movement in the world")
	game.do_dash()
	t.expect(p.dash_t==0 and p.dash_cd==0 and p.gu_effects.stamina==stamina,"invalid dash spends neither stamina nor cooldown")
	var resin:GuVirtual=game.get_node("/root/Gus").add_gu("resin_beetle")
	p.owned.append(resin.template_id)
	p.skill_slots[3]=resin.id
	game.cast_skill(3)
	t.expect(b.parts.leg_r.severed and b.parts.leg_r.bandaged and b.total_bleed_rate()==3,"hemostatic Gu closes the fastest bleeding stump without regrowth")

func _persistence() -> void:
	t.expect(game.save_game() and game._load_save(),"disk round trip")
	foe=pop.actors.east_bandit_0
	t.expect(p.body.parts.hand_l.severed and not p.body.parts.hand_l.bandaged and p.body.parts.leg_l.bandaged and p.body.parts.leg_r.severed and p.body.parts.leg_r.bandaged and p.body.recovery_delay==8,"player survives reload with distinct dressing and recovery delay")
	t.expect(foe.limbs.leg_r.severed and foe.limbs.hand_l.severed and game.npc.arm_speed()==0.7 and game.fx.chunks.is_empty(),"both NPC types persist with no repeated fragments")
	var old:=foe.save_data()
	foe.receive_hit(foe.max_hp,p,"hand_l",true)
	foe.animation.advance(1,false,foe.facing)
	t.expect(foe.dead and foe.animation.progress()==1 and foe.limbs.hand_l.severed and game.fx.chunks.is_empty() and not foe.is_bleeding(),"death keeps lost limbs and stops bleeding without new fragments")
	game.inspect_person(foe)
	game.npc_inspect_ui.select_tab("status")
	t.expect(game.paused and game.npc_inspect_ui.details.get_parsed_text().contains("离断") and game.npc_inspect_ui.portrait.texture==null,"corpse uses the clipped portrait")
	await _shot("limb_fallen")
	game.npc_inspect_ui.close()
	old.erase("limbs")
	foe.load_data(old)
	t.expect(foe.limb_snapshot().is_empty() and foe.leg_speed()==1 and foe.arm_speed()==1,"legacy NPC loads without invented injuries")
	old.limbs={"hand_l":{"hp":"bad","severed":true},"eye_l":{"hp":0},"leg_r":{"hp":23,"severed":"bad"}}
	foe.load_data(old)
	t.expect(foe.limbs.size()==4 and foe.limbs.hand_l.hp==18 and not foe.limbs.leg_r.severed,"malformed limb values are ignored")
	var legacy:=p.body.save_data()
	legacy.parts.hand_l.erase("severed")
	legacy.parts.eye_l.severed=true
	p.body.load_data(legacy)
	t.expect(p.body.parts.hand_l.destroyed and not p.body.parts.hand_l.severed and not p.body.parts.eye_l.severed,"legacy destruction remains distinct and non-limbs cannot be severed")

func _shot(label: String) -> void:
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	t.expect(game.get_viewport().get_texture().get_image().save_png("res://shot_"+label+".png")==OK,"capture "+label)
