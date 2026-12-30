extends "res://scripts/Main.gd"

# 仅由隔离运行器选择。正式场景及发布包都不需要测试类。
func _ready() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Gudao-QA-"):
		push_error("Run tests via tools/check_game.py in an isolated project")
		get_tree().quit(1)
		return
	await super._ready()
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1:
		get_tree().quit(1)
		return
	_run.call_deferred(args[0].trim_prefix("--"))

func _run(check:String) -> void:
	match check:
		"depthtest": await preload("res://tests/DepthTests.gd").new().run(self)
		"fiveregionstest": await preload("res://tests/FiveRegionsTests.gd").new().run(self)
		"centraltest": await preload("res://tests/CentralContinentTests.gd").new().run(self)
		"consoletest": await preload("res://tests/DevConsoleTests.gd").new().run(self)
		"journeytest": await preload("res://tests/JourneyTests.gd").new().run(self)
		"weathertest": await preload("res://tests/WeatherTests.gd").new().run(self)
		"eastseatest": await preload("res://tests/EasternSeaTests.gd").new().run(self)
		"westdeserttest": await preload("res://tests/WesternDesertTests.gd").new().run(self)
		"northplainstest": await preload("res://tests/NorthernPlainsTests.gd").new().run(self)
		"pilgrimagetest": await preload("res://tests/PilgrimageTests.gd").new().run(self)
		"southterraintest":
			var suite:=CanonTests.new()
			suite.game=self
			set_process(false)
			await suite.start_character(false)
			await SouthernBorderTests.new().run(suite)
			print("SOUTHTERRAINTEST checked=%d failures=%s"%[suite.checked,str(suite.failures)])
			get_tree().quit(0 if suite.failures.is_empty() else 1)
		"southwildstest": await preload("res://tests/SouthWildsTests.gd").new().run(self)
		"uilayouttest": await preload("res://tests/UiLayoutTests.gd").new().run(self)
		"multigutest": await preload("res://tests/MultiGuTests.gd").new().run(self)
		"droptest": await GroundDropTests.new().run(self)
		"shangtest": await ShangCityTests.new().run(self)
		"guupgradetest": await GuUpgradeTests.new().run(self)
		"adventuretest": await AdventureTests.new().run(self)
		"awakeningtest": await AwakeningTests.new().run(self)
		"terraintest": await TerrainTests.new().run(self)
		"populationtest": await PopulationTests.new().run(self)
		"inspecttest": await NpcInspectionTests.new().run(self)
		"socialtest": await NpcSocialTests.new().run(self)
		"exchangetest": await NpcExchangeTests.new().run(self)
		"arttest": await ArtAnimationTests.new().run(self)
		"appearancetest": await NpcAppearanceTests.new().run(self)
		"canonpeopletest": await CanonPeopleTests.new().run(self)
		"controltest": await ControlsSettingsTests.new().run(self)
		"charactertest": await CharacterSaveTests.new().run(self)
		"librarytest": await LibraryTests.new().run(self)
		"livingtest": await preload("res://tests/LivingTests.gd").new().run(self)
		"statustest": await PlayerStatusTests.new().run(self)
		"guvfxtest": await GuVfxTests.new().run(self)
		"utilitygutest": await UtilityGuTests.new().run(self)
		"sixtygutest": await SixtyGuTests.new().run(self)
		"hundredgutest": await HundredGuTests.new().run(self)
		"dueltest": await preload("res://tests/DuelTests.gd").new().run(self)
		"combattest": await preload("res://tests/CombatFlowTests.gd").new().run(self)
		"balancetest": await preload("res://tests/CombatBalanceTests.gd").new().run(self)
		"bodygutest": await BodyGuTests.new().run(self)
		"limbtest": await preload("res://tests/LimbTests.gd").new().run(self)
		"canontest": await CanonTests.new().run(self)
		"wildlifetest": await WildlifeTests.new().run(self)
		"ecologytest": await preload("res://tests/EcologyTests.gd").new().run(self)
		"wildlifeanimtest": await WildlifeAnimationTests.new().run(self)
		"rendertest": await RenderTests.new().run(self)
		"maptest","villagetest": await _run_routes(check)
		"zoomtest": await preload("res://tests/SurfaceZoomTests.gd").new().run(self)
		"perftest","perfscenes","weatherperf": await PerformanceTests.new().run(self,check=="perfscenes",check=="weatherperf")
		_:
			if check.begins_with("shot"):
				await _capture(check.trim_prefix("shot"))
			else:
				push_error("Unknown test "+check)
				get_tree().quit(1)

