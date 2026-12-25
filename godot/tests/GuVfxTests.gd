class_name GuVfxTests
extends RefCounted

var game:Node
var checked:=0
var failures:Array[String]=[]
var instances:Dictionary={}
var label:Label
var aim_point:=Vector2.INF

func expect(ok:bool,message:String) -> void:
	checked+=1
	if not ok:
		failures.append(message)
		print("GUVFXTEST FAIL "+message)

func count(kind:String) -> int:
	var result:=0
	for e in game.fx.gu.events:
		if e.kind==kind: result+=1
	return result

func reset() -> void:
	game.paused=false
	var p:Player=game.player
	p.body.reset_full()
	p.hp=100
	p.dead=false
	p.iframes=0
	p.impact.clear()
	p.shield=0
	p.jade_guard=false
	p.light_support_id=""
	p.gu_effects.load_data({})
	p.boar_cultivation.load_data({})
	p.aperture.stage=0
	p.yuan=44
	p.position=HouseInterior.ORIGIN
	p.animation.restore_dead(false)
	p.animation.action="idle"
	p.dir=0
	game.meditating=false
	game.projectiles.clear()
	game.fx.clear_transients()
	for gu in instances.values():
		gu.dead=false
		gu.location="aperture"

func cast(id:String,slot:int=0) -> void:
	game.player.skill_slots[slot]=instances[id].id
	instances[id].cast_left=0
	game.cast_skill(slot,aim_point)
	game.fx.gu.advance(0,game)

# active_enemies() only includes surface actors. Find an unobstructed outdoor lane.
func outdoor_lane() -> Vector2:
	game.exit_house(false)
	for y in range(30,43):
		for x in range(7,22):
			var start:=TerrainLayers.center(Vector2i(x,y))
			var end:=start+Vector2(124,0)
			if not game.world.attack_clear(start,end): continue
			var clear:=true
			for person in game.active_npcs():
				if person.position.distance_to(Geometry2D.get_closest_point_to_segment(person.position,start,end))<32: clear=false
			for dx in range(0,130,4):
				if game.world.collides(start.x+dx,start.y,14): clear=false
			if clear: return start
	expect(false,"surface lane for projectile tests")
	return game.player.position

func aim(at:Vector2) -> void:
	game.shake=0
	game._update_camera(0)
	game.camera.reset_smoothing()
	game.camera.force_update_scroll()
	await game.get_tree().process_frame
	aim_point=at
	await RenderingServer.frame_post_draw

func render(path:String,title:String) -> void:
	label.text=title
	game.player.queue_redraw()
	game.fx.queue_redraw()
	game.top.queue_redraw()
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	# Render deterministically even if another desktop window covers the test window.
	RenderingServer.force_draw()
	var err:=game.get_viewport().get_texture().get_image().save_png(path)
	expect(err==OK,"rendered "+path.get_file())

