extends RefCounted

const J = preload("res://scripts/world/MountainJourney.gd")
var game:Node
var test:=CanonTests.new()
var ui:JourneyUI
var t:MountainJourney

func shot(label:String) -> void:
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var viewport:Viewport=game.get_viewport()
	test.expect(viewport.get_texture().get_image().save_png("res://shot_journey_"+label+".png")==OK,"capture "+label)

func advance(target:float) -> void:
	while t.clock<target:
		var dt:=minf(0.25,target-t.clock)
		t.tick(dt)
		if game.paused or game.player.dead: break
	print("CHRONICLE ",t.clock," ",t.headline()," ",t.wine," ",t.duel," ",t.outcome," ",game.population.actors[J.BAI].position," ",game.population.actors[J.SHU].position)
	test.expect(is_equal_approx(t.clock,target) and J.valid(t.save_data()),"consistent chronology at "+str(target))

func approach(p:WorldPerson) -> void:
	for offset in [Vector2.DOWN,Vector2.LEFT,Vector2.UP,Vector2.RIGHT]:
		var pos:Vector2=p.position+offset*28
		if not game.world.collides(pos.x,pos.y,12) and game.world.conversation_clear(pos,p.position):
			game.player.position=pos
			break
	game.fog.reveal(game.player.position,game.fog.radius_world())
	p.show()
	game._update_camera(0)
	game.camera.reset_smoothing()

func intervene(id:String) -> void:
	var p:WorldPerson=game.population.actors[id]
	await test.key(KEY_L)
	test.expect(ui.contacts[id].is_visible_in_tree() and ui.report.text.contains(t.date_at(t.due(t.stage+1))) and ui.body.text.contains(J.INTERVENTIONS[id][0]),"active choice has exact deadline and dialogue "+id)
	await test.click(ui.contacts[id])
	test.expect(not game.paused and game.waypoint==p.position and game.waypoint_name==p.npc_name+" · 行踪" and not t.choices.has(id),"marking cannot perform the choice "+id)
	approach(p)
	await test.key(KEY_E)
	var b:Button=game.village_ui.find_child("Talk_timeline",true,false)
	test.expect(b!=null and game.village_ui.visible,"real dialogue offers "+id)
	if b!=null:
		if id==J.SHU: await shot("warning")
		await test.click(b)
	test.expect(t.choices.has(id) and t.intervention(p)=="","intervention recorded once "+id)
	game.village_ui.close()
	await test.key(KEY_L)
	test.expect(not ui.contacts[id].visible and not ui.body.text.contains(J.INTERVENTIONS[id][0]),"no second invitation after intervention "+id)
	await test.key(KEY_L)

func lost_contact_checks() -> void:
	var before:Dictionary=game._snapshot().duplicate(true)
	var zheng:WorldPerson=game.population.actors[J.ZHENG]
	zheng.receive_hit(9999,null)
	test.expect(game._load_save() and not t.alive(J.ZHENG),"unexpected death remains on reload")
	zheng=game.population.actors[J.ZHENG]
	await test.key(KEY_L)
	test.expect(ui.contacts[J.BAI].visible and not ui.contacts[J.ZHENG].visible and ui.body.text.contains("无法介入"),"loss of messenger leaves southern route available")
	await test.click(ui.incident_button)
	test.expect(ui.body.text.contains("非你所杀") and ui.body.text.contains("传讯中断") and not ui.routes.visible,"unexpected death distinguished from player kill")
	await test.click(ui.people[J.ZHENG])
	test.expect(not game.paused and game.waypoint_name.ends_with(" · 遗体") and game.waypoint==zheng.position,"dead messenger marker goes to his remains")
	test.expect(game._load_save(before),"restore living messenger")
	var bai:WorldPerson=game.population.actors[J.BAI]
	bai.receive_hit(9999,null)
	await test.key(KEY_L)
	test.expect(not ui.contacts[J.BAI].visible and not ui.contacts[J.ZHENG].visible and not ui.site_button.visible and not ui.report.text.contains("交谈时限"),"death before detonation removes both invitations and ice directions")
	ui.select(9)
	test.expect(not ui.routes.visible and ui.heading.text.contains("风雪未至"),"cancelled future has no ice action")
	await test.key(KEY_L)
	test.expect(game._load_save(before),"restore pre-loss branch")

