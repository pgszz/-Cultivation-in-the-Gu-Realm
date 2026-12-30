class_name MapTests
extends RefCounted

func run(test: CanonTests) -> void:
	var game:Node=test.game
	var before:=test.checked
	game.village_ui.close()
	game.journal.close()
	game.exit_house(false)
	game.world.destruction.load_data({})
	game.player.body.reset_full()
	game.player.position=Vector2(512,1040)
	game.clear_waypoint(false)
	_check_expansion(test)
	game.fog.load_data([150*240+220,179*240+238],240)
	test.expect(game.fog.discovered(Vector2(220,150)*32+Vector2(16,16)) and game.fog.discovered(Vector2(238,179)*32+Vector2(16,16)),"240-wide fog preserves old explored coordinates")
	test.expect(not game.fog.discovered(Vector2(300,112)*32+Vector2(16,16)),"old fog does not reveal shifted columns")
	var hidden:=MapPlaces.known(game,0)
	test.expect(not hidden.any(func(place): return place.pos==SettlementWalls.GATE),"unexplored east gate stays off the map index")
	test.expect(not hidden.any(func(place): return place.name=="巨石缝隙" or place.kind=="栖息地"),"unknown caves and habitats stay out of the directory")
	test.expect(not hidden.any(func(place): return place.has("site") and place.site.pos.y>=360),"southern extension has no undiscovered site entries")
	game.fog.reveal(game.player.position,game.fog.radius_world())
	await _check_overview(test)
	if "--maptest" in OS.get_cmdline_user_args():
		await preload("res://tests/WorldDirectoryTests.gd").new().run(test)
		await _check_pins(test)
	await _check_site_filters(test)
	game.fog.reveal(TerrainLayers.bounds(0).get_center(),TerrainLayers.extent(0).length())
	await _check_directory(test)
	await test.key(KEY_M)
	game.minimap_ui.set_mode("local")
	var atlas:AtlasMap=game.minimap_ui.atlas
	atlas.fit_world()
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	test.expect(game.get_viewport_rect().encloses(game.journal.panel.get_global_rect()),"expanded map panel fits viewport")
	test.expect(game.journal.panel.get_global_rect().encloses(atlas.get_global_rect()) and atlas.size.y>=260,"map retains a usable clipped viewport")
	# 放大到已探索的空地，避免全图比例下被邻近地名吸附。仍走真实普通左键。
	var pos:=Vector2(180,130)*32+Vector2(16,16)
	atlas.focus_position(pos,GameData.MAP_H/128.0)
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	test.expect(atlas._nearest_marker(atlas.world_to_map(pos)).is_empty(),"plain map location has no overlapping district label")
	await test.pointer(atlas.global_position+atlas.world_to_map(pos),MOUSE_BUTTON_LEFT)
	test.expect(game.waypoint.distance_to(pos)<1,"real map click places a point in world coordinates")
	var anchor:=atlas.size*0.5+Vector2(38,20)
	var under_mouse:=atlas.map_to_world(anchor)
	var world_zoom:float=game.zoom_level
	await test.pointer(atlas.global_position+anchor,MOUSE_BUTTON_WHEEL_UP)
	test.expect(atlas.zoom>1 and game.zoom_level==world_zoom,"map wheel zoom is independent of the world camera")
	test.expect(atlas.map_to_world(anchor).distance_to(under_mouse)<1,"zoom keeps the position beneath the cursor fixed")
	await test.click(game.minimap_ui.zoom_in)
	test.expect(atlas.zoom>1.25,"visible plus control zooms the map")
	var previous_center:=atlas.center
	var mark:Vector2=game.waypoint
	var drag_start:=atlas.global_position+atlas.size*0.5
	await _drag(game,drag_start,drag_start+Vector2(65,42),MOUSE_BUTTON_LEFT)
	test.expect(atlas.center.distance_to(previous_center)>100 and game.waypoint==mark,"left drag pans without replacing the marker")
	previous_center=atlas.center
	await _drag(game,drag_start,drag_start-Vector2(30,25),MOUSE_BUTTON_MIDDLE)
	test.expect(atlas.center.distance_to(previous_center)>100 and game.waypoint==mark,"middle drag pans without creating a marker")
	atlas.zoom_at(100,atlas.size*0.5)
	test.expect(atlas.zoom==AtlasMap.SURFACE_ZOOM and game.minimap_ui.zoom_in.disabled,"surface detail zoom stops at its limit")
	atlas.focus_position(TerrainLayers.bounds(0).position-Vector2(1000,1000))
	test.expect(atlas.map_to_world(Vector2.ZERO).x>=TerrainLayers.bounds(0).position.x-0.1 and atlas.map_to_world(Vector2.ZERO).y>=TerrainLayers.bounds(0).position.y-0.1,"panning clamps at the northwest border")
	atlas.focus_position(atlas.extent()+Vector2(1000,1000))
	test.expect(atlas.map_to_world(atlas.size).x<=TerrainLayers.bounds(0).end.x+0.1 and atlas.map_to_world(atlas.size).y<=TerrainLayers.bounds(0).end.y+0.1,"panning clamps at the southeast border")
	atlas.fit_world()
	test.expect(atlas.zoom==1 and game.minimap_ui.zoom_out.disabled,"fit-world restores the overview and minimum zoom")
	await test.pointer(atlas.global_position+atlas.world_to_map(mark),MOUSE_BUTTON_RIGHT)
	test.expect(game.waypoint==Vector2.ZERO and game.minimap_ui.clear_button.disabled,"right click clears the marker and disables clear control")
	game._load_save()
	test.expect(game.waypoint==Vector2.ZERO,"right-click removal survives save/load")
	game.fog.reveal(TerrainLayers.bounds(0).get_center(),TerrainLayers.extent(0).length())
	await test.pointer(atlas.global_position+atlas.world_to_map(pos),MOUSE_BUTTON_LEFT)
	await test.pointer(atlas.global_position+atlas.world_to_map(pos),MOUSE_BUTTON_LEFT)
	test.expect(game.waypoint==Vector2.ZERO,"clicking the same flag again cancels it")
	await test.pointer(atlas.global_position+atlas.world_to_map(pos),MOUSE_BUTTON_LEFT)
	await test.click(game.minimap_ui.clear_button)
	test.expect(game.waypoint==Vector2.ZERO,"visible cancel button clears the point")
	game.minimap_ui._mark(pos,"地图回归标记")
	await test.click(game.minimap_ui.target_button)
	test.expect(atlas.zoom>=3 and atlas.world_to_map(pos).distance_to(atlas.size*0.5)<1,"locate-marker control centers the selected destination")
	var retained_center:=atlas.center
	var retained_zoom:=atlas.zoom
	await test.key(KEY_ESCAPE)
	await test.key(KEY_M)
	test.expect(atlas.zoom==retained_zoom and atlas.center==retained_center,"reopening map retains its zoom and viewed region")
	await test.key(KEY_ESCAPE)
	game.player.position=Vector2(512,1040)
	game.set_waypoint(Vector2(9600,6700),"远岭目标")
	var guide:Dictionary=game.waypoint_guidance()
	test.expect(guide.direction=="东南" and guide.steps>200 and not guide.arrived,"outdoor guide gives a correct compass direction and distance")
	game._update_camera(0)
	game.camera.reset_smoothing()
	await game.get_tree().process_frame
	guide=game.hud.waypoint_indicator()
	test.expect(guide.offscreen and game.get_viewport_rect().has_point(guide.screen),"distant target is projected to a visible screen-edge arrow")
	game.hud.minimal=true
	test.expect(not game.hud.waypoint_indicator().is_empty(),"minimal HUD retains destination guidance")
	game.hud.minimal=false
	game.set_waypoint(game.player.position+Vector2(100,0),"近处目标")
	guide=game.hud.waypoint_indicator()
	test.expect(not guide.offscreen,"nearby target uses an on-screen flag")
	game.player.position=game.waypoint
	var log_count:int=game.logs.size()
	game._update_waypoint()
	var arrival_entry:Dictionary=game.logs.back()
	game._update_waypoint()
	test.expect(game.waypoint_guidance().arrived and game.waypoint_notified and game.logs.back()==arrival_entry and game.logs.size()==mini(8,log_count+1),"arrival is reported once while retaining the flag")
	game.enter_house(World.HOUSE_DATA[2])
	guide=game.waypoint_guidance()
	test.expect(guide.indoors and guide.target==HouseInterior.ORIGIN+Vector2(0,184) and not guide.arrived,"indoor navigation points to the actual exit before the outdoor target")
	var previous:Vector2=game.waypoint
	game.set_waypoint(TerrainLayers.STAIRS[0].lower,"地下",false,2)
	var next:=MapPlaces.next_target(game)
	test.expect(game.world.blocks.portals(0).any(func(gate): return gate.pos==next) and game.waypoint_guidance().indoors,"indoor map starts at outdoor door and targets a surface portal, walking still targets exit")
	game.set_waypoint(previous,"近处目标",false)
	game.player.position=HouseInterior.ORIGIN+Vector2(10,50)
	game.save_game()
	var saved:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.SAVE_PATH))
	var old_map:=saved.duplicate(true)
	old_map.map_width=480
	old_map.map_height=480
	old_map.map_version=8
	old_map.position=[480*32+2048+10,1074]
	old_map.explored=[444*480+410]
	old_map.ground_drops=[{"area":"house:"+game.current_house_id,"x":old_map.position[0],"y":1074,"items":{"timber":2}}]
	test.expect(game._load_save(old_map) and game.world.in_interior and game.player.position==HouseInterior.ORIGIN+Vector2(10,50),"480-wide save preserves the room position")
	test.expect(game.ground_drops.piles().get(game.player.position,{}).get("timber")==2,"room drops move with the old house")
	test.expect(game.fog.discovered_on(TerrainLayers.center(Vector2i(410,444)),0) and game.fog.explored_on(0).size()==1,"old surface fog decodes with the saved row width")
	saved["map_width"]=240
	saved["map_version"]=3
	saved["position"]=[240*32+2048+10,1024+50]
	var file:=FileAccess.open(game.SAVE_PATH,FileAccess.WRITE)
	file.store_string(JSON.stringify(saved))
	file.close()
	game._load_save()
	test.expect(game.world.in_interior and game.player.position==HouseInterior.ORIGIN+Vector2(10,50),"version-three map save preserves room-local position after expansion")
	test.expect(game.waypoint_name=="近处目标" and game.waypoint!=Vector2.ZERO,"saved destination survives map and indoor coordinate migration")
	game.exit_house(false)
	test.expect(not game.waypoint_guidance().indoors,"exit restores guidance toward the outdoor marker")
	mark=game.waypoint
	test.expect(not game.set_waypoint(Vector2(INF,0),"invalid") and not game.set_waypoint(TerrainLayers.bounds(0).position-Vector2(32,0),"invalid") and game.waypoint==mark,"invalid destinations cannot replace the current point")
	await _check_settlement_saves(test)
	# Exercise new resources and both camps through actual interaction and GUI.
	var inv:Inventory=game.get_node("/root/Inv")
	for site in World.EXPLORATION_SITES.slice(15):
		game.player.position=Vector2(site.pos)*32+Vector2(16,16)
		var item:="timber" if site.kind=="timber" else "rubble"
		var count:=inv.get_item_count(item)
		var bandages:=inv.get_item_count("bandage")
		if site.kind=="city":
			var gate:Vector2=game.player.position
			await test.key(KEY_E)
			test.expect(game.shang_city.active and game.shang_city.return_pos==gate,"E at Shang Liang Mountain enters the trading district")
			test.expect(game.shang_city.leave() and game.player.position==gate,"leaving the city restores the mountain gate")
		else: game._try_poi_interact()
		test.expect(game.visited_sites.has(site.id),"new site records its visit "+site.id)
		if site.kind in ["timber","rubble"]:
			test.expect(inv.get_item_count(item)==count+3,"new resource yields three supplies "+site.id)
			game._try_poi_interact()
			test.expect(inv.get_item_count(item)==count+3,"new resource respects cooldown "+site.id)
		elif site.kind=="camp":
			await test.click(game.village_ui.camp_claim)
			test.expect(inv.get_item_count("bandage")==bandages+2 and not game.claim_camp_supplies(site.id),"new camp grants its pack once "+site.id)
			game.village_ui.close()
	game.clear_waypoint()
	game._load_save()
	test.expect(game.waypoint==Vector2.ZERO and game.waypoint_guidance().is_empty(),"cleared guide stays absent after a real reload")
	test.expect(game.visited_sites.has("south_grove") and game.claimed_camps.has("far_camp") and game.claimed_camps.has("trail_camp"),"new visits and camp claims persist")
	print("MAPCONTROLS checked=%d"%(test.checked-before))
	await SouthernBorderTests.new().run(test)