func run(main:Node) -> void:
	game=main
	game.set_process(false)
	game.start_game()
	CanonTests.prepare_cultivator(game)
	game.fx.set_process(false)
	game.player.set_process(false)
	game.enter_house(World.HOUSE_DATA[2])
	game.set_camera_zoom(1.75)
	game.zone_banner_time=0
	game.logs.clear()
	var layer:=CanvasLayer.new()
	game.add_child(layer)
	label=Label.new()
	label.position=Vector2(270,58)
	label.size=Vector2(740,30)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",19)
	label.add_theme_color_override("font_color",Color("f3e4b7"))
	layer.add_child(label)
	for id in GameData.GU_ORDER: instances[id]=game.get_node("/root/Gus").add_gu(id)
	game.player.owned.assign(GameData.GU_ORDER)
	reset()
	await aim(game.player.position+Vector2(300,0))
	var p:Player=game.player
	var visuals:GuVfx=game.fx.gu

	# Normal and assisted crescents keep their existing gameplay size and cost.
	cast("moon_blade")
	expect(game.projectiles.size()==1 and p.yuan==34,"ordinary crescent costs ten essence")
	var pr:Dictionary=game.projectiles[0]
	expect(pr.gu_id=="moon_blade" and pr.r==6 and pr.dmg==26,"crescent retains physical radius and damage")
	game._update_projectiles(0.25)
	expect(pr.trail.size()>2 and pr.trail.size()<=16,"actual moving projectile builds bounded trail")
	await render("res://shot_guvfx_moon.png","月光蛊 · 月牙弹道与方向拖尾")
	reset()
	cast("little_light",1)
	cast("moon_blade")
	pr=game.projectiles[0]
	expect(pr.r==12 and pr.dmg==52 and p.yuan==31.5,"assisted crescent doubles radius and damage at existing combined cost")
	game._update_projectiles(0.25)
	await render("res://shot_guvfx_light.png","小光辅助 · 更大的月牙、银白刃缘与掌心星光")
	# Actual wall collision creates one impact, with no later phantom projectile.
	game._update_projectiles(0.6)
	expect(game.projectiles.is_empty() and count("moon_hit")==1,"wall consumes projectile and produces exactly one impact")
	await render("res://shot_guvfx_impact.png","月刃命中墙壁 · 碎光只在真实碰撞处出现")
	game.top._process(0)
	expect(not game.top._had_content,"empty top layer clears the last projectile drawing")

	# NPC and enemy hits use the same impact hook, including lethal targets.
	reset()
	game.exit_house(false)
	var npc:Npc=game.npc
	var old_pos:Vector2=npc.position
	p.position=old_pos-Vector2(55,0)
	await aim(npc.position)
	var hp:float=npc.hp
	cast("moon_blade")
	game._update_projectiles(0.12)
	expect(npc.hp<hp and count("moon_hit")==1,"actual NPC damage gets a single crescent impact")
	reset()
	p.position=outdoor_lane()
	await aim(p.position+Vector2(124,0))
	var enemy:Enemy=game.spawn_enemy("moon_blade",p.position+Vector2(65,0))
	cast("moon_blade")
	game._update_projectiles(0.15)
	expect(enemy.dead and count("moon_hit")==1,"lethal enemy hit still emits exactly one impact")
	game.enter_house(World.HOUSE_DATA[2])

	for id in ["jade_skin","copper_skin","iron_skin","stone_skin","beast_skin"]:
		reset()
		cast(id)
		expect(visuals.snapshot(game).get("guard","")==id,"live guard material follows "+id)
		game.damage_player(10)
		var last:Dictionary=visuals.events[-1]
		expect(last.kind=="guard_hit" and last.reduced>0 and last.id==id,"funded guard reports actual reduction for "+id)
		await render("res://shot_guvfx_"+id+".png",GameData.GU[id].name+" · 护体材质 / 受击反馈")
		p.iframes=0
		p.yuan=0
		game.damage_player(10)
		expect(not visuals.snapshot(game).has("guard") and visuals.events[-1].kind=="guard_break","unfunded guard collapses before drawing for "+id)
		reset()
		cast(id)
		game.paused=true
		game.move_gu(instances[id].id,"bag")
		visuals.advance(0.1,game)
		expect(not visuals.active.has("guard") and count("awaken")==0,"removing guard during paused menu clears its aura and activation for "+id)

	reset()
	cast("copper_skin")
	cast("jade_skin")
	expect(visuals.snapshot(game).guard=="jade_skin" and count("awaken")==1,"guard replacement has one material and removes old activation")
	instances.jade_skin.dead=true
	visuals.advance(0,game)
	expect(not visuals.active.has("guard"),"dead Gu cannot keep a visual guard")
	reset()
	cast("copper_skin")
	p.yuan=0
	game._update_owned_gu(0.1)
	expect(not visuals.snapshot(game).has("guard") and count("guard_break")==1,"upkeep exhaustion emits dispersal without requiring another incoming hit")

	reset()
	cast("brute_longhorn")
	cast("yellow_camel",1)
	expect(visuals.active.has("brute") and visuals.active.has("endurance"),"both independent temporary states can be shown together")
	p.atk_cd=0
	game.basic_attack(aim_point)
	expect(count("melee")==1 and visuals.events[-1].strong,"real empowered melee gets its own colored strike")
	await render("res://shot_guvfx_brute.png","蛮力天牛 · 双臂增力与强化普攻 / 黄骆 · 足部耐力流光")
	var before_hp:=p.hp
	var before_yuan:=p.yuan
	visuals.advance(1,game)
	expect(p.hp==before_hp and p.yuan==before_yuan and p.gu_effects.brute_left==5,"visual time never applies damage or spends gameplay resources")
	p.gu_effects.tick(5,p,game.get_node("/root/Gus"))
	visuals.advance(0,game)
	expect(not visuals.active.has("brute") and visuals.active.has("endurance"),"brute effect ends at real expiry while endurance remains")
	p.gu_effects.tick(10,p,game.get_node("/root/Gus"))
	visuals.advance(0,game)
	expect(not visuals.active.has("endurance"),"endurance aura ends with actual timer")

	reset()
	cast("yellow_camel",1)
	await aim(p.position+Vector2(250,0))
	var start:Vector2=p.position
	cast("dragon_cricket")
	var leap:Dictionary=visuals.events[-1]
	expect(count("leap")==1 and leap.from==start and leap.pos==p.position and p.position.distance_to(start)<=112.01,"leap trail ends exactly at the collision-tested destination (%s / %.4f)"%[str(leap),p.position.distance_to(start)])
	expect(p.iframes==0 and p.gu_effects.stamina==92,"leap art grants no invulnerability and preserves endurance discount")
	await render("res://shot_guvfx_leap.png","龙丸蛐蛐 · 腾跃残影与落地涟漪，黄骆节省体力")
	reset()
	p.position=HouseInterior.ORIGIN+Vector2(327,0)
	# Exercise the same near-wall aim at normal zoom.
	game.set_camera_zoom(1.0)
	await aim(p.position+Vector2(16,0))
	expect(game.world.collides(p.position.x+4,p.position.y,p.radius),"blocked leap fixture is touching the intact wall")
	cast("dragon_cricket")
	expect(count("leap")==0 and p.yuan==44 and p.gu_effects.stamina==100,"blocked leap produces neither success art nor resource charge")
	game.set_camera_zoom(1.75)
	game._update_camera(0)
	reset()
	p.yuan=0
	cast("brute_longhorn")
	cast("moon_blade")
	cast("jiu_chong")
	expect(visuals.events.is_empty() and visuals.snapshot(game).is_empty() and game.projectiles.is_empty(),"failed casts do not show successful effects")

	reset()
	cast("jiu_chong")
	expect(count("refine")==1 and p.aperture.refined_essence==5 and p.yuan==29,"wine mist follows successful essence conversion only")
	await render("res://shot_guvfx_wine.png","酒虫 · 酒雾收束，精炼真元汇入空窍")
	for id in ["white_boar","black_boar"]:
		reset()
		cast(id)
		expect(visuals.snapshot(game).get("training","")==id,"bodily training uses the active Gu's visual identity")
		game._update_owned_gu(0.5)
		visuals.advance(0.5,game)
		expect(p.boar_cultivation.progress>0,"training visual accompanies real permanent strength gain")
		await render("res://shot_guvfx_"+id+".png",GameData.GU[id].name+" · 静处养力，向身体汇聚的流光")
		game.stop_gu_training("")
		visuals.advance(0,game)
		expect(not visuals.active.has("training"),"training accents stop on interruption")

	reset()
	cast("jade_skin")
	cast("jiu_chong")
	game.paused=true
	var frozen:float=visuals.clock
	var life:float=visuals.events[-1].life
	visuals.advance(2,game)
	expect(visuals.clock==frozen and visuals.events[-1].life==life,"menu pause freezes transient and persistent animation clocks")
	game.paused=false
	game.save_game()
	game._load_save()
	visuals.advance(0,game)
	expect(visuals.active.is_empty() and visuals.events.is_empty(),"load clears temporary Gu presentation without reviving active powers")
	expect(game.get_node("/root/Gus").owned_gus.size()==GameData.GU_ORDER.size(),"load preserves all formal independent Gu while clearing only temporary presentation")
	for gu in game.get_node("/root/Gus").owned_gus: instances[gu.template_id]=gu
	reset()
	cast("jiu_chong")
	game.exit_house(false)
	expect(visuals.events.is_empty(),"leaving interior clears world-space effects")
	game.enter_house(World.HOUSE_DATA[2])
	reset()
	cast("jade_skin")
	game.player_death()
	visuals.advance(0.1,game)
	expect(visuals.events.is_empty() and visuals.active.is_empty(),"death clears active auras immediately")
	reset()
	game.death_layer.visible=false
	game.low_quality=true
	visuals.advance(0,game)
	await aim(p.position+Vector2(200,0))
	cast("iron_skin")
	cast("moon_blade",1)
	expect(not game.projectiles.is_empty(),"low quality cast creates projectile: "+game.last_action_message)
	game._update_projectiles(0.2)
	expect(not game.projectiles.is_empty() and game.projectiles[0].trail.size()<=8 and visuals.snapshot(game).get("guard","")=="iron_skin","low quality keeps real projectile and guard identity")
	await render("res://shot_guvfx_low.png","低画质 · 保留月牙轮廓、护体材质与受击识别")
	for i in 100: visuals.emit("moon_hit",p.position,"moon_blade",0.3,{"angle":0,"strong":false})
	expect(visuals.events.size()<=32,"low-quality burst backlog has a hard bound")
	visuals.advance(1,game)
	expect(visuals.events.is_empty(),"finished effects are removed")
	game.low_quality=false
	await motion_preview()
	await projectile_styles()
	await _clashes()
	if OS.get_environment("GUDAO_MOTION_PREVIEW")=="1": await record_moves()
	print("GUVFXTEST checked=%d failures=%s"%[checked,str(failures)])
	game.get_tree().quit(0 if failures.is_empty() else 1)