func lost_patrol_checks(active:Dictionary) -> void:
	var shu:WorldPerson=game.population.actors[J.SHU]
	game.set_waypoint(shu.position,shu.npc_name+" · 行踪",false)
	shu.receive_hit(9999,null)
	game._update_waypoint()
	test.expect(game.waypoint_name.ends_with(" · 遗体") and game.waypoint==shu.position,"existing tracker switches from live patrol leader to remains")
	for id in WolfTide.GUARDS: game.population.actors[id].receive_hit(9999,null)
	await test.key(KEY_L)
	test.expect(not ui.contacts[J.SHU].visible and ui.body.text.contains("无法介入") and ui.site_button.visible,"loss of patrol cancels warning but not voluntary defense")
	test.expect(ui.body.text.contains("无人接防") and not ui.body.text.contains("绷带包扎"),"no medical prompt for two fallen guards")
	for id in WolfTide.GUARDS:
		test.expect(ui.patrol_buttons[id].tooltip_text.contains("遗体"),"fallen patrol has remains marker "+id)
	await test.click(ui.incident_button)
	test.expect(ui.heading.text.contains("3 则") and ui.body.text.count("非你所杀")==3 and not ui.routes.visible,"incident list includes multiple unexpected losses without stale defense actions")
	await shot("lost_patrol")
	await test.key(KEY_L)
	test.expect(game._load_save(active) and t.incidents.is_empty() and t.alive(J.SHU),"alternate patrol remains alive and has no inherited loss")

