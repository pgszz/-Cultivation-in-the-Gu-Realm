class_name CharacterSaveTests
extends RefCounted

const STATE := "user://character_test_state.json"
var game: Node
var test := CanonTests.new()
var state := {}

func write(path: String, data: Variant) -> void:
	var file:=FileAccess.open(path,FileAccess.WRITE)
	file.store_string(data if data is String else JSON.stringify(data))
	file.close()

func next(phase: int) -> void:
	state.phase=phase
	state.checked=test.checked
	state.failures=test.failures
	write(STATE,state)

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	test.expect(game.get_viewport().get_texture().get_image().save_png("res://shot_characters_"+name+".png")==OK,"saved character screen "+name)

func create(title: String) -> String:
	var screen:StartScreen=game.start_screen
	await test.click(screen.create_button)
	test.expect(screen.new_overlay.visible,"new character dialog opens")
	screen.name_input.text=title
	await test.click(screen.create_confirm)
	test.expect(not screen.new_overlay.visible and screen.identity.text==title,"GUI creates and selects "+title)
	return screen.selected_id

func watch_loading(screen:StartScreen,kind:String) -> void:
	var loading:=screen.loading
	var paints:Array[float]=[]
	var stages:Dictionary={}
	var sampled:=func():
		if loading.visible:
			paints.append(loading.elapsed)
			stages[loading.detail.text]=true
	loading.draw.connect(sampled)
	for code in [KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE,KEY_O,KEY_TAB]:
		for press in [1,2,0]:
			var key:=InputEventKey.new()
			key.keycode=code
			key.pressed=press!=0
			key.echo=press==2
			game.get_viewport().push_input(key,true)
	test.expect(loading.visible and loading.has_focus() and not game.settings_ui.visible and not game.running,"loading owns input including held Enter, Esc, Tab and settings during "+kind)
	await shot("loading_"+kind)
	if loading.visible: await loading.finished
	loading.draw.disconnect(sampled)
	test.expect(paints.size()>=2 and paints.back()>paints.front(),"loading moon advances across rendered frames during "+kind)
	if kind=="restore":
		test.expect(stages.has("正在恢复山川与地貌") and stages.has("正在铺设山路与商道"),"old save redraws both terrain and navigation steps")
	await game.get_tree().process_frame

func loading_checks(screen:StartScreen,repo:CharacterSaves) -> void:
	# 在同一帧重复提交，覆盖双击、回车连发和加载中的返回操作。
	await test.click(screen.create_button)
	screen.name_input.text="过场校验"
	screen.create_confirm.pressed.emit()
	screen.name_input.text="重复请求"
	screen.create_confirm.pressed.emit()
	test.expect(screen.loading.visible and not game.running,"creation immediately owns input")
	await watch_loading(screen,"create")
	test.expect(repo.entries().size()==1 and screen.identity.text=="过场校验","only the first creation is committed")
	var id:=screen.selected_id
	var original:=FileAccess.get_file_as_string(repo.path_for(id))
	write(repo.path_for(id),"{broken")
	await test.click(screen.start_button)
	test.expect(not game.started and screen.start_button.disabled and not screen.loading.visible and "损坏" in screen.note.text,"load failure refreshes stale roster and keeps error text")
	write(repo.path_for(id),original)
	screen.refresh()
	await test.click(screen.delete_button)
	DirAccess.make_dir_recursive_absolute(repo.directory.path_join(id+".deleted"))
	await test.click(screen.delete_confirm)
	test.expect(screen.delete_overlay.visible and not screen.loading.visible and screen.delete_cancel.has_focus() and repo.entries().size()==1,"failed deletion preserves selection and retry dialog")
	DirAccess.remove_absolute(repo.directory.path_join(id+".deleted"))
	screen.delete_confirm.pressed.emit()
	screen.delete_confirm.pressed.emit()
	test.expect(screen.loading.visible,"deletion owns input")
	await watch_loading(screen,"delete")
	test.expect(repo.entries().is_empty() and not screen.delete_overlay.visible,"delete retry clears only the requested character")

