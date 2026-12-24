class_name NpcGuTests
extends RefCounted

## 使用正式人物、快捷位与命中判定。调用者已暂停 Main 的自动帧推进。
static func shot(game: Node, test: CanonTests, label: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image:Image=game.get_viewport().get_texture().get_image()
	test.expect(image.save_png("res://shot_npc_"+label+".png")==OK,"saved "+label)

static func run(game: Node, test: CanonTests) -> void:
	var previous:Dictionary=game._snapshot()
	var pop:PopulationSystem=game.population
	var guard:WorldPerson=pop.actors.guyue_patrol_0
	var bystander:WorldPerson=pop.actors.guyue_civil_0
	var center:=pop.walkable_position(Vector2(1104,1616))
	game.player.position=center
	game.player.impact.clear()
	game.paused=false
	guard.position=center+Vector2.RIGHT*50
	bystander.position=center+Vector2.LEFT*68
	game.zone_banner_time=0
	game.set_camera_zoom(1.75)
	guard.show()
	bystander.show()
	game._update_camera(0)
	game.camera.reset_smoothing()
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	var crowd:=[bystander,guard]
	var bubbles:=NpcBubbles.new()
	bubbles.tick(game,crowd)
	test.expect(guard.speech_left>0 and bystander.speech_left==0,"only the closest person greets in a crowd")
	await shot(game,test,"greeting")
	guard.social_tick(8)
	game.social_time+=120
	bubbles.tick(game,crowd)
	test.expect(guard.speech_left==0 and bystander.speech_left==0,"standing by a speaker never loops greetings")
	game.player.position=center+Vector2.UP*200
	bubbles.tick(game,crowd)
	game.player.position=center
	bubbles.tick(game,crowd)
	test.expect(guard.speech_left>0,"leaving and returning after the interval can trigger a greeting")
	guard.social_tick(8)
	bubbles.tick(game,[])
	game.social_time+=2
	bubbles.tick(game,[bystander])
	test.expect(bystander.speech_left==0,"global interval also gates different people")
	game.social_time+=24
	bubbles.tick(game,[])
	bubbles.tick(game,[guard])
	test.expect(guard.speech_left==0,"returning after 26 seconds cannot repeat a personal greeting")
	var early:=NpcBubbles.line(game,bystander)
	var stage:int=game.timeline.stage
	game.timeline.stage=3
	var wolf:=NpcBubbles.line(game,bystander)
	bystander.social.affinity=-35
	var wary:=NpcBubbles.line(game,bystander)
	bystander.social.affinity=65
	test.expect(early!=wolf and wary!=wolf and NpcBubbles.line(game,bystander)!=wary,"period and affinity both affect speech")
	game.timeline.stage=stage
	var gus:GuManager=game.get_node("/root/Gus")
	var ui:NpcInspectUI=game.npc_inspect_ui
	game.player.aperture.rank=3
	game.player.yuan=44
	for id in ["night_firefly","far_sight","horizon_owl_moth"]:
		var gu:=gus.add_gu(id)
		game.equip_gu(gu.id,0)
		game.player.cast_cds[0]=0
		test.expect(guard.gu_arts.report(guard).gu=="未探明","possession or binding alone reveals no information "+id)
		game.cast_skill(0,guard.position)
		game.inspect_person(guard)
		var allowed:bool=id in NpcGuArts.SCOUTS
		test.expect(ui.visible and game.player.utility_gu.has("vision") and ui.details.text.contains("月光蛊、小光蛊")==allowed and ui.details.text.contains("杀招    未探明"),"inspection honours the active Gu and conceals unwitnessed combos "+id)
		if id=="far_sight":
			await shot(game,test,"scouting")
			var original:=guard.position
			game.player.position=GameData.BONFIRE-Vector2(48,0)
			guard.position=GameData.BONFIRE+Vector2(48,0)
			test.expect(guard.gu_arts.report(guard).gu=="未探明","solid scenery blocks scouting")
			guard.position=original
			game.player.position=center
			guard.hide()
			test.expect(guard.gu_arts.report(guard).gu=="未探明","a hidden actor cannot be scouted")
			guard.show()
			gu.dead=true
			test.expect(guard.gu_arts.report(guard).gu=="未探明","a dead Gu cannot reveal a loadout")
			gu.dead=false
		ui.close()
		gu.location="bag"
		test.expect(guard.gu_arts.report(guard).gu=="未探明","a Gu returned to the bag stops revealing information "+id)
		gu.location="aperture"
		game.player.utility_gu.tick(30,game)
		test.expect(guard.gu_arts.report(guard).gu=="未探明","scouted information expires "+id)
	bystander.position=bystander.home
	var bandit:WorldPerson=pop.actors.east_bandit_0
	guard.position=center+Vector2.RIGHT*24
	bandit.position=center+Vector2.LEFT*40
	bandit.show()
	guard.attack_target=bandit
	guard.attack_direction=Vector2.LEFT
	pop.resolve_strike(guard)
	test.expect(not guard.gu_arts.seen_main,"a missed attack exposes no Gu")
	bandit.position=center+Vector2.LEFT*16
	game.player.position=center+Vector2(8,78)
	var hp:=bandit.hp
	pop.resolve_strike(guard)
	var first:=hp-bandit.hp
	test.expect(first>guard.damage and guard.gu_arts.report(guard).gu.contains("月光蛊") and not guard.gu_arts.report(guard).gu.contains("小光蛊") and not guard.gu_arts.seen_combo,"witnessing a single real attack reveals only the used Gu")
	hp=bandit.hp
	pop.resolve_strike(guard)
	test.expect(hp-bandit.hp==guard.damage and not guard.gu_arts.seen_combo,"a normal blow during recovery reveals no support Gu")
	game.social_time+=4
	game.fx.clear_transients()
	guard.target=bandit
	guard.attack_timer=0
	hp=bandit.hp
	pop.update_person(guard,0.01)
	guard.animation.advance(0.29,false,guard.facing)
	pop.update_person(guard,0.29)
	test.expect(hp-bandit.hp>first and guard.gu_arts.report(guard).combo.contains("双辉月斩") and guard.gu_arts.report(guard).gu.contains("小光蛊"),"a witnessed combination grants a lasting record of the move and support Gu")
	game.fx._process(0.08)
	await shot(game,test,"combo")
	game.inspect_person(guard)
	test.expect(ui.visible and ui.details.text.contains("双辉月斩") and ui.details.text.contains("亲眼所见"),"the inspection panel reports witnessed moves after scouting expires")
	await shot(game,test,"witnessed")
	ui.close()
	test.expect(game.save_game() and game._load_save(),"witnessed marks survive an actual character save")
	guard=pop.actors.guyue_patrol_0
	test.expect(guard.gu_arts.seen_combo and guard.gu_arts.report(guard).gu.contains("月光蛊") and not pop.actors.guyue_patrol_1.gu_arts.seen_main,"recreated population keeps knowledge separate by individual")
	guard.load_data({"witnessed":{"style":"fire","combo":true}})
	test.expect(not guard.gu_arts.seen_main,"inconsistent observations do not reveal a different technique")
	guard.load_data({})
	test.expect(guard.gu_arts.report(guard).gu=="未探明","legacy people start without invented knowledge")
	game.player.position=guard.position+Vector2(1600,0)
	guard.gu_arts.strike(guard,guard.damage,guard.position)
	test.expect(not guard.gu_arts.seen_main,"a distant unseen strike grants no knowledge")
	game._load_save(previous)
	game.save_game()
