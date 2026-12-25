class_name NpcInspectionTests
extends RefCounted

var game: Node
var test := CanonTests.new()

func pointer(person: Npc, pressed: bool, alt: bool = true) -> void:
	var pos:Vector2=person.get_global_transform_with_canvas()*Vector2(0,-18 if not person.dead else 0)
	var motion:=InputEventMouseMotion.new()
	motion.position=pos
	motion.global_position=pos
	motion.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0
	game.get_viewport().push_input(motion,true)
	var event:=InputEventMouseButton.new()
	event.position=pos
	event.global_position=pos
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=pressed
	event.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.alt_pressed=alt
	game.get_viewport().push_input(event,true)
	await game.get_tree().process_frame

func focus(person: Npc, offset: Vector2 = Vector2(-45,20)) -> void:
	game.player.position=person.position+offset
	game._update_camera(0)
	game.camera.reset_smoothing()
	await game.get_tree().process_frame
	await game.get_tree().process_frame

func run(main: Node) -> void:
	game=main
	test.game=game
	game.set_process(false)
	await test.start_character()
	var person:Npc=game.npc
	var ui:NpcInspectUI=game.npc_inspect_ui
	await focus(person)
	var hp:=person.hp
	var player_hp:float=game.player.hp
	await pointer(person,true)
	test.expect(ui.visible and ui.person==person and game.paused,"Alt-left click opens actual outdoor person and pauses")
	test.expect(not game._world_attack_held and person.hp==hp and not person.hostile,"inspection press neither arms melee nor changes relationship")
	game._process(0.5)
	test.expect(game.player.hp==player_hp and person.hp==hp,"inspection blocks combat simulation")
	await pointer(person,false)
	test.expect(game.get_viewport_rect().encloses(ui.panel.get_global_rect()),"person panel fits viewport")
	test.expect(ui.panel.get_global_rect().encloses(ui.talk_button.get_global_rect()),"talk action stays within panel")
	test.expect(ui.details.text.contains("修为    一转（试玩设定）") and ui.details.text.contains("基础攻击    10"),"attributes show the sandbox rank and actual attack")
	await test.click(ui.tabs.relations)
	test.expect(ui.active_tab=="relations" and ui.details.text.contains("中立") and ui.details.text.contains("古月山寨"),"real relations tab reads neutral attitude and faction")
	await test.click(ui.tabs.status)
	test.expect(ui.active_tab=="status" and ui.details.text.contains("健康") and ui.details.text.contains("停留"),"real status tab reads current life and activity")
	await test.key(KEY_TAB)
	test.expect(ui.visible and not game.journal.visible,"Tab does not stack journal on inspection")
	await test.key(KEY_C)
	test.expect(ui.visible and not game.journal.visible,"character shortcut does not switch modal unexpectedly")
	await test.click(ui.talk_button)
	test.expect(not ui.visible and game.village_ui.visible and game.village_ui.mode=="conversation" and game.paused,"inspection opens contextual conversation")
	game.village_ui.close()
	# Zoomed selection uses the actual canvas transform, not fixed screen coordinates.
	for zoom in [0.65,1.75]:
		game.set_camera_zoom(zoom)
		await focus(person)
		var motion:=InputEventMouseMotion.new()
		motion.position=person.get_global_transform_with_canvas()*Vector2(0,-18)
		game.get_viewport().push_input(motion,true)
		await RenderingServer.frame_post_draw
		test.expect(game.vitals.hovered==person and person.hp==hp and not ui.visible,"hover identifies a healthy resident at zoom %.2f without interaction"%zoom)
		game.vitals.notification(Node.NOTIFICATION_WM_MOUSE_EXIT)
		await game.get_tree().process_frame
		await RenderingServer.frame_post_draw
		test.expect(game.vitals.hovered==null,"leaving the window clears the health preview")
		await pointer(person,true)
		await pointer(person,false)
		test.expect(ui.visible and ui.person==person,"world click selects person at zoom %.2f" % zoom)
		await test.click(ui.close_button)
		test.expect(not ui.visible and not game.paused and not game._world_attack_held,"close button resumes without arming attack")
	game.set_camera_zoom(1)
	await focus(person,Vector2(-200,0))
	await pointer(person,true)
	await pointer(person,false)
	test.expect(ui.visible and ui.talk_button.disabled and ui.context_label.text.contains("距离"),"visible distant person is inspectable but cannot talk remotely")
	await test.key(KEY_ESCAPE)
	test.expect(not ui.visible and not game.paused and not game.pause_layer.visible,"Escape closes only inspection and resumes")
	game.player.position=person.position+Vector2(700,0)
	person.visible=true
	var screen:Vector2=person.get_global_transform_with_canvas()*Vector2(0,-18)
	test.expect(game.person_at_screen(screen)==null,"out-of-vision person cannot be selected despite stale visible flag")
	game.inspect_person(person)
	test.expect(not ui.visible,"direct inspection also rejects unseen person")
	await focus(person)
	screen=person.get_global_transform_with_canvas()*Vector2(0,-18)
	person.hide()
	test.expect(game.person_at_screen(screen)==null,"hidden person cannot be selected")
	person.show()
	# Deliberate attack remains available, while release reaches Main even over a modal.
	game.player.atk_cd=0
	var expected_aim:float=(person.position+Vector2(0,-18)-game.player.position).angle()
	await pointer(person,true,false)
	test.expect(not ui.visible and game._world_attack_held,"plain left press arms melee without opening inspection")
	# Main resolves the first hit from event.position. Check that actual swing, before any repeat.
	test.expect(game.player.animation.action=="strike" and absf(angle_difference(game.player.animation.direction,expected_aim))<0.01,"clicked world position sets the strike direction at this window size")
	test.expect(person.hp<hp and person.hostile,"the click itself injures the person and makes them hostile")
	await pointer(person,false,false)
	test.expect(not game._world_attack_held,"release disarms world attack")
	await pointer(person,true)
	await pointer(person,false)
	test.expect(ui.visible and ui.person==person,"hostile person can still be inspected")
	await test.click(ui.tabs.relations)
	test.expect(ui.details.text.contains("敌对") and ui.details.text.contains("遭到你的攻击"),"relations reflect actual attack consequence")
	test.expect(ui.talk_button.disabled,"hostile person's talk is disabled")
	await test.key(KEY_ESCAPE)
	person.load_data({})
	# Every resident resolves affiliation from its actual settlement data.
	for resident: Npc in game.residents.values():
		var profile:=resident.inspection_data()
		test.expect(profile.faction!="未知" and profile.place!="未知","registered resident has identity: "+resident.resident_id)
	# Indoor click must never select other hidden residents at the same local position.
	game.enter_house(World.HOUSE_DATA[1])
	person=game.residents.shop
	await focus(person)
	await pointer(person,true)
	await pointer(person,false)
	test.expect(ui.visible and ui.person==person and ui.name_label.text=="商铺伙计","indoor click resolves the current house occupant")
	game.residents.clinic.show()
	screen=person.get_global_transform_with_canvas()*Vector2(0,-18)
	test.expect(game.person_at_screen(screen)==person,"same-position person from another room cannot steal selection")
	game.residents.clinic.hide()
	test.expect(ui.portrait.texture.atlas==NpcAppearance.texture(person.get_appearance()) and ui.portrait.texture.region==NpcAppearance.region(person.get_appearance(),0),"portrait matches the selected resident's actual appearance")
	await test.click(ui.talk_button)
	test.expect(game.village_ui.visible and game.village_ui.mode=="conversation" and not ui.visible and game.paused,"shop inspection opens resident conversation")
	test.expect(not game._world_attack_held,"service button click cannot leak into melee")
	game.village_ui.close()
	person.take_damage(78,game)
	await pointer(person,true)
	await pointer(person,false)
	await test.click(ui.tabs.status)
	test.expect(ui.health_bar.value==person.hp and ui.details.text.contains("濒危") and ui.talk_button.disabled,"low health and hostility share live model state")
	test.expect(person.is_bleeding() and ui.details.text.contains("出血 · 衣物破损"),"real resident wound is shown in status")
	game.save_game()
	ui.close()
	person.load_data({})
	game._load_save()
	await focus(person)
	game.inspect_person(person)
	ui.select_tab("relations")
	test.expect(person.hostile and is_equal_approx(person.hp,22) and ui.details.text.contains("敌对"),"saved wounds and relationship restore in inspection")
	# External state updates while viewing refresh the panel without reviving anyone.
	person.take_damage(999,game)
	ui.select_tab("status")
	test.expect(ui.health_bar.value==0 and ui.details.text.contains("已死亡") and ui.talk_button.disabled,"death updates displayed life and prevents services")
	test.expect(not person.is_bleeding() and not ui.health_label.text.contains("出血"),"death stops active blood drops")
	ui.close()
	await pointer(person,true)
	await pointer(person,false)
	test.expect(ui.visible and ui.person==person,"corpse remains clickable for inspection")
	await test.click(ui.tabs.relations)
	test.expect(ui.details.text.contains("敌对"),"death preserves prior relationship")
	ui.close()
	game._load_save()
	test.expect(person.dead and person.inspection_data().health=="已死亡","dead person's state survives save reload")
	person.load_data({})
	test.expect(person.hp==person.max_hp and not person.hostile and not person.dead,"legacy missing resident fields retain safe defaults")
	game.exit_house(false)
	# Outdoor residents in the other villages use their own directions service.
	for id in ["bai_gatekeeper","xiong_walker"]:
		if not game.residents.has(id): continue
		person=game.residents[id]
		await focus(person)
		await pointer(person,true)
		await pointer(person,false)
		test.expect(ui.visible and ui.person==person,"outdoor settlement resident can be clicked: "+id)
		await test.click(ui.talk_button)
		test.expect(game.village_ui.visible and not ui.visible,"settlement directions open from selected person: "+id)
		game.village_ui.close()
	# Dynamic people provide their own attributes and portrait row to the same panel.
	for id in ["caravan_merchant","east_bandit_0"]:
		var actor:Npc=game.population.actors.get(id)
		if actor==null: continue
		await focus(actor)
		game.inspect_person(actor)
		await game.get_tree().process_frame
		var info:=actor.inspection_data()
		test.expect(ui.visible and ui.person==actor,"dynamic person shares inspection entry: "+id)
		test.expect(ui.details.text.contains("基础攻击    %.0f" % info.attack),"dynamic person's actual attack overrides fixed resident defaults: "+id)
		test.expect(ui.portrait.texture.atlas==NpcAppearance.texture(actor.get_appearance()) and ui.portrait.texture.region==NpcAppearance.region(actor.get_appearance(),0),"dynamic portrait uses its actual appearance: "+id)
		test.expect(ui.panel.get_global_rect().encloses(ui.summary.get_global_rect()),"long dynamic biography scrolls within panel: "+id)
		ui.select_tab("relations")
		test.expect(ui.details.text.contains(info.relationship_reason),"dynamic relationship reason is preserved: "+id)
		ui.close()
	await NpcGuTests.run(game,test)
	await injury_tests()
	await exchange_tests()
	await vitals_tests()
	print("INSPECTTEST checked=%d failures=%s" % [test.checked,str(test.failures)])
	game.get_tree().quit(0 if test.failures.is_empty() else 1)