func _check_overview(test: CanonTests) -> void:
	var game:Node=test.game
	var ui:MiniMapUI=game.minimap_ui
	var atlas:=ui.atlas
	var overview:=ui.overview
	var player_pos:Vector2=game.player.position
	var explored:int=game.fog.explored.size()
	# 综合回归在此之前可能已经看过图鉴，模拟换角后的首次打开。
	ui.view_owner="other_character"
	ui.search.text="旧筛选"
	ui.view_layer(0)
	await test.key(KEY_M)
	await game.get_tree().process_frame
	test.expect(atlas.is_visible_in_tree() and atlas.zoom==AtlasMap.NEARBY_ZOOM and ui.search.text.is_empty(),"first M starts in the current character's nearby district without stale filters")
	test.expect(ui.nav_buttons.local.text=="山川地表" and ui.layer_picker.text=="地表 · 山川" and ui.south_button.text=="南疆地图" and ui.south_button.tooltip_text.contains("地理志"),"walkable surface and regional gazetteer are clearly distinguished")
	test.expect(atlas.hit_labels.filter(func(label): return label.marker.get("kind","")=="建筑").size()>=5,"opening view labels the five village buildings")
	test.expect(overview.view_rect().has_point(overview.point_on_overview(player_pos)) and overview.view_rect().size.x<overview.size.x*0.25,"overview frame encloses the player at the western map boundary")
	var clinic:=atlas.markers.filter(func(marker): return marker.name=="古月药堂")
	if not clinic.is_empty():
		await test.pointer(atlas.global_position+clinic[0].bounds.get_center()-Vector2(12,9),MOUSE_BUTTON_LEFT)
		test.expect(game.waypoint==clinic[0].pos,"clicking the enlarged roof selects its entrance")
	var mark:Vector2=game.waypoint
	var middle:=overview.global_position+overview.size*0.5
	await test.pointer(middle,MOUSE_BUTTON_LEFT)
	test.expect(atlas.center.distance_to(TerrainLayers.bounds(0).get_center())<1 and atlas.zoom==AtlasMap.NEARBY_ZOOM,"overview click repositions the main view without zooming out")
	await _drag(game,middle,middle+Vector2(17,17),MOUSE_BUTTON_LEFT)
	test.expect(overview.view_rect().get_center().distance_to(overview.size*0.5+Vector2(17,17))<1,"dragging the overview updates the visible region")
	if overview.village_labels.size()==3:
		await test.pointer(overview.global_position+overview.village_labels[1].rect.get_center(),MOUSE_BUTTON_LEFT)
	test.expect(atlas.center.is_equal_approx(GameData.BAI_VILLAGE),"clicking the Bai village name on the overview focuses the district")
	test.expect(game.waypoint==mark and game.player.position==player_pos and game.fog.explored.size()==explored,"overview browsing preserves the flag, player and unexplored fog")
	var hall:Dictionary=World.HOUSE_DATA[5]
	ui._mark(hall.pos+Vector2(0,40),hall.name)
	atlas.zoom_at(AtlasMap.DISTRICT_ZOOM,atlas.size*0.5)
	atlas.focus_position(hall.pos+Vector2(0,160))
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	# 同一视野现在还会出现沿街商铺。逐栋核对原有九处题名，另查全部屋面与门口。
	var district:=World.HOUSE_DATA.filter(func(h): return h.get("clan","")==hall.clan)
	var original:=district.filter(func(h): return not h.get("travel",false))
	test.expect(original.size()==9 and district.size()==12,"Bai district includes nine original buildings and three street services")
	for house in district:
		var door:Vector2=house.pos+Vector2(0,40)
		test.expect(atlas.markers.any(func(m): return m.kind=="建筑" and m.name==house.name and m.pos==door),"district roof marks actual door "+house.id)
		if not house.get("travel",false):
			test.expect(atlas.hit_labels.any(func(label): return label.marker.name==house.name and label.marker.pos==door),"named building beside selected hall flag "+house.id)
	ui._clear()
	ui.view_layer(1)
	atlas.zoom_at(100,atlas.size*0.5)
	await game.get_tree().process_frame
	test.expect(atlas.zoom==8 and ui.zoom_in.disabled and overview.village_labels.is_empty() and ui.info.text.contains("地下一层踏查"),"underground uses local survey counts and scale without surface village labels")
	test.expect(ui.layer_picker.text==TerrainLayers.NAMES[1] and ui.layer_picker.get_item_text(2)==TerrainLayers.NAMES[2] and overview.size==Vector2(136,102),"underground names and overview retain the cave layers' aspect")
	ui.view_layer(0)
	await test.key(KEY_ESCAPE)