func journey_death_checks(repo: CharacterSaves, id: String, snapshot: Dictionary) -> void:
	var data:=snapshot.duplicate(true)
	data.erase("timeline")
	data.erase("population")
	test.expect(repo.save_character(id,data) and not repo.load_character(id).is_empty(),"older character without timeline or population remains playable")
	var journey:=MountainJourney.new()
	journey.game=game
	journey.stage=5
	journey.clock=journey.due(5)
	journey.duel="clash"
	journey.records.resize(6)
	journey.records.fill("山闻")
	data.timeline=journey.save_data()
	data.timeline.erase("tide") # 旧版纪事档还没有山口战报。
	data.timeline.erase("walls")
	data.population={"people":{}}
	var before:=FileAccess.get_file_as_string(repo.path_for(id))
	test.expect(not repo.save_character(id,data) and FileAccess.get_file_as_string(repo.path_for(id))==before,"missing Qing Shu death cannot overwrite a good save")
	data.population.people[MountainJourney.SHU]={"dead":true,"hp":0}
	test.expect(repo.save_character(id,data),"wood charm death is valid before a conclusion")
	journey.stage=9
	journey.clock=journey.due(9)
	journey.records.resize(10)
	journey.records.fill("山闻")
	journey.center=MountainJourney.EAST
	data.population.people[MountainJourney.BAI]={"dead":true,"hp":0}
	for ending in ["ice","quiet"]:
		journey.outcome=ending
		data.timeline=journey.save_data()
		data.timeline.erase("tide")
		data.timeline.erase("walls")
		test.expect(repo.save_character(id,data) and repo.entries()[0].status=="alive","recorded deaths preserve the playable character in "+ending)
		var complete:=repo.load_character(id)
		if not complete.has("population"): return
		for missing in [MountainJourney.SHU,MountainJourney.BAI]:
			var partial:=complete.duplicate(true)
			partial.population.people.erase(missing)
			write(repo.path_for(id),partial)
			test.expect(repo.entries()[0].status=="corrupt" and repo.load_character(id).is_empty(),"roster and load reject missing "+missing+" in "+ending)
		var reset:=complete.duplicate(true)
		reset.fresh=true
		write(repo.path_for(id),reset)
		test.expect(repo.entries()[0].status=="corrupt" and repo.load_character(id).is_empty(),"an existing conclusion cannot load as a fresh character")
		write(repo.path_for(id),complete)
	for invalid in [{"dead":false,"hp":100},{"dead":true,"hp":100},{"dead":"true","hp":0},{"dead":true,"hp":[]}]:
		data.population.people[MountainJourney.BAI]=invalid
		test.expect(not repo.save_character(id,data),"reject inconsistent Bai death "+str(invalid))

func periodic_checks(snapshot:Dictionary) -> void:
	var repo:=CharacterSaves.new("user://periodic_unit")
	var id:=repo.create_character("行路人")
	var live:=snapshot.duplicate(true)
	live.inventory.timber=32
	test.expect(repo.save_character(id,live),"initial live profile for periodic save")
	live.inventory.timber=47
	test.expect(repo.begin_periodic(id,live) and repo._encoder.is_started(),"periodic encoding runs on a private copy")
	live.inventory.timber=66
	test.expect(repo.finish_periodic() and repo.load_character(id).inventory.timber==47,"worker cannot see later inventory changes")
	test.expect(repo.begin_periodic(id,live),"start a periodic save before a transaction")
	live.inventory.timber=81
	test.expect(repo.save_character(id,live) and repo.finish_periodic() and repo.load_character(id).inventory.timber==81,"a late periodic result never replaces a newer transaction")
	var file:=repo.path_for(id)
	var original:=FileAccess.get_file_as_string(file)
	test.expect(repo.begin_periodic(id,live),"start a periodic save before an external change")
	write(file,"{broken")
	test.expect(not repo.finish_periodic() and FileAccess.get_file_as_string(file)=="{broken","periodic commit rechecks the original file")
	write(file,original)
	test.expect(repo.begin_periodic(id,live),"start a periodic save before a write failure")
	DirAccess.make_dir_recursive_absolute(file+".tmp")
	test.expect(not repo.finish_periodic() and FileAccess.get_file_as_string(file)==original,"failed periodic write preserves the last valid file")
	DirAccess.remove_absolute(file+".tmp")
	test.expect(not repo.begin_periodic(id,{"version":8}) and FileAccess.get_file_as_string(file)==original,"reject incomplete data before encoding")
	test.expect(repo.begin_periodic(id,live) and repo.mark_dead(id,live,"测试") and repo.finish_periodic() and repo.is_dead(id) and repo._read(file).hp==0,"death takes precedence over a pending autosave")
	var next_id:=repo.create_character("远行人")
	test.expect(repo.save_character(next_id,live) and repo.begin_periodic(next_id,live) and repo.delete_character(next_id) and repo.finish_periodic() and not FileAccess.file_exists(repo.path_for(next_id)),"delete cannot be undone by a late autosave")