func injury_shot(label: String) -> void:
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image:=game.get_viewport().get_texture().get_image()
	test.expect(image.save_png("res://shot_npc_"+label+".png")==OK,"saved NPC injury evidence "+label)

func injury_tests() -> void:
	var snapshot:Dictionary=game._snapshot()
	var fixed:Npc=game.npc
	var merchant:WorldPerson=game.population.actors.caravan_merchant
	var escort:WorldPerson=game.population.actors.caravan_guard_a
	var bandit:WorldPerson=game.population.actors.east_bandit_0
	var ui:NpcInspectUI=game.npc_inspect_ui
	var inv:Inventory=game.get_node("/root/Inv")
	var original:=fixed.position
	var center:=Vector2(1104,1616)
	game.player.position=center+Vector2.DOWN*95
	game._update_camera(0)
	game.camera.position=center+Vector2.UP*21
	game.camera.zoom=Vector2.ONE*5
	game.camera.reset_smoothing()
	game.fog.reveal(center,600)
	game.paused=true
	fixed.position=center+Vector2.LEFT*46
	merchant.position=center
	escort.position=center+Vector2.RIGHT*46
	for actor:Npc in [fixed,merchant,escort]:
		actor.show()
		actor.facing=PI/2
		actor.animation.advance(0.1,false,actor.facing)
	fixed.load_data({"hp":78})
	merchant.receive_hit(merchant.max_hp-11,bandit)
	game.fx.clear_transients()
	merchant.impact.clear()
	merchant.flee_left=0
	merchant.target=null
	merchant.hurt_timer=0
	merchant.activity="休整"
	merchant.animation.advance(1.0,false,PI/2)
	escort.load_data({"hp":58,"bandaged":true})
	escort.activity="护送"
	test.expect(fixed.wound_label()=="擦伤" and merchant.is_bleeding() and escort.bandaged and not escort.is_bleeding(),"each actor has independent wounds after NPC combat")
	for i in 21: merchant.advance_wounds(0.05,0)
	var stains:=merchant.wounds.spots.duplicate()
	var phase:=merchant.wounds.phase
	game.population.tick(0.8)
	test.expect(not stains.is_empty() and merchant.wounds.phase==phase and merchant.wounds.spots==stains and merchant.hp==11,"pause freezes blood drops without changing combat HP")
	await injury_shot("wounds")
	game.paused=false
	game.population.tick(0.016)
	test.expect(merchant.wounds.phase>phase and merchant.hp==11,"population clock resumes visual bleeding without HP loss")
	merchant.position=game.population.walkable_position(center)
	await focus(merchant,Vector2(0,12))
	game.inspect_person(merchant)
	ui.select_tab("status")
	test.expect(ui.visible and ui.health_label.text.contains("濒危 · 出血") and not ui.talk_button.disabled,"wounded merchant can be helped after danger")
	await injury_shot("bleeding")
	await test.click(ui.talk_button)
	inv.items.erase("bandage")
	await test.click(game.village_ui.actions.get_node("Talk_care"))
	test.expect(merchant.is_bleeding() and merchant.hp==11,"failed care does not stop bleeding")
	inv.add_item("bandage",1)
	await test.click(game.village_ui.actions.get_node("Talk_care"))
	test.expect(merchant.bandaged and not merchant.is_bleeding() and merchant.hp==29 and not inv.has_item("bandage",1),"care button consumes one bandage and stops bleeding even below half HP")
	game.village_ui.close()
	merchant.advance_wounds(BloodTrail.LIFETIME+0.1,0)
	test.expect(merchant.wounds.spots.is_empty(),"old spots fade without new drops after care")
	game.inspect_person(merchant)
	ui.select_tab("status")
	test.expect(ui.health_label.text.contains("已包扎") and not ui.details.text.contains("出血"),"portrait status updates after care")
	await injury_shot("dressed")
	ui.close()
	fixed.load_data({"hp":25,"bandaged":true})
	game.save_game()
	game._load_save()
	merchant=game.population.actors.caravan_merchant
	test.expect(fixed.bandaged and merchant.bandaged and merchant.hp==29 and merchant.wounds.spots.is_empty(),"real save reload restores both dressings but no transient drops")
	merchant.receive_hit(0,null)
	test.expect(merchant.bandaged,"zero damage leaves the dressing intact")
	merchant.receive_hit(1,null)
	test.expect(merchant.is_bleeding() and not merchant.bandaged,"new injury reopens a dressed wound")
	fixed.load_data({"hp":21,"conversation":{"care":true}})
	test.expect(fixed.is_bleeding() and not fixed.bandaged,"old conversation history does not count as a dressing")
	fixed.load_data({"hp":21,"bandaged":"false"})
	test.expect(fixed.is_bleeding(),"invalid dressing fields default to untreated")
	fixed.position=original
	game._load_save(snapshot)
	game._update_camera(0)
	game.camera.reset_smoothing()