func _shift_click(atlas: AtlasMap, point: Vector2) -> void:
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=atlas.global_position+point
		event.button_index=MOUSE_BUTTON_LEFT
		event.shift_pressed=true
		event.pressed=pressed
		atlas.get_viewport().push_input(event,true)
	await atlas.get_tree().process_frame

func _check_pins(test: CanonTests) -> void:
	var before:=test.checked
	var game:Node=test.game
	var ui:MiniMapUI=game.minimap_ui
	var atlas:=ui.atlas
	var panel:=ui.pin_panel
	var start:Vector2=game.player.position
	var saves:CharacterSaves=game.character_saves
	game.save_game()
	var original:=saves.load_character(game.character_id)
	var camp:=TerrainLayers.center(Vector2i(397,425))
	var first:=TerrainLayers.center(Vector2i(387,415))+Vector2(3,-4)
	var second:=TerrainLayers.center(Vector2i(406,422))
	var hidden:=TerrainLayers.center(Vector2i(424,420))
	game.fog.reveal(camp,530)
	var explored:Dictionary=game.fog.explored.duplicate()
	await test.key(KEY_M)
	atlas.focus_position(camp,AtlasMap.DISTRICT_ZOOM)
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	await test.pointer(atlas.global_position+atlas.world_to_map(first),MOUSE_BUTTON_LEFT)
	test.expect(game.waypoint.distance_to(first)<1 and game.waypoint_guidance().target==game.waypoint and ui.save_pins().is_empty(),"a ground click guides to the exact explored surface position without saving a pin")
	await test.pointer(atlas.global_position+atlas.world_to_map(hidden),MOUSE_BUTTON_LEFT)
	test.expect(not game.fog.discovered_on(hidden,0) and game.waypoint.distance_to(first)<1 and ui.cursor_info.text.contains("探索"),"unexplored ground cannot replace a valid surface flag")
	await _shift_click(atlas,atlas.world_to_map(hidden))
	test.expect(game.waypoint.distance_to(first)<1,"direct ground selection also respects fog")
	await test.click(ui.status_buttons["可领补给"])
	await test.click(ui.pin_button)
	test.expect(panel.is_visible_in_tree() and not ui.site_scroll.visible and not panel.save_button.disabled and ui.overview.highlights.is_empty(),"pin editor temporarily replaces the filtered directory")
	panel.name_input.text="山脊小路"
	await test.click(panel.save_button)
	var saved:=saves.load_character(game.character_id)
	test.expect(panel.save_button.disabled and saved.get("map_pins",[]).size()==1 and saved.map_pins[0].name=="山脊小路" and Vector2(saved.map_pins[0].x,saved.map_pins[0].y).distance_to(first)<1,"saving a named pin writes its precise position immediately and prevents duplicates")
	await _shift_click(atlas,atlas.world_to_map(camp+Vector2(12,4)))
	test.expect(game.waypoint.distance_to(camp)>1 and game.waypoint.distance_to(camp)<32 and game.waypoint_name.begins_with("自定标记"),"Shift selects the ground underneath a known camp icon")
	await test.pointer(atlas.global_position+atlas.world_to_map(second),MOUSE_BUTTON_LEFT)
	test.expect(game.waypoint.distance_to(second)<1 and not panel.save_button.disabled,"second click replaces the flag independently of the saved pin")
	await _check_failed_pin_writes(test)
	panel.name_input.text="东坡歇脚处"
	panel.name_input.grab_focus()
	await test.key(KEY_ENTER)
	await test.click(ui.clear_button)
	test.expect(game.waypoint==Vector2.ZERO and panel.save_button.disabled and ui.save_pins().size()==2 and panel.rows.get_child_count()==2,"Enter saves a second pin and cancelling the flag keeps both pins")
	await _capture_filters(test,"pins")
	test.expect(game.journal.panel.get_global_rect().encloses(panel.get_global_rect()) and panel.scroll.size.y>=80 and is_equal_approx(atlas.map_rect.size.aspect(),atlas.extent().aspect()),"pin controls and scroll area fit alongside the regional surface")
	await test.click(ui.back_to_sites)
	test.expect(ui.status_filter=="可领补给" and _filtered_names(ui)==["三叉山谷底营"] and ui.overview.highlights.has(camp),"returning from pins restores site filters and overview highlights")
	await test.pointer(atlas.global_position+atlas.world_to_map(first)-Vector2(0,9),MOUSE_BUTTON_LEFT)
	test.expect(game.waypoint.distance_to(first)<1 and game.waypoint_name=="图钉 · 山脊小路","pin head selects the saved location instead of the ground under its drawing")
	await test.pointer(atlas.global_position+atlas.world_to_map(first),MOUSE_BUTTON_RIGHT)
	test.expect(game.player.position==start and game.world.layer==0 and game.fog.explored==explored and game.waypoint==Vector2.ZERO,"using and clearing pins never moves the player or reveals fog")
	ui.view_layer(1)
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	test.expect(not ui.pin_button.is_visible_in_tree() and not panel.is_visible_in_tree() and not atlas.markers.any(func(p): return p.kind=="图钉"),"personal pins are absent underground")
	var underground:=Vector2(1900,1800)
	await test.pointer(atlas.global_position+atlas.world_to_map(underground),MOUSE_BUTTON_LEFT)
	test.expect(game.waypoint_layer==1 and game.waypoint.distance_to(underground)<1 and game.world.layer==0,"existing underground free selection keeps its own layer and walking guide")
	ui.view_layer(0)
	await test.click(ui.pin_button)
	test.expect(panel.save_button.disabled and ui.save_pins().size()==2,"underground flag cannot be stored as a surface pin")
	await test.click(ui.clear_button)
	await test.key(KEY_ESCAPE)
	await _check_pin_saves(test,first,second,hidden)
	_write_save(game,original)
	game._load_save()
	ui.view_layer(0)
	ui._clear_filters()
	atlas.fit_world()
	print("MAPPINS checked=%d"%(test.checked-before))

func _check_failed_pin_writes(test: CanonTests) -> void:
	var game:Node=test.game
	var ui:MiniMapUI=game.minimap_ui
	var panel:=ui.pin_panel
	var old_pins:=ui.save_pins()
	var saved:=FileAccess.get_file_as_string(game.SAVE_PATH)
	var temp:String=game.SAVE_PATH+".tmp"
	# 在隔离角色目录阻断临时文件创建，走真实的原子写入失败分支。
	test.expect(DirAccess.make_dir_recursive_absolute(temp)==OK,"block the test profile's temporary save path")
	await test.click(panel.save_button)
	test.expect(ui.save_pins()==old_pins and not game.character_saves.last_error.is_empty() and not panel.save_button.disabled,"failed pin addition rolls back and permits retry")
	if panel.rows.get_child_count()>0:
		await test.click(panel.rows.get_child(0).get_node("Remove"))
	test.expect(ui.save_pins()==old_pins and panel.rows.get_child_count()==1 and panel.hint.text.contains("保留") and FileAccess.get_file_as_string(game.SAVE_PATH)==saved,"failed pin deletion restores the same entry and keeps the disk snapshot")
	test.expect(DirAccess.remove_absolute(temp)==OK,"unblock pin writes in the isolated profile")

