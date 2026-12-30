class_name ShangCityTests
extends RefCounted

var game: Node
var city: ShangCity
var test:=CanonTests.new()

func click_action(id: String) -> void:
	await game.get_tree().process_frame
	city.ui.scroll.ensure_control_visible(city.ui.buttons[id])
	await game.get_tree().process_frame
	await test.click(city.ui.buttons[id])

func shot(label: String) -> void:
	print("SHANGTEST render "+label)
	game.logs.clear()
	game._update_camera(0)
	game.camera.reset_smoothing()
	game.camera.force_update_scroll()
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	test.expect(game.get_viewport().get_texture().get_image().save_png("res://shot_shang_"+label+".png")==OK,"rendered "+label)

func approach(id: String) -> void:
	game.player.position=ShangCityData.ORIGIN+Vector2(ShangCityData.building(id).pos)+Vector2(0,65)
	game._update_camera(0)
	game.camera.reset_smoothing()
	game.camera.force_update_scroll()

func _walkable(path:PackedVector2Array) -> bool:
	if path.size()<2: return false
	for i in range(1,path.size()):
		var steps:=maxi(1,ceili(path[i-1].distance_to(path[i])/3))
		for j in steps+1:
			if city.collides(path[i-1].lerp(path[i],float(j)/steps),12): return false
	return true

func _routes() -> void:
	var art:={}
	var map:=city.ui.street_map
	for id:String in ShangCityData.SERVICES:
		var icon:=ShangCityData.illustration(id)
		test.expect(not art.has(icon) and city.ui.buttons["Route_"+id].icon==icon and icon.atlas==RegionArt.SHANG_HOUSES,"own icon in the guide "+id)
		art[icon]=true
		test.expect(map.targets.has(id) and Rect2(Vector2.ZERO,map.size).encloses(map.targets[id]),"clickable city entrance "+id)
		var start:=ShangCityData.destination(id)
		for dest:String in ShangCityData.SERVICES:
			if dest==id: continue
			var path:=city.streets.path(city,start,dest)
			test.expect(_walkable(path) and path[0]==start and path[-1]==ShangCityData.destination(dest),"collision-free street route "+id+" -> "+dest)
	var saved:Vector2=game.player.position
	var turn:=ShangCityData.ORIGIN+Vector2(430,1080)
	game.player.position=turn
	var pace:=PlayerStatus.movement(game,Vector2.RIGHT)
	test.expect(is_equal_approx(pace.value,game.player.speed+game.player.spd_bonus) and not pace.factors.any(func(f):return f[0] in ["湿地","地形坡度"]),"surface under the commercial district cannot slow city movement")
	var target:Rect2=map.targets.stones
	await test.pointer(map.global_position+target.get_center(),MOUSE_BUTTON_LEFT)
	test.expect(city.guide=="stones" and not city.ui.visible and city.route().size()>2 and _walkable(city.route()),"clicking the gemstone shop avoids the inn")
	city.queue_redraw()
	await shot("routed")
	await test.click(game.hud.map_hitbox)
	test.expect(city.ui.visible and city.ui.mode=="travel","city minimap opens the street guide")
	if city.ui.visible:
		await click_action("Route_stones")
		test.expect(city.guide=="" and city.route().is_empty(),"repeat cancels street route")
		await test.key(KEY_M)
		await click_action("Route_gate")
		test.expect(city.guide=="gate" and city.prompt().contains("南门") and city.prompt().contains("行客栈") and _walkable(city.route()),"gate directions do not hide the nearby inn or vice versa")
	city.guide=""
	game.player.position=saved
	city.queue_redraw()

func _return_trips() -> void:
	var start:Vector2=game.player.position
	var p:=TerrainLayers.center(SouthTerrain.destination("shangliang"))
	game.change_layer(0,p,false)
	await test.key(KEY_E)
	test.expect(city.active and city.return_pos==p and city.prompt().contains("商量山山道"),"walk into city at Shang Liang Mountain")
	if city.active:
		var character:String=game.character_id
		game.character_id="missing_profile"
		var gate:Vector2=game.player.position
		test.expect(not city.leave() and city.active and game.player.position==gate and city.return_pos==p,"failed return save keeps traveler at city gate")
		game.character_id=character
		await test.key(KEY_E)
		if city.ui.visible and city.ui.buttons.has("LeaveCity"): await click_action("LeaveCity")
		test.expect(not city.active and game.player.position==p and game._load_save() and game.player.position==p,"click to return to the real mountain entrance and reload")
	var harbour:=TerrainLayers.center(FiveRegions.destination("e_sail"))
	game.change_layer(0,harbour,false)
	test.expect(city.enter() and city.return_title().contains("归帆埠"),"caravan records a real eastern port")
	if city.active:
		test.expect(game._load_save() and city.active and city.return_pos==harbour and city.leave() and game.player.position==harbour,"far port survives a city reload and return")
	game.change_layer(0,start,false)

