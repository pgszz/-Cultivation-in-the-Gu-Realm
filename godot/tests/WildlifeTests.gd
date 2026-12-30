class_name WildlifeTests
extends RefCounted

var checked:=0
var failures:Array[String]=[]
var game:Node

func expect(value: bool, message: String) -> void:
	checked+=1
	if not value:
		failures.append(message)
		print("WILDLIFETEST FAIL "+message)

# 需要特定初始生灵的用例先离开随机出生位置，避免在玩家视野内强行生成。
static func initial_population(game_root:Node) -> void:
	game_root.wildlife.clear()
	game_root.change_layer(0,TerrainLayers.center(Vector2i(16,32)),false)
	game_root.wildlife.rng.seed=20261118
	game_root.wildlife.initialize()

func run(main: Node) -> void:
	game=main
	game.set_process(false)
	game.start_game()
	initial_population(game)
	CanonTests.prepare_cultivator(game)
	var ecology:WildlifeSystem=game.wildlife
	var player:Player=game.player
	var species:Dictionary={}
	var initial_count:int=game.enemies.size()
	expect(initial_count==35,"all thirteen habitats contain their initial 35 residents")
	for actor in game.enemies:
		expect(actor.is_animal!=actor.is_monster and actor.is_monster==WildlifeData.MONSTERS.has(actor.kind),"animal and monster identities are exclusive "+actor.kind)
		species[actor.kind]=true
		expect(actor.data.id==actor.kind and actor.kind!="beast","species identity preserved "+actor.kind)
		expect(not game.world.collides(actor.position.x,actor.position.y,actor.radius),"resident has physical clearance "+actor.wildlife_slot)
		expect(actor.position.distance_to(player.position)>=640 and not ecology.is_safe_area(actor.position),"initial residents outside player safety zones "+actor.wildlife_slot)
	for id in WildlifeSystem.SPECIES:
		expect(species.has(id),"species lives in the actual main scene "+id)
		expect(WildlifeArt.texture(id)!=null,"portrait available "+id)
	if not failures.is_empty():
		print("WILDLIFETEST checked=%d failures=%s"%[checked,str(failures)])
		game.get_tree().quit(1)
		return
	var far:Enemy=ecology.actors["iron_den:0"]
	game._update_spawn(12)
	expect(is_instance_valid(far) and far in game.enemies,"distant animals persist instead of being despawned")
	for i in 12: game.random_spawn()
	expect(game.enemies.size()==initial_count,"repeated spawn scans respect per-habitat caps")
	var rabbit:Enemy=ecology.actors["bamboo_hare:0"]
	var old_radius:=rabbit.radius
	var old_hp:=rabbit.max_hp
	rabbit.hp=rabbit.max_hp*0.5
	ecology.tick_life(rabbit,400)
	expect(rabbit.growth_name()=="成年" and rabbit.radius>old_radius and rabbit.max_hp>old_hp,"juvenile grows into an adult with larger body and attributes")
	expect(is_equal_approx(rabbit.hp/rabbit.max_hp,0.5),"growth preserves injury proportion")
	expect(rabbit.cultivation_stage==0 and not rabbit.cultivating and not rabbit.is_monster,"ordinary animal never cultivates or transforms into a monster")
	var fox:Enemy=ecology.actors["valley_fox:0"]
	player.position=fox.position+Vector2(50,0)
	game.update_enemy(fox,0.1)
	expect(fox.state=="flee","timid animal flees instead of attacking")
	var beast:Enemy=ecology.actors["spirit_wolf:0"]
	player.position=Vector2(512,1040)
	beast.position=WildlifeSystem.center(WildlifeSystem.habitat_for(beast.habitat_id))
	beast.age_seconds=float(beast.data.mature)
	beast.refresh_growth()
	var attack:=beast.atk
	var juvenile:Enemy=game._make_host("green_wolf",beast.position)
	juvenile.habitat_id=beast.habitat_id
	juvenile.age_seconds=float(juvenile.data.mature)-1
	juvenile.calm_seconds=10
	ecology.tick_life(juvenile,2)
	expect(is_equal_approx(juvenile.cultivation_seconds,1),"juvenile time is excluded when a tick crosses adulthood")
	juvenile.free()
	for i in 200: game.update_enemy(beast,1)
	expect(beast.cultivation_stage==1 and beast.atk>attack and beast.cultivating,"adult beast cultivates independently in its den")
	var progress:=beast.cultivation_seconds
	player.position=beast.position+Vector2(160,0)
	game.update_enemy(beast,0.1)
	expect(beast.cultivation_seconds==progress and not beast.cultivating and beast.state=="chase","approach interrupts cultivation and triggers territorial combat")
	player.position=Vector2(512,1040)
	game.damage_enemy(beast,1,"none")
	game.update_enemy(beast,1)
	expect(beast.cultivation_seconds==progress,"recent injury prevents immediate cultivation")
	beast.threat_time=0
	beast.status.poison=5
	ecology.tick_life(beast,1)
	expect(beast.cultivation_seconds==progress,"negative status prevents cultivation")
	beast.status.poison=0
	beast.hp=beast.max_hp*0.5
	ecology.tick_life(beast,20)
	expect(beast.cultivation_seconds==progress,"severely injured beast cannot cultivate")
	beast.hp=beast.max_hp
	beast.cultivation_seconds=899
	ecology.tick_life(beast,2000)
	expect(beast.cultivation_seconds==900 and beast.cultivation_stage==3,"beast strength has a finite cultivation cap")
	var age:=rabbit.age_seconds
	game.paused=true
	game._process(60)
	expect(rabbit.age_seconds==age,"menu pause prevents growth")
	game.paused=false
	game.enter_house(World.HOUSE_DATA[2])
	game._process(1)
	expect(rabbit.age_seconds==age,"indoor play does not advance outdoor wildlife")
	game.exit_house(false)
	game.paused=false
	var habitat:=WildlifeSystem.habitat_for(rabbit.habitat_id)
	var slot:=rabbit.wildlife_slot
	var wall_progress:=player.aperture.wall_progress
	var money:=player.crystals
	var inv:Inventory=game.get_node("/root/Inv")
	var meat:=inv.get_item_count("rabbit_meat")
	game.kill_enemy(rabbit)
	expect(inv.get_item_count("rabbit_meat")==meat,"hunting leaves the rabbit on the ground")
	player.position=rabbit.position
	expect(game.ground_drops.pick_up() and inv.has_item("rabbit_skin"),"pick up the full rabbit harvest")
	expect(inv.get_item_count("rabbit_meat")==meat+1 and player.crystals==money and player.aperture.wall_progress==wall_progress,"hunting yields materials without currency or cultivation")
	expect(not ecology.actors.has(slot) and ecology.slots[slot].cooldown==habitat.cooldown,"death starts the habitat's own cooldown")
	game._update_spawn(20)
	expect(not ecology.actors.has(slot),"empty slot does not instantly respawn")
	var remaining:float=ecology.slots[slot].cooldown
	game.paused=true
	game._update_spawn(60)
	expect(ecology.slots[slot].cooldown==remaining,"spawn cooldown pauses with menus")
	game.paused=false
	player.position=WildlifeSystem.center(habitat)
	game._update_camera(0)
	game.camera.reset_smoothing()
	game._update_spawn(1000)
	expect(not ecology.actors.has(slot),"camping a cleared den never spawns an animal on the player")
	game.set_camera_zoom(0.65)
	player.body.apply_hit("eye_l",100)
	expect(not ecology.spawn_allowed(player.position+Vector2(100,0),habitat),"zoom and reduced vision do not weaken safe spawn distance")
	player.body.reset_full()
	player.position=Vector2(512,1040)
	game._update_camera(0)
	game.camera.reset_smoothing()
	game.random_spawn()
	expect(not ecology.actors.has(slot),"wide zoom also blocks a distant habitat still inside the camera")
	game.set_camera_zoom(1.0)
	game._update_camera(0)
	game.camera.reset_smoothing()
	for i in 3: game.random_spawn()
	expect(ecology.actors.has(slot),"cleared habitat replenishes once player leaves the area")
	if ecology.actors.has(slot):
		var young:Enemy=ecology.actors[slot]
		expect(young.age_seconds==0 and young.growth_name()=="幼年","replacement starts life as a juvenile")
		expect(young.position.distance_to(WildlifeSystem.center(habitat))<=habitat.radius,"replacement stays inside its configured habitat")
		game.kill_enemy(young)
	beast.position=WildlifeSystem.center(WildlifeSystem.habitat_for(beast.habitat_id))
	beast.age_seconds=1777
	beast.cultivation_seconds=320
	beast.refresh_growth()
	beast.hp=57
	beast.status.burn=4
	var saved_pos:=beast.position
	game.save_game()
	var before:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.SAVE_PATH))
	game._load_save()
	beast=ecology.actors["spirit_wolf:0"]
	expect(beast.age_seconds==1777 and beast.cultivation_seconds==320 and beast.hp==57 and beast.position==saved_pos and beast.status.burn==4,"save restores age, cultivation, wounds, position and status")
	expect(not ecology.actors.has(slot) and ecology.slots[slot].cooldown==habitat.cooldown,"loading preserves a dead slot and cooldown")
	game._load_save()
	beast=ecology.actors["spirit_wolf:0"]
	expect(game.enemies.size()==ecology.actors.size(),"loading twice does not duplicate residents")
	expect(beast.age_seconds==1777,"loading adds no offline growth")
	var beast_count:int=game.enemies.size()
	var beast_drop:=inv.get_item_count("green_wolf_fur")
	game.kill_enemy(beast)
	player.position=beast.position
	expect(inv.get_item_count("green_wolf_fur")==beast_drop and game.ground_drops.pick_up(),"monster loot is collected at the death site")
	expect(game.enemies.size()==beast_count-1 and inv.get_item_count("green_wolf_fur")==beast_drop+1,"monster category retains its own hunting drops")
	await _check_ui()
	var old_wildlife:Dictionary=before.wildlife
	before.erase("wildlife")
	before.version=6
	var file:=FileAccess.open(game.SAVE_PATH,FileAccess.WRITE)
	file.store_string(JSON.stringify(before))
	file.close()
	game._load_save()
	game._spawn_initial_enemies()
	expect(ecology.actors.size()==35 and game.enemies.size()==35,"legacy save initializes habitats without duplicate spawning")
	_check_south(old_wildlife)
	if failures.is_empty(): await _check_tracks()
	print("WILDLIFETEST checked=%d failures=%s"%[checked,str(failures)])
	game.get_tree().quit(0 if failures.is_empty() else 1)

