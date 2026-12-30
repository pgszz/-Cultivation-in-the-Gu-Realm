extends RefCounted

var game: Node
var ui: DevConsole
var test:=CanonTests.new()

func shot(name: String) -> void:
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var viewport:=game.get_viewport()
	var bounds:Rect2=viewport.get_visible_rect().grow(1)
	test.expect(bounds.encloses(ui.panel.get_global_rect()),"panel in viewport "+name)
	if ui.is_open():
		for control in [ui.entry,ui.output,ui.status,ui.results,ui.apply_button,ui.guard_button]:
			if control.is_visible_in_tree():
				test.expect(ui.panel.get_global_rect().encloses(control.get_global_rect()),"visible control "+control.name)
	test.expect(viewport.get_texture().get_image().save_png("res://shot_console_"+name+".png")==OK,"screenshot "+name)

func submit(line: String) -> void:
	ui.entry.grab_focus()
	ui.entry.text=line
	await test.key(KEY_ENTER)

func run(main: Node) -> void:
	game=main
	test.game=game
	ui=game.dev_console
	var tree:=game.get_tree()
	if tree.has_meta("console_reload"):
		var state:Dictionary=tree.get_meta("console_reload")
		tree.remove_meta("console_reload")
		test.checked=state.checked
		test.failures.assign(state.failures)
		test.expect(not ui.is_open() and not game.in_debug_sandbox() and not game.start_screen.start_button.disabled,"sandbox ends on return to roster")
		game.start_game(state.id)
		test.expect(game.started and game.player.rank==0 and game.player.crystals==state.stones,"reopen checkpoint")
		test.expect(game.get_node("/root/Gus").owned_gus.is_empty() and game.get_node("/root/Hunger").gu_data.is_empty() and game.get_node("/root/Inv").get_item_count("bandage")==3,"autoload state restored")
		test.expect(game.save_game(),"normal writes after sandbox")
		print("CONSOLETEST checked=%d failures=%s"%[test.checked,str(test.failures)])
		tree.quit(0 if test.failures.is_empty() else 1)
		return
	await test.key(KEY_F12)
	test.expect(not ui.is_open(),"no console on roster")
	game.start_game()
	var p:Player=game.player
	var inv:Inventory=game.get_node("/root/Inv")
	var gus:GuManager=game.get_node("/root/Gus")
	var hunger:HungerSystem=game.get_node("/root/Hunger")
	var id:String=game.character_id
	var potential:=p.aperture.potential
	await test.key(KEY_F12)
	test.expect(ui.is_open() and game.paused and ui.entry.has_focus(),"F12 and focus")
	var clock:float=game.play_time
	var zoom:float=game.zoom_level
	await tree.create_timer(1.25).timeout
	await shot("readonly")
	await test.pointer(Vector2(1,1),MOUSE_BUTTON_LEFT)
	await test.pointer(Vector2(2,2),MOUSE_BUTTON_WHEEL_UP)
	await test.key(KEY_J)
	await test.key(KEY_I)
	test.expect(game.paused and not game.journal.visible and game.zoom_level==zoom and not game._world_attack_held and p.atk_cd==0,"modal input")
	await submit("stats")
	test.expect(ui.history.back()=="stats" and ui.records.back().kind=="结果","Enter executes query")
	ui.entry.text="dra"
	await test.key(KEY_UP)
	test.expect(ui.entry.text=="stats","history back")
	await test.key(KEY_DOWN)
	test.expect(ui.entry.text=="dra","restore draft")
	ui.entry.text="gu moon_b"
	await test.key(KEY_TAB)
	test.expect(ui.entry.text=="gu moon_blade" and not game.journal.visible,"Tab completes ID without opening journal")
	ui.entry.clear()
	test.expect(game.play_time==clock,"frozen clock")
	await test.key(KEY_ESCAPE)
	test.expect(not game.paused and not ui.is_open(),"close restores play")
	await test.key(KEY_ESCAPE)
	var menu:VBoxContainer=game.pause_layer.get_meta("vbox")
	await test.click(menu.get_node("DevConsoleButton"))
	test.expect(ui.is_open() and not game.pause_layer.visible,"pause menu opens console")
	await test.key(KEY_QUOTELEFT)
	test.expect(game.pause_layer.visible and game.paused,"restore pause menu")
	await test.key(KEY_ESCAPE)
	game.open_journal("character")
	await test.key(KEY_F12)
	test.expect(not ui.is_open() and game.journal.visible,"no takeover from journal")
	game.journal.close()
	await test.key(KEY_QUOTELEFT)
	var cmd:=ui.commands
	test.expect(cmd.catalog.entries.gu.size()==GameData.GU.size() and cmd.catalog.entries.spawn.size()==WildlifeSystem.SPECIES.size(),"complete gu and animal lists")
	test.expect(cmd.catalog.entries.give.size()==Inventory.ITEM_INFO.size()+FoodSystem.GRAINS.size(),"all inventory and food")
	for site in World.EXPLORATION_SITES:
		test.expect(cmd.catalog.entries.goto.has(site.id) and cmd.catalog.entries.goto[site.id].pos==TerrainLayers.center(site.pos),"map index "+site.id)
	for line in ["help","stats","body","near","where","bag","owned","perf","hud on","hud off"]:
		test.expect(cmd.run(line).ok,"query "+line)
	for line in ["heal","give bandage 1","rank 1 1","speed 2","guard on","tp 0 20 20","spawn bear","gu moon_blade"]:
		test.expect(not cmd.run(line).ok,"read-only "+line)
	test.expect(p.rank==0 and inv.get_item_count("bandage")==3 and not cmd.guard and Engine.time_scale==1,"read-only state")
	game.character_id="invalid"
	await test.click(ui.enter_button)
	test.expect(not cmd.sandbox and ui.records.back().kind=="错误","failed save prevents sandbox")
	game.logs.clear()
	game.character_id=id
	p.crystals+=7
	await test.click(ui.enter_button)
	var saved:=FileAccess.get_file_as_string(game.SAVE_PATH)
	var snapshot:Dictionary=game.character_saves.load_character(id)
	test.expect(cmd.sandbox and snapshot.crystals==p.crystals and snapshot.rank==0,"checkpoint saved before edits")
	ui.execute("clear")
	for line in ["gu hope_gu","gu moon_blade","rank 0 1","rank 6 1","rank 5 5","give bad 1","give bandage -1","give bandage 99.5","give bandage 99999999999999999999999","give bandage 990","guard maybe","speed 0","speed inf","tp 1 128 0","tp 1 0 -1","tp 0 -99999 0","tp 0 1.5 0","tp 8 1 1","spawn dragon","unknown","heal extra"]:
		test.expect(not cmd.run(line).ok,"reject "+line)
	test.expect(gus.owned_gus.is_empty() and inv.get_item_count("bandage")==3 and p.rank==0,"invalid commands atomic")
	await submit("rank 5 4")
	test.expect(p.aperture.at_limit() and p.aperture.potential==potential and p.yuan==potential and p.captured.size()==1,"rank cap and one awakening")
	test.expect(not cmd.run("wall 100").ok,"no progress at cap")
	await submit("rank 1 2")
	test.expect(p.rank==1 and ui.stage_select.selected==1 and cmd.run("wall 95").ok and p.xiuwei==95,"wall by realm")
	await test.click(ui.tabs["gu"])
	ui.search.text="月光"
	ui.search.text_changed.emit("月光")
	await test.click(ui.apply_button)
	test.expect(gus.owned_gus.size()==1 and p.vital_gu_id==p.skill_slots[0] and hunger.gu_data.has(p.vital_gu_id),"refined UI and vital identity")
	await test.click(ui.alternate)
	test.expect(p.captured.size()==2 and p.captured.back().id=="moon_blade","captured UI")
	await submit("gu 月光蛊")
	test.expect(p.skill_slots[1]!="" and p.skill_slots[0]!=p.skill_slots[1],"distinct instances")
	ui._filter_items("")
	ui.search.text=""
	await shot("catalog")
	for i in 8: cmd.run("gu jiu_chong")
	test.expect(p.gu_bar.page_count()==2 and p.owned.size()==10 and hunger.gu_data.size()==10,"reserve page and hunger")
	hunger.update(100)
	test.expect(cmd.run("feed").ok and hunger.get_hunger(p.vital_gu_id)==100,"feed live instances")
	await test.click(ui.tabs["give"])
	ui._filter_items("绷带")
	ui.amount.value=4
	await test.click(ui.apply_button)
	test.expect(inv.get_item_count("bandage")==7 and cmd.run("give 绷带 3").ok and inv.get_item_count("bandage")==10,"item UI and Chinese name")
	test.expect(cmd.run("stones 345").ok and p.crystals==345,"set stones")
	test.expect(cmd.run("guard on").ok,"guard")
	game.damage_player(10)
	test.expect(p.hp==p.max_hp and cmd.run("guard off").ok and cmd.run("hurt 2").ok and p.hp<p.max_hp,"guard and real damage")
	p.body.apply_hit("leg_l",15)
	test.expect(cmd.run("heal").ok and p.hp==p.max_hp and p.body.part_status("leg_l")=="完好","body restore")
	p.yuan=0
	p.gu_effects.stamina=0
	p.atk_cd=2
	gus.owned_gus[0].cast_left=2
	test.expect(cmd.run("fill").ok and p.yuan==potential and p.gu_effects.stamina==100,"refill")
	test.expect(cmd.run("cooldown").ok and p.atk_cd==0 and gus.owned_gus[0].cast_left==0,"cooldowns")
	test.expect(cmd.run("goto 深岩避风台").ok and game.world.layer==2 and not cmd.run("spawn bear").ok,"deep travel and spawn rejection")
	test.expect(cmd.run("tp 1 16 18").ok and game.world.layer==1 and TerrainLayers.cell_at(p.position)==Vector2i(16,18),"cell travel")
	test.expect(cmd.run("tp 0 -1 30").ok==game.world.blocks.valid(Vector2i(-1,30),0),"signed coordinates follow surface bounds")
	test.expect(cmd.run("goto ridge_wolf").ok and game.world.on_surface(),"surface return")
	var count:int=game.enemies.size()
	var normal_slots:int=game.wildlife.slots.size()
	test.expect(cmd.run("spawn wolf").ok and game.enemies.size()==count+1,"spawn")
	var wolf:Enemy=game.enemies.back()
	game.update_enemy(wolf,0.05)
	test.expect(wolf.is_animal and wolf.growth_ratio()==1 and game.wildlife.slots.size()==normal_slots,"wildlife AI uses independent home")
	test.expect(cmd.run("near").ok and cmd.run("despawn").ok and game.enemies.size()==count,"remove only temporary creatures")
	await test.click(ui.tabs[""])
	await submit("help")
	test.expect("tp 层 X Y" in ui.output.get_parsed_text() and "rank 转数" in ui.output.get_parsed_text(),"help includes parameter descriptions")
	await test.click(ui.hud_button)
	await test.click(ui.probe_button)
	await submit("speed 0.5")
	test.expect(Engine.time_scale==0.5 and cmd.watch,"monitor and speed")
	game.save_t=12.5
	await test.key(KEY_F12)
	await shot("monitor")
	test.expect(ui.probe.visible and ui.probe.mouse_filter==Control.MOUSE_FILTER_IGNORE,"collision overlay active and click-through")
	var center:=TerrainLayers.center(ui.probe.sample_cell)
	test.expect(ui.probe.blocked==game.world.collides(center.x,center.y,p.radius,true),"probe agrees with world collision")
	test.expect(ui.monitor.get_global_rect().position.y>=game.hud.map_hitbox.get_global_rect().end.y+24,"monitor clears minimap")
	test.expect(game.get_viewport().get_visible_rect().encloses(ui.monitor.get_global_rect()),"monitor stays inside viewport after content resize")
	test.expect(ui.monitor.visible and game.save_t<12 and game._save_before_leaving() and game.save_game(),"autosave, quit, explicit save")
	test.expect(saved==FileAccess.get_file_as_string(game.SAVE_PATH),"official file unchanged")
	await test.key(KEY_F12)
	ui.execute("clear")
	test.expect(ui.records.is_empty(),"clear records")
	for i in 215: game.add_log("测试 %d"%i,Color.WHITE)
	test.expect(ui.records.size()==DevConsole.LOG_LIMIT and game.logs.size()==8,"log limits")
	game.player_death("沙盒验证")
	test.expect(not ui.is_open() and Engine.time_scale==1 and game._save_before_leaving(),"death unwinds console and speed")
	test.expect(not game.character_saves.is_dead(id) and saved==FileAccess.get_file_as_string(game.SAVE_PATH),"sandbox death never marks official file")
	test.expect(game.character_saves.load_character(id).get("rank",-1)==0,"original mortal still loadable")
	tree.set_meta("console_reload",{"checked":test.checked,"failures":test.failures,"id":id,"stones":snapshot.crystals})
	game.return_to_characters()
