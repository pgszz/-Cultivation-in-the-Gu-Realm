class_name ArtAnimationTests
extends RefCounted

var game: Node
var checked := 0
var failures: Array[String] = []

func expect(condition: bool, message: String) -> void:
	checked+=1
	if not condition:
		failures.append(message)
		print("ARTTEST FAIL "+message)

func wait(seconds: float) -> void:
	await game.get_tree().create_timer(seconds).timeout

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image:=game.get_viewport().get_texture().get_image()
	var error:=image.save_png("res://shot_art_"+name+".png")
	expect(error==OK,"saved animation evidence "+name)

func run(main: Node) -> void:
	game=main
	game.start_game()
	CanonTests.prepare_cultivator(game)
	game.set_process(false)
	await MaterialDamageTests.new().run(self)
	await ActorImpactTests.new().run(self)
	game.paused=false
	var p: Player=game.player
	var d: DestructionSystem=game.world.destruction
	var inv: Inventory=game.get_node("/root/Inv")
	var home: Vector2=World.HOUSE_DATA[2].pos
	p.position=home+Vector2(74,52)
	p.dir=-PI*0.5
	game.npc.position=p.position+Vector2(90,0)
	game.npc.player_pos=p.position
	game.set_camera_zoom(1.4)
	game._update_camera(0)
	game.camera.reset_smoothing()
	game.fog.reveal(p.position,600)
	await wait(0.1)
	game.basic_attack(p.position+Vector2.DOWN*40)
	expect(p.animation.action=="strike","real basic attack starts strike pose")
	await wait(0.11)
	expect(p.animation.frame()==3,"strike reaches contact pose")
	game.paused=true
	var held:=p.animation.elapsed
	await wait(0.16)
	expect(is_equal_approx(held,p.animation.elapsed),"menu pause freezes actor pose")
	await shot("strike")
	game.paused=false
	await wait(0.5)
	expect(p.animation.action=="idle","strike recovers to idle")
	await _check_injuries(p)
	p.body.apply_hit("hand_l",30)
	expect(p.injury_severe and p.injury_region=="hand_l" and p.injury_time>0,"body destruction triggers localized injury feedback")
	p.body.reset_full()
	var gu: GuVirtual=game.get_node("/root/Gus").add_gu("moon_blade")
	gu.location="aperture"
	p.skill_slots[0]=gu.id
	p.yuan=44
	game.cast_skill(0)
	expect(p.animation.action=="cast" and not game.projectiles.is_empty(),"real moon blade casts with original pose")
	await shot("cast")
	game.damage_player(1)
	expect(p.animation.action=="hurt","real player damage starts recoil")
	await wait(0.09)
	game.paused=true
	await shot("hurt")
	game.paused=false
	var house: WorldProp=d.objects["house:home"].visual
	await _check_sections(house,home)
	# Bring the same side down, then finish the weakened structure through the doorway.
	game.strike_world(home+Vector2(-42,-20),1,730,"none",Vector2.ZERO,-1,false)
	house.advance_visual(1)
	game.strike_world(home+Vector2(0,-20),1,45,"none",Vector2.ZERO,-1,false)
	expect(house.hit_time>0 and not house.broken,"nonlethal impact shakes intact facade")
	game.strike_world(home+Vector2(0,-20),1,9999,"none",Vector2.ZERO,-1,false)
	var wood:=inv.get_item_count("timber")
	expect(house.broken and house.collapse_elapsed==0,"lethal hit starts collapse once")
	expect(not game.world.collides(home.x,home.y-20,4),"collision clears immediately while visual collapses")
	await wait(0.28)
	expect(house.collapse_elapsed>0 and house.collapse_elapsed<CollapseAnimation.DURATION,"collapse advances over rendered frames")
	game.paused=true
	var collapse_held:=house.collapse_elapsed
	await wait(0.15)
	expect(is_equal_approx(collapse_held,house.collapse_elapsed),"pause freezes collapse")
	await shot("collapse")
	game.strike_world(home+Vector2(0,-20),1,9999,"none",Vector2.ZERO,-1,false)
	expect(inv.get_item_count("timber")==wood and house.collapse_elapsed==collapse_held,"repeat hit neither restarts collapse nor duplicates loot")
	game.fx.clear_transients()
	# Replay the presentation at fixed simulation intervals for a reviewable clip.
	for i in 25:
		house.collapse_elapsed=float(i)*CollapseAnimation.DURATION/24.0
		house.queue_redraw()
		await shot("collapse_%03d"%i)
	game.paused=false
	await wait(0.05)
	expect(house.collapse_elapsed==CollapseAnimation.DURATION,"collapse reaches final ruin")
	await shot("ruin")
	game.hud.show()
	var saved:=d.save_data()
	d.load_data(saved,d.salvaged.keys())
	expect(house.broken and house.collapse_elapsed==CollapseAnimation.DURATION,"load restores settled ruin without replay")
	p.position=home+Vector2(74,52)
	inv.add_item("timber",30)
	inv.add_item("rubble",30)
	expect(game.repair_world_object("house:home"),"rebuild succeeds with original resource rules")
	expect(not house.broken and house.hit_time==0 and game.world.collides(home.x,home.y-20,4),"rebuild resets visual and restores collider")
	game.strike_world(home+Vector2(0,-20),1,9999,"none",Vector2.ZERO,-1,false)
	expect(house.collapse_elapsed==0,"rebuilt building can animate another collapse")
	expect(d.salvage_yield("house:home").is_empty(),"animation replay cannot renew salvage")
	game.npc.take_damage(1,game)
	expect(game.npc.animation.action!="hurt" and game.npc.hp==game.npc.max_hp-1,"fixed cultivator takes light damage without recoil")
	game.npc.take_damage(CombatBalance.INTERRUPT,game)
	expect(game.npc.animation.action=="hurt","a hard hit starts the resident recoil pose")
	game.npc.take_damage(9999,game)
	expect(game.npc.dead and game.npc.animation.action=="death","resident lethal hit starts falling")
	await wait(0.2)
	await shot("resident_fall")
	game.npc.load_data(game.npc.save_data())
	expect(game.npc.animation.frame(true)==5 and game.npc.animation.progress()==1,"saved dead resident is already fallen")
	game.enter_house(World.HOUSE_DATA[0])
	p.position=HouseInterior.ORIGIN+Vector2(40,100)
	game._update_camera(0)
	game.camera.reset_smoothing()
	game.strike_world(HouseInterior.ORIGIN+Vector2(190,100),1,9999,"none",Vector2.ZERO,-1,false)
	expect(game.world.interior.fixture_effects.has("interior:clinic:storage"),"interior damage starts furniture collapse")
	await wait(0.3)
	game.paused=true
	await shot("furniture")
	d.load_data(d.save_data(),d.salvaged.keys())
	expect(game.world.interior.fixture_effects.is_empty(),"loading clears all transient furniture effects")
	game.exit_house()
	p.position=home+Vector2(74,52)
	game._update_camera(0)
	game.camera.reset_smoothing()
	game.paused=false
	game.player_death()
	expect(p.dead and game.paused and not game.death_layer.visible,"death freezes gameplay before modal")
	await wait(0.22)
	await shot("player_fall")
	await wait(0.6)
	expect(p.animation.frame()==5 and game.death_layer.visible,"player fall completes before death dialog")
	print("ARTTEST checked=%d failures=%s"%[checked,str(failures)])
	game.get_tree().quit(0 if failures.is_empty() else 1)