func motion_preview() -> void:
	# Fixed simulation steps render the production effects, rather than illustrative replacements.
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://vfx_frames"))
	reset()
	game.player.aperture.stage=2
	await aim(game.player.position+Vector2(250,0))
	cast("jade_skin")
	cast("little_light",1)
	cast("yellow_camel",2)
	expect(game.fx.gu.active.size()==3,"motion capture begins with actual guard, light and endurance")
	for frame in 60:
		if frame in [0,24]:
			cast("moon_blade")
			expect(not game.projectiles.is_empty(),"motion capture casts real assisted crescent")
		if frame==12:
			game.player.iframes=0
			game.damage_player(8)
		if frame==30: cast("brute_longhorn")
		if frame==36:
			game.player.atk_cd=0
			game.basic_attack(aim_point)
		if frame==44:
			cast("dragon_cricket")
			expect(count("leap")==1,"motion capture includes real leap event")
		game._update_projectiles(1.0/15)
		game._update_owned_gu(1.0/15)
		game.fx._process(1.0/15)
		game.player.iframes=maxf(0,game.player.iframes-1.0/15)
		game.player._process(1.0/15)
		await render("res://vfx_frames/%03d.png"%frame,"实战特效演示 · 辅光月刃 / 玉皮受击 / 蛮力 / 黄骆 / 腾跃")


