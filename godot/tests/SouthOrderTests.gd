extends SceneTree

# 只在 check_game.py 的隔离窗口副本中用 --script res://tests/SouthOrderTests.gd 运行。
const BANKS := "southland_banks"
const GORGE := "southland_gorge"
const RIDGES := "southland_ridges"
var test:=CanonTests.new()
var road:=preload("res://tests/SouthWildsTests.gd").new()
var game:Node
var ledger:CommissionLedger
var inv:Inventory
var ui:VillageUI
var places:Dictionary={}

func _initialize() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Gudao-QA-"):
		push_error("Southern commissions require isolated user data")
		quit(1)
		return
	_run.call_deferred()

func _run() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await game.wait_for_world()
	game.set_process(false)
	test.game=game
	await test.start_character(false)
	ledger=game.commissions
	inv=root.get_node("Inv")
	ui=game.village_ui
	road.test=test
	road.game=game
	road.world=game.world
	road.player=game.player
	for site in World.EXPLORATION_SITES: places[site.id]=site
	test.expect(game.running and game.player.rank==0,"mortal start")
	var aperture:Dictionary=game.player.aperture.save_data()
	var clock:float=game.timeline.clock
	_legacy()
	await _orders()
	test.expect(game.player.aperture.save_data()==aperture and game.timeline.clock==clock and not game.journal.visible,"no cultivation, reading or elapsed time required")
	print("SOUTHORDERROUTE steps=%d visits=%d"%[road.steps,game.visited_sites.size()])
	print("SOUTHORDERTEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	quit(0 if test.failures.is_empty() else 1)

func _legacy() -> void:
	var old:Dictionary=game._snapshot().duplicate(true)
	old.version=5
	var door:Vector2=MountainJourney.house("archive").pos+Vector2(0,40)
	old.waypoint=[door.x,door.y]
	old.waypoint_name=MountainJourney.house("archive").name
	old.erase("waypoint_counter")
	old.erase("commissions")
	test.expect(game.character_saves._valid_snapshot(old) and game._load_save(old) and ledger.states.is_empty(),"no ledger in a version 5 snapshot")
	test.expect(game.waypoint==door and game.waypoint_counter=="","old building flag at a counter remains an ordinary destination")
	old.version=6
	old.commissions={"timber":{"completed":2,"remaining":42.0},"south_trail":{"accepted":true},"east_trail":{"completed":1}}
	test.expect(game.character_saves._valid_snapshot(old) and game._load_save(old) and ledger.states.size()==3,"version 6 orders load without southern entries")
	for id in [BANKS,GORGE,RIDGES]:
		test.expect(not ledger.state(id).accepted and ledger.state(id).completed==0,"new order starts unclaimed "+id)
	test.expect(CommissionLedger.ORDERS.mountain_notes.sites.size()==9 and CommissionLedger.ORDERS.has("rubble"),"original survey and material orders remain")

func _counter(id:String) -> bool:
	var door:Vector2=MountainJourney.house(id).pos+Vector2(0,50)
	if not road._walk(TerrainLayers.cell_at(door)): return false
	await test.key(KEY_E)
	test.expect(game.current_house_id==id and ledger.at_counter(game),"enter working counter "+id)
	game.player.position=HouseInterior.ORIGIN+HouseInterior.DESK_FOCUS+Vector2(0,25)
	await test.key(KEY_E)
	await process_frame
	await process_frame
	for button in ui.actions.get_children():
		if button is Button and button.text.begins_with("山寨委托"):
			ui.action_scroll.ensure_control_visible(button)
			await test.click(button)
			var opened:bool=ui.mode=="commissions" and ui.order_buttons.has_all([BANKS,GORGE,RIDGES])
			test.expect(opened,"commission menu via service button "+id)
			return opened
	test.expect(false,"missing commission entry "+id)
	return false

func _capture(id:String,label:String) -> void:
	await process_frame
	await process_frame
	var card:Control=ui.order_buttons[id].get_parent().get_parent().get_parent()
	ui.action_scroll.scroll_vertical=roundi(card.position.y)
	await test._capture_commission("south_"+label)
	test.expect(ui.action_scroll.get_global_rect().grow(1).encloses(card.get_global_rect()),"whole card visible "+label)

func _map_orders() -> bool:
	await test.key(KEY_M)
	for button in game.minimap_ui.find_children("*","Button",true,false):
		if button.text=="山寨委托" and button.is_visible_in_tree():
			await test.click(button)
			var opened:bool=ui.visible and ui.mode=="commissions" and not game.journal.visible
			test.expect(opened,"M opens commissions on layer "+str(game.world.layer))
			return opened
	test.expect(false,"commission link missing on layer "+str(game.world.layer))
	return false

func _mark(order:String,destination:String) -> void:
	var counter:bool=destination in CommissionLedger.COUNTERS
	var place:Dictionary=MountainJourney.house(destination) if counter else places[destination]
	var point:Vector2=place.pos+Vector2(0,40) if counter else TerrainLayers.center(place.pos)
	var before:Vector2=game.player.position
	var visits:Dictionary=game.visited_sites.duplicate()
	var orders:=ledger.save_data()
	var bag:=inv.items.duplicate()
	await test._click_order_route(order)
	test.expect(game.waypoint_layer==0 and game.waypoint==point and game.waypoint_name==place.name,"route "+order+" -> "+destination)
	test.expect(game.waypoint_counter==(destination if counter else ""),"only a counter route carries service identity "+destination)
	test.expect(game.player.position==before and game.visited_sites==visits and ledger.save_data()==orders and inv.items==bag,"marking cannot move, survey, transact or gather "+destination)

func _navigation() -> Array:
	return [game.waypoint,game.waypoint_name,game.waypoint_layer,game.waypoint_notified,game.waypoint_counter,game.waypoint_guidance(),FileAccess.get_sha256(game.SAVE_PATH)]

func _failed_route(order:String) -> void:
	var before:Array=_navigation()
	var original:String=game.character_id
	game.character_id="missing_profile"
	await test._click_order_route(order)
	game.character_id=original
	test.expect(_navigation()==before and ui.message.text.contains("保存失败"),"failed route switch retains the previous saved guide "+order)

func _cancel() -> void:
	var orders:=ledger.save_data()
	var visits:Dictionary=game.visited_sites.duplicate()
	var pos:Vector2=game.player.position
	await test.key(KEY_M)
	var before:Array=_navigation()
	var original:String=game.character_id
	game.character_id="missing_profile"
	await test.click(game.minimap_ui.clear_button)
	game.character_id=original
	test.expect(_navigation()==before and not game.minimap_ui.clear_button.disabled,"failed cancellation preserves navigation and allows retry")
	await test.click(game.minimap_ui.clear_button)
	test.expect(game.waypoint==Vector2.ZERO and game.waypoint_name.is_empty() and game.waypoint_guidance().is_empty() and MapPlaces.next_target(game)==Vector2.ZERO,"cancel removes the flag and the walking guide")
	await test.key(KEY_ESCAPE)
	var saved:Dictionary=game.character_saves.load_character(game.character_id)
	test.expect(game.waypoint_counter=="" and saved.get("waypoint_counter","")=="","cancel clears the service identity in memory and on disk")
	test.expect(saved.waypoint_name.is_empty() and saved.waypoint[0]==0 and saved.waypoint[1]==0 and ledger.save_data()==orders and visits==game.visited_sites and game.player.position==pos,"cancel persists without changing orders, visits or position")

func _guide(point:Vector2,label:String) -> void:
	var guide:Dictionary=game.waypoint_guidance()
	test.expect(guide.get("target")==point and MapPlaces.next_target(game)==point and guide.get("transition","").begins_with(label),"HUD and map agree on "+label)

func _walk_cave(target:Vector2) -> bool:
	var grid:=AStarGrid2D.new()
	grid.region=Rect2i(Vector2i.ZERO,TerrainLayers.UNDER_SIZE)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	for y in grid.region.size.y:
		for x in grid.region.size.x:
			var cell:=Vector2i(x,y)
			if game.world.blocks.solid(cell,game.world.layer): grid.set_point_solid(cell)
	var path:Array[Vector2i]=grid.get_id_path(TerrainLayers.cell_at(game.player.position),TerrainLayers.cell_at(target))
	for cell in path:
		var step:Vector2=TerrainLayers.center(cell)-game.player.position
		game.world.move_body(game.player,step.x,step.y,game.player.radius)
		if game.player.position.distance_to(TerrainLayers.center(cell))>0.1: break
		game.fog.reveal(game.player.position,game.fog.radius_world())
	var reached:bool=not path.is_empty() and game.player.position.distance_to(target)<0.1
	test.expect(reached,"walk cave passage to "+str(target))
	return reached

func _underground() -> bool:
	var bamboo:Dictionary=TerrainLayers.ENTRANCES[0]
	var exit_gate:Dictionary=TerrainLayers.ENTRANCES[2]
	var west:Dictionary=TerrainLayers.STAIRS[0]
	if not road._walk(TerrainLayers.cell_at(bamboo.pos)): return false
	await test.key(KEY_E)
	test.expect(game.world.layer==1 and game.player.position==bamboo.landing,"enter bamboo shaft with the shop marker active")
	_guide(exit_gate.landing,exit_gate.name)
	if not await _map_orders(): return false
	# 从竹林地穴看，直投地表坐标会误选柳林。算上山脚地穴的出口则渡口营更近。
	await _mark(BANKS,"southland_ferry")
	_guide(exit_gate.landing,exit_gate.name)
	await test.key(KEY_ESCAPE)
	if not _walk_cave(west.upper): return false
	await test.key(KEY_E)
	test.expect(game.world.layer==2 and game.player.position==west.lower,"descend west stair without losing destination")
	if not _walk_cave(TerrainLayers.SITES[4].pos): return false
	if not await _map_orders(): return false
	await _mark("counter","archive")
	await _failed_route(RIDGES)
	await _mark(RIDGES,"southland_fir")
	_guide(west.lower,west.name)
	await test.key(KEY_ESCAPE)
	await _cancel()
	test.expect(game._load_save() and game.world.layer==2 and game.waypoint_guidance().is_empty(),"cancel survives a deep-cave reload")
	if not await _map_orders(): return false
	await _mark(GORGE,"southland_scree")
	await test.key(KEY_ESCAPE)
	_guide(west.lower,west.name)
	await test.key(KEY_M)
	await process_frame
	await RenderingServer.frame_post_draw
	var image:Image=root.get_texture().get_image()
	test.expect(image.save_png("res://shot_commission_south_deep_%d.png"%image.get_width())==OK,"deep route screenshot")
	await test.key(KEY_ESCAPE)
	if not _walk_cave(west.lower): return false
	await test.key(KEY_E)
	_guide(exit_gate.landing,exit_gate.name)
	if not _walk_cave(exit_gate.landing): return false
	await test.key(KEY_E)
	test.expect(game.world.on_surface() and game.player.position==exit_gate.pos and game.waypoint==TerrainLayers.center(places.southland_scree.pos),"E exits at the foothill shaft with the gorge still marked")
	_guide(game.waypoint,"")
	return true

func _ordinary_door() -> void:
	# 通过山志检索同名、同坐标的建筑，覆盖委托标点后让柜台停办。
	var door:Vector2=game.waypoint
	var title:String=game.waypoint_name
	var search:LineEdit=game.minimap_ui.search
	await test.key(KEY_M)
	search.text=title
	search.text_changed.emit(title)
	search.grab_focus()
	await test.key(KEY_ENTER)
	test.expect(game.waypoint==door and game.waypoint_name==title and game.waypoint_counter=="","ordinary atlas selection replaces identical commission flag")
	await test.key(KEY_ESCAPE)
	test.expect(game._load_save() and game.waypoint_counter=="","ordinary building flag reloads without service identity")
	game.residents.archive.hostile=true
	game._update_waypoint()
	test.expect(game.waypoint==door and game.waypoint_name==title and game.waypoint_guidance().get("target")==door,"closing the academy never redirects ordinary map navigation")
	game.residents.archive.hostile=false

func _return_routes() -> void:
	if not await _map_orders(): return
	test.expect(ledger.ready("rubble",game) and ledger.next_site("rubble",game).is_empty(),"six or more stones switch gathering to hand-in")
	await _mark("rubble","archive")
	await _mark(BANKS,"archive")
	test.expect(not ledger.state(BANKS).accepted and ui.message.text.contains("接取"),"surveyed but unaccepted route offers acceptance")
	await _mark(GORGE,"archive")
	test.expect(ui.message.text.contains("交付") and ui.order_buttons[GORGE].disabled,"remote finished survey sends player to hand-in")
	await test.key(KEY_ESCAPE)
	var saved:Dictionary=game.character_saves.load_character(game.character_id)
	game.clear_waypoint(false)
	test.expect(saved.get("waypoint_counter")=="archive" and game._load_save() and game.waypoint_counter=="archive" and game.world.house_at(game.waypoint).get("id")=="archive","recover the academy commission marker from disk")
	await _ordinary_door()
	if not await _map_orders(): return
	await _mark(GORGE,"archive")
	await test.key(KEY_ESCAPE)
	var progress:Dictionary=ledger.save_data()
	game.residents.archive.hostile=true
	game._update_waypoint()
	var shop:Dictionary=MountainJourney.house("shop")
	var shop_door:Vector2=shop.pos+Vector2(0,40)
	test.expect(game.waypoint_counter=="shop" and game.waypoint==shop_door and game.waypoint_name==shop.name and game.last_action_message.contains(shop.name),"closing the marked academy redirects to the open shop and notifies the player")
	_guide(shop_door,"")
	test.expect(game.save_game() and game._load_save() and game.waypoint_counter=="shop" and game.waypoint==shop_door,"redirected destination retains its purpose across save and reload")
	await _cancel()
	if not await _map_orders(): return
	await _failed_route(GORGE)
	await _mark(GORGE,"shop")
	test.expect(game.world.house_at(game.waypoint).get("id")=="shop","hostile academy skipped for the real shop entrance")
	await _capture(GORGE,"fallback")
	await _mark("south_trail","south_pass")
	var previous:Array=_navigation()
	game.residents.archive.hostile=false
	game.residents.shop.dead=true
	await test._click_order_route(GORGE)
	test.expect(ui.message.text.contains("停办") and ledger.next_counter(game).get("id")=="archive" and _navigation()==previous,"stale button rejected without overwriting the detour")
	await _mark(GORGE,"archive")
	await test.key(KEY_ESCAPE)
	var building:Dictionary=game.world.destruction.objects["house:archive"]
	var hp:float=building.hp
	building.hp=0.0
	game._update_waypoint()
	test.expect(game.waypoint_counter=="" and game.waypoint==Vector2.ZERO and game.waypoint_guidance().is_empty() and game.last_action_message.contains("取消") and ledger.save_data()==progress,"dead shopkeeper and collapsed academy cancel only the guide and notify the player")
	if not await _map_orders(): return
	test.expect(ledger.next_counter(game).is_empty() and ui.actions.find_child("OrderRoute_"+GORGE,true,false)==null and ui.actions.find_child("OrderRoute_"+BANKS,true,false)==null,"no acceptance or delivery route to a closed counter")
	building.hp=hp
	game.residents.shop.dead=false
	await test.key(KEY_ESCAPE)
	game._update_waypoint()
	test.expect(game.waypoint==Vector2.ZERO and game.save_game() and game._load_save() and game.waypoint_counter=="" and game.waypoint==Vector2.ZERO,"a cancelled commission flag stays cleared when counters reopen and after reload")

func _visit(id:String) -> bool:
	var site:Dictionary=places[id]
	if not road._walk(site.pos): return false
	test.expect(not game.visited_sites.has(id),"walking alone does not count "+id)
	if id=="southland_scree":
		var before:=_transaction()
		var original:String=game.character_id
		game.character_id="missing_profile"
		await test.key(KEY_E)
		game.character_id=original
		test.expect(not game.visited_sites.has(id) and not ledger.ready(GORGE,game) and _transaction()==before,"unsaved final survey cannot complete the order")
	await test.key(KEY_E)
	test.expect(game.visited_sites.has(id),"E records "+id)
	if ui.visible: await test.key(KEY_ESCAPE)
	return game.visited_sites.has(id)

func _transaction() -> Array:
	return [ledger.save_data(),game.player.crystals,inv.items.duplicate(),game.player.aperture.save_data(),FileAccess.get_sha256(game.SAVE_PATH)]

func _failed_click(id:String) -> void:
	var before:=_transaction()
	var original:String=game.character_id
	game.character_id="missing_profile"
	await test._click_order(id)
	game.character_id=original
	test.expect(ui.message.text.contains("保存失败") and before==_transaction(),"failed save restores order, wallet, bag and original file "+id)

func _deliver(id:String,item:String,count:int) -> void:
	var coins:int=game.player.crystals
	var bag:=inv.items.duplicate()
	bag[item]=inv.get_item_count(item)+count
	await test._click_order(id)
	test.expect(game.player.crystals==coins+60 and inv.items==bag,"exact payout "+id)
	test.expect(ledger.state(id).completed==1 and not ledger.state(id).accepted and ui.order_buttons[id].disabled,"one-time button closed "+id)
	var saved:Dictionary=game.character_saves.load_character(game.character_id)
	test.expect(saved.crystals==coins+60 and saved.inventory.get(item)==bag[item] and saved.commissions[id].completed==1,"payout and completion saved together "+id)
	test.expect(not ledger.accept(id,game) and not ledger.submit(id,game) and game.player.crystals==coins+60 and inv.items==bag,"no second payout "+id)

func _orders() -> void:
	if not await _counter("shop"): return
	await _capture(BANKS,"banks")
	await _capture(RIDGES,"ridges")
	await _failed_click(GORGE)
	await test._click_order(GORGE)
	test.expect(ledger.state(GORGE).accepted and ui.order_buttons[GORGE].disabled and not ledger.submit(GORGE,game),"accepted before departure, incomplete survey cannot pay")
	await test._click_order("rubble")
	await _mark("rubble","south_pass")
	await _mark(BANKS,"southland_willow")
	await _mark(GORGE,"southland_scree")
	test.expect(game.waypoint_guidance().target==HouseInterior.ORIGIN+Vector2(0,184) and MapPlaces.next_target(game)==game.waypoint,"shop guides first to exit and maps from doorway")
	await test.key(KEY_ESCAPE)
	game.exit_house(false)
	if not await _underground(): return
	# 先走三叉山，再由东向西折返。沿路只踏查，不领营地补给。
	for id in ["southland_fir","southland_hollow","southland_overlook","southland_talus"]:
		if not await _visit(id): return
		if id=="southland_hollow":
			if not await _map_orders(): return
			await _mark(RIDGES,"southland_overlook")
			test.expect(ledger.progress(RIDGES,game).contains("2/4") and not ledger.progress(RIDGES,game).contains(places[id].name),"detour skips both visits including current camp")
			await test.key(KEY_ESCAPE)
	test.expect(ledger.requirements_met(RIDGES,game) and not ledger.ready(RIDGES,game) and not ledger.requirements_met(GORGE,game),"all prior visits count independently of acceptance")
	if not await _map_orders(): return
	test.expect(inv.get_item_count("rubble")==3 and game.poi_cd.southland_talus>0,"three stones short and standing at a cooling source")
	# 新图中的东南断石台近于白骨山。先核对最近可采点，再核对两处冷却后的备选。
	test.expect(ledger.next_site("rubble",game).get("id")=="southeast_broken_stage","twenty steps to the nearest refreshed stone")
	await _mark("rubble","southeast_broken_stage")
	game.poi_cd.southeast_broken_stage=90.0
	ui.show_commissions()
	await process_frame
	await _mark("rubble","southland_scree")
	game.poi_cd.erase("southeast_broken_stage")
	await _mark(GORGE,"southland_gate")
	await _capture(GORGE,"detour")
	await test.key(KEY_ESCAPE)
	for id in ["southland_gate","southland_drift","southland_ledge"]:
		if not await _visit(id): return
	test.expect(not ledger.ready(GORGE,game) and ledger.next_site(GORGE,game).get("id")=="southland_scree" and ledger.progress(GORGE,game).contains("3/4"),"last unvisited gorge stop")
	if not await _visit("southland_scree"): return
	test.expect(ledger.ready(GORGE,game) and not ledger.submit(GORGE,game) and not ledger.accept(RIDGES,game),"no field transaction")
	for id in ["southland_shoal","southland_ferry","southland_isle"]:
		if not await _visit(id): return
	test.expect(not ledger.requirements_met(BANKS,game) and ledger.next_site(BANKS,game).get("id")=="southland_willow","east bank and island cannot substitute for west bank")
	if not await _visit("southland_willow"): return
	test.expect(game._load_save() and game.visited_sites.size()==12 and game.claimed_camps.is_empty() and ledger.ready(GORGE,game),"real visits and pending order survive reload without camp claims")
	test.expect(ledger.progress("mountain_notes",game).contains("0/9"),"southern visits do not fill the original nine stops")
	await _return_routes()
	if not await _counter("archive"): return
	for id in [RIDGES,BANKS]:
		await test._click_order(id)
		test.expect(ledger.ready(id,game) and not ui.order_buttons[id].disabled,"accept after visiting "+id)
	var extra:=inv.room_for("bandage")
	inv.add_item("bandage",extra)
	ui.show_commissions()
	var before:=_transaction()
	test.expect(ui.order_buttons[GORGE].disabled and not ledger.submit(GORGE,game) and before==_transaction() and ledger.ready(GORGE,game),"full stack retains funds and eligibility")
	inv.remove_item("bandage",3)
	ui.show_commissions()
	before=_transaction()
	test.expect(ui.order_buttons[GORGE].disabled and not ledger.submit(GORGE,game) and before==_transaction() and ledger.ready(GORGE,game),"three spaces cannot take four bandages, no partial payment")
	await _capture(GORGE,"capacity")
	await _deliver(RIDGES,"jade",1)
	inv.remove_item("bandage",extra-3)
	ui.show_commissions()
	await _failed_click(GORGE)
	test.expect(ledger.ready(GORGE,game) and not ui.order_buttons[GORGE].disabled,"retry without travelling again")
	await _deliver(GORGE,"bandage",4)
	await _deliver(BANKS,"bamboo_wine",2)
	await _capture(RIDGES,"paid")
	ui.close()
	var coins:int=game.player.crystals
	var bag:=inv.items.duplicate()
	test.expect(game._load_save() and ledger.at_counter(game),"reload the last hand-in at the academy")
	for id in [BANKS,GORGE,RIDGES]:
		test.expect(ledger.state(id).completed==1 and not ledger.accept(id,game) and not ledger.submit(id,game) and ledger.next_site(id,game).is_empty(),"paid once across reload "+id)
	# JSON 回读的数量可能为浮点数，逐项比较数值并核对物品种类。
	test.expect(game.player.crystals==coins and inv.items.size()==bag.size(),"saved wallet and inventory size remain exact")
	for item in bag:
		test.expect(inv.items.get(item)==bag[item],"saved item quantity "+item)
	test.expect(ledger.state("timber").completed==2 and ledger.state("timber").remaining==42 and ledger.state("south_trail").accepted and ledger.state("east_trail").completed==1,"original cooldown, acceptance and completion unchanged")
	var stale:=CommissionLedger.new()
	stale.load_data({BANKS:{"accepted":true,"completed":1}})
	test.expect(not stale.ready(BANKS,game) and not stale.submit(BANKS,game),"completed one-time order wins over stale acceptance")