func _check_pin_saves(test: CanonTests, first: Vector2, second: Vector2, hidden: Vector2) -> void:
	var game:Node=test.game
	var ui:MiniMapUI=game.minimap_ui
	var saves:CharacterSaves=game.character_saves
	var primary:String=game.character_id
	var saved:=saves.load_character(primary)
	var pins:Array=saved.get("map_pins",[])
	test.expect(pins.size()==2 and pins[0].name=="东坡歇脚处" and pins[1].name=="山脊小路","disk retains both pins after cancelling the temporary destination")
	if pins.size()!=2: return
	var other:=saves.create_character("图钉隔离")
	game._select_character(other,saves.load_character(other))
	test.expect(game._load_save() and ui.save_pins().is_empty(),"fresh character starts without the first character's pins")
	game.fog.load_data([])
	game.fog.reveal(game.player.position,game.fog.radius_world())
	var home:Vector2=game.player.position
	await test.key(KEY_M)
	await _shift_click(ui.atlas,ui.atlas.world_to_map(home))
	await test.click(ui.pin_button)
	await test.click(ui.pin_panel.save_button)
	test.expect(ui.save_pins().size()==1 and saves.load_character(other).get("map_pins",[]).size()==1 and saves.load_character(primary).map_pins==pins,"second character saves its own unnamed pin without modifying the first profile")
	await test.key(KEY_ESCAPE)
	game._select_character(primary,saved)
	test.expect(game._load_save() and ui.save_pins()==pins,"switching back restores both pins after restoring surface discovery")
	var legacy:=saved.duplicate(true)
	legacy.erase("map_pins")
	_write_save(game,legacy)
	test.expect(game._load_save() and ui.save_pins().is_empty(),"loading an old profile without map_pins resets the pin list")
	var dirty:=saved.duplicate(true)
	dirty.map_pins.append_array([null,{"x":hidden.x,"y":hidden.y},{"x":-1,"y":0},{"x":"1","y":2},{"x":INF,"y":16},{"x":home.x,"y":home.y,"layer":1},{"x":first.x+1,"y":first.y}])
	ui.load_pins(dirty.map_pins)
	test.expect(ui.save_pins()==pins and not game.fog.discovered_on(hidden,0),"malformed, duplicate, underground and undiscovered entries are filtered without revealing terrain")
	_write_save(game,saved)
	game._load_save()
	await test.key(KEY_M)
	await test.click(ui.pin_button)
	if ui.pin_panel.rows.get_child_count()==2:
		await test.click(ui.pin_panel.rows.get_child(0).get_node("Pick"))
	test.expect(game.waypoint.distance_to(second)<1 and game.waypoint_guidance().target==game.waypoint and ui.atlas._on_map(ui.atlas.world_to_map(second)) and game.player.position==Vector2(saved.position[0],saved.position[1]),"taking a restored pin focuses the atlas and feeds the walking guide")
	await _capture_filters(test,"pin_route")
	if ui.pin_panel.rows.get_child_count()==2:
		await _check_pin_rename(test)
		await _check_waypoint_retry(test)
		await test.click(ui.pin_panel.rows.get_child(0).get_node("Remove"))
	await test.key(KEY_ESCAPE)
	test.expect(not game.journal.visible and not game.paused,"Escape outside rename exits the pin list and resumes play")
	test.expect(game._load_save() and ui.save_pins()==[pins[1]] and game.waypoint.distance_to(second)<1,"deleting a pin persists without cancelling the active destination or removing other pins")

func _check_waypoint_retry(test: CanonTests) -> void:
	var before:=test.checked
	var game:Node=test.game
	var ui:MiniMapUI=game.minimap_ui
	var panel:=ui.pin_panel
	var atlas:=ui.atlas
	var origin:Vector2=game.player.position
	var temp:String=game.SAVE_PATH+".tmp"
	await test.click(panel.rows.get_child(0).get_node("Pick"))
	game.waypoint_notified=true
	var previous:Vector2=game.waypoint
	var title:String=game.waypoint_name
	var next:Dictionary=panel.entries[1]
	var center:=atlas.center
	var zoom:=atlas.zoom
	var snapshot:=FileAccess.get_file_as_string(game.SAVE_PATH)
	test.expect(DirAccess.make_dir_recursive_absolute(temp)==OK,"block waypoint writes for a real pin click")
	await test.click(panel.rows.get_child(1).get_node("Pick"))
	var failure:String=game.last_action_message
	test.expect(not failure.is_empty() and ui.map_help.is_visible_in_tree() and ui.map_help.text.contains(failure) and ui.info.text.contains(title),"failed pick displays the actual reason alongside the old destination")
	test.expect(game.waypoint==previous and game.waypoint_name==title and game.waypoint_notified and game.waypoint_layer==0 and game.waypoint_guidance().target==previous,"failed click preserves the route, layer and arrival state")
	test.expect(atlas.center==center and atlas.zoom==zoom and panel.is_visible_in_tree() and FileAccess.get_file_as_string(game.SAVE_PATH)==snapshot,"failed pin click neither focuses the rejected point nor overwrites the profile")
	await _capture_filters(test,"pin_retry")
	test.expect(DirAccess.remove_absolute(temp)==OK,"enable retrying the same pin")
	await test.click(panel.rows.get_child(1).get_node("Pick"))
	test.expect(game.waypoint==next.pos and game.waypoint_name==next.name and atlas.center==next.pos and not ui.map_help.text.contains(failure) and game.character_saves.load_character(game.character_id).waypoint_name==next.name,"retry on the same row sets, focuses and persists the destination and clears the error")
	snapshot=FileAccess.get_file_as_string(game.SAVE_PATH)
	test.expect(DirAccess.make_dir_recursive_absolute(temp)==OK,"block writes for cancelling a route")
	await test.click(ui.clear_button)
	test.expect(game.waypoint==next.pos and game.waypoint_name==next.name and not ui.clear_button.disabled and not ui.target_button.disabled and ui.map_help.text.contains(game.last_action_message),"failed clear retains the flag, reason and retry controls")
	await test.pointer(atlas.global_position+atlas.world_to_map(next.pos),MOUSE_BUTTON_RIGHT)
	test.expect(game.waypoint==next.pos and ui.info.text.contains(next.name) and FileAccess.get_file_as_string(game.SAVE_PATH)==snapshot,"right-click failure keeps the saved route and visible destination")
	test.expect(DirAccess.remove_absolute(temp)==OK,"enable retrying cancel")
	await test.click(ui.clear_button)
	test.expect(game.waypoint==Vector2.ZERO and ui.clear_button.disabled and not ui.map_help.text.contains(failure) and game.character_saves.load_character(game.character_id).waypoint_name.is_empty(),"retrying cancel removes the persisted flag and clears the error")
	await test.click(ui.back_to_sites)
	ui.search.text="三叉山谷底营"
	ui.search.text_changed.emit(ui.search.text)
	ui.search.grab_focus()
	center=atlas.center
	test.expect(DirAccess.make_dir_recursive_absolute(temp)==OK,"block writes for a directory search")
	await test.key(KEY_ENTER)
	test.expect(game.waypoint==Vector2.ZERO and ui.search.has_focus() and ui.search.text=="三叉山谷底营" and atlas.center==center and ui.map_help.text.contains(game.last_action_message),"failed Enter keeps the search ready for retry without a phantom flag")
	test.expect(DirAccess.remove_absolute(temp)==OK,"enable retrying the search")
	await test.key(KEY_ENTER)
	test.expect(game.waypoint_name=="三叉山谷底营" and not ui.search.has_focus() and game.player.position==origin and not ui.map_help.text.contains(failure),"Enter retries the unchanged search without moving the player")
	ui._clear_filters()
	await test.click(ui.pin_button)
	await test.click(panel.rows.get_child(0).get_node("Pick"))
	print("MAPWAYPOINTRETRY checked=%d"%(test.checked-before))