func run(main: Node) -> void:
	game=main
	city=game.shang_city
	test.game=game
	game.set_process(false)
	await test.start_character()
	game.player.crystals=1000
	game.player.position=Vector2(512,1040)
	var origin:Vector2=game.player.position
	city.ui.open()
	await shot("preview")
	await click_action("EnterCity")
	test.expect(city.active and not city.ui.visible and not game.paused,"actual travel button enters walkable city")
	test.expect(not game.world.on_surface() and game.active_enemies().is_empty() and game.active_npcs().is_empty(),"city isolates Qingmao wildlife and residents")
	test.expect(not game.world.collides(game.player.position.x,game.player.position.y,12),"arrival position is walkable")
	city.seed_value=8189
	var p:Vector2=game.player.position
	game.world.move_body(game.player,50,-30,12)
	test.expect(game.player.position.distance_to(p)>40,"city uses actual world movement")
	await shot("street")
	await test.key(KEY_M)
	test.expect(city.ui.visible and game.paused,"M opens city guide and pauses")
	await shot("guide")
	test.expect(game.get_viewport_rect().encloses(city.ui.panel.get_global_rect()),"city guide fits viewport")
	await _routes()
	if city.ui.visible: await test.key(KEY_ESCAPE)
	var cash:int=game.player.crystals
	test.expect(not city.buy_stone(1) and game.player.crystals==cash,"cannot purchase remotely")
	approach("stones")
	await test.key(KEY_E)
	test.expect(city.ui.visible and city.ui.mode=="stones","E opens stone service")
	await shot("stones")
	var id:int=city.offers[0].id
	await click_action("BuyStone_"+str(id))
	test.expect(city.stones.size()==1 and game.player.crystals==cash-12,"purchase consumes real money")
	test.expect(not city.buy_stone(id),"same rock cannot be purchased twice")
	var sealed:Dictionary=city.stone_result(city.stones[0],true)
	var snapshot:Dictionary=game._snapshot()
	city.ui.close()
	test.expect(game._load_save(snapshot),"city snapshot reload accepted")
	test.expect(city.active and city.stones.size()==1 and city.stone_result(city.stones[0],true)==sealed,"unopened stone identity and outcome persist")
	approach("stones")
	var caps:int=game.player.captured.size()
	var inv:Inventory=game.get_node("/root/Inv")
	var rubble:int=inv.get_item_count("rubble")
	var result:=city.open_stone(id,true)
	test.expect(not result.is_empty() and city.stones.is_empty(),"opening consumes exactly one purchased stone")
	test.expect((game.player.captured.size()==caps+1 if result.kind=="live" else inv.get_item_count("rubble")==rubble+1),"opening produces actual unrefined Gu or rubble")
	cash=game.player.crystals
	test.expect(city.open_stone(id,true).is_empty() and cash==game.player.crystals,"cannot claim opening twice")
	# Deterministic outcome boundaries, without consuming or changing production RNG.
	var found:Dictionary={}
	var consistent:=true
	var live_row:Dictionary={}
	for rock_id in range(1,600):
		var row:={"id":rock_id,"tier":2}
		var outcome:=city.stone_result(row,true)
		found[outcome.kind]=true
		if outcome.kind=="live":
			consistent=consistent and city.stone_result(row,false).kind in ["live","broken"]
			if rock_id>city.serial: live_row=row
		if found.size()==4: break
	test.expect(found.has("empty") and found.has("dead") and found.has("live") and found.has("broken"),"all four stone outcomes exist")
	test.expect(consistent,"method changes survival, not sealed content")
	if not live_row.is_empty():
		city.serial=int(live_row.id)
		city.offers=[live_row.duplicate()]
		caps=game.player.captured.size()
		var owned:int=game.get_node("/root/Gus").owned_gus.size()
		test.expect(city.buy_stone(int(live_row.id)),"buy a sealed live-Gu fixture via actual purchase")
		var live:=city.open_stone(int(live_row.id),true)
		test.expect(live.get("kind","")=="live" and game.player.captured.size()==caps+1 and game.get_node("/root/Gus").owned_gus.size()==owned,"live prize enters unrefined list without granting a refined instance")
		result=live
	else: test.expect(false,"live-Gu fixture found")
	cash=game.player.crystals
	# Fail a real write by temporarily selecting a missing profile; resources must roll back.
	id=int(city.offers[0].id)
	var before:Dictionary=city.save_data()
	var character_id:String=game.character_id
	game.character_id="missing_profile"
	test.expect(not city.buy_stone(id) and city.stones==before.stones and city.offers==before.offers and cash==game.player.crystals,"purchase rollback on save failure")
	game.character_id=character_id
	# Extraction must retain both the stone and money if writing the result fails.
	id=int(city.offers[0].id)
	test.expect(city.buy_stone(id),"purchase rollback fixture for extraction")
	before=city.save_data()
	cash=game.player.crystals
	caps=game.player.captured.size()
	rubble=inv.get_item_count("rubble")
	game.character_id="missing_profile"
	test.expect(city.open_stone(id,true).is_empty() and city.stones==before.stones and game.player.crystals==cash and game.player.captured.size()==caps and inv.get_item_count("rubble")==rubble,"extraction rollback preserves stone money and reward")
	game.character_id=character_id
	city.notice=result.text
	city.ui.last_result=result
	city.ui.open("stones")
	city.ui.stone_view.reveal(result)
	await game.get_tree().create_timer(1.6).timeout
	await shot("opened")
	city.ui.close()
	# Actual melee and projectile geometry share the city building collision.
	approach("stones")
	game.player.position=ShangCityData.ORIGIN+Vector2(430,595)
	game.player.atk_cd=0
	game.basic_attack(ShangCityData.ORIGIN+Vector2(430,540))
	test.expect(game.world.destruction.health("shang:stones")==1080,"ordinary fists cannot demolish a city shop")
	game.player.atk_cd=0
	game.player.gu_effects.brute_left=1
	game.basic_attack(ShangCityData.ORIGIN+Vector2(430,540))
	test.expect(game.world.destruction.health("shang:stones")==1073,"strengthened melee overcomes city masonry")
	game.player.gu_effects.brute_left=0
	var prop:WorldProp=city.props[0]
	var left:=ShangCityData.ORIGIN+Vector2(370,535)
	game.spawn_projectile(left+Vector2(0,60),Vector2(0,-520),1440,"none","player",{})
	game._update_projectiles(0.2)
	test.expect(prop.structure.hp[0]==0 and city.available("stones") and not city.collides(left,12),"city projectile opens one bay while the shop remains usable")
	game.strike_world(game.player.position,85,3000,"none",Vector2.UP,-1,false,"shang:stones")
	test.expect(prop.broken and prop.collapse_elapsed==0 and not city.available("stones"),"collapse starts and service closes")
	var behind:=ShangCityData.ORIGIN+Vector2(430,418)
	test.expect(city.streets.path(city,behind,"stones").size()==2,"fallen hall leaves a direct path")
	test.expect(not game.world.collides(ShangCityData.ORIGIN.x+430,ShangCityData.ORIGIN.y+540,12),"collapsed building releases collision")
	cash=game.player.crystals
	test.expect(not city.buy_stone(id) and game.player.crystals==cash,"ruined shop cannot transact")
	game.paused=true
	for frame in 24:
		prop.collapse_elapsed=float(frame)/23*CollapseAnimation.DURATION
		prop.queue_redraw()
		await shot("collapse_%02d"%frame)
	print("SHANGTEST restore collapsed city")
	snapshot=game._snapshot()
	game._load_save(snapshot)
	print("SHANGTEST repair and services")
	test.expect(game.world.destruction.broken("shang:stones"),"city damage survives load")
	approach("stones")
	for item in game.world.destruction.repair_cost("shang:stones"): inv.add_item(item,100)
	test.expect(game.repair_world_object("shang:stones"),"actual repair restores city building")
	test.expect(city.available("stones"),"repaired shop resumes service")
	var detour:=city.streets.path(city,behind,"stones")
	test.expect(detour.size()>2 and _walkable(detour),"repaired walls invalidate the route")
	approach("guild")
	inv.add_item("timber",12)
	cash=game.player.crystals
	test.expect(city.deliver("timber") and game.player.crystals==cash+80,"order rewards actual delivery")
	test.expect(not city.deliver("timber"),"order cannot reward twice")
	approach("market")
	test.expect(city.buy_supply("bandage"),"market buys real inventory item")
	var stock_before:int=inv.get_item_count("bandage")
	inv.items.bandage=Inventory.MAX_STACK*10
	cash=game.player.crystals
	test.expect(not city.buy_supply("bandage") and game.player.crystals==cash,"full inventory never consumes payment")
	inv.items.bandage=stock_before
	approach("inn")
	game.player.hp=50
	test.expect(city.rest() and game.player.hp==85,"inn paid recovery")
	approach("arena")
	print("SHANGTEST arena")
	game.player.hp=game.player.max_hp
	city.ui.open("arena")
	await shot("arena_menu")
	cash=game.player.crystals
	await click_action("StartBout")
	test.expect(city.bout and game.player.crystals==cash-20 and is_instance_valid(city.opponent),"real arena button spawns fighting opponent")
	test.expect(not city.finish_bout(true),"cannot claim victory while opponent lives")
	test.expect(not city.leave(),"cannot travel during bout")
	var end:Vector2=game.player.position
	game.world.move_body(game.player,-2000,0,12)
	test.expect(ShangCityData.arena_rect().has_point(game.player.position),"arena confines combatants")
	game.player.position=end
	city.opponent.position=game.player.position+Vector2(40,0)
	city.opponent.tick(0.1,game)
	var health:float=game.player.hp
	city.opponent.tick(0.6,game)
	test.expect(game.player.hp<health,"opponent windup delivers real damage")
	city.opponent.take_damage(city.opponent.max_hp*0.5,game)
	test.expect(city.opponent.is_bleeding() and city.bout and not city.opponent.defeated,"arena half-health opponent bleeds during the bout")
	await shot("arena_combat")
	city.opponent.take_damage(1000,game)
	test.expect(city.opponent.defeated and not city.opponent.is_bleeding(),"arena defeat stops bleeding before deferred settlement")
	await game.get_tree().process_frame
	test.expect(not city.bout and city.wins==1 and game.player.crystals==cash+30,"defeat settles exactly one victory")
	cash=game.player.crystals
	test.expect(not city.finish_bout(true) and game.player.crystals==cash,"victory cannot pay twice")
	city.ui.close()
	for level in [1,2]:
		approach("arena")
		city.wins=level*10
		cash=game.player.crystals
		test.expect(city.start_bout() and city.bout_level==level and game.combat.receipt_left==0,"new tier shows no stale winnings")
		var prize:=80 if level==1 else 120
		city.opponent.take_damage(999,game)
		var old_id:String=game.character_id
		game.character_id="missing_profile"
		test.expect(not city.finish_bout(true) and city.bout and game.player.crystals==cash-20 and game.combat.receipt_left==0,"failed payout rolls back")
		game.character_id=old_id
		await game.get_tree().process_frame
		test.expect(not city.bout and city.wins==level*10+1 and game.player.crystals==cash-20+prize and game.combat.money==prize,"tier pays one prize after successful retry")
		test.expect(not city.finish_bout(true) and game.player.crystals==cash-20+prize,"tier cannot pay twice")
		city.ui.close()
	approach("arena")
	game.player.hp=game.player.max_hp
	test.expect(city.start_bout(),"second match starts")
	snapshot=game._snapshot()
	game._load_save(snapshot)
	test.expect(city.active and not city.bout and city.losses==1,"reloading unfinished bout records a single forfeiture")
	snapshot=game._snapshot()
	game._load_save(snapshot)
	test.expect(city.losses==1,"saved forfeiture is not counted twice")
	test.expect(city.leave() and game.player.position.distance_to(origin)<2 and game.world.on_surface(),"return restores exact Qingmao location")
	await _return_trips()
	# Old saves retain all existing behavior and receive an empty city state.
	snapshot=game._snapshot()
	snapshot.erase("shang_city")
	game._load_save(snapshot)
	test.expect(not city.active and city.wins==0 and city.stones.is_empty(),"old saves get safe city defaults")
	var invalid:Dictionary=game._snapshot()
	invalid.shang_city.offers=[{"id":1,"tier":99}]
	test.expect(not game.character_saves._valid_snapshot(invalid),"malformed city data rejected before load")
	invalid=game._snapshot()
	invalid.shang_city.return_pos=["bad",0]
	test.expect(not game.character_saves._valid_snapshot(invalid),"malformed return coordinates rejected")
	game.player.body.reset_full()
	game.player.hp=game.player.max_hp
	await shot("qingmao_ground")
	for sample in [{"name":"forest_ground","pos":Vector2(800,480)},{"name":"moss_ground","pos":Vector2(704,1552)},{"name":"gravel_ground","pos":Vector2(1568,1392)}]:
		game.player.position=game.world.safe_outdoor_position(sample.pos)
		await shot(sample.name)
	# An actual fatal hit inside the arena obeys the character permadeath marker.
	game.paused=false
	game.player.body.reset_full()
	game.player.hp=game.player.max_hp
	game.player.position=Vector2(512,1040)
	test.expect(city.enter(),"revisit city for death boundary")
	approach("arena")
	test.expect(city.start_bout(),"death test begins real match")
	game.player.iframes=0
	game.damage_player(100000)
	test.expect(game.player.dead and game.character_saves.is_dead(game.character_id),"arena lethal damage permanently seals character")
	test.expect(game.character_saves.load_character(game.character_id).is_empty(),"dead arena character cannot be loaded")
	print("SHANGTEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	game.get_tree().quit(0 if test.failures.is_empty() else 1)