func repository_checks() -> void:
	var repo:=CharacterSaves.new("user://character_unit")
	var snapshot:Dictionary=game._snapshot()
	periodic_checks(snapshot)
	for title in ["","  ","../bad","方[源]","abcdefghijklmnopq"]:
		test.expect(repo.create_character(title).is_empty(),"reject invalid name "+title)
	var id:=repo.create_character("独立存档")
	test.expect(not id.is_empty(),"create independent repository profile")
	test.expect(repo.create_character("独立存档").is_empty(),"duplicate names rejected")
	test.expect(repo.path_for("../../canon_save").is_empty() and repo.load_character("../../canon_save").is_empty(),"path traversal rejected")
	for row in [[0,3,0,0],[3,2,3,2],[99,12,5,3]]:
		var mismatch:=snapshot.duplicate(true)
		mismatch.rank=8
		mismatch.aperture.rank=row[0]
		mismatch.aperture.stage=row[1]
		test.expect(repo.save_character(id,mismatch),"test independent character rank metadata "+str(row[0]))
		var card:=repo.entries()[0]
		var loaded:=ApertureState.new()
		loaded.load_data(repo.load_character(id).aperture)
		test.expect(card.rank==row[2] and card.stage==row[3] and card.rank==loaded.rank and card.stage==loaded.stage,"roster uses the playable aperture rank and stage "+str(row[0]))
	test.expect(repo.save_character(id,snapshot),"complete snapshot saves atomically")
	var original:=FileAccess.get_file_as_string(repo.path_for(id))
	DirAccess.make_dir_recursive_absolute(repo.path_for(id)+".tmp")
	test.expect(not repo.save_character(id,snapshot),"failed temporary write reported")
	test.expect(FileAccess.get_file_as_string(repo.path_for(id))==original,"failed save preserves previous file")
	test.expect(repo.mark_dead(id,snapshot,"测试致命伤"),"death marker survives failed snapshot write")
	DirAccess.remove_absolute(repo.path_for(id)+".tmp")
	write(repo.path_for(id),original)
	CharacterSaves.session_dead.clear()
	var reopened:=CharacterSaves.new(repo.directory)
	test.expect(reopened.load_character(id).is_empty() and reopened.entries()[0].status=="dead","disk marker rejects restored living snapshot after memory reset")
	test.expect(reopened.entries()[0].death_reason=="测试致命伤","death marker retains cause even when final snapshot could not be written")
	test.expect(not reopened.save_character(id,snapshot),"normal save cannot resurrect locked character")
	test.expect(reopened.delete_character(id) and reopened.entries().is_empty(),"dead character can be deleted")
	test.expect(not reopened.save_character(id,snapshot),"late save cannot recreate deleted profile")
	var id2:=repo.create_character("独立存档")
	test.expect(not id2.is_empty() and id2!=id,"deleted name can be reused with a new identity")
	journey_death_checks(repo,id2,snapshot)
	write(repo.path_for(id2),"{broken")
	test.expect(repo.entries()[0].status=="corrupt" and repo.load_character(id2).is_empty(),"malformed JSON is shown but not loaded")
	for malformed in [{"version":99},{"version":8,"body":{"parts":[]}},{"version":8,"aperture":{"stage":[]}},{"version":8,"gus":[42]},{"version":8,"position":[{},0]}]:
		write(repo.path_for(id2),malformed)
		test.expect(repo.load_character(id2).is_empty(),"reject unsupported or malformed snapshot "+str(malformed))
	for invalid in [{"house_id":[]},{"hunger":{"x":{"current_hunger":[]}}},{"fresh":{}},{"body":{"dead":[]}},{"gu_shop_purchased":{"jade_skin":[]}}]:
		var damaged:=snapshot.duplicate(true)
		damaged.profile={"id":id2,"name":"独立存档","status":"alive"}
		damaged.merge(invalid,true)
		write(repo.path_for(id2),damaged)
		test.expect(repo.entries()[0].status=="corrupt" and repo.load_character(id2).is_empty(),"bad field in otherwise complete profile is blocked "+str(invalid))
	test.expect(repo.delete_character(id2),"corrupt snapshot may be deleted")
	var legacy_path:="user://legacy_fixture.json"
	var old:=snapshot.duplicate(true)
	old.version=7
	write(legacy_path,old)
	var legacy_text:=FileAccess.get_file_as_string(legacy_path)
	test.expect(repo.import_legacy(legacy_path),"legacy v7 imports")
	test.expect(repo.load_character("legacy").get("profile",{}).get("name")=="旧角色","legacy appears as named profile")
	test.expect(repo.import_legacy(legacy_path) and repo.entries().size()==1,"legacy import is idempotent")
	test.expect(FileAccess.get_file_as_string(legacy_path)==legacy_text,"legacy source remains unchanged")
	test.expect(repo.delete_character("legacy") and repo.import_legacy(legacy_path) and repo.entries().is_empty(),"deleted legacy does not reappear")
	for version in [4,5,6,7]:
		var compatible:=CharacterSaves.new("user://legacy_v"+str(version))
		old.version=version
		write(legacy_path,old)
		test.expect(compatible.import_legacy(legacy_path) and not compatible.load_character("legacy").is_empty(),"legacy version %d accepted"%version)
	var sparse:={"version":4,"hp":75,"crystals":38,"inventory":{"timber":9},"owned":["moon_blade"]}
	write(legacy_path,sparse)
	var migrated:=CharacterSaves.new("user://legacy_sparse")
	test.expect(migrated.import_legacy(legacy_path),"v4 without aperture, body and instance array imports")
	var loaded:=migrated.load_character("legacy")
	test.expect(loaded.get("version")==8 and loaded.hp==75 and loaded.inventory.timber==9 and loaded.owned==["moon_blade"] and loaded.aperture.is_empty() and loaded.body.is_empty() and loaded.gus.is_empty(),"missing legacy fields receive defaults without discarding existing state")
	var stranded:=sparse.duplicate(true)
	stranded.version=8
	stranded.profile={"id":"legacy","name":"旧角色","status":"alive","created_at":"2026-11-18","updated_at":"2026-11-18"}
	write(migrated.path_for("legacy"),stranded)
	test.expect(migrated.import_legacy(legacy_path) and migrated.load_character("legacy").get("crystals")==38,"previous unplayable import is repaired only when identical to source")
	stranded.crystals=76
	write(migrated.path_for("legacy"),stranded)
	var changed:=FileAccess.get_file_as_string(migrated.path_for("legacy"))
	test.expect(migrated.import_legacy(legacy_path) and FileAccess.get_file_as_string(migrated.path_for("legacy"))==changed,"a mismatched damaged profile is never overwritten from an older file")
	var dead_legacy:=CharacterSaves.new("user://legacy_dead")
	old.hp=0
	write(legacy_path,old)
	test.expect(dead_legacy.import_legacy(legacy_path) and dead_legacy.load_character("legacy").is_empty(),"legacy zero HP cannot resurrect")
	var blocked:=CharacterSaves.new("user://character_blocker")
	write(blocked.directory,"not a directory")
	test.expect(blocked.create_character("不可写").is_empty() and not blocked.last_error.is_empty(),"creation failure is reported")
	test.expect(not blocked.mark_dead("c_0123456789",snapshot,"失败测试") and blocked.is_dead("c_0123456789"),"total write failure reports failure and keeps session death lock")