func _check_sections(house: WorldProp, home: Vector2) -> void:
	var id:="house:home"
	var d:DestructionSystem=game.world.destruction
	var p:Player=game.player
	var inv:Inventory=game.get_node("/root/Inv")
	var structure:HouseStructure=house.structure
	var left:=home+Vector2(-42,-20)
	var right:=home+Vector2(42,-20)
	# Keep the facade and sign visible for the fixed-time review frames.
	for person in game.active_npcs():
		if person.position.distance_to(home)<140: person.position+=Vector2(230,0)
	p.position=home+Vector2(-10,50)
	game.set_camera_zoom(1.75)
	game._update_camera(0)
	game.camera.position=home+Vector2(48,-12)
	game.camera.reset_smoothing()
	game.fx.clear_transients()
	game.projectiles.clear()
	game.paused=true
	game.hud.hide()
	p.position=home+Vector2(108,62)
	await shot("house_intact")
	p.position=home+Vector2(-10,50)
	game.paused=false
	p.atk_cd=0
	p.gu_effects.brute_left=1.0
	game.basic_attack(left)
	p.gu_effects.brute_left=0
	p.position=home+Vector2(108,62)
	expect(structure.hp[0]<structure.capacity and structure.hp[1]==structure.capacity and structure.hp[2]==structure.capacity,"aimed melee hits the left support, not the nearest door")
	game.strike_world(left,1,380,"none",Vector2.ZERO,-1,false)
	game.paused=true
	house.advance_visual(1)
	game.fx.clear_transients()
	await shot("house_cracks")
	var wood:=inv.get_item_count("timber")
	game.strike_world(left,1,330,"none",Vector2.ZERO,-1,false)
	expect(structure.hp[0]==0 and not house.broken and structure.hp[2]==structure.capacity,"local breach preserves the far wall")
	expect(inv.get_item_count("timber")==wood and not d.salvaged.has(id) and game.service_available("home"),"partial collapse keeps service and defers salvage")
	game.fx.clear_transients()
	for frame in 15:
		house.advance_visual(HouseAnimation.FALL_TIME/14.0 if frame>0 else 0.0)
		house.queue_redraw()
		await shot("wall_%03d"%frame)
	await shot("house_breach")
	expect(not game.world.collides(left.x,left.y,p.radius) and game.world.collides(right.x,right.y,p.radius),"only the broken bay is passable")
	expect(not game.population.outdoor_blocked(left) and game.population.outdoor_blocked(right),"population movement shares the opening")
	var hp:=house.hp
	game.spawn_projectile(left+Vector2(0,55),Vector2(0,-500),25,"none","player",{})
	game._update_projectiles(0.19)
	expect(not game.projectiles.is_empty() and game.projectiles[0].pos.y<home.y-42 and house.hp==hp,"real projectile travels through the open bay")
	game.projectiles.clear()
	game.spawn_projectile(right+Vector2(0,55),Vector2(0,-500),25,"none","player",{})
	game._update_projectiles(0.19)
	expect(game.projectiles.is_empty() and structure.hp[2]<structure.capacity,"intact bay stops the same projectile")
	p.position=home+Vector2(-10,50)
	game.world.move_body(p,-32,0,p.radius)
	game.world.move_body(p,0,-70,p.radius)
	expect(p.position.distance_to(left)<1,"player walks into the opening")
	var snapshot:Dictionary=JSON.parse_string(JSON.stringify(game._snapshot()))
	expect(game._load_save(snapshot) and structure.hp[0]==0 and structure.hp[2]>0 and p.position.distance_to(left)<1,"save restores the opening before player placement")
	inv.add_item("timber",20)
	inv.add_item("rubble",20)
	wood=inv.get_item_count("timber")
	expect(not game.repair_world_object(id) and inv.get_item_count("timber")==wood,"occupied partial breach blocks repair at no cost")
	p.position=home+Vector2(-10,50)
	game.village_ui.show_destruction(id)
	await game.get_tree().process_frame
	await shot("house_inspect")
	game.village_ui.close()
	expect(game.repair_world_object(id) and not structure.breached() and game.world.collides(left.x,left.y,p.radius),"partial repair seals opening and restores all sections")
	expect(not d.save_sections().has(id) and not d.salvaged.has(id),"repair clears section save without consuming salvage")
	var legacy:=HouseStructure.new(320)
	legacy.restore(120)
	expect(legacy.hp[0]==40 and not legacy.breached(),"legacy total is spread evenly without opening a new passage")
	legacy.restore(120,[0,10,12])
	expect(legacy.hp[0]==40,"invalid split falls back to the saved durability")
	# A fire on the far right must keep burning there until water reaches it.
	game.projectile_terrain_hit({"pos":right,"el":"fire","gu_id":"ember_moth","dmg":12.0},{"id":id,"block":false})
	var burning_hp:=structure.hp[2]
	game.world.environment.tick(0.55,game)
	expect(structure.hp[2]<burning_hp and structure.hp[1]==structure.capacity,"fire damage stays on the struck support")
	game.projectile_terrain_hit({"pos":right,"el":"water","gu_id":"stream_gu","dmg":12.0},{"id":id,"block":false})
	var wet_hp:=house.hp
	game.world.environment.tick(0.55,game)
	expect(house.hp==wet_hp,"water extinguishes the burning support")
	expect(game.repair_world_object(id),"scorched facade repairs before collapse test")
	game.projectile_terrain_hit({"pos":left,"el":"fire","gu_id":"ember_moth","dmg":730.0},{"id":id,"block":false})
	var after_breach:=house.hp
	game.world.environment.tick(0.55,game)
	expect(house.hp==after_breach and structure.hp[0]==0,"a burnt-out bay does not spread fire damage across the opening")
	expect(game.repair_world_object(id),"partly burnt building can be restored")
	game.fx.clear_transients()
	game.reaction_events.clear()
	game.world.environment.cells.clear()
	p.position=home+Vector2(108,62)
	game._update_camera(0)
	game.camera.position=home+Vector2(48,-12)
	game.camera.reset_smoothing()