func _visit(pos: Vector2) -> void:
	game.player.position=pos
	game._update_camera(0)
	game.camera.force_update_scroll()
	var half_view:Vector2=game.get_viewport_rect().size*0.5/game.zoom_level
	var expected:=pos.clamp(TerrainLayers.bounds(0).position+half_view,TerrainLayers.bounds(0).end-half_view)
	expect(game.camera.get_screen_center_position().distance_to(expected)<1,"camera settled within map bounds at "+str(pos))

func _check_south(old: Dictionary) -> void:
	var ecology:WildlifeSystem=game.wildlife
	# 同帧定点检查，避免平滑镜头仍停留在上一个试验位置。
	game.camera.position_smoothing_enabled=false
	# 只保留旧版十三处的真实记录，包括刚刚死亡、仍在冷却的兔子。
	for habitat in WildlifeSystem.SOUTH_HABITATS+WildlifeSystem.REGIONAL_HABITATS:
		for i in int(habitat.capacity): old.slots.erase(habitat.id+":"+str(i))
	expect(old.slots.size()==35 and WildlifeSystem.ORIGINAL_HABITATS.size()==16,"original 35 slots plus three southern habitats")
	ecology.load_data(old)
	game.random_spawn()
	expect(ecology.slots.size()==102 and ecology.actors.size()==34,"legacy thirteen-den save adds seven southern and sixty regional slots without global spawns")
	expect(ecology.slots["bamboo_hare:0"].cooldown==180 and ecology.actors["spirit_wolf:0"].hp==57,"old cooldown and injured monster survive habitat expansion")
	var approaches:=[Vector2i(36,452),Vector2i(192,420),Vector2i(332,438)]
	var zones:=[World.SouthWilds.RIVER,World.SouthWilds.GORGE,World.SouthWilds.RIDGES]
	var count:=34
	for i in WildlifeSystem.SOUTH_HABITATS.size():
		var h:Dictionary=WildlifeSystem.SOUTH_HABITATS[i]
		var home:=WildlifeSystem.center(h)
		expect(game.world.surface_zone_at(home)==zones[i] and not game.world.collides(home.x,home.y,12),"walkable habitat in its southern region "+h.id)
		for site in World.SouthWilds.SITES:
			if site.kind=="camp":
				var camp:=TerrainLayers.center(site.pos)
				expect(ecology.is_safe_area(camp) and home.distance_to(camp)>h.radius+260,"camp beyond pursuit range "+h.id+" / "+site.id)
		_visit(home)
		game._update_spawn(2.1)
		expect(ecology.actors.size()==count,"no first spawn under player "+h.id)
		game.set_camera_zoom(0.65)
		_visit(home+Vector2(768,0))
		game._update_spawn(2.1)
		expect(ecology.actors.size()==count,"visible den stays vacant at wide zoom "+h.id)
		game.set_camera_zoom(1.0)
		_visit(TerrainLayers.center(approaches[i]))
		expect(not ecology.spawn_allowed(home,h),"the walkable den approach stays clear of spawns "+h.id)
		game._update_spawn(2.1)
		count+=int(h.capacity)
		expect(ecology.actors.size()==count and game.enemies.size()==count,"only the approached habitat fills "+h.id)
		for j in int(h.capacity):
			var key:String=h.id+":"+str(j)
			var actor:Enemy=ecology.actors.get(key)
			expect(actor!=null and actor.kind==["deer","bear","green_wolf"][i] and actor.is_monster==(i==2) and actor.is_animal!=(i==2),"resident species and category "+key)
			if actor==null: continue
			var pos:=actor.position
			expect(pos.distance_to(home)<=h.radius and not ecology.is_safe_area(pos) and not game.fog.can_see(pos),"safe offscreen spawn in den "+key)
			var extent:=Vector2.ONE*float(WildlifeSystem.SPECIES[actor.kind].radius)
			var lo:=TerrainLayers.cell_at(pos-extent)
			var hi:=TerrainLayers.cell_at(pos+extent)
			for y in range(lo.y,hi.y+1):
				for x in range(lo.x,hi.x+1):
					expect(not game.world.road_tiles.has(GameData.surface_index(x,y)) and not game.world.is_solid_tile(game.world.tile_at(x,y)),"adult footprint clear of roads, water and obstacles "+key)
		print("SOUTH WILDLIFE ",h.id," at ",h.tile," residents=",ecology.actors.size())
	if not ecology.actors.has("sancha_wolf:1") or not ecology.actors.has("baigu_bear:0"): return
	var wolf:Enemy=ecology.actors["sancha_wolf:1"]
	wolf.cultivation_seconds=240
	wolf.refresh_growth()
	wolf.hp=51
	var saved_pos:=wolf.position
	game.kill_enemy(ecology.actors["baigu_bear:0"])
	expect(game._load_save(),"load southern wildlife from character save")
	wolf=ecology.actors.get("sancha_wolf:1")
	expect(wolf!=null and wolf.hp==51 and wolf.cultivation_seconds==240 and wolf.position.is_equal_approx(saved_pos),"southern monster injury, cultivation and location persist")
	var bear_key:="baigu_bear:0"
	expect(not ecology.actors.has(bear_key) and ecology.slots[bear_key].cooldown==480 and ecology.slots[bear_key].generation==1,"bear death and cooldown persist")
	_visit(WildlifeSystem.center(WildlifeSystem.habitat_for("baigu_bear")))
	game._update_spawn(481)
	expect(not ecology.actors.has(bear_key) and ecology.slots[bear_key].cooldown==0,"waiting on the bear den blocks replacement")
	_visit(TerrainLayers.center(approaches[1]))
	game._update_spawn(2.1)
	expect(ecology.actors.has(bear_key) and ecology.actors[bear_key].age_seconds==0 and ecology.actors.size()==42,"bear replenishes as a juvenile, no duplicates after all cooldowns")