func exchange_tests() -> void:
	var ui:NpcInspectUI=game.npc_inspect_ui
	var inv:Inventory=game.get_node("/root/Inv")
	game.enter_house(World.HOUSE_DATA[1])
	var person:Npc=game.residents.shop
	person.load_data({})
	await focus(person)
	inv.items={"timber":6,"bandage":1}
	game.player.crystals=100
	game.inspect_person(person)
	await test.click(ui.tabs.items)
	test.expect(ui.items_panel.visible and not ui.details.visible and ui.item_buttons.has("bandage"),"items tab displays real personal supplies")
	test.expect(ui.panel.get_global_rect().encloses(ui.items_panel.get_global_rect()),"inventory controls fit within the panel")
	var coins:=person.carried_crystals
	var stock:=int(person.carried_items.bandage)
	await test.click(ui.item_buttons.bandage)
	test.expect(game.player.crystals==98 and person.carried_crystals==coins+2 and person.carried_items.bandage==stock-1 and inv.get_item_count("bandage")==2,"real buy button transfers both goods and currency")
	await test.click(ui.player_button)
	ui.quantity.value=2
	await game.get_tree().process_frame
	await test.click(ui.item_buttons.timber)
	test.expect(inv.get_item_count("timber")==4 and person.carried_items.timber==2 and game.player.crystals==100 and person.carried_crystals==coins,"real sell button respects selected quantity and pays from recipient wallet")
	inv.add_item("moon_petals",10)
	ui.refresh()
	test.expect(ui.item_buttons.moon_petals.disabled and not PersonExchange.trade(game,person,"moon_petals",1,false) and not PersonExchange.trade(game,person,"moon_petals",9,false),"individual petals cannot be sold at a full pack price")
	ui.quantity.value=10
	await test.click(ui.item_buttons.moon_petals)
	test.expect(not inv.has_item("moon_petals") and game.player.crystals==101 and person.carried_crystals==coins-1,"ten petals sell for exactly one stone")
	test.expect(PersonExchange.trade(game,person,"moon_petals",10,true) and inv.get_item_count("moon_petals")==10 and game.player.crystals==100 and person.carried_crystals==coins,"buying back a pack creates no extra money")
	ui.quantity.value=2
	var before:=person.save_possessions()
	var inventory_before:=inv.items.duplicate()
	var original:String=game.character_id
	var social:=person.social.save_data(person)
	game.character_id="missing_profile"
	test.expect(not PersonExchange.trade(game,person,"bandage",1,true) and before==person.save_possessions() and inventory_before==inv.items and game.player.crystals==100 and social==person.social.save_data(person),"failed trade save restores both wallets, possessions and social history")
	game.character_id=original
	var previous:=person.position
	person.position=HouseInterior.ORIGIN+Vector2(-364,0)
	game.player.position=HouseInterior.ORIGIN+Vector2(-330,0)
	test.expect(not PersonExchange.trade(game,person,"bandage",1,true) and person.save_possessions()==before,"short distances cannot bypass a solid wall")
	person.position=previous
	await focus(person)
	for amount in [0,-1,991]:
		test.expect(not PersonExchange.trade(game,person,"bandage",amount,true),"invalid quantity is rejected: "+str(amount))
	test.expect(not PersonExchange.trade(game,person,"moonlight",1,true),"Gu template cannot be traded as ordinary inventory")
	test.expect(not PersonExchange.trade(game,person,"bandage",stock+1,true),"insufficient item quantity rejects the entire transaction")
	test.expect(before==person.save_possessions() and inventory_before==inv.items and game.player.crystals==100,"rejected requests leave both inventories and money unchanged")
	game.player.crystals=0
	test.expect(not PersonExchange.trade(game,person,"bamboo_wine",1,true) and person.save_possessions()==before,"insufficient player funds preserve seller goods")
	game.player.crystals=100
	person.carried_crystals=0
	test.expect(not PersonExchange.trade(game,person,"timber",1,false) and inv.items==inventory_before,"seller cannot receive invented money from an empty NPC wallet")
	person.carried_crystals=coins
	inv.items.bandage=990
	test.expect(not PersonExchange.trade(game,person,"bandage",1,true) and person.save_possessions()==before,"full player stack rejects purchase without losing stock or currency")
	inv.items.bandage=2
	person.carried_items.timber=990
	test.expect(not PersonExchange.trade(game,person,"timber",1,false) and inv.get_item_count("timber")==4,"full NPC stack rejects sale without removing player goods")
	person.carried_items.timber=2
	person.hostile=true
	test.expect(not PersonExchange.trade(game,person,"bandage",1,true),"hostile living person refuses trade")
	person.hostile=false
	test.expect(not PersonExchange.loot(game,person,"bandage") and person.save_possessions()==before,"living person cannot be looted")
	await focus(person,Vector2(-200,0))
	test.expect(not PersonExchange.trade(game,person,"bandage",1,true),"distant transaction is rejected even with the panel open")
	await focus(person)
	game.save_game()
	ui.close()
	game._load_save()
	test.expect(person.save_possessions()==before and inv.get_item_count("timber")==4 and game.player.crystals==100,"real save reload preserves both sides of completed transactions")
	await focus(person)
	person.take_damage(999,game)
	test.expect(person.dead and person.save_possessions()==before,"death preserves exact existing belongings rather than rolling rewards")
	test.expect(not PersonExchange.trade(game,person,"bandage",1,true),"corpse cannot trade")
	await focus(person,Vector2(-200,0))
	test.expect(not PersonExchange.loot(game,person,"",1,true) and person.save_possessions()==before,"distant corpse cannot be looted")
	await focus(person)
	await pointer(person,true)
	await pointer(person,false)
	await test.click(ui.inventory_button)
	test.expect(ui.active_tab=="items" and ui.loot_all_button.visible and not ui.player_button.visible,"corpse exposes loot controls through actual inspection action")
	var bandages:=inv.get_item_count("bandage")
	await test.click(ui.item_buttons.bandage)
	test.expect(inv.get_item_count("bandage")==bandages+1 and not person.carried_items.has("bandage"),"individual corpse item transfers once")
	inv.items.bamboo_wine=990
	await test.click(ui.loot_all_button)
	test.expect(person.carried_crystals==0 and game.player.crystals==100+coins and person.carried_items=={"bamboo_wine":2},"loot-all collects money and fitting items while leaving full-stack remainder")
	test.expect(not PersonExchange.loot(game,person,"",1,true) and person.carried_items.bamboo_wine==2,"repeated loot with full inventory does not delete leftovers")
	inv.items.bamboo_wine=989
	test.expect(PersonExchange.loot(game,person,"bamboo_wine",2) and inv.get_item_count("bamboo_wine")==990 and person.carried_items.bamboo_wine==1,"partial capacity transfers only available room")
	inv.items.bamboo_wine=988
	PersonExchange.loot(game,person,"",1,true)
	ui.refresh()
	test.expect(ui.loot_all_button.disabled and ui.item_buttons.is_empty(),"empty corpse stays inspectable and shows an exhausted inventory")
	ui.close()
	game._load_save()
	test.expect(person.dead and person.carried_items.is_empty() and person.carried_crystals==0,"looted corpse remains empty after save reload")
	var total:int=game.player.crystals
	game._load_save()
	test.expect(not PersonExchange.loot(game,person,"",1,true) and game.player.crystals==total,"repeated load and loot cannot duplicate money")
	person.load_data({"dead":true,"hp":0})
	test.expect(person.carried_items.is_empty() and person.carried_crystals==0,"legacy corpse without possessions does not generate rewards")
	person.load_data({})
	test.expect(person.carried_items.bandage==2 and person.carried_crystals==24,"legacy living resident receives identity-specific defaults")
	game.exit_house(false)
	game.population.load_data({"stock":{"bandage":2,"bamboo_wine":0,"timber":3,"rubble":1},"people":{}})
	var merchant:WorldPerson=game.population.actors.caravan_merchant
	test.expect(merchant.carried_items.bandage==2 and int(merchant.carried_items.get("bamboo_wine",0))==0,"legacy shared stock migrates into merchant belongings")
	merchant.carried_items.bandage=1
	var saved:Dictionary=game.population.save_data()
	saved.stock={"bandage":8}
	game.population.load_data(saved)
	merchant=game.population.actors.caravan_merchant
	test.expect(merchant.carried_items.bandage==1 and game.population.stock.bandage==1,"personal inventory takes precedence over stale shared stock")
	await focus(merchant)
	merchant.flee_left=2
	test.expect(not PersonExchange.trade(game,merchant,"bandage",1,true),"fleeing person refuses trade")
	merchant.flee_left=0
	var health:=merchant.hp
	var merchant_goods:=merchant.save_possessions()
	merchant.receive_hit(health+1,game.player)
	test.expect(merchant.save_possessions()==merchant_goods,"dynamic person's death preserves personal inventory")
	PersonExchange.loot(game,merchant,"",1,true)
	var remaining:=merchant.save_possessions()
	game.save_game()
	game._load_save()
	merchant=game.population.actors.caravan_merchant
	test.expect(merchant.dead and merchant.save_possessions()==remaining,"dynamic person's loot state survives actual population recreation")
	var porter:WorldPerson=game.population.actors.caravan_porter
	porter.route_index=3
	porter.position=porter.route[3]
	porter.wait_left=0
	game.population.restock_left=0
	game.population.update_person(porter,0.1)
	test.expect(merchant.save_possessions()==remaining,"surviving caravan arriving at market cannot restock its dead merchant")
	# Alt clicks on empty world space never start an attack.
	var empty:=InputEventMouseButton.new()
	empty.position=Vector2(120,120)
	empty.button_index=MOUSE_BUTTON_LEFT
	empty.pressed=true
	empty.alt_pressed=true
	game._unhandled_input(empty)
	test.expect(not game._world_attack_held and not ui.visible,"Alt click on empty space never arms an attack")

