class_name GroundDropTests
extends RefCounted

var test:=CanonTests.new()
var game:Node
var drops:GroundDrops
var inv:Inventory
var player:Player

func run(main: Node) -> void:
	game=main
	test.game=game
	game.set_process(false)
	game.start_game()
	drops=game.ground_drops
	inv=game.get_node("/root/Inv")
	player=game.player
	await _trail_and_bag()
	await _pickup_preview()
	_capacity_and_rollback()
	_locations()
	_gather_retry()
	await _camp_retry()
	_cave_retry()
	_loading()
	await _large_bag()
	await _village_economy()
	print("DROPTEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	game.get_tree().quit(0 if test.failures.is_empty() else 1)

func _trail_and_bag() -> void:
	test.expect(drops.piles().size()==GroundDrops.TRAIL_ITEMS.size(),"initial trail caches are unique")
	for site in World.EXPLORATION_SITES:
		if not GroundDrops.TRAIL_ITEMS.has(site.id): continue
		player.position=TerrainLayers.center(site.pos)
		test.expect(not game.world.collides(player.position.x,player.position.y,12,true) and drops.nearby().size()==1,"trail cache is reachable from "+site.id)
	player.position=TerrainLayers.center(World.EXPLORATION_SITES[1].pos)
	var origin:=player.position
	await test.key(KEY_G)
	test.expect(inv.get_item_count("timber")==2 and drops.nearby().is_empty(),"world G key transfers cache once")
	await test.key(KEY_G)
	test.expect(game._load_save() and inv.get_item_count("timber")==2 and drops.nearby().is_empty(),"repeated key and reload do not recreate the cache")
	var ui:InventoryUI=game.inventory_ui
	await test.key(KEY_I)
	await test.click(ui.slots[0])
	test.expect(ui.detail_drop.disabled and ui.drop_all.disabled,"currency cannot be discarded")
	for i in ui._entries.size():
		if ui._entries[i].id=="timber": await test.click(ui.slots[i])
	await test.click(ui.drop_all)
	test.expect(not inv.has_item("timber") and drops.piles().get(origin,{}).get("timber")==2,"bag button places the entire stack at the player's feet")
	for i in ui._entries.size():
		if ui._entries[i].id=="bandage": await test.click(ui.slots[i])
	await test.click(ui.detail_drop)
	test.expect(inv.get_item_count("bandage")==2 and drops.piles().get(origin,{}).get("bandage")==1,"single item joins a nearby pile")
	await test.key(KEY_G)
	test.expect(not inv.has_item("timber"),"journal prevents pickup input")
	await test.key(KEY_I)
	test.expect(game._load_save() and drops.nearby().size()==1,"uncollected mixed pile survives reload")
	player.position=origin+Vector2(70,0)
	test.expect(not drops.pick_up() and not inv.has_item("timber"),"outside pickup range")
	player.position=origin
	player.body.unconscious=true
	test.expect(drops.hint().is_empty() and not drops.pick_up(),"unconscious player cannot see or use a pickup action")
	player.body.unconscious=false
	player.impact.active=true
	test.expect(drops.hint().is_empty() and not drops.pick_up(),"pickup is unavailable during knockback")
	player.impact.clear()
	await test.key(KEY_G)
	test.expect(inv.get_item_count("timber")==2 and inv.get_item_count("bandage")==3 and drops.nearby().is_empty(),"mixed pickup conserves both stacks")
	test.expect(not drops.put_down("bandage",-1) and not drops.put_down("bandage",9) and not drops.put_down("moon_blade",1) and not drops.put_down("currency",1),"reject invalid amounts, currency and Gu")

func _capture_hint(key: String) -> void:
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var line:=drops.hint()
	var width:=ThemeDB.fallback_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
	print("DROPTEST ",key," width=",width," ",line)
	test.expect(not line.is_empty() and width<=356 and game.hud._show_world_ui(),key+" hint fits between side panels")
	var image:Image=game.get_viewport().get_texture().get_image()
	test.expect(image.save_png("res://shot_pickup_"+key+".png")==OK,key+" pickup capture")

func _pickup_preview() -> void:
	var here:=player.position
	var old_bag:=inv.items.duplicate()
	var old_ground:=drops.save_data()
	game.logs.clear()
	game.fog.reveal(here,game.fog.radius_world())
	game._update_camera(0)
	game.camera.reset_smoothing()
	var first:=here+Vector2(-40,0)
	var second:=here+Vector2(32,16)
	var far_pile:=here+Vector2(68,0)
	drops.place(first,{"timber":2})
	drops.place(second,{"timber":3,"rabbit_skin":1})
	drops.place(far_pile,{"timber":8,"fox_pelt":1})
	var line:=drops.hint()
	test.expect(drops.nearby().size()==2 and line.contains("全部拾取") and line.count("木料")==1 and line.contains("木料 ×5") and line.contains("兔皮 ×1") and not line.contains("赤狐皮"),"reachable stacks merge by item and exclude distant quantities")
	await _capture_hint("all")
	inv.items.timber=987
	var bag:=inv.items.duplicate()
	var ground:=drops.save_data()
	line=drops.hint()
	test.expect(line.contains("拾取部分") and line.contains("木料 ×3") and line.contains("兔皮 ×1") and line.contains("留下 木料 ×2"),"three spaces are shared by both stacks while another item fits")
	await _capture_hint("partial")
	test.expect(inv.items==bag and drops.save_data()==ground,"drawing previews does not move items")
	await test.key(KEY_G)
	test.expect(inv.get_item_count("timber")==990 and inv.get_item_count("rabbit_skin")==1 and not drops.piles().has(first) and drops.piles().get(second)=={"timber":2} and drops.piles().get(far_pile)=={"timber":8,"fox_pelt":1},"G matches the preview and preserves the exact pile and unreachable items")
	line=drops.hint()
	test.expect(line.contains("携带上限") and not line.contains("G") and line.contains("木料 ×2") and not drops.pick_up(),"remaining items are all capped and do not advertise G")
	await _capture_hint("full")
	test.expect(game._load_save() and drops.hint()==line,"capped remainder survives reload")
	drops.place(first,{"tempered_sinew_care":1,"iron_bone_care":2,"jade_bone_care":1,"rubble":2,"moon_petals":3})
	line=drops.hint()
	test.expect(line.contains("拾取部分") and line.contains("5种共9份") and line.contains("留下 木料 ×2") and not line.contains("食材未核实"),"long names collapse to quantities without hiding the only capped item")
	await _capture_hint("many")
	await test.key(KEY_G)
	test.expect(game.last_action_message.contains("5种共9份") and inv.get_item_count("iron_bone_care")==2 and drops.piles().get(second)=={"timber":2},"many-item receipt stays short and capped materials remain")
	inv.remove_item("timber",2)
	test.expect(drops.hint().contains("全部拾取") and drops.pick_up() and drops.hint().is_empty() and not inv.has_item("fox_pelt"),"free capacity updates immediately and a distant pile alone has no prompt")
	player.position=far_pile-Vector2(GroundDrops.REACH,0)
	test.expect(drops.hint().contains("赤狐皮 ×1"),"the reach boundary includes a visible pile")
	player.body.parts.eye_l.destroyed=true
	player.body.parts.eye_r.destroyed=true
	test.expect(not game.fog.can_see(far_pile) and drops.hint().is_empty() and not drops.pick_up(),"the same pile outside injured vision is neither advertised nor collected")
	player.body.parts.eye_l.destroyed=false
	player.body.parts.eye_r.destroyed=false
	test.expect(drops.pick_up() and inv.get_item_count("fox_pelt")==1 and drops.piles().get(far_pile)=={"timber":8},"restored sight allows the pelt at the reach boundary but the timber is capped")
	test.expect(drops.hint().contains("木料 ×8") and not drops.hint().contains("赤狐皮") and not drops.pick_up(),"boundary preview keeps only the capped remainder")
	player.position=here
	inv.items=old_bag
	drops.load_data(old_ground)

func _capacity_and_rollback() -> void:
	player.position=TerrainLayers.center(World.EXPLORATION_SITES[0].pos)
	inv.items.timber=989
	game._try_poi_interact()
	test.expect(game.last_action_message.contains("木料 ×2") and game.last_action_message.contains("携带上限") and not game.last_action_message.contains("按 G"),"overflow explains the capped item instead of asking to immediately pick it up")
	game._try_poi_interact()
	var here:=player.position
	test.expect(inv.get_item_count("timber")==990 and drops.piles().get(here,{}).get("timber")==2,"only actual capacity is consumed and gathering cooldown protects overflow")
	drops.place(here+Vector2(28,0),{"rabbit_skin":1})
	test.expect(drops.pick_up() and inv.has_item("rabbit_skin") and not drops.pick_up(),"a full item does not block other nearby drops")
	inv.remove_item("timber")
	test.expect(drops.pick_up() and drops.piles()[here].timber==1 and inv.get_item_count("timber")==990,"partial pickup leaves exact remainder")
	inv.remove_item("timber")
	var original:String=game.character_id
	game.character_id="missing_profile"
	var bag:=inv.items.duplicate()
	var ground:=drops.save_data()
	var hint:=drops.hint()
	test.expect(not drops.pick_up() and inv.items==bag and drops.save_data()==ground,"failed pickup save rolls back bag and pile")
	test.expect(not drops.put_down("bandage",1) and inv.items==bag and drops.save_data()==ground,"failed drop save rolls back bag and pile")
	test.expect(not hint.is_empty() and drops.hint()==hint,"rollback restores the pickup preview")
	game.character_id=original
	test.expect(drops.pick_up() and not drops.pick_up(),"retry can take the original remainder once")
	player.position=TerrainLayers.center(World.EXPLORATION_SITES[5].pos)
	inv.items.bandage=990
	test.expect(game.claim_camp_supplies("old_camp") and not game.claim_camp_supplies("old_camp"),"camp claim remains one shot")
	test.expect(drops.piles().get(player.position,{}).get("bandage")==2 and inv.get_item_count("bamboo_wine")==2,"camp overflow keeps only excess supplies")

func _locations() -> void:
	game.enter_house(World.HOUSE_DATA[0])
	test.expect(drops.put_down("bamboo_wine",1),"put down in clinic")
	game.exit_house(false)
	game.enter_house(World.HOUSE_DATA[1])
	test.expect(drops.nearby().is_empty() and drops.hint().is_empty() and not drops.pick_up(),"identical room coordinates cannot cross house IDs")
	player.position=HouseInterior.ORIGIN+Vector2(-330,0)
	drops.place(player.position-Vector2(34,0),{"timber":1})
	test.expect(drops.nearby().is_empty() and drops.hint().is_empty() and not drops.pick_up(),"a wall blocks both the hint and pickup")
	game.exit_house(false)
	game.enter_house(World.HOUSE_DATA[0])
	test.expect(drops.pick_up() and inv.get_item_count("bamboo_wine")==2,"returning to the correct room recovers the item")
	game.change_layer(1,Vector2(528,592),false)
	test.expect(drops.put_down("bamboo_wine",1),"place below ground")
	game.change_layer(2,Vector2(592,592),false)
	test.expect(drops.nearby().is_empty() and drops.put_down("bandage",1),"lower cave has its own piles")
	test.expect(game._load_save() and game.world.layer==2 and drops.pick_up(),"saved lower cave pile can be collected")
	game.change_layer(1,Vector2(528,592),false)
	test.expect(drops.pick_up() and inv.get_item_count("bamboo_wine")==2,"upper cave pile survives a round trip")
	game.change_layer(0,Vector2(512,1040),false)
	game.shang_city.enter(true)
	test.expect(drops.put_down("bamboo_wine",1) and game._load_save() and game.shang_city.active and drops.pick_up(),"city drops survive returning to a city save")
	game.shang_city.leave(false)

func _gather_retry() -> void:
	var site:Dictionary=World.SouthWilds.SITES[0]
	var here:=TerrainLayers.center(site.pos)
	player.position=here
	inv.items.timber=989
	drops.place(here,{"timber":4,"rabbit_skin":1})
	var bag:=inv.items.duplicate()
	var ground:=drops.save_data()
	var original:String=game.character_id
	game.character_id="missing_profile"
	test.expect(game._try_poi_interact() and not game.visited_sites.has(site.id) and not game.poi_cd.has(site.id),"failed first harvest consumes E without recording a visit or cooldown")
	test.expect(inv.items==bag and drops.save_data()==ground,"failed harvest restores the existing mixed pile and the last bag space")
	game.character_id=original
	test.expect(game._try_poi_interact() and game.visited_sites.has(site.id) and game.poi_cd.get(site.id,0)>0,"harvest retry records a visit and cooldown")
	test.expect(inv.get_item_count("timber")==990 and drops.piles().get(here)=={"timber":6,"rabbit_skin":1},"one timber fits and two merge with the original four")
	test.expect(game._load_save() and game.visited_sites.has(site.id) and game.poi_cd.get(site.id,0)>0 and game._try_poi_interact() and inv.get_item_count("timber")==990 and drops.piles().get(here)=={"timber":6,"rabbit_skin":1},"saved cooldown prevents duplicate harvest after reload")

func _camp_retry() -> void:
	var site:Dictionary=World.SouthWilds.SITES[2]
	var here:=TerrainLayers.center(site.pos)
	player.position=here
	inv.items.bandage=989
	inv.items.bamboo_wine=1
	var bag:=inv.items.duplicate()
	var ground:=drops.save_data()
	var ui:VillageUI=game.village_ui
	var original:String=game.character_id
	game.character_id="missing_profile"
	test.expect(game._try_poi_interact() and ui.visible and ui.mode=="camp" and not game.visited_sites.has(site.id),"camp stays open without counting an unsaved visit")
	var ask:Button=ui.actions.find_child("CampRoads",true,false)
	if ask!=null:
		await game.get_tree().process_frame
		ui.action_scroll.ensure_control_visible(ask)
		await test.click(ask)
	test.expect(ui.mode=="camp_roads" and not game.visited_sites.has(site.id),"directions still work after an unsaved camp visit")
	ui.close()
	test.expect(not game.claim_camp_supplies(site.id) and not game.claimed_camps.has(site.id) and not game.visited_sites.has(site.id) and inv.items==bag and drops.save_data()==ground,"failed camp claim leaves no flags, supplies or overflow")
	game.character_id=original
	test.expect(game._try_poi_interact() and game.visited_sites.has(site.id) and is_instance_valid(ui.camp_claim) and not ui.camp_claim.disabled,"camp visit can be saved on retry")
	game.character_id="missing_profile"
	test.expect(not game.claim_camp_supplies(site.id) and game.visited_sites.has(site.id) and not game.claimed_camps.has(site.id) and inv.items==bag and drops.save_data()==ground,"failed claim preserves a previously saved visit")
	game.character_id=original
	test.expect(game.claim_camp_supplies(site.id) and not game.claim_camp_supplies(site.id),"camp retry grants supplies once")
	ui.close()
	test.expect(game._load_save() and game.visited_sites.has(site.id) and game.claimed_camps.has(site.id) and not game.claim_camp_supplies(site.id),"camp cannot be claimed again after reload")
	test.expect(inv.get_item_count("bandage")==990 and inv.get_item_count("bamboo_wine")==2 and drops.piles().get(here)=={"bandage":1},"camp retry saves one spare bandage on the ground and one of each item in the bag")

func _cave_retry() -> void:
	var site:Dictionary=TerrainLayers.SITES[0]
	drops.place(site.pos,{"bandage":7},"layer:0")
	game.change_layer(site.layer,site.pos,false)
	inv.items.bandage=989
	drops.place(site.pos,{"bandage":2})
	var bag:=inv.items.duplicate()
	var ground:=drops.save_data()
	var blocks:TerrainLayers=game.world.blocks
	var original:String=game.character_id
	game.character_id="missing_profile"
	test.expect(game._try_layer_interact() and not blocks.visited.has(site.id) and not blocks.claimed.has(site.id),"failed cave interaction consumes E and rolls back both site flags")
	test.expect(inv.items==bag and drops.save_data()==ground,"failed cave claim restores the bag and both layers' piles")
	game.character_id=original
	test.expect(game._try_layer_interact() and blocks.visited.has(site.id) and blocks.claimed.has(site.id),"cave retry records both flags")
	test.expect(game._load_save() and game.world.layer==site.layer and game.world.blocks.visited.has(site.id) and game.world.blocks.claimed.has(site.id),"cave location and claim survive reload")
	test.expect(game._try_layer_interact() and inv.get_item_count("bandage")==990 and drops.piles().get(site.pos)=={"bandage":3},"revisiting the cave cannot double its overflow")
	game.change_layer(0,Vector2(512,1040),false)
	test.expect(drops.piles().get(site.pos)=={"bandage":7},"surface pile at the same cave coordinates remains isolated")

func _loading() -> void:
	var snapshot:Dictionary=game._snapshot()
	snapshot.ground_drops=[]
	test.expect(game._load_save(snapshot) and drops.piles().is_empty(),"empty saved world stays empty")
	snapshot.erase("ground_drops")
	test.expect(game._load_save(snapshot) and drops.piles().size()==GroundDrops.TRAIL_ITEMS.size(),"legacy save gets trail supplies without carrying over other piles")
	drops.load_data([null,{"area":"layer:9","x":22,"y":22,"items":{"bandage":1}},{"area":"layer:0","x":GameData.MAP_MIN.x*GameData.TILE-1,"y":22,"items":{"bandage":1}},{"area":"layer:0","x":512,"y":1040,"items":{"bandage":1,"timber":-1,"moon_blade":1,"rubble":1.5,"currency":2,"jade":"bad"}}])
	test.expect(drops.save_data().size()==1 and drops.piles()[Vector2(512,1040)]=={"bandage":1},"bad locations, types, counts and non-items are ignored")
	drops.load_data([{"area":"layer:0","x":-1,"y":22,"items":{"bandage":1}}])
	test.expect(drops.piles().get(Vector2(-1,22))=={"bandage":1},"negative positions within the expanded world retain real cargo")

func _large_bag() -> void:
	var ui:InventoryUI=game.inventory_ui
	for id in FoodSystem.GRAINS:
		inv.items[id]=1
		if inv.items.size()>=55: break
	CanonTests.prepare_cultivator(game)
	await test.key(KEY_I)
	await game.get_tree().process_frame
	var index:=ui._entries.size()-1
	test.expect(index>=48 and ui.slots.size()>index,"items remain accessible after the first 48 slots")
	if ui.slots.size()>index:
		ui.scroll.ensure_control_visible(ui.slots[index])
		await test.click(ui.slots[index])
		test.expect(ui.selected_id=="capture:0" and ui.portrait.visible and ui.portrait.texture!=null and ui.detail_drop.disabled and ui.drop_all.disabled,"unrefined Gu retains artwork and drop protection at end of a long bag")
	await test.key(KEY_I)

func _village_economy() -> void:
	game.enter_house(World.HOUSE_DATA[1])
	var ledger:CommissionLedger=game.commissions
	var ui:VillageUI=game.village_ui
	inv.items={"moon_petals":981,"timber":6,"bandage":990}
	player.crystals=600
	ui.show_service("shop")
	await test.click(ui.supply_buttons.moon_petals)
	test.expect(inv.get_item_count("moon_petals")==981 and player.crystals==600,"nine free spaces cannot buy a ten-petal pack or consume currency")
	test.expect(not game.buy_supply("bandage",1) and player.crystals==600,"a full stack cannot be charged")
	test.expect(not game.buy_supply("bamboo_wine",-1) and not game.buy_supply("jade",1) and not game.buy_supply("timber",1) and player.crystals==600,"shop refuses negative, forged and unavailable offers")
	inv.remove_item("moon_petals")
	await test.click(ui.supply_buttons.moon_petals)
	ui.close()
	test.expect(game._load_save() and inv.get_item_count("moon_petals")==990 and player.crystals==599,"a single purchase saves the exact ten petals and price")
	var original:String=game.character_id
	game.character_id="missing_profile"
	var bag:=inv.items.duplicate()
	var discovered:=player.discovered.duplicate()
	var captures:=player.captured.duplicate(true)
	var remaining:int=game.gu_shop_remaining("jade_skin")
	test.expect(not game.buy_supply("jade",4) and not game.sell_supply("timber") and bag==inv.items and player.crystals==599,"failed save restores village purchases and sales")
	test.expect(remaining>0 and not game.buy_gu("jade_skin") and player.captured==captures and player.discovered==discovered and game.gu_shop_remaining("jade_skin")==remaining and not game.jade_gu_purchased and player.crystals==599,"failed Gu purchase restores rare stock, discovery, bag and funds")
	test.expect(not ledger.accept("timber",game) and not ledger.state("timber").accepted,"failed save cannot accept a commission")
	game.character_id=original
	test.expect(ledger.accept("timber",game) and not ledger.submit("timber",game) and ledger.ready("timber",game) and inv.items==bag and player.crystals==599,"a full bag preserves the accepted commission, all materials and funds")
	inv.remove_item("moon_petals",10)
	game.character_id="missing_profile"
	bag=inv.items.duplicate()
	test.expect(not ledger.submit("timber",game) and ledger.ready("timber",game) and ledger.state("timber").completed==0 and ledger.state("timber").remaining==0 and inv.items==bag and player.crystals==599,"failed commission save refunds materials and clears reward and cooldown")
	game.character_id=original
	test.expect(ledger.submit("timber",game) and game._load_save() and not ledger.submit("timber",game) and player.crystals==609 and not inv.has_item("timber") and inv.get_item_count("moon_petals")==990,"one retry grants the entire reward exactly once across reload")
	game.exit_house(false)
	game.enter_house(World.HOUSE_DATA[0])
	test.expect(not game.buy_supply("jade",4) and not game.buy_supply("bandage",-1) and player.crystals==609,"clinic accepts only its own merchandise at the posted price")