func tide_checks() -> void:
	var w:=t.tide
	var p:Player=game.player
	var active:Dictionary=game._snapshot().duplicate(true)
	test.expect(w.running() and w.actors.size()==2 and w.wave==1,"first pack arrives while exploring indoors")
	if w.actors.size()!=2: return
	var supplies:Inventory=game.get_node("/root/Inv")
	var old_timber:=supplies.get_item_count("timber")
	var old_rubble:=supplies.get_item_count("rubble")
	p.position=J.house("home").pos+Vector2(0,55)
	game.fog.reveal(p.position,game.fog.radius_world())
	game._update_camera(0)
	game.camera.reset_smoothing()
	await shot("fort")
	await test.key(KEY_L)
	await test.click(ui.board_button)
	await test.click(ui.fort_marker)
	test.expect(game.waypoint_name=="守寨竹楼" and not game.paused,"board marks the supply house")
	await test.key(KEY_E)
	var guide:Dictionary=game.waypoint_guidance()
	test.expect(guide.get("target")==HouseInterior.ORIGIN+HouseInterior.DESK_FOCUS and not guide.get("arrived",true),"fort doorway guides toward desk instead of exit")
	p.position=HouseInterior.ORIGIN+Vector2(160,-29)
	test.expect(game.waypoint_guidance().get("arrived",false) and game.world.interaction_prompt(p.position).contains("领取修缮工料"),"desk guidance and kit prompt agree")
	await test.key(KEY_E)
	var kit:Button=game.village_ui.find_child("FortKit",true,false)
	test.expect(kit!=null and not kit.disabled,"bamboo house becomes a temporary supply fort")
	if kit!=null:
		var profile_id:String=game.character_id
		game.character_id=""
		w.claim_kit()
		game.character_id=profile_id
		test.expect(w.kit_wave==0 and supplies.get_item_count("timber")==old_timber and supplies.get_item_count("rubble")==old_rubble,"failed supply save returns the kit")
		var stock:=supplies.items.duplicate()
		supplies.add_item("rubble",supplies.room_for("rubble"))
		test.expect(w.claim_kit().contains("背包") and w.kit_wave==0 and supplies.get_item_count("timber")==old_timber,"one full stack cannot cause partial issue or consume a wave")
		supplies.items=stock
		await test.click(kit)
		test.expect(kit.disabled and supplies.get_item_count("timber")==old_timber+1 and supplies.get_item_count("rubble")==old_rubble+1,"one construction kit in current wave")
		game.village_ui.close()
		test.expect(game._load_save() and w.kit_wave==1 and w.kit_blocker().contains("已领过"),"cannot reclaim current kit after reload")
		test.expect(w.claim_kit().contains("已领过") and supplies.get_item_count("timber")==old_timber+1 and supplies.get_item_count("rubble")==old_rubble+1,"second request leaves both material counts unchanged")
		test.expect(game.world.interaction_prompt(p.position).contains("已领过"),"desk shows the reason for a blocked claim")
		await shot("desk")
	test.expect(game._load_save(active),"restoring pre-fort line")
	await lost_patrol_checks(active)
	var first:Enemy=w.actors["0.0"]
	test.expect(first.is_animal and not first.is_monster and first.carried_gu.is_empty() and not game.wildlife.actors.has(first.tide_id),"no den, demon or parasite attached")
	var bad:=t.save_data()
	bad.tide.entries["0.0"].hp=-3
	test.expect(not J.valid(bad),"invalid wolf health rejected")
	bad=t.save_data()
	bad.tide.entries.erase("0.1")
	test.expect(not J.valid(bad),"missing member cannot be silently respawned")
	# 站在北侧巡卫身后两格。即使 08:00 起雾，首击两端也都在视野内。
	p.position=w.post+Vector2(-64,-32)
	test.expect(not game.world.collides(p.position.x,p.position.y,p.radius),"patrol observer stands on open ground")
	game.set_camera_zoom(1.18)
	game._update_camera(0)
	game.camera.reset_smoothing()
	game.fog.reveal(p.position,game.fog.radius_world())
	await test.key(KEY_L)
	var point:=first.position
	t.tick(5)
	test.expect(first.position==point and ui.site_button.visible and ui.patrol_banner.is_visible_in_tree(),"reading pauses the pack and shows report")
	await test.click(ui.site_button)
	test.expect(not game.paused and game.waypoint==w.post,"mark defensive line")
	advance(361)
	test.expect(first.position.distance_to(w.post)<365 and not game.world.collides(first.position.x,first.position.y,first.radius),"pack marches on the pass")
	var unseen:Vector2=p.position+Vector2.RIGHT*(game.fog.radius_world()+1.0)
	game.wolf_signs.strike_guard(w.post,unseen)
	game.wolf_signs.strike_guard(unseen,w.post)
	test.expect(game.fog.can_see(w.post) and not game.fog.can_see(unseen) and game.wolf_signs._strikes.is_empty(),"a hidden endpoint never discloses a strike")
	for i in 48:
		t.tick(0.05)
		game.wolf_signs._process(0.05)
		if not game.wolf_signs._strikes.is_empty(): break
	test.expect(not game.wolf_signs._strikes.is_empty(),"guard responds with visible counterstrike")
	t.tick(0.08)
	await shot("wolves")
	test.expect(game.hud.wolf_alert() and game.npc_sight_ui.position.y>game.hud.waypoint_banner().end.y+34,"patrol portraits leave the alert visible")
	await test.key(KEY_L)
	await shot("patrol")
	await test.click(ui.patrol_buttons[WolfTide.GUARDS[1]])
	test.expect(not game.paused and game.waypoint==game.population.actors.guyue_patrol_1.position,"locate patrol from report")
	advance(385)
	test.expect(w.count("guard")==2 and w.actors.is_empty() and game.kills==0 and not game.population.actors.guyue_patrol_1.hostile,"guards defend without player loot, credit or blame")
	test.expect(game._load_save(active),"restore live pack")
	first=w.actors["0.0"]
	first.status.frozen=2
	game.damage_enemy(first,9,"none",false)
	test.expect(game.save_game() and game._load_save() and w.actors.size()==2 and w.actors["0.0"].hp==51 and w.actors["0.0"].status.frozen==2,"restore actual wolf wounds and control")
	first=w.actors["0.0"]
	var kill_pos:=first.position
	first.hp=1
	p.position=first.position+Vector2(0,36)
	p.atk_cd=0
	game.basic_attack(first.position)
	test.expect(game.kills==1 and w.count("player")==1 and game.ground_drops.piles()[kill_pos].wolf_fang==1 and t.line_name()=="并肩守寨","player participation changes the branch and leaves normal loot")
	test.expect(game._load_save() and w.actors.size()==1 and game.ground_drops.piles()[kill_pos].wolf_fang==1 and not w.actors.has("0.0"),"load cannot duplicate loot or killed wolf")
	test.expect(game.ground_drops.piles()[kill_pos].tide_eyes==1 and not w.trade_blocker("tide_eyes").is_empty(),"event trophy cannot be redeemed remotely")
	game.ground_drops.pick_up()
	var inv:Inventory=game.get_node("/root/Inv")
	test.expect(inv.get_item_count("tide_eyes")==1,"recover event trophy with ordinary drops")
	p.position=WolfTide.SQUARE+Vector2(0,30)
	game._update_camera(0)
	game.camera.reset_smoothing()
	game.fog.reveal(p.position,game.fog.radius_world())
	await shot("square")
	await test.key(KEY_E)
	test.expect(ui.extra.is_visible_in_tree() and not ui.offers.tide_eyes.disabled,"physical double banner opens with E")
	if ui.extra.is_visible_in_tree():
		var initial_id:String=game.character_id
		game.character_id="missing_profile"
		w.trade("tide_eyes")
		game.character_id=initial_id
		test.expect(w.turned_in==0 and w.balance()==0 and inv.has_item("tide_eyes"),"rejected trophy write cannot mint credit or consume a pair")
		await test.click(ui.offers.tide_eyes)
		await shot("standings")
		test.expect(w.balance()==20 and w.turned_in==1 and not inv.has_item("tide_eyes") and ui.offers.tide_eyes.disabled,"trophy consumed and credited just once")
		var unspent:Dictionary=game._snapshot().duplicate(true)
		var profile:String=game.character_id
		game.character_id=""
		w.trade("vitality_leaf")
		test.expect(w.balance()==20 and w.purchases.is_empty() and p.captured.is_empty(),"failed requisition rolls back")
		game.character_id=profile
		await test.click(ui.offers.vitality_leaf)
		test.expect(w.balance()==0 and p.captured.size()==1 and p.captured[0].id=="vitality_leaf" and w.standings()[0].score==20,"exchange does not lower historic standing")
		await test.key(KEY_L)
		test.expect(game._load_save() and w.balance()==0 and w.turned_in==1 and p.captured.size()==1 and not inv.has_item("tide_eyes"),"reload cannot duplicate voucher or reward")
		w.trade("vitality_leaf")
		w.trade("tide_eyes")
		test.expect(p.captured.size()==1 and w.turned_in==1 and w.balance()==0,"repeat exchange after reload is refused without new credit")
		var invalid_ledger:=t.save_data()
		invalid_ledger.tide.turned_in=2
		test.expect(not J.valid(invalid_ledger),"reject more trophies than kills")
		invalid_ledger=t.save_data()
		invalid_ledger.tide.purchases.far_sight=1
		test.expect(not J.valid(invalid_ledger),"reject overspending")
		invalid_ledger=t.save_data()
		invalid_ledger.tide.kit_wave=2
		test.expect(not J.valid(invalid_ledger),"reject future kit wave")
		test.expect(game._load_save(unspent) and w.balance()==20 and p.captured.is_empty(),"restore unspent points for the limited scout branch")
	var other:Enemy=w.actors["0.1"]
	other.hp=1
	other.status.poison=1.0
	other.status.frozen=1.5
	var ground:=other.position
	game.change_layer(1,TerrainLayers.ENTRANCES[0].landing,false)
	t.tick(1.5)
	test.expect(game.active_enemies().is_empty() and game.ground_drops.piles().is_empty() and w.count("player")==2 and game.ground_drops.areas["layer:0"].get(ground,{}).get("wolf_fang")==1,"delayed poison stays on the surface")
	test.expect(game.save_game() and game._load_save() and game.ground_drops.piles().is_empty() and game.ground_drops.areas["layer:0"].get(ground,{}).get("tide_eyes")==1,"offscreen trophy stays on the surface across reload")
	game.change_layer(0,ground,false)
	test.expect(game.ground_drops.pick_up() and inv.get_item_count("tide_eyes")==1 and not game.ground_drops.pick_up(),"collect the second pair only once after returning")
	p.position=WolfTide.SQUARE+Vector2(0,30)
	w.trade("tide_eyes")
	w.credit_repair(260)
	test.expect(w.turned_in==2 and w.repairs==240 and w.balance()==80,"repair points cap at forty alongside paid trophies")
	var before_stock:=inv.items.duplicate()
	inv.add_item("bandage",inv.room_for("bandage")-1)
	test.expect(w.trade("bandage").contains("已满") and inv.room_for("bandage")==1 and not w.purchases.has("bandage") and w.balance()==80,"no partial two-bandage exchange or charge")
	inv.items=before_stock
	w.trade("far_sight")
	test.expect(game._load_save() and w.balance()==40 and w.purchases.get("far_sight")==1 and p.captured.size()==1 and p.captured[0].id=="far_sight","single-copy scout is persisted")
	test.expect(w.trade("far_sight").contains("兑完") and w.balance()==40 and p.captured.size()==1,"scout stock exhausted after reload even with enough points")
	var bandages:=inv.get_item_count("bandage")
	w.trade("bandage")
	test.expect(game._load_save() and w.balance()==35 and inv.get_item_count("bandage")==bandages+2 and w.purchases.get("bandage")==1,"bandage purchase restores both items and one charge")
	test.expect(game._load_save(active),"restore alternate patrol")
	for id in WolfTide.GUARDS:
		var patrol:WorldPerson=game.population.actors[id]
		patrol.take_wound(patrol.hp-WolfTide.RETREAT_HP)
	game.change_layer(1,TerrainLayers.ENTRANCES[0].landing,false)
	advance(395)
	test.expect(game.world.walls.hp==0 and game._load_save() and game.world.walls.hp==0,"gate breaks after repeated assaults and remains broken")
	advance(403)
	test.expect(w.count("breach")==2 and t.line_name()=="山口失守" and t.orders.get("guyue_civil_0",{}).get("place")=="古月西巷","underground player does not stop breaches or civilian orders")
	test.expect(t.orders.has("guyue_civil_0") and game.population.actors.guyue_civil_0.position.distance_to(t.orders.guyue_civil_0.point)<32,"villagers walk to shelter")
	game.change_layer(0,TerrainLayers.ENTRANCES[0].pos,false)
	p.position=WolfTide.GATE
	inv.add_item("timber")
	inv.add_item("rubble")
	test.expect(game.world.walls.repair(game) and w.repairs==30 and w.balance()==5,"actual repairs earn limited credit")
	test.expect(game._load_save() and w.repairs==30 and game.world.walls.hp==30,"repair and credit survive a save together")
	test.expect(not game.world.walls.repair(game) and w.repairs==30 and w.balance()==5 and not inv.has_item("timber") and not inv.has_item("rubble"),"reloading a repair never refunds its supplies or credits it twice")
	game.world.walls.restore({"hp":115})
	inv.add_item("timber")
	inv.add_item("rubble")
	test.expect(game.world.walls.repair(game) and w.repairs==35 and w.balance()==5,"near-full gate credits five actual points only")
	test.expect(not game.world.walls.repair(game) and w.repairs==35,"cannot resubmit a repair to a full gate")
	game.world.walls.hit_gate(90)
	game._update_camera(0)
	game.camera.reset_smoothing()
	game.fog.reveal(p.position,game.fog.radius_world())
	await shot("gate")
	var guard:WorldPerson=game.population.actors.guyue_patrol_0
	approach(guard)
	game.set_waypoint(guard.position,guard.npc_name+" · 行踪",false)
	await test.key(KEY_E)
	var care:Button=game.village_ui.find_child("Talk_care",true,false)
	if care!=null: await test.click(care)
	game.village_ui.close()
	t.tick(0.25)
	game._update_waypoint()
	test.expect(guard.hp==58 and t.orders.guyue_patrol_0.place=="东南山口" and game.waypoint==guard.position,"dressing a retreating patrol sends him back and the marker follows")
	test.expect(game.save_game() and game._load_save() and w.count("breach")==2 and t.orders.has("guyue_civil_0"),"breach and shelter persist")
	var old:=active.duplicate(true)
	old.timeline.tide.erase("kit_wave")
	w.wave=3
	test.expect(game._load_save(old) and w.wave==1 and w.kit_wave==1 and J.valid(t.save_data()),"legacy claim default uses the loaded wave")
	old.timeline.erase("tide")
	test.expect(game._load_save(old) and w.wave==1 and w.actors.is_empty() and w.count("legacy")==2,"old timeline does not replay elapsed waves")
	test.expect(game._load_save(active) and w.resolved.is_empty() and w.actors.size()==2,"restore untouched line without duplicates")
	game.clear_waypoint(false)

