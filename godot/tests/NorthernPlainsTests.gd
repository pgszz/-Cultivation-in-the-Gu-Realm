extends RefCounted

const Data := preload("res://scripts/data/NorthernPlainsData.gd")
var test:=CanonTests.new()
var game:Node
var world:World
var steps:=0

func _shot(label:String) -> void:
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	test.expect(game.get_viewport().get_texture().get_image().save_png("res://shot_north_"+label+".png")==OK,"capture "+label)

func _map() -> void:
	var origin:Vector2=game.player.position
	var known:Array=game.fog.explored.keys()
	var old_id:=416*1152+400
	game.fog.load_data([old_id],1152,9)
	test.expect(game.fog.discovered(TerrainLayers.center(Vector2i(16,32))) and not game.fog.discovered(TerrainLayers.center(GameData.MAP_MIN+Vector2i(400,416))),"v9 fog stays at Qing Mao after the origin moves north")
	game.fog.load_data(known)
	game.clear_waypoint(false)
	await test.key(KEY_M)
	var ui:MiniMapUI=game.minimap_ui
	await test.click(ui.nav_buttons.world)
	await game.get_tree().process_frame
	await test.pointer(ui.world_atlas.global_position+ui.world_atlas.regions.north.get_center(),MOUSE_BUTTON_LEFT)
	var panel:=ui.northern
	var chart:=panel.chart
	await _shot("atlas")
	var image:=game.get_viewport().get_texture().get_image()
	var scale:Vector2=Vector2(image.get_size())/game.get_viewport_rect().size
	var grass:=image.get_pixelv(Vector2i((chart.global_position+chart.point(Vector2(60,330)))*scale))
	test.expect(grass.g>grass.r and grass.g>grass.b,"frame leaves the green grassland visible")
	test.expect(panel.is_visible_in_tree() and not ui.main_columns.visible and game.get_viewport_rect().encloses(panel.mark_button.get_global_rect()),"north map and mark button fit")
	test.expect(chart.boxes.size()==17 and Data.SITES.size()==17,"complete atlas")
	for id:String in Data.SITES:
		if not chart.boxes.has(id): continue
		var box:Rect2=chart.boxes[id]
		var clear:=Rect2(Vector2.ZERO,chart.size).encloses(box)
		for other in chart.boxes:
			if other!=id and box.intersects(chart.boxes[other]): clear=false
		await test.pointer(chart.global_position+box.get_center(),MOUSE_BUTTON_LEFT)
		test.expect(clear and chart.selected==id and panel.detail.get_parsed_text().contains(Data.SITES[id].fact),"individually selectable and sourced "+id)
	test.expect(game.waypoint==Vector2.ZERO and game.player.position==origin and game.fog.explored.keys()==known,"reading north does not reveal or travel")
	await test.click(panel.mark_button)
	var point:=TerrainLayers.center(Data.destination(chart.selected))
	test.expect(ui.mode=="local" and game.waypoint==point and game.waypoint_layer==0 and game.player.position==origin and game.fog.explored.keys()==known,"north link marks the corresponding surface tile")
	game.journal.close()
	test.expect(game._load_save() and game.waypoint==point and game.player.position==origin,"negative-coordinate destination survives load")
	game.clear_waypoint(false)
	await test.key(KEY_M)
	for gate:String in NorthTerrain.GATES.values():
		await test.click(ui.nav_buttons.world)
		await game.get_tree().process_frame
		await test.pointer(ui.world_atlas.global_position+ui.world_atlas.regions.north.get_center(),MOUSE_BUTTON_LEFT)
		await test.click(panel.gate_buttons[gate])
		test.expect(ui.mode=="local" and game.waypoint==TerrainLayers.center(SouthTerrain.destination(gate)) and game.player.position==origin and game.fog.explored.keys()==known,"mark south entrance without revealing terrain "+gate)
		game.clear_waypoint(false)
	game.journal.close()