func _vitals_frame(at: Vector2, shot: String = "") -> void:
	await game.get_tree().process_frame
	var motion:=InputEventMouseMotion.new()
	motion.position=at
	motion.global_position=at
	game.get_viewport().push_input(motion,true)
	await RenderingServer.frame_post_draw
	if not shot.is_empty():
		# HUD 与名牌分别重绘，待两者都响应悬停后再取证。
		await game.get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image:Image=game.get_viewport().get_texture().get_image()
		test.expect(image.save_png("res://shot_vitals_"+shot+".png")==OK,"saved vitals "+shot)

func _vitals_camera(center: Vector2, zoom: float) -> void:
	game.player.position=center
	game.set_camera_zoom(zoom)
	game.shake=0
	game._update_camera(0)
	game.camera.reset_smoothing()
	game.camera.force_update_scroll()
	game.fog.reveal(center,game.fog.radius_world())
	await game.get_tree().process_frame
	await game.get_tree().process_frame

func _vitals_animal(id: String, pos: Vector2) -> Enemy:
	var animal:Enemy=game._make_host(id,pos)
	animal.age_seconds=animal.data.mature
	animal.refresh_growth()
	game.enemies_root.add_child(animal)
	game.enemies.append(animal)
	return animal

func _check_plates(label: String, important: Array) -> void:
	var vitals:WorldVitals=game.vitals
	var screen:Rect2=game.get_viewport_rect().grow(-5)
	var bounds:Array[Rect2]=[game.hud.player_panel.get_global_rect(),game.hud.map_hitbox.get_global_rect()]
	if game.npc_sight_ui.visible: bounds.append(game.npc_sight_ui.get_global_rect())
	var view:Transform2D=game.get_viewport().get_canvas_transform()
	for person:Npc in game.active_npcs():
		if not person.is_visible_in_tree() or person.dead: continue
		var base:=view*person.visual_position()
		if game.get_viewport_rect().has_point(base):
			bounds.append(Rect2(base-Vector2(12,44)*view.get_scale(),Vector2(24,50)*view.get_scale()))
	if game.target_hint!=null:
		var vp:Vector2=game.get_viewport_rect().size
		bounds.append(Rect2(vp.x*0.5-180,vp.y-130,360,55))
	var clear:=true
	var inside:=true
	for unit:Node2D in vitals.plates:
		var rect:Rect2=vitals.plates[unit]
		if not screen.encloses(rect): inside=false
		for other in bounds:
			if rect.grow(2).intersects(other): clear=false
		bounds.append(rect)
	test.expect(inside and not vitals.plates.is_empty(),label+" visible plates fit inside the window")
	test.expect(clear,label+" plates avoid each other, people, player HUD, target bar, portraits and map")
	for unit:Node2D in important:
		test.expect(vitals.plates.has(unit) and vitals.amounts.get(unit)==VitalBar.amount(unit.hp,unit.max_hp),label+" keeps full values for "+unit.name)

