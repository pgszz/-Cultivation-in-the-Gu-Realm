extends RefCounted

var test:=CanonTests.new()
var game:Node
var p:Player
var gus:GuManager
var ids:Array[String]=[]

func shot(label:String) -> void:
	game.hud.player_panel.refresh()
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image:Image=game.get_viewport().get_texture().get_image()
	test.expect(image.save_png("res://shot_multigu_"+label+".png")==OK,"capture "+label)

func run(main:Node) -> void:
	game=main
	game.set_process(false)
	test.game=game
	await test.start_character(false)
	p=game.player
	gus=game.get_node("/root/Gus")
	await test.key(KEY_X)
	await test.key(KEY_9)
	test.expect(p.gu_bar.page==0 and p.rank==0 and game.projectiles.is_empty(),"mortal cannot page or cast")
	CanonTests.prepare_cultivator(game)
	for id in ["moon_blade","little_light","copper_skin","brute_longhorn","yellow_camel","dragon_cricket","night_firefly","wind_shear","moon_blade",
			"moon_blade","iron_skin","jade_skin","jade_skin","far_sight","bronze_relic","night_firefly","jiu_chong","stream_gu","moon_blade","white_boar","black_boar"]:
		ids.append(gus.add_gu(id).id)
		p.owned.append(id)
	gus.owned_gus[1].location="body"
	gus.owned_gus[19].location="bag"
	gus.owned_gus[20].dead=true
	p.vital_gu_id=ids[0]
	var legacy:Dictionary=game._snapshot().duplicate(true)
	legacy.skill_slots=[ids[2],"",ids[0]]
	test.expect(game._load_save(legacy) and p.skill_slots.slice(0,4)==[ids[2],"",ids[0],ids[1]],"old empty key and custom order survive migration")
	legacy.skill_slots=[ids[0],ids[1],ids[2]]
	test.expect(game._load_save(legacy) and p.skill_slots==ids.slice(0,9),"three-key save preserves original order and fills keys 4 to 9")
	test.expect(p.gu_bar.page_count()==3 and p.gu_bar.reserve==ids.slice(9,19),"reserve excludes external and dead instances")
	test.expect(game.equipped_gu(-1)==null and game.equipped_gu(19)==null and game.equipped_gu(99)==null,"empty and invalid keys have no fallback")
	await _battle()
	await _locate()
	await _consume()
	await _full_roster()
	print("MULTIGUTEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	game.get_tree().quit(0 if test.failures.is_empty() else 1)

func _battle() -> void:
	p.yuan=44
	for key in [KEY_2,KEY_3,KEY_4,KEY_5]: await test.key(key)
	for i in [1,2,3,4]:
		test.expect(GuBar.active(p,gus.owned_gus[i]),"four compatible effects coexist "+ids[i])
	test.expect(p.yuan==16 and p.light_support_id==ids[1],"light in palm and actual strength/endurance costs")
	await shot("active")
	await test.key(KEY_9)
	test.expect(game.projectiles.size()==1 and game.projectiles[0].dmg==52 and p.yuan==3.5,"ninth key fires combined moon blade while all four effects coexist")
	p.yuan=44
	await test.key(KEY_X)
	await test.key(KEY_1)
	test.expect(p.gu_bar.page==1 and game.projectiles.size()==2 and p.yuan==31.5,"an unbound duplicate fires with light from the first page")
	await test.key(KEY_Z)
	await test.key(KEY_9)
	await test.key(KEY_X)
	await test.key(KEY_1)
	test.expect(game.projectiles.size()==2 and p.yuan==31.5 and p.skill_slots==ids.slice(0,9),"turning pages cannot reset cooldowns, spend or rebind")
	await test.key(KEY_5)
	test.expect(p.yuan==31.5 and not p.utility_gu.has("vision"),"rank restriction holds on reserve page")
	await test.key(KEY_2)
	test.expect(p.gu_effects.guard_id==ids[10] and not GuBar.active(p,gus.owned_gus[2]),"secondary guard replaces first guard")
	await test.key(KEY_3)
	test.expect(p.jade_guard_id==ids[11] and p.gu_effects.guard_id.is_empty(),"jade skin tracks exact instance and replaces iron")
	await shot("reserve")
	await test.key(KEY_0)
	test.expect(p.gu_bar.page==0 and p.jade_guard and p.light_support_id==ids[1],"0 returns directly without cancelling effects")
	await test.key(KEY_Z)
	test.expect(p.gu_bar.page==2,"previous wraps to last page")
	await test.key(KEY_9)
	test.expect(game.projectiles.size()==2,"empty slot on last page never fires first-page Gu")
	await test.key(KEY_X)
	test.expect(p.gu_bar.page==0,"next wraps to first page")

func _locate() -> void:
	var ui:ApertureUI=game.aperture_ui
	await test.key(KEY_Q)
	await test.key(KEY_X)
	await test.key(KEY_1)
	test.expect(game.paused and p.gu_bar.page==0 and game.projectiles.size()==2,"menu does not page or cast")
	ui.select_gu(ids[19])
	test.expect(ui.locate_button.disabled and ui.bind_button.disabled,"external Gu cannot be located or bound")
	ui.select_gu(ids[20])
	test.expect(ui.locate_button.disabled and ui.bind_button.disabled,"dead Gu cannot be located or bound")
	ui.search.text="月光蛊"
	ui.search.text_changed.emit(ui.search.text)
	ui.select_gu(ids[18])
	test.expect(ui.target.item_count==9 and ui.residence.text.contains("第 3 页") and not ui.locate_button.disabled,"Q finds exact duplicate beyond page two")
	await shot("locate")
	await test.click(ui.locate_button)
	test.expect(not game.paused and p.gu_bar.page==2 and game.projectiles.size()==2,"locating does not cast at the UI click")
	await test.key(KEY_1)
	test.expect(game.projectiles.size()==3 and gus.owned_gus[18].cast_left>0,"first key hits exact chosen instance")
	var original:String=game.character_id
	game.character_id="missing_profile"
	test.expect(not game.equip_gu(ids[18],8) and p.gu_bar.page==2 and p.skill_slots==ids.slice(0,9),"failed bind preserves page and bindings")
	game.character_id=original
	gus.owned_gus[18].cast_left=2.5
	await test.key(KEY_Q)
	ui.select_gu(ids[18])
	ui.target.select(8)
	ui.target.item_selected.emit(8)
	await test.click(ui.bind_button)
	test.expect(p.gu_bar.page==0 and game.equipped_gu(8).id==ids[18] and p.gu_bar.reserve.has(ids[8]),"Q binds key nine and displaced Gu stays available")
	await test.key(KEY_ESCAPE)
	await test.key(KEY_9)
	test.expect(gus.owned_gus[18].cast_left==2.5 and game.projectiles.size()==3,"rebinding does not shorten cooldown")
	test.expect(game.move_gu(ids[12],"bag") and p.jade_guard_id==ids[11],"removing an idle duplicate leaves jade guard active")
	test.expect(game.move_gu(ids[11],"bag") and not p.jade_guard,"only withdrawing the active instance cancels jade")
	var slots:=p.skill_slots.duplicate()
	test.expect(game._load_save() and p.skill_slots==slots and p.gu_bar.page==0 and p.gu_bar.reserve.has(ids[8]) and not p.gu_bar.reserve.has(ids[11]),"reload preserves key nine and rebuilds reserve on page one")
	test.expect(game.move_gu(ids[18],"bag") and game.equipped_gu(8)==null and game.move_gu(ids[18],"aperture") and p.gu_bar.reserve.has(ids[18]),"returning Gu usable without overwriting an empty binding")

func _consume() -> void:
	var index:=p.gu_bar.index_of(p,ids[14])
	test.expect(index>=GuBar.WIDTH,"unbound relic available")
	game.enter_house(World.HOUSE_DATA[1])
	await test.key(KEY_X)
	var old_stage:=p.aperture.stage
	var original:String=game.character_id
	game.character_id="missing_profile"
	await test.key(KEY_1+index%GuBar.WIDTH)
	test.expect(p.aperture.stage==old_stage and game.equipped_gu(index).id==ids[14] and p.gu_bar.page==1,"failed relic save leaves the exact reserve key usable")
	game.character_id=original
	await test.key(KEY_1+index%GuBar.WIDTH)
	test.expect(p.aperture.stage==old_stage+1 and gus.get_gu_by_id(ids[14])==null,"unbound relic consumed exactly once")
	test.expect(game.equipped_gu(index)==null and p.gu_bar.index_of(p,ids[14])==-1,"consumption leaves a safe gap until next page turn")
	await test.key(KEY_1+index%GuBar.WIDTH)
	test.expect(p.aperture.stage==old_stage+1 and game.equipped_gu(index)==null,"repeat key cannot cast the next occupant")
	await test.key(KEY_Z)
	test.expect(not p.gu_bar.reserve.has("") and p.gu_bar.page==0,"next deliberate turn compacts gaps")

func _full_roster() -> void:
	var data:Dictionary=game._snapshot().duplicate(true)
	data.gus=[]
	data.hunger={}
	data.skill_slots=[]
	data.vital_gu_id=""
	for tid in GameData.GU_ORDER:
		var gu:=GuVirtual.new(tid)
		data.gus.append(gu.to_dict())
		if data.skill_slots.size()<GuBar.WIDTH: data.skill_slots.append(gu.id)
	test.expect(game._load_save(data) and p.gu_bar.page_count()==14,"all 120 types fit across 14 pages")
	var aligned:=true
	for i in GameData.GU_ORDER.size():
		var gu:GuVirtual=game.equipped_gu(i)
		if gu==null or gu.template_id!=GameData.GU_ORDER[i] or p.gu_bar.index_of(p,gu.id)!=i: aligned=false
	test.expect(aligned,"every live instance has one accessible position")
	await test.key(KEY_Z)
	test.expect(p.gu_bar.page==13 and game.equipped_gu(119).template_id==GameData.GU_ORDER.back(),"last partial page reachable from the first")
	var hunger:HungerSystem=game.get_node("/root/Hunger")
	for i in range(117,120): hunger.gu_data[data.gus[i].id].dead=true
	game._update_owned_gu(0.0)
	test.expect(game.equipped_gu(117)==null and p.gu_bar.index_of(p,data.gus[119].id)==-1,"dead reserve Gu vacate their own keys")
	await test.key(KEY_X)
	test.expect(p.gu_bar.page==0 and p.gu_bar.page_count()==13,"next page wraps to home when the previous last page vanished")