# 只取地表道路，按四邻格实际调用角色碰撞，不借助游泳、跳跃或挖掘。
func _walk(goal:Vector2i) -> bool:
	var start:=TerrainLayers.cell_at(game.player.position)
	var queue:Array[Vector2i]=[start]
	var prev:={start:start}
	var i:=0
	while i<queue.size() and not prev.has(goal):
		var p:=queue[i]
		i+=1
		for dir:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var q:=p+dir
			if q.y> -250 or prev.has(q) or not GameData.MAP_RECT.has_point(q): continue
			if not world.road_tiles.has(GameData.surface_index(q.x,q.y)): continue
			var center:=TerrainLayers.center(q)
			if world.collides(center.x,center.y,game.player.radius): continue
			prev[q]=p
			queue.append(q)
	if not prev.has(goal): return false
	var path:Array[Vector2i]=[]
	var cursor:=goal
	while cursor!=start:
		path.append(cursor)
		cursor=prev[cursor]
	path.reverse()
	for cell in path:
		var point:=TerrainLayers.center(cell)
		var delta:Vector2=point-game.player.position
		world.move_body(game.player,delta.x,delta.y,game.player.radius)
		if world.water_at(point) or game.player.position.distance_to(point)>0.1: return false
		steps+=1
	game.fog.reveal(game.player.position,game.fog.radius_world())
	return true

func _field(id:String) -> void:
	game.logs.clear()
	game.last_action_message=""
	game.zone_banner_text=world.zone_name(world.zone_at(game.player.position))
	game.zone_banner_time=2
	game._update_camera(0)
	game.camera.reset_smoothing()
	game.camera.force_update_scroll()
	game._update_camera(0)
	world.queue_redraw()
	await _shot(id)

func _journey() -> void:
	var inv:Inventory=game.get_node("/root/Inv")
	var bandages:=inv.get_item_count("bandage")
	var timber:=inv.get_item_count("timber")
	var rubble:=inv.get_item_count("rubble")
	for edge:int in [NorthTerrain.SOUTH,NorthTerrain.PASS]:
		var valid:=true
		for dy in range(-3,4):
			game.player.position=TerrainLayers.center(Vector2i(0,edge+dy))
			var move:=PlayerStatus.movement(game,Vector2.UP)
			var expected:=""
			if absi(dy)<=2:
				if edge==NorthTerrain.SOUTH: expected="圣贤界壁" if dy<0 else "瘴气界壁"
				else: expected="甘草界壁" if dy<0 else "圣贤界壁"
			var walls:Array=move.factors.filter(func(f): return f[0].ends_with("界壁"))
			if walls!=([] if expected=="" else [[expected,0.85]]): valid=false
			if expected!="" and not world.interaction_prompt(game.player.position).begins_with(expected): valid=false
		test.expect(valid,"paired wall names, prompts and single penalty across five tiles at "+str(edge))
	game.player.position=TerrainLayers.center(SouthTerrain.destination("renyan"))
	await test.key(KEY_E)
	test.expect(game.last_action_message.contains("北原风柳滩"),"west trailhead names the northern destination")
	for id in ["willow","dufu","ge_camp","hongyan","mengqiu","icefield","snow","tianchuan","nuanzhao","longxiang","caofu","yutian","cong_valley","yueya","stone_forest","royal_plain","taiqiu"]:
		var ok:=_walk(Data.destination(id))
		test.expect(ok and world.exploration_at(game.player.position).get("id")==id,"walk on dry roads to "+id)
		if not ok: return
		if id in ["dufu","yueya","stone_forest","hongyan","yutian","taiqiu"]: await _field(id)
		await test.key(KEY_E)
		test.expect(game.visited_sites.has(id),"E surveys "+id)
		if id=="dufu": test.expect(game.last_action_message.contains("葛家营地"),"wood receipt keeps directions to the western camp")
		if Data.SITES[id].kind=="camp":
			test.expect(game.village_ui.visible,"camp visible "+id)
			await test.click(game.village_ui.camp_claim)
			test.expect(game.claimed_camps.has(id) and not game.claim_camp_supplies(id),"supplies granted once "+id)
			game.village_ui.close()
	var finish:Vector2=game.player.position
	test.expect(inv.get_item_count("bandage")==bandages+6 and inv.get_item_count("timber")==timber+12,"three camps and four wood sites pay their own supplies")
	test.expect(inv.get_item_count("rubble")==rubble+9,"three rubble sites pay their own supplies")
	test.expect(game._load_save() and game.player.position==finish and game.fog.discovered(finish) and game.claimed_camps.has("yueya") and game.visited_sites.has("taiqiu") and game.poi_cd.get("taiqiu",0)>0,"northern position, fog, camping and cooldown survive reload")
	await test.key(KEY_M)
	var ui:MiniMapUI=game.minimap_ui
	await test.click(ui.nav_buttons.world)
	await game.get_tree().process_frame
	await test.pointer(ui.world_atlas.global_position+ui.world_atlas.regions.north.get_center(),MOUSE_BUTTON_LEFT)
	test.expect(ui.northern.chart.traveler==Data.SITES.taiqiu.at and ui.northern.progress.text.contains("17 / 17") and ui.northern.chart.visited.has("dufu"),"field position and survey progress after load")
	await _shot("visited")
	game.journal.close()
	test.expect(_walk(SouthTerrain.destination("blue_river")) and game.player.rank==0 and world.on_surface(),"mortal walks out via the second pass to Bi Long")
	await test.key(KEY_E)
	test.expect(game.last_action_message.contains("玉田草场"),"east trailhead names the northern destination")
	print("NORTHROADS steps=",steps)