func _check_tracks() -> void:
	var ecology:WildlifeSystem=game.wildlife
	var tracks:=ecology.tracks
	var world:World=game.world
	var player:Player=game.player
	# 用原专项已自然补齐的住兽定点拍摄，保留真实迷雾和地表，不预设标点或移动兽群。
	player.reset_stats_for_rank(0)
	player.captured.clear()
	game.clear_waypoint(false)
	game.logs.clear()
	game.last_action_message=""
	game.set_camera_zoom(1.5)
	game.get_viewport().warp_mouse(game.hud.map_hitbox.get_global_rect().get_center())
	var before:=ecology.save_data()
	var seed_before:=ecology.rng.state
	var views:=[Vector2(0,-86),Vector2(0,-84),Vector2(10,14)]
	for i in WildlifeSystem.SOUTH_HABITATS.size():
		var h:Dictionary=WildlifeSystem.SOUTH_HABITATS[i]
		var home:=WildlifeSystem.center(h)
		_visit(home+views[i])
		game.last_zone=world.zone_at(player.position)
		game.zone_banner_text=world.zone_name(game.last_zone)
		game.zone_banner_time=1.8
		game.fog.reveal(player.position,game.fog.radius_world())
		await game.get_tree().process_frame
		await RenderingServer.frame_post_draw
		var path:Array=WildlifeTracks.TRAILS[h.id]
		expect(tracks.is_visible_in_tree() and tracks.habitat_id==h.id and tracks.shown==(1<<path.size())-1,"complete visible trail beside den "+h.id+" mask="+str(tracks.shown))
		for offset:Vector2 in path:
			var point:=home+offset
			var cell:=TerrainLayers.cell_at(point)
			expect(game.fog.can_see(point) and not world.road_tiles.has(GameData.surface_index(cell.x,cell.y)) and not world.collides(point.x,point.y,15),"visible, walkable and off-road "+h.id+" "+str(cell))
		var shot:String="res://shot_tracks_"+h.id+".png"
		expect(game.get_viewport().get_texture().get_image().save_png(shot)==OK,"capture surface tracks "+h.id)
		print("SOUTH TRACKS ",h.id," mask=",tracks.shown," shot=",shot)
	expect(ecology.rng.state==seed_before and ecology.save_data()==before and game.waypoint==Vector2.ZERO and player.rank==0,"clues leave ecology, RNG, progression and waypoint untouched")

	var wolf_home:=WildlifeSystem.center(WildlifeSystem.habitat_for("sancha_wolf"))
	var full_mask:=tracks.shown
	game.change_layer(1,TerrainLayers.ENTRANCES[0].landing,false)
	await RenderingServer.frame_post_draw
	expect(not tracks.is_visible_in_tree() and tracks.shown==0,"no stale surface tracks underground")
	game.change_layer(0,wolf_home+views[2],false)
	await RenderingServer.frame_post_draw
	expect(tracks.is_visible_in_tree() and tracks.shown==full_mask,"surface trail restored once on return")
	expect(not tracks._ground(wolf_home+Vector2(-30,48)),"reject even a partial overlap with the den approach")
	_visit(wolf_home+Vector2(32,224))
	await RenderingServer.frame_post_draw
	var behind_trees:Vector2=wolf_home+WildlifeTracks.TRAILS.sancha_wolf[-1]
	expect(game.fog.can_see(behind_trees) and not world.attack_clear(player.position,behind_trees) and (tracks.shown & (1<<5))==0,"forest occludes tracks inside the fog radius")
	game.set_camera_zoom(0.65)
	_visit(wolf_home+Vector2(0,560))
	await RenderingServer.frame_post_draw
	expect(not tracks.visible and tracks.shown==0,"zooming out never reveals tracks beyond sight")

	var home:=WildlifeSystem.center(WildlifeSystem.habitat_for("baigu_bear"))
	_visit(home+Vector2(0,-360))
	await RenderingServer.frame_post_draw
	var seen:=tracks.shown
	player.body.apply_hit("eye_l",100)
	await RenderingServer.frame_post_draw
	expect(seen!=0 and tracks.shown!=0 and tracks.shown!=seen and (tracks.shown & ~seen)==0,"injured vision clips individual prints even on explored land")
	player.body.reset_full()
	_visit(home+views[1])
	await RenderingServer.frame_post_draw
	var first:Vector2=home+WildlifeTracks.TRAILS.baigu_bear[0]
	var cell:=TerrainLayers.cell_at(first)
	var result:=world.blocks.hit(cell,0,100)
	await RenderingServer.frame_post_draw
	expect(result.get("destroyed",false) and tracks.shown!=0 and (tracks.shown & 1)==0,"digging removes only affected prints without moving the trail")
	var bear:Enemy=ecology.actors["baigu_bear:0"]
	var other:Enemy=ecology.actors["baigu_bear:1"]
	var saved_pos:=bear.position
	bear.position=home+Vector2(650,0)
	game.kill_enemy(other)
	await RenderingServer.frame_post_draw
	expect(not tracks.visible,"a distant survivor and a fading corpse do not mark the den")
	bear.position=saved_pos
	await RenderingServer.frame_post_draw
	expect(tracks.visible,"returning resident restores local clues")
	game.kill_enemy(bear)
	await RenderingServer.frame_post_draw
	expect(not tracks.visible and tracks.shown==0,"last death clears the trail during cooldown")
	expect(game._load_save(),"reload emptied den and dug ground")
	await RenderingServer.frame_post_draw
	expect(ecology.tracks==tracks and not tracks.visible and world.blocks.floor_hp(cell,0)==0,"reloading reuses the renderer without phantom residents")