func _check_pin_rename(test: CanonTests) -> void:
	var before:=test.checked
	var game:Node=test.game
	var ui:MiniMapUI=game.minimap_ui
	var panel:=ui.pin_panel
	var rows:=panel.rows
	var original:=ui.save_pins()
	var old_file:=FileAccess.get_file_as_string(game.SAVE_PATH)
	var target:Vector2=game.waypoint
	var title:String=game.waypoint_name
	var position:Vector2=game.player.position
	var explored:Dictionary=game.fog.explored.duplicate()
	var center:=ui.atlas.center
	game.waypoint_notified=true
	await test.click(rows.get_child(0).get_node("Rename"))
	test.expect(panel.rename_input!=null and panel.rename_input.has_focus() and panel.rename_input.text==original[0].name,"inline rename starts with the stored name and keyboard focus")
	if panel.rename_input==null: return
	panel.rename_input.text="松林歇脚处"
	await _capture_filters(test,"pin_rename")
	await test.click(rows.get_child(0).get_node("Cancel"))
	test.expect(panel.rename_input==null and ui.save_pins()==original and game.waypoint_name==title,"cancel discards a pin draft without changing the active destination")
	await test.click(rows.get_child(1).get_node("Rename"))
	panel.rename_input.text="暂存草稿"
	await test.key(KEY_ESCAPE)
	test.expect(panel.is_visible_in_tree() and panel.rename_input==null and ui.save_pins()==original,"Escape cancels the edited row and leaves the pin list open")
	await test.click(rows.get_child(0).get_node("Rename"))
	panel.rename_input.text="不要保存"
	await test.click(ui.back_to_sites)
	await test.click(ui.pin_button)
	test.expect(panel.rename_input==null and ui.save_pins()==original and game.waypoint==target and game.waypoint_notified and FileAccess.get_file_as_string(game.SAVE_PATH)==old_file,"returning to the directory discards the draft and preserves the flag and exact snapshot")
	await test.click(rows.get_child(0).get_node("Rename"))
	panel.rename_input.text=original[1].name
	var temp:String=game.SAVE_PATH+".tmp"
	test.expect(DirAccess.make_dir_recursive_absolute(temp)==OK,"block the isolated profile's rename write")
	await test.click(rows.get_child(0).get_node("Confirm"))
	test.expect(ui.save_pins()==original and game.waypoint==target and game.waypoint_name==title and game.waypoint_notified and FileAccess.get_file_as_string(game.SAVE_PATH)==old_file,"a failed rename restores the original pin, route, arrival state and disk data")
	test.expect(DirAccess.remove_absolute(temp)==OK,"unblock saving the renamed pin")
	test.expect(panel.rename_input!=null and panel.rename_input.text==original[1].name and panel.hint.text.contains("重试"),"unsaved text remains editable for retry")
	if panel.rename_input==null: return
	panel.rename_input.grab_focus()
	await test.key(KEY_ENTER)
	var renamed:=ui.save_pins()
	var shared_title:String="图钉 · "+original[1].name
	test.expect(renamed.size()==2 and renamed[0].name==renamed[1].name and renamed[1]==original[1] and renamed[0].x==original[0].x and renamed[0].y==original[0].y,"retry with Enter accepts a duplicate name in place without reordering pins")
	test.expect(game.waypoint==target and game.waypoint_name==shared_title and game.waypoint_notified and game.waypoint_guidance().target==target and ui.info.text.contains(shared_title),"active pin and walking guide change name together without restarting arrival")
	await _capture_filters(test,"pin_duplicates")
	test.expect(rows.get_child(0).get_node("Pick").text.contains("(406, 422)") and rows.get_child(1).get_node("Pick").text.contains("(387, 415)") and ui.atlas.hit_labels.any(func(hit): return hit.marker.name==shared_title and hit.marker.pos==target),"coordinates distinguish equal names and the new flag label is drawn")
	test.expect(game.player.position==position and game.fog.explored==explored and ui.atlas.center==center and game.world.layer==0,"renaming never moves the player, pans the atlas or reveals terrain")
	await test.key(KEY_ESCAPE)
	test.expect(game._load_save() and ui.save_pins()==renamed and game.waypoint==target and game.waypoint_name==shared_title,"active rename and duplicate pin names round-trip in one real profile")
	await test.key(KEY_M)
	await test.click(ui.pin_button)
	await test.click(rows.get_child(1).get_node("Pick"))
	test.expect(game.waypoint==panel.entries[1].pos and game.waypoint!=target,"taking the other same-named pin targets its own coordinates")
	await test.click(rows.get_child(0).get_node("Rename"))
	panel.rename_input.text="   "
	await test.click(rows.get_child(0).get_node("Confirm"))
	test.expect(panel.entries[0].label.is_empty() and panel.entries[0].name.contains("(406, 422)") and game.waypoint_name==shared_title and game.waypoint==panel.entries[1].pos,"blank name falls back to coordinates and leaves the other same-named route alone")
	ui._mark(target,"沿路标点")
	await test.click(rows.get_child(0).get_node("Rename"))
	panel.rename_input.text="东坡新路"
	await test.click(rows.get_child(0).get_node("Confirm"))
	test.expect(game.waypoint==target and game.waypoint_name=="沿路标点" and ui.save_pins()[0].name=="东坡新路","ordinary marker at the exact pin position retains its independent title")
	await _check_full_pin_list(test)
	print("MAPPINRENAME checked=%d"%(test.checked-before))

func _check_full_pin_list(test: CanonTests) -> void:
	var game:Node=test.game
	var ui:MiniMapUI=game.minimap_ui
	var panel:=ui.pin_panel
	var original:=ui.save_pins()
	var expanded:=original.duplicate(true)
	for x in range(385,408):
		var pos:=TerrainLayers.center(Vector2i(x,425))
		expanded.append({"name":"三叉山南坡第十处山路","x":pos.x,"y":pos.y})
	ui.load_pins(expanded)
	await test.click(ui.pin_button)
	test.expect(panel.rows.get_child_count()==24 and panel.save_button.disabled,"the capped list still offers rename without requiring a free slot")
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	panel.scroll.scroll_vertical=10000
	await game.get_tree().process_frame
	var last:=panel.rows.get_child_count()-1
	test.expect(panel.scroll.get_global_rect().encloses(panel.rows.get_child(last).get_global_rect()),"scroll to the last pin before editing")
	await test.click(panel.rows.get_child(last).get_node("Rename"))
	await _capture_filters(test,"pin_last_row")
	test.expect(panel.rename_input!=null and panel.scroll.get_global_rect().encloses(panel.rename_input.get_global_rect()),"last row can be edited without jumping out of the scroll area")
	if panel.rename_input!=null:
		panel.rename_input.text="满额改名"
		await test.click(panel.rows.get_child(last).get_node("Confirm"))
	test.expect(ui.save_pins().size()==24 and ui.save_pins().back().name=="满额改名" and ui.save_pins().slice(0,2)==original,"renaming at capacity updates only the last slot")
	ui.load_pins(original)
	await test.click(ui.pin_button)

func _filtered_names(ui: MiniMapUI) -> Array:
	var names:=[]
	for button in ui.destination_buttons.get_children():
		if button.is_visible_in_tree(): names.append(button.get_meta("place").name)
	return names

func _site_row(ui: MiniMapUI, id: String) -> String:
	for button in ui.destination_buttons.get_children():
		var place:Dictionary=button.get_meta("place")
		if place.has("site") and place.site.id==id: return button.text
	return ""

func _capture_filters(test: CanonTests, label: String) -> void:
	if not "--maptest" in OS.get_cmdline_user_args(): return
	await test.game.get_tree().process_frame
	await test.game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image:Image=test.game.get_viewport().get_texture().get_image()
	var path:="res://shot_map_%s_%dx%d.png"%[label,image.get_width(),image.get_height()]
	test.expect(image.save_png(path)==OK,"capture "+path)