func launch(id: String, from: Vector2, distance: float) -> void:
	reset()
	var p:Player=game.player
	p.position=from
	p._process(0)
	p.aperture.rank=5
	p.aperture.stage=3
	p.utility_gu.cooldowns.clear()
	p.skill_slots[0]=instances[id].id
	instances[id].cast_left=0
	game.fx.gu.advance(0,game)
	game.cast_skill(0,from+Vector2.RIGHT*distance)

func projectile_styles() -> void:
	var p:Player=game.player
	var base:=HouseInterior.ORIGIN+Vector2(-62,24)
	for low in [false,true]:
		game.low_quality=low
		var styles:={}
		var casts:=0
		for id in GameData.GU_ORDER:
			var skill:Dictionary=GameData.GU[id].skill
			if skill.kind!="utility_projectile": continue
			casts+=1
			var style:=GuSpellArt.motif(id)
			var prefix:="res://shot_spell_"+style+("_low" if low else "")
			var amount:=int(skill.get("count",1))
			launch(id,base,124.0)
			expect(p.animation.cast_id==id and game.projectiles.size()==amount and count("element_hit")==0,"projectile cast "+id)
			game._update_projectiles(0.13)
			p._process(0.13)
			for pr in game.projectiles:
				expect(pr.gu_id==id and pr.trail.size()>1 and pr.trail.size()<=(8 if low else 16),"moving trail "+id)
			if not styles.has(style): await render(prefix+".png",GameData.GU[id].name+" · 出手")
			game._update_projectiles(0.8)
			game.fx._process(0.1)
			p._process(0.4)
			expect(game.projectiles.is_empty() and count("element_hit")==amount,"one landing per projectile "+id)
			for e in game.fx.gu.events:
				if e.kind=="element_hit":
					expect(e.id==id and e.surface and absf(base.distance_to(e.pos)-124.0)<0.1,"landing anchor "+id)
			if not styles.has(style): await render(prefix+"_hit.png",GameData.GU[id].name+" · 落点")
			styles[style]=true
			game.fx._process(0.27)
			expect(count("element_hit")==0,"landing retires "+id)
		expect(casts==23 and styles.size()==9,"23 ranged Gu and 9 visual families in each quality mode")
	game.low_quality=false
	reset()
	base=outdoor_lane()
	var target:Enemy=game.spawn_enemy("moon_blade",base+Vector2(68,0))
	launch("frost_midge",base,124.0)
	game._update_projectiles(0.25)
	expect(target.dead and count("element_hit")==2,"piercing shot hits creature once and reaches the surface")
	var contacts:=0
	for event in game.fx.gu.events:
		if event.kind=="element_hit" and not event.surface: contacts+=1
	expect(contacts==1,"only terrain hits produce a ground accent")
	game.enter_house(World.HOUSE_DATA[2])