func _run_routes(check:String) -> void:
	set_process(false)
	start_game()
	var test:=CanonTests.new()
	test.game=self
	test._check_routes()
	if check=="maptest": await MapTests.new().run(test)
	else: await SettlementTests.new().run(test)
	print("%s checked=%d failures=%s"%[check.to_upper(),test.checked,str(test.failures)])
	get_tree().quit(0 if test.failures.is_empty() else 1)

func _capture(scenario:String) -> void:
	match scenario:
		"blockmountain","underground","deepcave","layermap","blockimpact":
			await TerrainTests.new().shot(self,scenario)
		"population","caravan","bandits","caravantrade","populationmotion":
			await PopulationTests.capture(self,scenario)
		"wildlifemotion": await WildlifeAnimationPreview.new().capture(self)
		"bag": await _take_shot_bag()
		"refine": await _take_shot_refine()
		"comp": await _take_shot_comp()
		"body": await _take_shot_body()
		_:
			if scenario.begins_with("item"): await _take_shot_bag(scenario.trim_prefix("item"))
			else: await _take_polish_shot(scenario)

func spawn_enemy(id: String, pos: Vector2) -> Enemy:
	var e := Enemy.new()
	e.setup(id)
	e.position = pos
	enemies_root.add_child(e)
	enemies.append(e)
	return e

func _take_shot_refine() -> void:
	start_game()
	player.captured.clear()
	for id in GameData.GU_ORDER:
		player.captured.append({"id":id,"rank":1,"quality":"normal","progress":0.0})
	player.crystals = 500
	open_refine()
	_refine_at(0)
	await get_tree().create_timer(0.7).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path("res://shot_refine.png")
	var err := img.save_png(path)
	print("SHOTREFINE path=%s err=%d refining=%s" % [path, err, str(refining)])
	get_tree().quit()

func _take_shot_bag(item_id: String = "capture:0") -> void:
	start_game()
	await get_tree().process_frame
	var inv := get_node_or_null("/root/Inv")
	inv.add_item("rabbit_meat", 2)
	inv.add_item("timber", 3)
	inv.add_item("rubble", 4)
	inv.add_item("jade", 1)
	if item_id.ends_with("_meat") or item_id=="pork_ration":
		for meat in ["deer_meat","wolf_meat","bear_meat","boar_meat","pheasant_meat"]:
			inv.add_item(meat,3)
		inv.add_item("pork_ration",1)
	open_journal("inventory")
	inventory_ui.selected_id=item_id
	inventory_ui.refresh_inventory()
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path("res://shot_bag.png" if item_id=="capture:0" else "res://shot_item%s.png"%item_id)
	var err := img.save_png(path)
	print("SHOTBAG path=%s err=%d" % [path, err])
	get_tree().quit()

func _take_shot_body() -> void:
	start_game()
	await get_tree().process_frame
	player.body.apply_hit("eye_l", 20.0, "fire")
	player.body.apply_hit("leg_l", 80.0, "none")
	player.body.apply_hit("hand_r", 20.0, "none")
	open_journal("body")
	body_ui.selected_part = "leg_l"
	body_ui.queue_redraw()
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path("res://shot_body.png")
	var err := img.save_png(path)
	print("SHOTBODY path=%s err=%d" % [path, err])
	get_tree().quit()


func _take_shot_comp() -> void:
	start_game()
	player.discovered.clear()
	for id in GameData.GU_ORDER:
		player.discovered.append(id)
	compendium_ui.refresh()
	compendium_ui.visible = true
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path("res://shot_comp.png")
	var err := img.save_png(path)
	print("SHOTCOMP path=%s err=%d" % [path, err])
	get_tree().quit()