func _check_injuries(p: Player) -> void:
	var old_dir:=p.dir
	var old_scale:=p.scale
	var old_position:=p.position
	var old_zoom:Vector2=game.camera.zoom
	# 移到寨外，避免放大检查时街上的姓名牌和对话压在衣服上。
	p.position+=Vector2(680,400)
	game._update_camera(0)
	game.camera.position+=Vector2.UP*50
	game.camera.reset_smoothing()
	game.fog.reveal(p.position,600)
	var body:=p.body
	var effects:=p.injuries
	p.dir=PI*0.5
	p.scale=Vector2.ONE*3.0
	game.camera.zoom=Vector2.ONE*2.2
	p.take_body_hit(46,"none","torso")
	p.take_body_hit(13,"none","hand_r")
	p.take_body_hit(32,"none","leg_l")
	var saved:=body.save_data()
	await wait(1.18)
	game.paused=true
	expect(effects.source=="leg_l" and not effects.spots.is_empty(),"Heavy leg injury drips onto ground after impact")
	var frozen:=effects.phase
	var stains:=effects.spots.duplicate()
	await wait(0.13)
	expect(effects.phase==frozen and effects.spots==stains,"Pause freezes drops and ground stains")
	await shot("wounded")
	body.stop_bleed("leg_l")
	body.heal_part("leg_l",12)
	effects.advance(0.1,p.position,false,game.world.layer,false)
	expect(effects.source=="" and effects.spots.size()==stains.size(),"Dressing stops the active drop without creating another stain")
	p.queue_redraw()
	await shot("dressed")
	effects.advance(4.1,p.position,false,game.world.layer,false)
	expect(effects.spots.is_empty(),"Old stains fade after bleeding stops")
	body.reset_full()
	body.load_data(saved)
	for i in 50: effects.advance(0.25,p.position+Vector2(i,0),false,game.world.layer,false)
	expect(effects.source=="leg_l" and effects.spots.size()<=ActorInjuries.MAX_SPOTS and not effects.spots.is_empty(),"Saved injuries resume with bounded ground marks")
	effects.advance(0.1,p.position,true,game.world.layer,false)
	expect(effects.spots.is_empty(),"Relocation clears the old trail")
	for i in 10: effects.advance(0.25,p.position,false,game.world.layer,true)
	expect(effects.spots.is_empty(),"Swimming leaves no ground stains")
	var sheets:=[PaintedArt.HERO.get_image(),ActorAnimation.EXTRA.get_image()]
	for row in 4:
		for extra in [true,false]:
			for frame in (6 if extra else 5):
				var left:=ActorInjuries.anchor("leg_l",row,frame,extra)
				var right:=ActorInjuries.anchor("leg_r",row,frame,extra)
				expect(left!=right and ((left.x>right.x)==(row in [0,1])),"Distinct legs follow facing %d frame %d"%[row,frame])
				var sheet:Image=sheets[1 if extra else 0]
				for part in BodyComponent.PARTS:
					var mark:=ActorInjuries.anchor(part,row,frame,extra)
					var pixel:=Vector2i((mark+Vector2(32,52))*4)+Vector2i(frame,row)*256
					expect(sheet.get_pixelv(pixel).a>0.6,"Wound on painted silhouette %s row %d frame %d extra %s"%[part,row,frame,extra])
	p.position=old_position
	game._update_camera(0)
	game.camera.zoom=old_zoom
	game.camera.reset_smoothing()
	p.scale=old_scale
	p.dir=old_dir
	body.reset_full()
	effects.clear()
	game.paused=false