func _check_site_filters(test: CanonTests) -> void:
	var game:Node=test.game
	var ui:MiniMapUI=game.minimap_ui
	var start:Vector2=game.player.position
	var visits:Dictionary=game.visited_sites
	var camps:Dictionary=game.claimed_camps
	var cooldowns:Dictionary=game.poi_cd
	var underground:Dictionary=game.world.blocks.visited
	var layers:Dictionary=game.fog.save_layers()
	var old_ground:Array=game.ground_drops.save_data()
	game.ground_drops.load_data(null)
	# 独立于综合回归此前的游历进度，保留大部分迷雾。
	game.visited_sites={"central_camp":true,"stone_gully":true}
	game.claimed_camps={"central_camp":true}
	game.poi_cd={"stone_gully":0.25}
	for i in [0,1,3,4,5,8]:
		game.fog.reveal(MountainJourney.surface_point(World.EXPLORATION_SITES[i]),320)
	var explored:int=game.fog.explored.size()
	var nearest:=MountainJourney.surface_point(World.EXPLORATION_SITES[4])
	await test.key(KEY_M)
	await _check_site_supplies(test)
	await test.click(ui.status_buttons["待踏查"])
	test.expect(_filtered_names(ui)==["南麓竹坡","东麓竹坳","山民歇脚棚","溪谷渡口"],"pending sites include only known unvisited places and camps in distance order")
	test.expect(ui.status_buttons["待踏查"].text.ends_with(" 4") and ui.status_buttons["可采集"].text.ends_with(" 2") and ui.status_buttons["可领补给"].text.ends_with(" 1"),"known status counts overlap and exclude cooldowns and claimed camps")
	test.expect(ui.overview.highlights.size()==4 and ui.overview.highlights.has(nearest) and game.waypoint==Vector2.ZERO,"filter highlights only known matches without placing a flag")
	await test.click(ui.nearest_button)
	test.expect(game.waypoint==nearest and game.waypoint_guidance().target==nearest and ui.atlas._on_map(ui.atlas.world_to_map(nearest)),"nearest result focuses and supplies the walking guide")
	await _capture_filters(test,"pending")
	var middle:=ui.overview.global_position+ui.overview.size*0.5
	await _drag(game,middle,middle+Vector2(17,17),MOUSE_BUTTON_LEFT)
	test.expect(game.waypoint==nearest and ui.overview.highlights.size()==4 and game.player.position==start and game.fog.explored.size()==explored,"overview drag with filters preserves destination, matches and fog")
	ui.category.select(3)
	ui.category.item_selected.emit(3)
	test.expect(_filtered_names(ui)==["山民歇脚棚"] and ui.status_buttons["待踏查"].text.ends_with(" 1"),"camp category narrows pending count")
	ui.search.text="远岭驿棚"
	ui.search.text_changed.emit(ui.search.text)
	ui.search.grab_focus()
	await test.key(KEY_ENTER)
	test.expect(ui.empty_result.is_visible_in_tree() and ui.reset_filters.is_visible_in_tree() and ui.nearest_button.disabled and ui.overview.highlights.is_empty() and game.waypoint==nearest,"an undiscovered camp cannot be found, highlighted or marked with Enter")
	await _capture_filters(test,"empty")
	var center:=ui.atlas.center
	await test.click(ui.reset_filters)
	test.expect(ui.status_filter.is_empty() and ui.category.selected==0 and ui.search.text.is_empty() and not ui.empty_result.visible and ui.site_scroll.scroll_vertical==0 and game.waypoint==nearest and ui.atlas.center==center,"clear filters restores the list without moving the view or clearing the flag")
	await test.click(ui.status_buttons["可采集"])
	test.expect(_filtered_names(ui)==["南麓竹坡","东麓竹坳"],"gatherable filter excludes lookouts and material still on cooldown")
	game.poi_cd.stone_gully=0.0
	ui.refresh()
	test.expect(_filtered_names(ui).has("东南石滩"),"visited material appears again when cooldown ends")
	game.visited_sites.old_camp=true
	ui.refresh()
	await test.click(ui.status_buttons["可领补给"])
	test.expect(_filtered_names(ui)==["山民歇脚棚"],"having surveyed a camp does not imply having claimed its supplies")
	await test.click(ui.status_buttons["可领补给"])
	test.expect(ui.status_filter.is_empty() and _filtered_names(ui).has("溪边营地"),"toggling a status off restores claimed camps")
	await test.click(ui.status_buttons["待踏查"])
	ui.category.select(2)
	ui.search.text="  溪谷  "
	ui.search.text_changed.emit(ui.search.text)
	ui.search.grab_focus()
	await test.key(KEY_ENTER)
	var ford:=MountainJourney.surface_point(World.EXPLORATION_SITES[1])
	test.expect(_filtered_names(ui)==["溪谷渡口"] and game.waypoint==ford and game.waypoint_layer==0,"Enter selects the first combined category, query and status match")
	await test.key(KEY_ESCAPE)
	game.player.position=ford
	await test.key(KEY_E)
	await test.key(KEY_M)
	test.expect(game.visited_sites.has("river_ford") and ui.empty_result.is_visible_in_tree() and ui.status_buttons["待踏查"].text.ends_with(" 0") and game.waypoint==ford,"E survey removes the pending result on reopen while keeping the destination")
	await _check_ford_pickup(test)
	var cave:Dictionary=TerrainLayers.SITES[1]
	var tile:=Vector2i(cave.pos/GameData.TILE)
	game.fog.load_layers({"1":[tile.y*TerrainLayers.UNDER_SIZE.x+tile.x]})
	game.world.blocks.visited={"under_camp":true}
	ui.view_layer(1)
	test.expect(ui.status_filter.is_empty() and ui.search.text.is_empty() and ui.category.selected==0 and not ui.nearest_button.visible and not ui.status_buttons["可采集"].visible,"switching layers resets all filters and hides inapplicable controls")
	await test.click(ui.status_buttons["待踏查"])
	test.expect(_filtered_names(ui)==[cave.name] and ui.overview.highlights==PackedVector2Array([cave.pos]),"underground filters use only this layer's fog and survey records")
	ui.search.grab_focus()
	await test.key(KEY_ENTER)
	test.expect(game.waypoint_layer==1 and game.waypoint==cave.pos and game.waypoint_guidance().transition!="" and game.world.layer==0,"cross-layer Enter guides to a portal without changing player layer")
	await _capture_filters(test,"underground")
	await test.click(ui.clear_button)
	test.expect(game.waypoint==Vector2.ZERO and game.waypoint_guidance().is_empty() and _filtered_names(ui)==[cave.name],"cancel clears navigation and retains active filters")
	var claimed:Dictionary=game.world.blocks.claimed
	game.world.blocks.claimed={"under_camp":true}
	game.world.blocks.visited.under_vein=true
	ui._clear_filters()
	ui.category.select(2)
	ui.refresh()
	test.expect(_site_row(ui,"under_camp").contains("已取走") and _site_row(ui,"under_river").contains("无补给") and _site_row(ui,"under_vein").contains("玉石（二两） ×1"),"underground separates empty lookouts, claimed loot and remaining items")
	await _capture_filters(test,"stone_supplies")
	ui.set_mode("notes")
	test.expect(ui.notes.text.contains("玉石（二两） ×1") and not ui.notes.text.contains("深层玉脉") and not ui.notes.text.contains("南部碎石厅"),"notes describe the current layer's known stone supplies only")
	ui.set_mode("local")
	game.world.blocks.claimed=claimed
	ui.view_layer(2)
	await test.click(ui.status_buttons["待踏查"])
	test.expect(ui.empty_result.visible and ui.overview.highlights.is_empty(),"unknown deep sites never inherit shallower highlights")
	game.player.position=start
	game.visited_sites=visits
	game.claimed_camps=camps
	game.poi_cd=cooldowns
	game.world.blocks.visited=underground
	game.ground_drops.load_data(old_ground)
	game.fog.load_layers(layers)
	ui.view_layer(0)
	await test.key(KEY_ESCAPE)