# Last fixture in the isolated process. Nothing below writes the character.
func vitals_tests() -> void:
	var clinic:WorldProp=game.world.destruction.objects["house:clinic"].visual
	var vitals:WorldVitals=game.vitals
	var screen:Rect2=game.get_viewport_rect()
	var away:=screen.get_center()+Vector2(70,65)
	game.paused=false
	game.target_hint=null
	for person:Npc in game.active_npcs(): person.position=Vector2(2400,2400)
	for animal:Enemy in game.active_enemies(): animal.position=Vector2(2400,2400)
	for zoom in [0.65,1.75]:
		await _vitals_camera(clinic.position+Vector2(110,70),zoom)
		var door:=clinic.get_global_transform_with_canvas()*Vector2(0,-16)
		await _vitals_frame(door,"building" if zoom>1 else "")
		test.expect(vitals.hovered==clinic and clinic.hp==clinic.max_hp,"hover healthy house at zoom %.2f"%zoom)
		_check_plates("house %.2f"%zoom,[clinic])
		await _vitals_frame(away,"restored" if zoom>1 else "")
		test.expect(vitals.hovered==null and clinic.hp==clinic.max_hp and vitals.plates.has(clinic) and not vitals.amounts.has(clinic),"moving off the house restores the short plaque at zoom %.2f"%zoom)
	game.world.destruction.hit_area(clinic.position+Vector2.UP*20,2,780,1,"",Vector2.ZERO,-1,"house:clinic")
	clinic.advance_visual(1)
	test.expect(clinic.structure.breached() and not clinic.broken,"real damaged clinic with an open bay")
	var group:Array[Npc]=[]
	var locations:=[Vector2(-52,38),Vector2(-17,35),Vector2(19,36),Vector2(53,36),Vector2(-39,82),Vector2(-5,82),Vector2(32,83),Vector2(72,86)]
	for id in ["caravan_guard_a","caravan_porter","caravan_guard_b","guyue_civil_0","guyue_civil_1","guyue_patrol_0","guyue_civil_2","guyue_patrol_1"]:
		var actor:Npc=game.population.actors[id]
		actor.load_data({})
		actor.position=clinic.position+locations[group.size()]
		actor.facing=PI/2
		actor.speech_left=0
		group.append(actor)
	group[0].hp=18
	group[1].hp=39
	group[2].hp=102
	group[3].speech="小心路边的狼群！"
	group[3].speech_left=4
	var wolf:=_vitals_animal("wolf",clinic.position+Vector2(108,43))
	var hare:=_vitals_animal("rabbit",clinic.position+Vector2(-86,74))
	wolf.hp=wolf.max_hp*0.55
	hare.hp=hare.max_hp*0.19
	game.target_hint=wolf
	for zoom in [0.65,1.25,1.75]:
		await _vitals_camera(clinic.position+Vector2(128,105),zoom)
		var face:=group[5].get_global_transform_with_canvas()*Vector2(0,-15)
		await _vitals_frame(face,"crowd_%d"%roundi(zoom*100))
		test.expect(vitals.hovered==group[5],"front person wins over the crowd at %.2f"%zoom)
		_check_plates("crowd %.2f"%zoom,[group[5],wolf,group[0],hare,clinic])
		var stable:=vitals.plates.duplicate()
		await _vitals_frame(face)
		test.expect(vitals.plates==stable,"static crowd keeps the same layout at %.2f"%zoom)
		if zoom==1.25:
			var pos:=clinic.get_global_transform_with_canvas()*Vector2(0,-28)
			await _vitals_frame(pos,"breach")
			test.expect(vitals.hovered==clinic and not vitals.amounts.has(group[5]),"moving from front rank to damaged building releases the healthy guard")
			_check_plates("breach",[clinic,wolf,group[0],hare])
			await _vitals_frame(away)
			test.expect(vitals.hovered==null and vitals.amounts.has(clinic),"damaged building remains expanded after hover ends")
			var off_actor:=vitals.plates.duplicate()
			await _vitals_frame(away+Vector2(48,12))
			test.expect(vitals.hovered==null and vitals.plates==off_actor,"moving over empty ground does not displace actor or building labels")
	await _vitals_camera(Vector2(670,950),1.75)
	var inverse:Transform2D=game.get_viewport().get_canvas_transform().affine_inverse()
	hare.position=inverse*Vector2(screen.end.x-16,screen.size.y*0.52)
	var outside:=_vitals_animal("rabbit",inverse*Vector2(screen.end.x+32,screen.size.y*0.42))
	await _vitals_frame(hare.get_global_transform_with_canvas()*Vector2(0,-5),"edge")
	test.expect(vitals.hovered==hare and game.fog.can_see(outside.position) and not vitals.plates.has(outside),"edge rabbit is hovered, offscreen rabbit in sight stays offscreen")
	_check_plates("right edge",[hare,clinic,wolf])
	# The overlapping rabbit is behind the patrol. Sliding down the same edge exposes it.
	hare.position=group[5].position+Vector2.UP*20
	await _vitals_frame(hare.get_global_transform_with_canvas()*Vector2(0,-4))
	test.expect(vitals.hovered==group[5] and vitals.amounts.has(group[5]),"foreground guard wins above the overlapping rabbit at the left edge")
	for edge:Vector2 in [Vector2(13,screen.size.y*0.72),Vector2(screen.size.x*0.81,12),Vector2(screen.size.x*0.81,screen.end.y-12)]:
		hare.position=inverse*edge
		await _vitals_frame(edge-Vector2(0,4))
		test.expect(vitals.hovered==hare,"on-screen animal remains hoverable at "+str(edge))
		_check_plates("edge "+str(edge),[hare])
	await _vitals_camera(Vector2(1024,1024),0.65)
	hare.position=game.player.position+Vector2.RIGHT*(game.fog.radius_world()+10)
	var hidden:=hare.get_global_transform_with_canvas().origin
	await _vitals_frame(hidden)
	test.expect(screen.has_point(hidden) and vitals.hovered!=hare and not vitals.plates.has(hare),"fogged rabbit inside the viewport cannot expose its health")