func _take_polish_shot(scenario: String) -> void:
	if scenario != "menu":
		start_game()
		player.position=Vector2(510,1060)
		player.owned.assign(GameData.GU_ORDER)
		_sync_owned_gus()
		fog.reveal(player.position,fog.radius_world())
		_update_camera(0)
		camera.reset_smoothing()
		if scenario in ["vitals","vitalswide"]:
			# Isolated composition: a breached bay, two injured people and a wounded wolf.
			paused=true
			player.position=Vector2(512,1016)
			for person in active_npcs(): person.position=Vector2(1400,1040)
			var patrol:WorldPerson=population.actors.guyue_patrol_0
			patrol.position=Vector2(351,1066)
			patrol.hp=113
			npc.position=Vector2(598,958)
			npc.hp=46
			var wolf:Enemy=_make_host("wolf",Vector2(681,1075))
			wolf.age_seconds=wolf.data.mature
			wolf.refresh_growth()
			wolf.hp=wolf.max_hp*0.22
			enemies_root.add_child(wolf)
			enemies.append(wolf)
			target_hint=wolf
			world.destruction.hit_area(Vector2(320,876),2,780,1,"",Vector2.ZERO,-1,"house:clinic")
			world.destruction.objects["house:clinic"].visual.advance_visual(1.0)
			if scenario=="vitalswide": hud.hide()
			set_camera_zoom(0.65 if scenario=="vitalswide" else 1.25)
			_update_camera(0)
			camera.reset_smoothing()
			fog.reveal(player.position,fog.radius_world())
		if scenario=="drops":
			player.position=TerrainLayers.center(World.EXPLORATION_SITES[1].pos)
			ground_drops.place(player.position+Vector2(-46,12),{"rabbit_meat":1,"rabbit_skin":1})
			ground_drops.place(player.position+Vector2(118,-44),{"fox_pelt":1})
			fog.reveal(player.position,fog.radius_world())
			_update_camera(0)
			camera.reset_smoothing()
			paused=true
		if scenario in ["npcinspect","npcrelations","npcstatus","npcdead","npcitems","npcsell","npcloot"]:
			enter_house(World.HOUSE_DATA[1])
			var person:Npc=residents.shop
			player.position=person.position+Vector2(-55,20)
			_update_camera(0)
			camera.reset_smoothing()
			person.visible=true
			if scenario in ["npcrelations","npcstatus"]:
				person.load_data({"hp":34,"hostile":true})
			if scenario=="npcdead": person.load_data({"hp":0,"hostile":true,"dead":true})
			if scenario in ["npcitems","npcsell","npcloot"]:
				person.load_data({"hp":0 if scenario=="npcloot" else 100,"dead":scenario=="npcloot","possessions":{"items":{"bandage":3,"bamboo_wine":2,"rabbit_meat":2,"timber":6,"rubble":4},"crystals":24}})
				player.crystals=48
				get_node("/root/Inv").items={"timber":6,"rabbit_meat":3,"bandage":2,"rubble":4}
			inspect_person(person)
			if scenario=="npcrelations": npc_inspect_ui.select_tab("relations")
			if scenario in ["npcstatus","npcdead"]: npc_inspect_ui.select_tab("status")
			if scenario in ["npcitems","npcsell","npcloot"]: npc_inspect_ui.select_tab("items")
			if scenario=="npcsell": npc_inspect_ui._set_selling(true)
		if scenario=="interior": enter_house(World.HOUSE_DATA[0])
		if scenario in ["wildlife","wildlifebeasts"]:
			open_journal("map")
			minimap_ui.set_mode("beasts" if scenario=="wildlifebeasts" else "wildlife")
			if scenario=="wildlifebeasts":
				await get_tree().process_frame
				await get_tree().process_frame
				minimap_ui.wildlife_view.scroll_vertical=0
		if scenario in ["wildlifefield","wildlifecultivate"]:
			var habitat:Dictionary=WildlifeSystem.HABITATS[0 if scenario=="wildlifefield" else 7]
			var actor:Enemy=wildlife.actors.get(habitat.id+":0")
			if actor!=null:
				if actor.is_monster:
					actor.position=WildlifeSystem.center(habitat)
					actor.age_seconds=float(actor.data.mature)
					actor.cultivation_seconds=220.0
				actor.refresh_growth()
				var observer_offset:=Vector2(-340,0) if actor.is_monster else Vector2(-120,85)
				player.position=world.safe_outdoor_position(actor.position+observer_offset)
				if actor.is_monster:
					actor.calm_seconds=9.0
					wildlife.tick_life(actor,0.0)
				for resident in enemies: resident.player_pos=player.position
				target_hint=actor
				fog.reveal(player.position,fog.radius_world())
				_update_camera(0)
				camera.reset_smoothing()
			paused=true
		if scenario=="shop":
			enter_house(World.HOUSE_DATA[1])
			village_ui.show_service("shop")
		if scenario=="gushop":
			enter_house(World.HOUSE_DATA[1])
			village_ui.show_service("shop")
			await get_tree().process_frame
			await get_tree().process_frame
			village_ui.action_scroll.ensure_control_visible(village_ui.gu_buttons.black_boar)
		if scenario=="gutraining":
			player.boar_cultivation.progress=0.3
			player.boar_cultivation.daily_used=15
			open_journal("character")
		if scenario=="guwave2shop":
			enter_house(World.HOUSE_DATA[1])
			village_ui.show_service("shop")
			village_ui.shop_filter.select(1)
			village_ui._filter_shop()
			await get_tree().process_frame
			await get_tree().process_frame
			village_ui.action_scroll.ensure_control_visible(village_ui.gu_buttons.dragon_cricket)
		if scenario=="guwave2food":
			enter_house(World.HOUSE_DATA[1])
			village_ui.show_service("shop")
			village_ui.shop_filter.select(2)
			village_ui._filter_shop()
			await get_tree().process_frame
			await get_tree().process_frame
			village_ui.action_scroll.ensure_control_visible(village_ui.supply_buttons.dragon_cricket_care)
		if scenario in ["guwave2","gudefense","gucricket"]:
			player.discovered.assign(GameData.GU_ORDER)
			compendium_ui.refresh()
			if scenario=="gudefense":
				compendium_ui.category.select(2)
				compendium_ui._apply_filter()
			var chosen:String={"guwave2":"brute_longhorn","gudefense":"copper_skin","gucricket":"dragon_cricket"}[scenario]
			compendium_ui._show_detail(chosen)
			compendium_ui.show()
			await get_tree().process_frame
			await get_tree().process_frame
			compendium_ui.list_scroll.ensure_control_visible(compendium_ui._buttons[chosen])
			paused=true
		if scenario=="gucombat":
			for gu in get_node("/root/Gus").owned_gus:
				if gu.template_id in ["iron_skin","brute_longhorn","yellow_camel"]:
					var slot:int=["iron_skin","brute_longhorn","yellow_camel"].find(gu.template_id)
					equip_gu(gu.id,slot)
					gu.cast_left=0
					cast_skill(slot)
			paused=true
		if scenario=="commissions":
			enter_house(World.HOUSE_DATA[1])
			get_node("/root/Inv").add_item("timber",6)
			commissions.accept("timber",self)
			village_ui.show_commissions()
		if scenario in ["camp","notes"]:
			var site:Dictionary=World.EXPLORATION_SITES[5]
			player.position=Vector2(site.pos)*32+Vector2(16,16)
			fog.reveal(player.position,fog.radius_world())
			_update_camera(0)
			camera.reset_smoothing()
			if scenario=="camp":
				player.body.apply_hit("hand_l",10)
				_try_poi_interact()
			else:
				for i in [0,1,5,8]: visited_sites[World.EXPLORATION_SITES[i].id]=true
				claimed_camps[site.id]=true
				open_journal("map")
				minimap_ui.set_mode("notes")
		if scenario in ["gujade","guliquor","gulight","guwhite","gublack"]:
			player.discovered.assign(GameData.GU_ORDER)
			compendium_ui.refresh()
			compendium_ui._show_detail({"gujade":"jade_skin","guliquor":"jiu_chong","gulight":"little_light","guwhite":"white_boar","gublack":"black_boar"}[scenario])
			compendium_ui.show()
			paused=true
		if scenario=="journal":
			player.body.apply_hit("leg_l",30)
			player.body.apply_hit("eye_l",20)
			open_journal("body")
			body_ui.select_part("leg_l")
		if scenario=="map": open_journal("map")
		if scenario=="atlasfull":
			fog.reveal(TerrainLayers.bounds(0).get_center(),TerrainLayers.extent(0).length())
			open_journal("map")
			minimap_ui.atlas.fit_world()
		if scenario=="mapzoom":
			fog.reveal(TerrainLayers.bounds(0).get_center(),TerrainLayers.extent(0).length())
			set_waypoint(Vector2(274,104)*32+Vector2(16,16),"云溪长桥",false)
			open_journal("map")
			minimap_ui.atlas.focus_position(waypoint)
		if scenario in ["baivillage","xiongvillage","baidistrict","xiongdistrict","villagedirections","villagemap"]:
			var house:Dictionary=World.HOUSE_DATA[6 if scenario in ["xiongvillage","xiongdistrict"] else 5]
			player.position=house.pos+Vector2(0,160)
			set_waypoint(house.pos+Vector2(0,40),house.name,false)
			if scenario in ["baidistrict","xiongdistrict"]:
				zoom_level=minf(0.46,(get_viewport_rect().size.y-96)/1536.0) # Whole-district review fixture.
				fog.reveal(player.position,1400)
				fog.set_process(false)
				fog.hide() # Overview fixture only; gameplay retains normal sight.
				hud.hide()
			_update_camera(0)
			camera.reset_smoothing()
			fog.reveal(player.position,fog.radius_world())
			if scenario=="villagedirections": village_ui.show_directions("bai","白家守寨人")
			if scenario=="villagemap":
				fog.reveal(player.position,1800)
				open_journal("map")
				minimap_ui.atlas.zoom=8
				minimap_ui.atlas.focus_position(player.position)
			paused=true
		if scenario in ["baishop","xiongclinic","clanspring"]:
			var house_id:String={"baishop":"bai_shop","xiongclinic":"xiong_clinic","clanspring":"bai_spring"}[scenario]
			enter_house(SettlementData.building(house_id))
			if scenario!="clanspring": village_ui.show_service(house_id)
			paused=true
		if scenario in ["mapguide","maparrival","mapexit","mapfrontier"]:
			set_waypoint(Vector2(302,142)*32+Vector2(16,16),"远岭驿棚",false)
			if scenario=="maparrival": player.position=waypoint+Vector2(0,35)
			elif scenario=="mapexit": enter_house(World.HOUSE_DATA[2])
			elif scenario=="mapfrontier": player.position=Vector2(274,104)*32+Vector2(16,45)
			_update_camera(0)
			camera.reset_smoothing()
			fog.reveal(player.position,fog.radius_world())
			paused=true
		if scenario=="exploration":
			player.position=Vector2(World.EXPLORATION_SITES[5].pos)*32+Vector2(16,70)
			_update_camera(0)
			camera.reset_smoothing()
			fog.reveal(player.position,fog.radius_world())
			paused=true
		if scenario=="minimal":
			hud.minimal=true
			paused=true
		if scenario=="character": open_journal("character")
		if scenario=="elements": open_journal("elements")
		if scenario=="aperture":
			player.aperture.essence=24
			player.aperture.refined_essence=5
			player.aperture.wall_progress=36
			open_journal("aperture")
		if scenario=="worldmap":
			open_journal("map")
			minimap_ui.show_world()
		if scenario=="fog":
			player.body.apply_hit("eye_l",100)
			paused=true
		if scenario=="meditation":
			enter_house(World.HOUSE_DATA[2])
			toggle_meditation()
			_update_meditation(15)
			paused=true
		if scenario in ["destruction","repair"]:
			var home_pos:Vector2=World.HOUSE_DATA[2].pos
			strike_world(home_pos+Vector2(0,-20),2,9999,"none",Vector2.ZERO,-1,false)
			player.position=home_pos+Vector2(0,54)
			_update_camera(0)
			camera.reset_smoothing()
			fog.reveal(player.position,fog.radius_world())
			if scenario=="repair":
				get_node("/root/Inv").add_item("timber",20)
				get_node("/root/Inv").add_item("rubble",20)
				village_ui.show_destruction("house:home")
			paused=true
		if scenario=="damageinterior":
			enter_house(World.HOUSE_DATA[2])
			strike_world(HouseInterior.ORIGIN+Vector2(190,100),1,9999,"none",Vector2.ZERO,-1,false)
			strike_world(HouseInterior.ORIGIN+Vector2(180,-100),1,45,"none",Vector2.ZERO,-1,false)
			strike_world(HouseInterior.ORIGIN+Vector2(-346,0),1,310,"none",Vector2.ZERO,-1,false)
			paused=true
		if scenario=="reaction": open_journal("elements")
		if scenario=="waterfall":
			player.position=Vector2(1094,390)
			_update_camera(0)
			camera.reset_smoothing()
			fog.reveal(player.position,fog.radius_world())
			paused=true
		if scenario=="cave":
			enter_house(World.HOUSE_DATA[7])
			paused=true
		if scenario=="occlusion":
			player.position=World.HOUSE_DATA[2].pos+Vector2(0,-100)
			_update_camera(0)
			camera.reset_smoothing()
		if scenario in ["village","interior","occlusion"]: paused=true
	await get_tree().create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path("res://shot_%s.png" % scenario)
	var err := img.save_png(path)
	print("POLISHSHOT scenario=%s err=%d path=%s" % [scenario,err,path])
	get_tree().quit(0 if err==OK else 1)