func run(main: Node) -> void:
	game=main
	test.game=main
	game.set_process(false)
	if FileAccess.file_exists(STATE):
		state=JSON.parse_string(FileAccess.get_file_as_string(STATE))
		test.checked=int(state.checked)
		test.failures.assign(state.failures)
	var phase:=int(state.get("phase",0))
	var screen:StartScreen=game.start_screen
	var repo:CharacterSaves=game.character_saves
	var inv:Inventory=game.get_node("/root/Inv")
	var gus:GuManager=game.get_node("/root/Gus")
	test.expect(not game.started and screen.visible,"scene opens at character selection")
	if phase==0:
		repository_checks()
		test.expect(screen.start_button.disabled and screen.delete_button.disabled,"empty roster disables enter/delete")
		await loading_checks(screen,repo)
		await test.click(screen.create_button)
		await test.click(screen.create_confirm)
		test.expect(screen.new_overlay.visible and screen.name_error.is_visible_in_tree() and not screen.name_error.text.is_empty(),"empty name remains in creation UI with error")
		await test.click(screen.create_cancel)
		state.a=await create("山行客")
		state.b=await create("听雨人")
		await test.click(screen.create_button)
		screen.name_input.text="山行客"
		await test.click(screen.create_confirm)
		test.expect(screen.new_overlay.visible and repo.entries().size()==2,"duplicate GUI creation preserves both profiles")
		await test.click(screen.create_cancel)
		await test.click(screen.card_buttons[state.a])
		test.expect(screen.selected_id==state.a,"real card click selects character")
		test.expect(game.get_viewport_rect().encloses(screen.start_button.get_global_rect()),"enter button fits viewport")
		await shot("selection")
		screen.start_button.pressed.emit()
		screen.start_button.pressed.emit()
		game.start_game(state.b)
		test.expect(screen.loading.visible and not game.running and not game.started,"repeated enter cannot replace a pending request")
		await watch_loading(screen,"new")
		test.expect(game.started and game.character_id==state.a and game.character_name=="山行客","GUI enters selected character")
		var arrival:World=game.world
		var keys:=arrival._chunk_keys(Rect2(arrival.camera_pos,arrival.view_size).grow(GameData.TILE))
		test.expect(not arrival.preparing_arrival and not keys.is_empty() and keys.all(func(key): return arrival.terrain_chunks.has(key)),"entry has already painted every visible ground chunk")
		test.expect(game.player.rank==0 and game.player.yuan==0 and game.player.captured.is_empty(),"new character is mortal before save-isolation fixture")
		test.expect(inv.has_item("moon_petals",10) and gus.owned_gus.is_empty(),"new character has canonical starter inventory")
		CanonTests.prepare_cultivator(game)
		inv.items["timber"]=17
		game.player.crystals=321
		game.player.body.apply_hit("hand_l",5)
		state.arm_hp=game.player.body.parts.hand_l.hp
		var gu:GuVirtual=gus.add_gu("moon_blade")
		gu.location="aperture"
		game.player.owned.append("moon_blade")
		state.gu=gu.id
		game._sync_owned_gus()
		game.equip_gu(gu.id,2)
		test.expect(game.player.skill_slots[2]==state.gu and game.player.skill_slots.count("")==GuBar.WIDTH-1,"moving a binding to key 3 frees key 1 before saving")
		game.visited_sites["test_site"]=true
		game.claimed_camps["test_camp"]=true
		game.commissions.states["village_errand"]={"accepted":true,"completed":2,"remaining":10.0}
		# Use a real commission ID so its reader retains the record.
		var order_id:String=CommissionLedger.ORDERS.keys()[0]
		game.commissions.states[order_id]={"accepted":true,"completed":2,"remaining":10.0}
		state.order=order_id
		var object_id:String=game.world.destruction.objects.keys()[0]
		game.world.destruction.objects[object_id].hp=0
		state.object=object_id
		game.play_time=123
		await test.key(KEY_ESCAPE)
		next(1)
		await test.click(game.pause_layer.get_meta("vbox").get_node("ReturnCharacters"))
		return
	if phase==1:
		test.expect(repo.entries().size()==2 and screen.selected_id==state.a,"return remembers selection and both profiles")
		await test.click(screen.card_buttons[state.b])
		await test.click(screen.start_button)
		test.expect(game.character_id==state.b and game.player.crystals==60 and not inv.items.has("timber"),"second character has independent currency/inventory")
		test.expect(gus.owned_gus.is_empty() and gus.active_gu==null and game.get_node("/root/Hunger").gu_data.is_empty(),"new character clears previous gu and hunger references")
		test.expect(game.player.body.parts.hand_l.hp==game.player.body.parts.hand_l.max_hp and game.visited_sites.is_empty() and game.claimed_camps.is_empty(),"second body/exploration/camps are fresh")
		test.expect(not game.world.destruction.broken(state.object) and game.commissions.states.is_empty(),"second world and commissions are independent")
		game.player.hp=1
		game.player.iframes=0
		game.damage_player(2,"physical")
		test.expect(game.player.dead and FileAccess.file_exists(repo.directory.path_join(state.b+".dead")),"HP death locks disk immediately")
		test.expect(game.player.animation.action=="death" and not game.death_layer.visible,"lock precedes death animation and modal")
		test.expect(not game.save_game() and repo.load_character(state.b).is_empty(),"dead character cannot save alive or load")
		await game.get_tree().create_timer(1.3).timeout
		test.expect(game.death_layer.visible,"death animation finishes with character-return menu")
		await shot("death")
		next(2)
		await test.click(game.death_layer.get_meta("vbox").get_node("ReturnCharacters"))
		return
	if phase==2:
		CharacterSaves.session_dead.clear()
		test.expect(screen.selected_id==state.b and screen.start_button.disabled and not screen.delete_button.disabled,"dead profile cannot enter but can be deleted")
		game.start_game(state.b)
		test.expect(not game.started,"direct start also refuses death after scene reload and memory reset")
		await shot("fallen")
		await test.click(screen.card_buttons[state.a])
		screen.start_button.pressed.emit()
		await watch_loading(screen,"restore")
		test.expect(game.character_id==state.a and game.player.crystals==321 and inv.items.get("timber")==17,"return button saved first character currency and inventory")
		test.expect(gus.owned_gus.size()==1 and gus.owned_gus[0].id==state.gu and game.player.skill_slots[2]==state.gu and game.player.skill_slots.count("")==GuBar.WIDTH-1,"gu identity, binding and empty keys survive switching without duplicates")
		var incomplete:=repo.load_character(state.a)
		incomplete.erase("owned")
		incomplete.skill_slots=[state.gu,"",state.gu]
		test.expect(game._load_save(incomplete) and game.player.owned==["moon_blade"] and gus.get_gu_by_id(state.gu)!=null and game.get_node("/root/Hunger").gu_data.has(state.gu),"instance and hunger survive a missing legacy template list")
		test.expect(game.player.skill_slots[0]==state.gu and game.player.skill_slots.count("")==GuBar.WIDTH-1,"old duplicate bindings collapse to a single usable shortcut")
		test.expect(game.player.body.parts.hand_l.hp==state.arm_hp and game.play_time==123,"injury and play time persist")
		test.expect(game.world.destruction.broken(state.object) and game.visited_sites.has("test_site") and game.claimed_camps.has("test_camp"),"world damage and exploration survive switching")
		test.expect(game.commissions.states[state.order].completed==2,"commissions survive switching")
		game.player.body.apply_hit("head",9999)
		test.expect(game.player.dead and repo.is_dead(state.a) and repo.load_character(state.a).is_empty(),"body death signal also locks character")
		await game.get_tree().create_timer(1.3).timeout
		next(3)
		await test.click(game.death_layer.get_meta("vbox").get_node("ReturnCharacters"))
		return
	if phase==3:
		await test.click(screen.card_buttons[state.b])
		await test.click(screen.delete_button)
		test.expect(screen.delete_overlay.visible and "听雨人" in screen.delete_text.text,"delete confirmation names exact character")
		await shot("delete")
		await test.click(screen.delete_cancel)
		test.expect(repo.entries().size()==2,"cancel deletion preserves both characters")
		await test.click(screen.delete_button)
		await test.click(screen.delete_confirm)
		test.expect(repo.entries().size()==1 and repo.entries()[0].id==state.a,"delete removes only selected character")
		test.expect(not FileAccess.file_exists(repo.path_for(state.b)) and not FileAccess.file_exists(repo.directory.path_join(state.b+".dead")),"deleted snapshot and death record removed")
		await test.click(screen.delete_button)
		await test.click(screen.delete_confirm)
		test.expect(repo.entries().is_empty() and screen.start_button.disabled,"all profiles deleted yields usable empty roster")
		await shot("empty")
		state.c=await create("新的山行客")
		test.expect(not repo.load_character(state.c).has("appearance"),"new profiles only use the built-in hero")
		await test.click(screen.start_button)
		test.expect(game.player.hp>0 and not game.player.dead and not inv.items.has("timber") and gus.owned_gus.is_empty(),"fresh life does not inherit dead characters")
		game.player.crystals=1234
		# Leave via the same guard used by the OS close notification, then reload its disk snapshot.
		test.expect(game._save_before_leaving(),"window-close save guard succeeds")
		test.expect(repo.load_character(state.c).crystals==1234,"window-close guard persists last mutation")
		next(4)
		game.return_to_characters()
		return
	if phase==4:
		test.expect(repo.entries().size()==1 and screen.selected_id==state.c,"deleted characters do not return after scene rebuild")
		var old_save:=repo.load_character(state.c)
		old_save.appearance={"base":"imported","actor_asset":"a".repeat(64)+".png"}
		write(repo.path_for(state.c),old_save)
		screen.refresh()
		await test.click(screen.start_button)
		test.expect(game.character_id==state.c and game.player.crystals==1234,"last living character loads saved close state")
		state.locked=repo.create_character("重启锁档")
		var living:Dictionary=game._snapshot()
		test.expect(repo.save_character(state.locked,living),"prepare restart snapshot")
		var old_text:=FileAccess.get_file_as_string(repo.path_for(state.locked))
		test.expect(repo.mark_dead(state.locked,living,"重启测试"),"persist restart death lock")
		write(repo.path_for(state.locked),old_text)
		repo.remember_selection(state.c)
		game.player.crystals=4321
		next(5)
		print("CHARACTERTEST checked=%d failures=%s"%[test.checked,str(test.failures)])
		# The runner starts a new OS process with the same isolated user directory.
		game._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		return
	if phase==5:
		test.expect(CharacterSaves.session_dead.is_empty(),"new engine process has no in-memory death registry")
		test.expect(repo.is_dead(state.locked) and repo.load_character(state.locked).is_empty(),"process restart rejects healthy snapshot with death marker")
		test.expect(repo.load_character(state.a).is_empty() and repo.load_character(state.b).is_empty(),"deleted profiles remain absent after process restart")
		test.expect(not repo.load_character(state.c).has("appearance"),"saving after loading a legacy character drops obsolete player art")
		game.start_game(state.c)
		test.expect(game.player.crystals==4321,"OS close notification saved final mutation before process restart")
		print("CHARACTERTEST checked=%d failures=%s"%[test.checked,str(test.failures)])
		game.get_tree().quit(0 if test.failures.is_empty() else 1)