func _check_mark(gui: CanonTests, index: int, id: String) -> void:
	var ui:MiniMapUI=game.minimap_ui
	await game.get_tree().process_frame
	var row:HBoxContainer=ui.wildlife_rows.get_child(index)
	var button:Button=row.get_child(1).get_child(-1)
	ui.wildlife_view.ensure_control_visible(button)
	await RenderingServer.frame_post_draw
	expect(game.get_viewport().get_texture().get_image().save_png("res://shot_wildlife_"+id+".png")==OK,"capture habitat card "+id)
	await gui.click(button)
	var h:=WildlifeSystem.habitat_for(id)
	expect(game.waypoint_name==h.name and game.waypoint==WildlifeSystem.center(h) and game.waypoint_layer==0,"southern bestiary button marks surface destination "+id)

func _check_ui() -> void:
	var gui:=CanonTests.new()
	gui.game=game
	await gui.key(KEY_M)
	expect(game.journal.visible and game.journal.active_page=="map","M opens actual journal")
	game.minimap_ui.set_mode("wildlife")
	await game.get_tree().process_frame
	expect(game.minimap_ui.wildlife_view.visible and game.minimap_ui.wildlife_rows.get_child_count()==32,"bestiary exposes twelve original and twenty regional animal habitat cards")
	var first:HBoxContainer=game.minimap_ui.wildlife_rows.get_child(0)
	var details:VBoxContainer=first.get_child(1)
	var button:Button=details.get_child(details.get_child_count()-1)
	await gui.click(button)
	expect(game.waypoint_name=="山林兔窝" and game.waypoint==WildlifeSystem.center(WildlifeSystem.HABITATS[0]),"actual habitat button sets walking destination")
	await _check_mark(gui,10,"huanglong_deer")
	await _check_mark(gui,11,"baigu_bear")
	game.minimap_ui.set_mode("beasts")
	expect(game.minimap_ui.wildlife_rows.get_child_count()==9,"four original and five regional monster habitats on separate page")
	await _check_mark(gui,3,"sancha_wolf")
	await gui.key(KEY_ESCAPE)
	expect(not game.journal.visible and not game.paused,"bestiary closes back to play")