func _check_site_supplies(test: CanonTests) -> void:
	var game:Node=test.game
	var ui:MiniMapUI=game.minimap_ui
	var active:Dictionary=game.player.utility_gu.active
	game.player.utility_gu.active={"harvest":{"left":10.0,"timber_bonus":2}}
	var ground:Array=game.ground_drops.save_data()
	ui.refresh()
	test.expect(_site_row(ui,"bamboo_hollow").contains("木料 ×5") and _site_row(ui,"stone_gully").contains("地表活动 1 秒后恢复"),"gather preview uses current harvest effect and rounds positive cooldown up")
	test.expect(_site_row(ui,"old_camp").contains("绷带 ×2") and _site_row(ui,"old_camp").contains("青竹酒（一坛） ×1") and _site_row(ui,"central_camp").contains("补给已领取"),"camp supply lists match pack and claim state")
	ui.search.text="木料"
	ui.search.text_changed.emit(ui.search.text)
	test.expect(_filtered_names(ui)==["南麓竹坡","东麓竹坳","溪谷渡口"],"material search includes known harvests and current trail stock, excluding undiscovered caches")
	await _capture_filters(test,"materials")
	ui.search.text="青竹酒"
	ui.search.text_changed.emit(ui.search.text)
	test.expect(_filtered_names(ui)==["山民歇脚棚"],"claimed camp and undiscovered wine pickups do not match supply search")
	ui._clear_filters()
	ui.set_mode("notes")
	test.expect(ui.notes.text.contains("山川行记") and ui.notes.text.contains("山野地表活动时恢复"),"surface notes and harvest conditions cover the expanded walking map")
	test.expect(ui.notes.text.contains("木料 ×5") and ui.notes.text.contains("补给已领取") and ui.notes.text.contains("G 拾取") and not ui.notes.text.contains("远岭驿棚") and not ui.notes.text.contains("云溪长桥"),"surface notes share known supplies and hide missing sites")
	test.expect(game.ground_drops.save_data()==ground and game.poi_cd.stone_gully==0.25 and game.claimed_camps.size()==1,"browsing leaves ground, camp and cooldown unchanged")
	await _capture_filters(test,"supply_notes")
	game.player.utility_gu.active=active
	ui.set_mode("local")

func _check_ford_pickup(test: CanonTests) -> void:
	var game:Node=test.game
	var ui:MiniMapUI=game.minimap_ui
	var inv:Inventory=game.get_node("/root/Inv")
	var bag:=inv.items.duplicate()
	await test.click(ui.reset_filters)
	test.expect(_site_row(ui,"river_ford").contains("G 拾取  木料 ×2"),"E surveying the ford leaves both G supplies")
	await test.key(KEY_ESCAPE)
	inv.items.timber=Inventory.MAX_STACK*10-1
	await test.key(KEY_G)
	await test.key(KEY_M)
	test.expect(inv.room_for("timber")==0 and _site_row(ui,"river_ford").contains("木料 ×1") and _site_row(ui,"river_ford").contains("同类已满"),"partial G pickup displays the remaining single unit and capacity condition")
	await test.key(KEY_ESCAPE)
	inv.remove_item("timber",1)
	await test.key(KEY_G)
	await test.key(KEY_M)
	ui.category.select(2)
	ui.category.item_selected.emit(2)
	test.expect(_site_row(ui,"river_ford").contains("散物已取空") and _site_row(ui,"river_ford").contains("不再刷新"),"fully collected trail cache stays depleted independently of E")
	await _capture_filters(test,"depleted")
	ui.search.text="木料"
	ui.search.text_changed.emit(ui.search.text)
	test.expect(_filtered_names(ui)==["东麓竹坳","南麓竹坡"],"depleted pickup no longer matches material search")
	inv.items=bag

func _check_directory(test: CanonTests) -> void:
	var game:Node=test.game
	var ui:MiniMapUI=game.minimap_ui
	var atlas:=ui.atlas
	var player_pos:Vector2=game.player.position
	await test.click(game.hud.map_hitbox)
	await game.get_tree().process_frame
	test.expect(game.journal.visible and game.paused and atlas.is_visible_in_tree() and atlas.zoom>=3 and atlas._on_map(atlas.world_to_map(player_pos)),"HUD map opens a close-up of the player's current layer")
	test.expect(ui.info.text.contains("古月山寨") and ui.info.text.contains("踏查"),"current location and progress survive layer information refresh")
	test.expect(atlas.places.any(func(place): return place.name=="巨石缝隙") and atlas.places.any(func(place): return place.kind=="栖息地"),"after discovery cave and habitat markers share the searchable directory")
	test.expect(atlas.places.any(func(place): return place.pos==SettlementWalls.GATE and place.name=="古月寨东门"),"known east gate is searchable at the traversable opening")
	ui.category.select(1)
	ui.search.text="白溪地穴"
	ui.search.text_changed.emit(ui.search.text)
	test.expect(ui.empty_result.visible,"category combines with search and displays an empty result")
	ui.search.text="白家药堂"
	ui.search.text_changed.emit(ui.search.text)
	ui.search.grab_focus()
	await test.key(KEY_ENTER)
	await game.get_tree().process_frame
	var door:Vector2=SettlementData.HOUSES[0].pos+Vector2(0,40)
	test.expect(game.waypoint.is_equal_approx(door) and atlas._on_map(atlas.world_to_map(door)) and game.player.position==player_pos,"Enter in search focuses and marks a building door without moving player")
	var labels:=atlas.hit_labels.filter(func(label): return label.marker.pos==door)
	test.expect(not labels.is_empty(),"flag keeps a readable clickable label in a dense district")
	if not labels.is_empty():
		await test.pointer(atlas.global_position+labels[0].rect.get_center(),MOUSE_BUTTON_LEFT)
		test.expect(game.waypoint==Vector2.ZERO,"clicking the flag name cancels the destination")
	ui._mark(door,"白家药堂")
	await test.pointer(atlas.global_position+atlas.world_to_map(door)+Vector2(8,-15),MOUSE_BUTTON_LEFT)
	test.expect(game.waypoint==Vector2.ZERO,"the visible flag fabric cancels the marker just like the base")
	ui.view_layer(1)
	test.expect(ui.category.selected==0 and ui.search.text.is_empty() and not ui.empty_result.visible,"layer changes reset stale directory filters")
	ui.view_layer(0)
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	var villages:=atlas.hit_labels.filter(func(label): return label.marker.get("kind","")=="山寨")
	test.expect(villages.size()==3,"overview keeps all three village names despite nearby markers")
	if not villages.is_empty():
		var label:Dictionary=villages.back()
		await test.pointer(atlas.global_position+label.rect.get_center(),MOUSE_BUTTON_LEFT)
		test.expect(game.waypoint.is_equal_approx(label.marker.pos),"clicking a map label targets its place rather than the ground beneath the text")
	await _check_southern_directory(test)
	game.clear_waypoint(false)
	game.journal.close()

func _check_southern_directory(test: CanonTests) -> void:
	var game:Node=test.game
	var ui:MiniMapUI=game.minimap_ui
	var atlas:=ui.atlas
	var overview:=ui.overview
	var origin:Vector2=game.player.position
	var explored:int=game.fog.explored.size()
	var southern:=atlas.places.filter(func(p): return p.has("site") and p.site.pos.y>=360 and not SouthTerrain.outside(p.site.pos.x,p.site.pos.y))
	test.expect(southern.size()==15 and atlas.places.filter(func(p): return p.has("site")).size()==World.EXPLORATION_SITES.size(),"full discovery includes all registered sites and the 15 along the old southern edge")
	test.expect(is_equal_approx(atlas.map_rect.size.aspect(),atlas.extent().aspect()) and absf(overview.size.aspect()-atlas.extent().aspect())<0.02 and Rect2(Vector2.ZERO,atlas.size).encloses(atlas.map_rect),"fit-world and overview show the entire surface without distortion")
	await _capture_filters(test,"square")
	ui.search.text="三叉山"
	ui.search.text_changed.emit(ui.search.text)
	var sites:=ui.destination_buttons.get_children().filter(func(b): return b.visible and b.get_meta("place").has("site"))
	test.expect(sites.size()==4 and _site_row(ui,"southland_fir").contains("木料") and _site_row(ui,"southland_talus").contains("碎石") and _site_row(ui,"southland_hollow").contains("绷带"),"southern places expose the actual harvest and camp types")
	ui.search.text="三叉山望谷台"
	ui.search.text_changed.emit(ui.search.text)
	ui.search.grab_focus()
	await test.key(KEY_ENTER)
	var point:=TerrainLayers.center(Vector2i(398,461))
	var marker:=atlas.world_to_map(point)
	test.expect(game.waypoint==point and atlas._on_map(marker) and overview.view_rect().has_point(overview.point_on_overview(point)),"Enter focuses the southern lookout in both views")
	await test.pointer(atlas.global_position+marker,MOUSE_BUTTON_WHEEL_UP)
	test.expect(atlas.zoom>3.0 and atlas.map_to_world(marker).distance_to(point)<1.0 and game.waypoint==point,"scrolling over a southern flag preserves its world anchor")
	var last_center:=atlas.center
	var start:=overview.global_position+overview.size*0.5
	await _drag(game,start,overview.global_position+overview.size*Vector2(0.24,0.94),MOUSE_BUTTON_LEFT)
	test.expect(atlas.center.x<last_center.x and atlas.center.y>360*GameData.TILE and game.waypoint==point and game.player.position==origin and game.fog.explored.size()==explored,"overview drag reaches the southern strip without moving the player or destination")
	await test.click(ui.target_button)
	test.expect(atlas._on_map(atlas.world_to_map(point)) and game.waypoint_guidance().target==point,"locate returns to the far southern destination and retains navigation")
	await _capture_filters(test,"south_zoom")
	await test.click(ui.clear_button)
	ui._clear_filters()
	atlas.fit_world()