func run(main:Node) -> void:
	game=main
	test.game=main
	game.set_process(false)
	await test.start_character(false)
	ui=game.journal.pages.journey
	t=game.timeline
	var p:Player=game.player
	var inv:Inventory=game.get_node("/root/Inv")
	var id:String=game.character_id
	var start:Dictionary=game._snapshot().duplicate(true)
	var crystals:=p.crystals
	SettlementWallTests.run(game,test.expect)
	test.expect(J.calendar(0)=="1年01月01日  08:00" and J.calendar(120)=="1年01月02日  00:00","calendar starts at dawn and crosses midnight")
	test.expect(J.calendar(5340)=="1年02月01日  00:00" and J.calendar(64740)=="2年01月01日  00:00","calendar rolls over months and years")
	await test.key(KEY_L)
	test.expect(ui.is_visible_in_tree() and game.paused and not p.aperture.is_open(),"L opens as independent mortal")
	var seconds:=t.clock
	game._process(1.0)
	t.tick(2)
	test.expect(t.clock==seconds,"world pauses while reading")
	await shot("world")
	test.expect(ui.body.text.contains("青竹酒 1 坛") and ui.cave_button.is_visible_in_tree() and ui.body.text.contains(t.date_at(t.due(2))),"own wine supply and early cave deadline")
	inv.remove_item("bamboo_wine",1)
	ui.refresh()
	test.expect(ui.body.text.contains("没有青竹酒") and ui.body.text.contains("求购") and not inv.has_item("bamboo_wine"),"missing wine shows sources without gifting materials")
	inv.add_item("bamboo_wine")
	ui.refresh()
	await test.click(ui.cave_button)
	test.expect(game.waypoint==J.house("flower_cave").pos and game.waypoint_name==J.SECRET and inv.has_item("bamboo_wine") and not game.cave_gu_claimed,"cave marker cannot spend wine or claim a worm")
	await test.key(KEY_L)
	ui.select(3)
	test.expect(ui.body.text.contains(t.date_at(t.due(3))) and ui.body.text.contains(t.date_at(t.due(4))) and not ui.routes.visible,"preview shows later warning window without premature directions")
	test.expect(ui.stamp.text.contains(J.calendar(0)) and ui.rows[9].visible and ui.rows[9].text.contains(J.calendar(840)),"today and forecast available on opening")
	ui.select(9)
	test.expect(ui.heading.text.contains(J.calendar(840)) and t.records.size()==1,"preview does not resolve a future event")
	ui.select(0)
	await test.click(ui.read_button)
	test.expect(ui.reader.is_visible_in_tree() and not ui.layout.visible,"open book from world")
	var next:Button=ui.reader.find_child("Next",true,false)
	if next!=null:
		await test.click(next)
		test.expect(game.ren_zu_page==1 and RenZuBook.CHAPTERS.size()>=7,"book navigation")
		await shot("book")
		await test.click(ui.reader.find_child("Back",true,false))
	test.expect(ui.layout.is_visible_in_tree() and game.save_game() and game._load_save() and game.ren_zu_page==1,"book bookmark survives reload")
	await test.click(ui.people[J.YUAN])
	test.expect(not game.paused and game.waypoint==game.population.actors[J.YUAN].position,"person button marks actual position")
	advance(110)
	test.expect(t.orders[J.YUAN].point.distance_to(J.CAVE)<80,"Fang Yuan seeks the cave himself")
	advance(220)
	test.expect(t.wine=="yuan" and game.cave_gu_claimed and p.captured.is_empty() and inv.has_item("bamboo_wine"),"NPC secures the only cave opportunity")
	await test.key(KEY_L)
	test.expect(not ui.cave_button.visible and ui.body.text.contains("方源已取走") and not ui.body.text.contains("进洞靠近"),"NPC claim removes the player's claim prompt")
	await test.key(KEY_L)
	game.enter_house(J.house("flower_cave"))
	game._claim_cave_gu()
	test.expect(inv.has_item("bamboo_wine") and p.captured.is_empty(),"no duplicate after NPC claim")
	var effects:Dictionary=p.utility_gu.person_status
	effects[J.YUAN]={"frozen":0.4,"slow":0.8,"bind":0.6,"burn":3.0,"poison":2.0}
	var traveler:WorldPerson=game.population.actors[J.YUAN]
	var before:=traveler.position
	t.tick(0.2)
	test.expect(traveler.position==before and p.utility_gu.person_speed(traveler)==0,"distant frozen person cannot walk early")
	t.tick(1.0)
	test.expect(p.utility_gu.person_speed(traveler)==1 and effects[J.YUAN].burn==3 and effects[J.YUAN].poison==2,"distant movement timers expire without offscreen status damage")
	effects.erase(J.YUAN)
	advance(350)
	game.exit_house(false)
	test.expect(t.stage==3 and not p.aperture.is_open(),"distant events advance in an interior")
	await tide_checks()
	advance(529.65)
	await test.key(KEY_L)
	test.expect(ui.body.text.contains("已错过") and not ui.contacts[J.SHU].visible and ui.body.text.contains(t.date_at(t.due(4))),"warning deadline passed while both actors live")
	await shot("missed")
	await test.key(KEY_L)
	game.set_camera_zoom(0.85)
	game.clear_waypoint(false)
	approach(game.population.actors[J.SHU])
	await shot("duel")
	test.expect(game.get_children().any(func(child): return child is MountainSigns and child.visible and child._duel),"wood and ice clash is present")
	advance(545)
	test.expect(t.duel=="clash" and not t.alive(J.SHU) and t.alive(J.BAI),"wood charm duel outcome")
	advance(775)
	test.expect(t.tide.wave==3 and not t.tide.running() and t.tide.resolved.size()==8 and t.tide.actors.is_empty(),"finite three packs resolved before blood curtain")
	approach(game.population.actors[J.BAI])
	await shot("veil")
	test.expect(game.get_children().any(func(child): return child is MountainSigns and child.visible and child._veil),"blood curtain is present")
	await test.key(KEY_L)
	await shot("blood")
	test.expect(ui.contacts[J.BAI].is_visible_in_tree() and ui.contacts[J.ZHENG].is_visible_in_tree() and ui.report.text.contains("00:05"),"both blood curtain choices shown with five seconds left")
	ui.select(3)
	test.expect(ui.body.text.contains("已错过") and not ui.body.text.contains("无法介入") and not ui.routes.visible,"later death cannot erase a past warning opportunity")
	await test.key(KEY_L)
	advance(838.5)
	await test.key(KEY_L)
	test.expect(ui.site_button.visible and not ui.contacts[J.BAI].visible and not ui.contacts[J.ZHENG].visible and ui.body.text.count("已错过")==2,"ice warning has only the hazard marker")
	await test.click(ui.site_button)
	test.expect(game.waypoint_name=="寒潮将至" and game.waypoint==t.ice_center(),"last warning points at actual ice source")
	game.clear_waypoint(false)
	game.set_camera_zoom(0.75)
	approach(game.population.actors[J.BAI])
	test.expect(t.ice_age()<0 and t.ice_age()>-10,"charge precedes detonation")
	await shot("charge")
	advance(840.55)
	test.expect(t.outcome=="ice" and t.trapped and not t.alive(J.BAI) and t.alive(J.YUAN),"first detonation stops before rewind")
	test.expect(t.center.distance_to(J.EAST)<128 and t.ice_speed(t.center)==0.55 and t.ice_speed(J.HILL)==1.0,"local moving cold front")
	await shot("burst")
	advance(841.25)
	await shot("bloom")
	test.expect(game.get_children().filter(func(child): return child is IceField and child.visible).size()==2,"fore and background ice are present")
	var wounded:int=0
	for i in 4:
		var civilian:WorldPerson=game.population.actors["guyue_civil_"+str(i)]
		if civilian.hp<civilian.max_hp and not civilian.hostile: wounded+=1
	test.expect(wounded>0,"village blast wounds exposed civilians without blaming player")
	var center:=t.center
	test.expect(game.save_game() and game._load_save() and t.center==center and is_equal_approx(t.ice_age(),1.25),"load restores ice animation time")
	advance(852)
	var prisoner:WorldPerson=game.population.actors[J.YUAN]
	var still:=prisoner.position
	var hp:=prisoner.hp
	game.set_camera_zoom(1.45)
	p.position=game.population.walkable_position(prisoner.position-Vector2(120,0))
	game.fog.reveal(p.position,game.fog.radius_world())
	game._update_camera(0)
	game.camera.reset_smoothing()
	prisoner.take_damage(9999,game)
	game.population.tick(0.25)
	test.expect(prisoner.ice_trapped() and prisoner.position==still and prisoner.hp==hp and not prisoner.hostile and not game.person_talk_blocker(prisoner).is_empty() and not PersonExchange.blocker(game,prisoner).is_empty(),"ice prison blocks walking, harm, conversation and trade")
	await shot("prison")
	test.expect(not t.alive(J.BAI) and not t.alive(J.SHU) and t.ice_speed(center)==0.85,"persistent aftermath")
	test.expect(p.crystals==crystals and not p.aperture.is_open() and game.kills==0,"world has no hero reward or forced awakening")
	await shot("relic")
	await test.key(KEY_L)
	await shot("ending")
	test.expect(ui.people[J.YUAN].text.contains("冰隙") and ui.people[J.BAI].text.contains("遗体") and ui.body.text.count("已错过")==2,"ice-bound survivor and dead person have distinct navigation")
	await test.click(ui.incident_button)
	test.expect(not ui.routes.visible and ui.body.text.contains("绝体自爆") and ui.body.text.contains("青书化树"),"incident page clears replay and navigation from prior selection")
	ui.select(9)
	await test.click(ui.watch_button)
	test.expect(ui.memory.is_visible_in_tree() and not ui.layout.visible,"watch an event missed offscreen")
	ui.replay.playing=false
	ui.replay.seek(1.25)
	await shot("memory")
	await test.click(ui.replay.back_button)
	test.expect(t.clock==852 and t.records.size()==10 and ui.layout.visible,"replay cannot change world")
	await test.key(KEY_L)
	game.enter_house(J.house("home"))
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	test.expect(t.ice_speed(center)==1.0 and not game.get_children().any(func(child): return child is IceField and child.visible),"indoor ground unaffected")
	game.exit_house(false)
	var legacy:=start.duplicate(true)
	legacy.erase("timeline")
	legacy.erase("ren_zu_page")
	legacy.day_time=192.5
	legacy.journey_completed=true
	legacy.cave_gu_claimed=true
	test.expect(game._load_save(legacy) and t.wine=="player" and game.ren_zu_page==0 and t.stage==0 and p.crystals==crystals,"legacy claim preserved without reissuing rewards")
	test.expect(t.date_at(0)=="1年01月01日  01:40" and game.population.day_clock==100 and t.save_data().dawn==12.5,"old worlds retain time of day")
	var malformed:=t.save_data()
	malformed.clock="bad"
	test.expect(not J.valid(malformed),"reject malformed clock")
	malformed=t.save_data()
	malformed.stage=9
	test.expect(not J.valid(malformed),"reject future stage")
	test.expect(game._load_save(start) and t.choices.is_empty() and t.ice_age()==-INF,"fresh timeline isolated from previous branch")
	game.world.destruction.load_data({"house:spring_cave":0,"house:flower_cave":0})
	for cave in ["spring_cave","flower_cave"]:
		game.set_waypoint(J.house(cave).pos if cave=="spring_cave" else J.house(cave).pos+Vector2(0,40),J.GROTTO if cave=="spring_cave" else J.house(cave).name)
		p.position=J.house(cave).pos+Vector2(0,40)
		await test.key(KEY_E)
		test.expect(game.current_house_id==cave and game.waypoint_guidance().get("target")==HouseInterior.ORIGIN+HouseInterior.CAVE_FOCUS,"collapsed cave still has indoor guidance "+cave)
		if cave=="spring_cave": game.exit_house(false)
	p.position=HouseInterior.ORIGIN+HouseInterior.CAVE_FOCUS
	game.character_id="missing_profile"
	await test.key(KEY_E)
	test.expect(inv.has_item("bamboo_wine") and not game.cave_gu_claimed and t.wine=="" and p.captured.is_empty(),"failed save returns wine")
	game.character_id=id
	await test.key(KEY_E)
	await test.key(KEY_E)
	test.expect(t.wine=="player" and p.captured.size()==1 and not inv.has_item("bamboo_wine") and t.due(9)==900,"one player interception shifts later events")
	game.exit_house(false)
	advance(340)
	test.expect(t.stage==2 and t.orders[J.YUAN].place=="古月商铺","changed route and later wolf tide")
	advance(410)
	var shu:WorldPerson=game.population.actors[J.SHU]
	p.position=Vector2(400,1200)
	await test.key(KEY_L)
	test.expect(ui.report.text.contains(t.date_at(540)) and ui.report.text.contains("02:10") and ui.body.text.contains("东山道"),"warning deadline follows the shifted timeline")
	shu.hostile=true
	ui.refresh()
	test.expect(ui.body.text.contains("敌对") and not ui.contacts[J.SHU].visible and ui.people[J.SHU].text.contains("拒谈"),"hostility hides the conversation action but preserves location")
	shu.hostile=false
	ui.refresh()
	await shot("choices")
	await test.key(KEY_L)
	test.expect(t.intervention(shu)=="","no remote intervention")
	approach(shu)
	game.character_id="missing_profile"
	t.intervene(shu)
	game.character_id=id
	test.expect(not t.choices.has(J.SHU),"failed intervention rolls back")
	await intervene(J.SHU)
	test.expect(game._load_save() and t.choices.has(J.SHU) and t.orders[J.SHU].place=="古月药堂","warning survives reload and changes schedule")
	advance(610)
	test.expect(t.duel=="avoided" and t.alive(J.SHU),"warning prevents wood charm death")
	advance(755)
	await lost_contact_checks()
	await intervene(J.ZHENG)
	var sent:Dictionary=game._snapshot().duplicate(true)
	game.population.actors[J.ZHENG].receive_hit(9999,null)
	await test.key(KEY_L)
	test.expect(ui.body.text.count("口信仍然有效")==1 and ui.body.text.contains("西南山道") and ui.contacts[J.BAI].visible and not ui.contacts[J.ZHENG].visible,"messenger death cannot undo a delivered message")
	await shot("delivered")
	await test.click(ui.incident_button)
	test.expect(ui.body.text.contains("口信仍然有效") and not ui.body.text.contains("传讯中断"),"loss report distinguishes a previously delivered warning")
	await test.key(KEY_L)
	test.expect(game._load_save(sent),"restore delivered branch")
	await intervene(J.BAI)
	test.expect(t.orders.has("guyue_civil_0") and t.orders[J.BAI].point.distance_to(J.HILL)<90,"evacuation and alternate blast route")
	advance(905)
	test.expect(t.center.distance_to(J.HILL)<100 and t.ice_speed(J.EAST)==1 and t.alive(J.SHU),"ice moved away from the village")
	test.expect(game.population.actors.guyue_civil_0.position.distance_to(J.REFUGE)<128,"residents physically reach shelter")
	for i in 4:
		var civilian:WorldPerson=game.population.actors["guyue_civil_"+str(i)]
		test.expect(civilian.hp==civilian.max_hp,"evacuated villager unhurt "+str(i))
	await test.key(KEY_L)
	await shot("branch")
	test.expect(ui.body.text.contains("南麓竹坡") and ui.body.text.contains("4 / 4") and not ui.body.text.contains("已错过"),"choice recap records actual ice location and evacuees")
	await test.key(KEY_L)
	test.expect(game._load_save(start),"restore alternate world")
	var yuan:WorldPerson=game.population.actors[J.YUAN]
	yuan.take_damage(9999,game)
	test.expect(t.incidents.size()==1 and t.incidents[0].cause=="player" and t.orders[J.ZHENG].point.distance_to(J.CAVE)<70,"killing elder brother sends the survivor to investigate")
	test.expect(game._load_save() and t.incidents.size()==1 and not t.alive(J.YUAN),"death and cause persist")
	t.tick(215)
	test.expect(not game.cave_gu_claimed and t.wine=="","dead seeker cannot take the wine worm")
	await test.key(KEY_L)
	test.expect(ui.cave_button.visible and ui.body.text.contains("抢先的时机已过") and ui.body.text.contains("取走不会改动日期"),"late opportunity remains distinct from changing the timeline")
	await test.key(KEY_L)
	var bad_loss:=t.save_data()
	bad_loss.incidents.append(bad_loss.incidents[0])
	test.expect(not J.valid(bad_loss),"reject duplicate death")
	bad_loss=t.save_data()
	bad_loss.incidents[0].time=999
	test.expect(not J.valid(bad_loss),"reject future death")
	var bad_pop:Dictionary=game._snapshot().duplicate(true)
	bad_pop.population.people[J.YUAN].dead=false
	test.expect(not game.character_saves._valid_snapshot(bad_pop),"loss cannot be restored as a living actor")
	test.expect(game._load_save(start) and t.incidents.is_empty(),"alternate world has no casualty log")
	var bai:WorldPerson=game.population.actors[J.BAI]
	bai.take_damage(9999,game)
	await test.key(KEY_L)
	await test.click(ui.incident_button)
	test.expect(ui.body.text.contains("击杀") and ui.body.text.contains(J.calendar(0)) and ui.rows[9].text.contains("风雪未至"),"visible death details and changed forecast")
	await shot("loss")
	await test.key(KEY_L)
	t.tick(905)
	test.expect(t.wine=="yuan" and t.tide.wave==3 and t.tide.resolved.size()==8,"a large step still advances ordinary travel and all timed packs")
	test.expect(t.outcome=="quiet" and t.alive(J.SHU) and t.ice_age()==-INF and t.records.size()==10,"prior death cancels duel and explosion across large delta")
	test.expect(game._load_save() and not t.alive(J.BAI) and t.outcome=="quiet","dead NPC never respawned")
	test.expect(t.title_at(4)=="山道无战" and t.title_at(8)=="寒意消散" and t.title_at(9)=="风雪未至","historical titles preserve the cancelled branch")
	if not game.cave_gu_claimed:
		game.enter_house(J.house("flower_cave"))
		game._claim_cave_gu()
		test.expect(t.wine=="late" and t.due(9)==840 and game._load_save(),"late claim never rewrites history")
	print("JOURNEYTEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	game.get_tree().quit(0 if test.failures.is_empty() else 1)