func _old_map() -> void:
	var old:Dictionary=game._snapshot()
	var camp:=TerrainLayers.center(Vector2i(613,91))
	var lake:=TerrainLayers.center(Data.destination("yueya"))
	var goal:=TerrainLayers.center(Vector2i(664,156))
	old.map_version=9
	old.map_width=704
	old.position=[camp.x+5,camp.y-1]
	old.waypoint=[goal.x,goal.y]
	old.waypoint_layer=0
	old.explored=[91*704+613,32*704+16,704*704]
	old.map_pins=[{"x":camp.x,"y":camp.y,"name":"湖岸"}]
	old.ground_drops=[{"area":"layer:0","x":camp.x,"y":camp.y,"items":{"timber":2}}]
	test.expect(game._load_save(old) and game.player.position==lake+Vector2(5,-1) and game.waypoint==TerrainLayers.center(Data.destination("yutian")),"legacy north station and route keep the local offset")
	test.expect(game.fog.discovered(lake) and not game.fog.discovered(camp) and game.fog.discovered(TerrainLayers.center(Vector2i(16,32))),"704 north fog moves with the camp, Qing Mao stays put")
	var pins:Array=game.minimap_ui.save_pins()
	test.expect(pins.size()==1 and Vector2(pins[0].x,pins[0].y)==lake and game.ground_drops.piles().get(lake,{}).get("timber")==2,"old map pin and pile follow the camp")
	test.expect(game.claimed_camps.has("yueya") and old.position[0]==camp.x+5,"no duplicate reward or modification of original snapshot")
	old.map_width=1152
	test.expect(NorthTerrain.migrate_snapshot(old).position==old.position and HouseInterior.migration_offset(704)==(GameData.MAP_W-704)*32,"same version south map is independent, old indoor coordinates track width")
	var updated:Dictionary=game._snapshot()
	test.expect(updated.map_version==11 and updated.map_width==2432 and game._load_save(updated) and game.player.position==lake+Vector2(5,-1) and game.fog.discovered(lake),"version 11 does not repeat the legacy shift")

func run(main:Node) -> void:
	game=main
	game.set_process(false)
	test.game=game
	await test.start_character(false)
	world=game.world
	var s:=Data.SITES
	test.expect(s.royal_plain.at==Data.SIZE/2 and s.icefield.at.y<s.royal_plain.at.y and s.stone_forest.at.x>s.yueya.at.x and s.ge_camp.at.x<s.dufu.at.x and s.caofu.at.x>s.yutian.at.x,"central plain and relative directions")
	test.expect(world.north_terrain.at(Data.destination("dufu").x,Data.destination("dufu").y)==NorthTerrain.HAZE and world.north_terrain.at(Data.destination("nuanzhao").x,Data.destination("nuanzhao").y)==NorthTerrain.MARSH,"purple grassland and marsh")
	var lake:=GameData.NORTH_RECT.position+Vector2i(379,156)
	test.expect(world.tile_at(lake.x,lake.y)==GameData.T_WATER and world.tile_at(lake.x,lake.y-35)!=GameData.T_WATER,"crescent has continuous belly and dry inner bay")
	await _map()
	await _journey()
	_old_map()
	print("NORTHPLAINSTEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	game.get_tree().quit(0 if test.failures.is_empty() else 1)