func _check_expansion(test: CanonTests) -> void:
	var world:World=test.game.world
	test.expect(GameData.MAP_W==2432 and GameData.MAP_H==1920,"expanded world covers 2432 by 1920 tiles")
	var settlements:=WorldLore.SETTLEMENTS
	for i in settlements.size():
		for j in range(i+1,settlements.size()):
			var steps:float=settlements[i].pos.distance_to(settlements[j].pos)/GameData.TILE
			test.expect(steps>=260,"villages are separated by at least 260 tiles: "+settlements[i].name+" / "+settlements[j].name)
			print("SETTLEMENT distance %s / %s = %.1f tiles"%[settlements[i].name,settlements[j].name,steps])
	# Travel through more chunks than the cache can hold, then return to the first.
	var first:=Vector2i(0,0)
	for i in 28:
		world._ensure_terrain(Rect2(Vector2(i%14,i/14)*1024+Vector2(32,32),Vector2(64,64)))
	test.expect(world.terrain_chunks.size()<=World.MAX_TERRAIN_CHUNKS and not world.terrain_chunks.has(first),"long-distance travel evicts old terrain chunks within the cache budget")
	world._ensure_terrain(Rect2(32,32,64,64))
	test.expect(world.terrain_chunks.has(first) and world.terrain_chunks[first].texture.get_width()==1024,"returning to an evicted region rebuilds its terrain")
	var distant_id:=""
	for id in world.destruction.objects:
		var tile:Vector2i=world.destruction.objects[id].tile
		if tile.x>400 and tile.y>300:
			distant_id=id
			break
	test.expect(distant_id!="","new remote ranges contain destructible terrain")
	if distant_id!="":
		var tile:Vector2i=world.destruction.objects[distant_id].tile
		var point:=Vector2(tile)*32+Vector2(16,16)
		var key:=Vector2i(tile.x/32,tile.y/32)
		test.expect(not world.terrain_chunks.has(key),"remote destruction fixture starts outside terrain cache")
		world.destruction.hit_area(point,2,10000,10000)
		test.expect(world.tile_at(tile.x,tile.y)==GameData.T_GRASS and world.minimap_texture.get_image().get_pixel(tile.x-GameData.MAP_MIN.x,tile.y-GameData.MAP_MIN.y).is_equal_approx(world._minimap_color(tile.x,tile.y)),"off-screen destruction updates collision and minimap without a cached texture")
		world._ensure_terrain(Rect2(point-Vector2(16,16),Vector2(32,32)))
		var local:=tile*32-key*1024+Vector2i(16,16)
		# A cleared tile now exposes its local meadow/forest/moss/gravel substrate.
		var expected:Color=world.ground_tiles[world._natural_ground_material(tile.x,tile.y)].get_pixel((tile.x%8)*32+16,(tile.y%8)*32+16)
		test.expect(world.terrain_chunks[key].texture.get_image().get_pixel(local.x,local.y).is_equal_approx(expected),"visiting damaged remote terrain paints the updated ground")
	world.destruction.load_data({})

func _check_settlement_saves(test: CanonTests) -> void:
	var game:Node=test.game
	game.save_game()
	var baseline:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(game.SAVE_PATH))
	for index in 2:
		var moved:Dictionary=World.RELOCATED_SETTLEMENTS[index]
		var house:Dictionary=World.HOUSE_DATA[5+index]
		var expected:Vector2=moved.current+Vector2(0,50)
		for width in [80,160,240,320]:
			var saved:=baseline.duplicate(true)
			saved["map_width"]=width
			saved["map_version"]=4
			saved["house_id"]=""
			saved["position"]=[moved.old.x,moved.old.y+50]
			saved["waypoint"]=[moved.old.x,moved.old.y+40]
			saved["waypoint_name"]=house.name
			var q:=Vector2i(moved.old/32)
			saved["explored"]=[q.y*width+q.x,30*width+14]
			saved["world_damage"]={"house:"+house.id:125.0}
			_write_save(game,saved)
			game._load_save()
			test.expect(game.player.position==expected and game.waypoint==moved.current+Vector2(0,40),"old outdoor position and destination follow relocated "+house.id+" from width "+str(width))
			test.expect(game.fog.discovered(moved.current) and game.fog.discovered(moved.old) and game.fog.discovered(Vector2(14,30)*32) and not game.fog.discovered(Vector2(330,170)*32),"old fog retains geography and only copies known village cells: "+house.id+" / "+str(width))
			test.expect(game.world.destruction.objects["house:"+house.id].hp==125,"relocated house retains saved damage "+house.id+" / "+str(width))
		game.save_game()
		game._load_save()
		test.expect(game.player.position==expected and game.waypoint==moved.current+Vector2(0,40),"current map save never applies settlement migration twice "+house.id)
		test.expect(game.world.zone_at(expected)==house.id and game.wildlife.is_safe_area(expected),"relocated village remains a wildlife safe area "+house.id)
		game.paused=false
		await test.key(KEY_E)
		test.expect(game.world.in_interior and game.current_house_id==house.id,"E enters relocated village hall "+house.id)
		game.player.position=HouseInterior.ORIGIN+Vector2(0,184)
		await test.key(KEY_E)
		test.expect(not game.world.in_interior and game.player.position==expected,"E exits at relocated village door "+house.id)
		var indoor:=baseline.duplicate(true)
		indoor["map_width"]=320
		indoor["map_version"]=4
		indoor["house_id"]=house.id
		indoor["position"]=[320*32+2048+10,1024+50]
		_write_save(game,indoor)
		game._load_save()
		test.expect(game.world.in_interior and game.player.position==HouseInterior.ORIGIN+Vector2(10,50) and game.outdoor_return==expected,"320-wide indoor save preserves room position and new exit "+house.id)
		game.exit_house(false)
		indoor["world_damage"]={"house:"+house.id:0.0}
		_write_save(game,indoor)
		game._load_save()
		test.expect(not game.world.in_interior and game.player.position==expected and game.world.destruction.broken("house:"+house.id),"old destroyed interior resumes outside relocated ruin "+house.id)
	_write_save(game,baseline)
	game._load_save()
	test.expect(World.migrate_outdoor_position(Vector2(6000,4000),4)==Vector2(6000,4000),"unmoved wilderness saves retain their geographic position")

func _write_save(game: Node, data: Dictionary) -> void:
	var file:=FileAccess.open(game.SAVE_PATH,FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()

func _drag(game: Node, from: Vector2, to: Vector2, button: int) -> void:
	var motion:=InputEventMouseMotion.new()
	motion.position=from
	game.get_viewport().push_input(motion,true)
	var press:=InputEventMouseButton.new()
	press.position=from
	press.button_index=button
	press.pressed=true
	game.get_viewport().push_input(press,true)
	motion=InputEventMouseMotion.new()
	motion.position=to
	motion.relative=to-from
	motion.button_mask=MOUSE_BUTTON_MASK_LEFT if button==MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_MIDDLE
	game.get_viewport().push_input(motion,true)
	var release:=InputEventMouseButton.new()
	release.position=to
	release.button_index=button
	game.get_viewport().push_input(release,true)
	await game.get_tree().process_frame