# Optional fixed-step recordings use the actual viewport, player, attack and projectile handlers.
func record_moves() -> void:
	var p:Player=game.player
	var dt:=1.0/25.0
	var center:Vector2=game.get_viewport_rect().size*0.5
	var path:="res://motion_frames/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	reset()
	# Keep the demo mat clear after the impact tests have broken the underlying boards.
	var boards:={}
	var objects:Dictionary=game.world.destruction.objects
	for key in objects.keys():
		if objects[key].kind=="plank":
			boards[key]=objects[key]
			objects.erase(key)
	game.world.interior.queue_redraw()
	p.atk_cd=0
	p.position=HouseInterior.ORIGIN+Vector2(-68,0)
	p._process(0)
	game.camera.zoom=Vector2.ONE*3.4
	game.camera.force_update_scroll()
	label.position=center+Vector2(-574,-204)
	for frame in 115:
		if frame<10: p.position.x+=p.speed*dt
		if frame>=16 and frame<112 and (frame-16)%16==0:
			game.basic_attack(p.position+Vector2.RIGHT*80)
			expect(p.animation.action=="strike" and p.animation.beat==int((frame-16)/16.0),"live combo order")
		p.atk_cd=maxf(0,p.atk_cd-dt)
		game.fx._process(dt)
		p._process(dt)
		var title:String="疾行" if frame<10 else ("收步" if frame<16 else SkillLibrary.STRIKES[p.animation.beat])
		await render(path+"moves_%03d.png"%frame,title)
	game.camera.zoom=Vector2.ONE*2.4
	game.camera.force_update_scroll()
	label.position=center+Vector2(-406,-153)
	for id in ["stream_gu","frost_midge","ember_moth","thunder_pupa","vine_spider","wind_shear","venom_gnat","stone_pellet","golden_splinter"]:
		launch(id,HouseInterior.ORIGIN+Vector2(-52,13),86.0)
		for frame in 25:
			game.fx._process(dt)
			game._update_projectiles(dt)
			p._process(dt)
			await render(path+id+"_%03d.png"%frame,GameData.GU[id].name)
	objects.merge(boards)
	game.world.interior.queue_redraw()

func _clashes() -> void:
	var p:Player=game.player
	var start:=HouseInterior.ORIGIN+Vector2(-62,24)
	var end:=start+Vector2(124,0)
	var moon:={"gu_id":"moon_blade","color":Color("92dcf4")}
	for low in [false,true]:
		game.low_quality=low
		launch("moon_blade",start,180)
		game.spawn_projectile(end,Vector2.LEFT*460,20,"moon","enemy",moon)
		if low: game.projectiles.reverse()
		game._update_projectiles(0.25)
		expect(game.projectiles.is_empty() and p.hp==100 and count("moon_hit")==0 and game.fx.clashes.bursts.size()==1,"opposed crescents cancel once without a terrain or actor impact")
		if not game.fx.clashes.bursts.is_empty():
			expect(game.fx.clashes.bursts[0].pos.distance_to((start+end)*0.5)<0.15,"swept collision midpoint")
		game.fx._process(0.08)
		await render("res://shot_guvfx_clash"+("_low" if low else "")+".png","实战对波 · 月刃相消")
		game.fx._process(0.7)
		expect(game.fx.clashes.bursts.is_empty(),"clash removes itself")
	game.low_quality=false
	launch("stream_gu",start,180)
	game.spawn_projectile(end,Vector2.LEFT*370,20,"fire","enemy",{"gu_id":"ember_moth"})
	game._update_projectiles(0.17)
	expect(game.projectiles.size()==1 and game.projectiles[0].weakened and game.projectiles[0].dmg==9 and game.projectiles[0].terrain_damage==9,"water crosses fire with half damage in main game")
	launch("moon_blade",start,180)
	game.spawn_projectile(end,Vector2.LEFT*460,20,"moon","player",moon)
	game._update_projectiles(0.16)
	expect(game.projectiles.size()==2 and game.fx.clashes.bursts.is_empty(),"friendly shots do not cancel")
	launch("moon_blade",start,26)
	game.spawn_projectile(end,Vector2.LEFT*460,20,"moon","enemy",moon)
	game._update_projectiles(0.16)
	expect(game.projectiles.size()==1 and game.projectiles[0].owner=="enemy" and count("moon_hit")==1 and game.fx.clashes.bursts.is_empty(),"earlier ground contact wins")
	launch("moon_blade",start,180)
	game.spawn_projectile(end,Vector2.LEFT*460,20,"moon","enemy",moon)
	game.projectiles[1].height+=1
	game._update_projectiles(0.16)
	expect(game.projectiles.size()==2 and game.fx.clashes.bursts.is_empty(),"no cross-floor cancellation")
	launch("moon_blade",start,180)
	game.spawn_projectile(end+Vector2.DOWN*24,Vector2.LEFT*460,20,"moon","enemy",moon)
	game._update_projectiles(0.16)
	expect(game.projectiles.size()==2 and game.fx.clashes.bursts.is_empty(),"parallel offset is a clean miss")
	var wall_start:=HouseInterior.ORIGIN+Vector2(190,24)
	launch("moon_blade",wall_start,480)
	var wall_shot:Dictionary=game.projectiles[0]
	game.spawn_projectile(wall_start+Vector2.RIGHT*370,Vector2.LEFT*460,20,"moon","enemy",moon)
	game._update_projectiles(0.7)
	expect(wall_shot.life<=0 and wall_shot.travel<180 and count("moon_hit")>=1 and game.fx.clashes.bursts.is_empty(),"a wall between opposing casts takes the shot first")
	launch("moon_blade",start,180)
	p.position=end-Vector2.RIGHT*32
	game.spawn_projectile(end,Vector2.LEFT*460,20,"moon","enemy",moon)
	game._update_projectiles(0.15)
	expect(p.hp<100 and game.projectiles.size()==1 and game.fx.clashes.bursts.is_empty(),"a player hit before the crossing cannot retroactively block it")
	for pair in NpcGuArts.ARTS.values():
		reset()
		p.position=start
		p.aperture.rank=5
		p.aperture.stage=3
		p.utility_gu.clear_active()
		p.utility_gu.cooldowns.clear()
		aim_point=end
		cast(pair.support,0)
		expect(p.utility_gu.ready_art(game,pair.main)==pair.name,"HUD preview before consuming support "+pair.name)
		cast(pair.main,1)
		if pair.main!="moon_blade": expect(p.utility_gu.ready_art(game,pair.main)=="","one trigger per support "+pair.name)
		var amount:=int(GameData.GU[pair.main].skill.get("count",1))
		var matching:=0
		for pr in game.projectiles:
			if pr.gu_id==pair.main and pr.art==pair.name: matching+=1
		expect(matching==amount,"main game paid combination "+pair.name)
	reset()
	p.utility_gu.clear_active()
	launch("wind_shear",start,180)
	instances.wind_shear.location="bag"
	cast("ember_moth",1)
	expect(game.projectiles.size()==2 and game.projectiles[-1].art=="","cannot combine with a support in the bag")
	reset()
	launch("wind_shear",start,180)
	p.utility_gu.tick(3.1,game)
	cast("ember_moth",1)
	expect(game.projectiles.size()==2 and game.projectiles[-1].art=="","expired field primer")
	reset()
