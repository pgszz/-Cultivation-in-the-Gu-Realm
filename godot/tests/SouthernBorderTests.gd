class_name SouthernBorderTests
extends RefCounted

func run(test: CanonTests) -> void:
	var game:Node=test.game
	var before:=test.checked
	_verify_terrain(test)
	if "--southterraintest" in OS.get_cmdline_user_args(): await _full_chart(test)
	var ids:Dictionary={}
	for row in SouthernBorderData.SITES:
		test.expect(not ids.has(row.id) and Rect2(Vector2.ZERO,SouthernBorderData.EXTENT).has_point(row.pos),"south map unique in-bounds site "+row.id)
		ids[row.id]=true
		var valid_sources:bool=not row.sources.is_empty()
		for source in row.sources: valid_sources=valid_sources and SouthernBorderData.SOURCES.has(source)
		for clan_id in row.get("clans",[]): valid_sources=valid_sources and not SouthernBorderData.clan(clan_id).is_empty()
		test.expect(valid_sources and not row.reading.is_empty(),"south site has provenance, interpretation and valid clan links "+row.id)
	var super_count:=0
	ids.clear()
	for row in SouthernBorderData.CLANS:
		test.expect(not ids.has(row.id) and (row.site=="" or not SouthernBorderData.site(row.site).is_empty()),"clan has unique identity and optional valid site "+row.id)
		ids[row.id]=true
		if row.tier=="超级家族": super_count+=1
	test.expect(super_count==13 and SouthernBorderData.clan("bai").site!=SouthernBorderData.clan("bai_hundred").site,"late thirteen-clan registry and distinct white/hundred clans")
	test.expect(SouthernBorderData.clan("yang").name=="羊家" and SouthernBorderData.site("guishou").kind=="家族资源地","Yang spelling and resource site do not invent a headquarters")
	test.expect(SouthernBorderData.site("wanshe").pos.x<SouthernBorderData.site("dapeng").pos.x and SouthernBorderData.site("guishou").pos.y>SouthernBorderData.site("wanshe").pos.y,"western family relative positions preserve text evidence")
	test.expect(SouthernBorderData.site("renyan").pos.y<SouthernBorderData.site("red_blue").pos.y and SouthernBorderData.site("dazhai").pos.y>SouthernBorderData.site("red_blue").pos.y and SouthernBorderData.site("yanshou").pos.x>SouthernBorderData.site("red_blue").pos.x,"Chai Ba Xia retain north south east relations at river junction")
	var intersects:=false
	var blue:Array=SouthernBorderData.RIVERS[1].points
	var yellow:Array=SouthernBorderData.RIVERS[2].points
	for a in range(1,blue.size()):
		for b in range(1,yellow.size()):
			if Geometry2D.segment_intersects_segment(blue[a-1],blue[a],yellow[b-1],yellow[b])!=null: intersects=true
	test.expect(not intersects,"blue and yellow rivers never intersect in schematic")
	game.journal.open_page("map")
	game.minimap_ui.set_mode("local")
	game.set_waypoint(Vector2(640,1040),"保留本地目的地")
	var position:Vector2=game.player.position
	var waypoint:Vector2=game.waypoint
	var layer:int=game.world.layer
	await test.click(game.minimap_ui.south_button)
	var ui:SouthernBorderUI=game.minimap_ui.southern
	var atlas:=ui.map
	atlas.fit_map()
	await game.get_tree().process_frame
	test.expect(ui.is_visible_in_tree() and not game.minimap_ui.main_columns.visible,"actual south button opens its own atlas and catalog")
	test.expect(game.get_viewport_rect().encloses(game.journal.panel.get_global_rect()) and game.journal.panel.get_global_rect().encloses(atlas.get_global_rect()),"southern atlas fits viewport")
	test.expect(atlas.label_for(SouthernBorderData.site("wanshe")).contains("池家") and not atlas.label_for(SouthernBorderData.site("baigu")).contains("百家"),"clan labels include evidenced sites but do not assign future Bai ownership")
	await test.click(ui.clan_toggle)
	test.expect(not atlas.show_clans,"visible clan overlay control toggles labels")
	await test.click(ui.clan_toggle)
	await test.click(ui.route_toggle)
	test.expect(not atlas.show_routes,"visible inferred-route control toggles the schematic trail")
	await test.click(ui.route_toggle)
	await screenshot(test,"overview")
	await test.pointer(atlas.global_position+atlas.to_map(SouthernBorderData.site("shangliang").pos),MOUSE_BUTTON_LEFT)
	test.expect(ui.selected_key=="shangliang" and ui.detail.text.contains("商家城") and ui.local_button.visible,"real point click shows city detail and its walking marker")
	var anchor:=atlas.size*0.5
	var coordinate:=atlas.from_map(anchor)
	var camera_zoom:float=game.zoom_level
	await test.pointer(atlas.global_position+anchor,MOUSE_BUTTON_WHEEL_UP)
	test.expect(atlas.zoom>1 and atlas.from_map(anchor).distance_to(coordinate)<0.1 and game.zoom_level==camera_zoom,"south wheel zoom anchors cursor independently of world camera")
	await test.click(ui.zoom_in)
	var old_center:=atlas.center
	await MapTests.new()._drag(game,atlas.global_position+anchor,atlas.global_position+anchor+Vector2(35,25),MOUSE_BUTTON_LEFT)
	test.expect(atlas.center.distance_to(old_center)>5 and ui.selected_key=="shangliang","south dragging pans without selecting a different place")
	atlas.zoom_at(100,atlas.size*0.5)
	test.expect(atlas.zoom==5 and ui.zoom_in.disabled,"south atlas zoom limit is enforced")
	atlas.focus_site("wuyi")
	test.expect(atlas.from_map(Vector2.ZERO).x>=-0.1 and atlas.from_map(atlas.size).y<=SouthernBorderData.EXTENT.y+0.1,"zoomed panning clamps at map edges")
	ui.filter.select(2)
	ui.filter.item_selected.emit(2)
	test.expect(ui.rows.get_child_count()==13,"super-clan filter lists all thirteen families")
	ui.search.text="商家"
	ui.search.text_changed.emit(ui.search.text)
	test.expect(ui.rows.get_child_count()==1,"family search narrows catalog")
	await test.click(ui.rows.get_child(0))
	test.expect(ui.selected_key=="clan:shang" and atlas.selected_site=="shangliang" and ui.detail.text.contains("正文记载") and ui.detail.text.contains("读者理解"),"actual catalog button focuses clan site and separates evidence from inference")
	await screenshot(test,"clan")
	ui.detail.meta_clicked.emit("source:shang")
	test.expect(ui.source_back.visible and ui.detail.text.contains("商家内城") and ui.detail.text.contains("在浏览器查看来源"),"source link displays provenance before optional external browser opening")
	await screenshot(test,"source")
	await test.click(ui.source_back)
	test.expect(ui.selected_key=="clan:shang" and not ui.source_back.visible,"return from provenance restores selected entry")
	ui.search.text=""
	ui.filter.select(4)
	ui.refresh_rows()
	await test.click(ui.rows.get_node("Entry_clan_hou"))
	test.expect(atlas.selected_site=="" and not ui.local_button.visible and ui.detail.text.contains("位置待考"),"unknown headquarters leaves no fabricated map marker or travel action")
	await screenshot(test,"unknown")
	ui.filter.select(0)
	ui.search.text="白家"
	ui.refresh_rows()
	test.expect(ui.rows.has_node("Entry_clan_bai") and not ui.rows.has_node("Entry_clan_bai_hundred"),"white family search never confuses the hundred clan")
	test.expect(game.player.position==position and game.world.layer==layer and game.waypoint==waypoint,"browsing all southern content preserves player layer position and local navigation")
	ui.select_entry("clan:bai")
	await test.click(ui.local_button)
	test.expect(game.minimap_ui.mode=="local" and game.minimap_ui.atlas.display_layer==0 and game.waypoint==waypoint and game.player.position==position,"local button views Bai settlement without teleporting or replacing waypoint")
	game.minimap_ui.set_mode("world")
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	var world_atlas:WorldAtlas=game.minimap_ui.world_atlas
	await test.pointer(world_atlas.global_position+world_atlas.regions.south.get_center(),MOUSE_BUTTON_LEFT)
	test.expect(game.minimap_ui.mode=="south","five-region map south click enters detailed southern atlas")
	var fog_size:int=game.fog.explored_on(0).size()
	ui.select_entry("shangliang")
	await test.click(ui.local_button)
	test.expect(game.minimap_ui.mode=="local" and game.waypoint==TerrainLayers.center(SouthTerrain.destination("shangliang")),"gazetteer marks the city gate on the walkable map")
	test.expect(game.player.position==position and game.fog.explored_on(0).size()==fog_size,"marking a destination never moves the player or reveals terrain")
	game.clear_waypoint()
	ui.search.text=""
	ui.filter.select(0)
	ui.refresh_rows()
	ui.select_entry("qingmao",false)
	atlas.fit_map()
	game.minimap_ui.set_mode("local")
	game.journal.close()
	print("SOUTHBORDER checked=%d"%(test.checked-before))

func screenshot(test: CanonTests, name: String) -> void:
	await test.game.get_tree().process_frame
	await test.game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path:="res://shot_south_"+name+".png"
	test.expect(test.game.get_viewport().get_texture().get_image().save_png(path)==OK,"south atlas screenshot "+name)

func _verify_terrain(test:CanonTests) -> void:
	var world:World=test.game.world
	var water:=world.south_terrain.rivers
	var starts:={}
	var safe:=true
	for seed_value in 256:
		var spot:=world.random_spawn_position(seed_value)
		var tile:=TerrainLayers.cell_at(spot)
		starts[tile]=true
		if not GameData.SOUTH_RECT.has_point(tile) or world.collides(spot.x,spot.y,12) or world.blocks.walk_height(tile)!=0 or world.bridge_tiles.has(GameData.surface_index(tile.x,tile.y)):
			safe=false
	test.expect(safe and starts.size()>25,"varied dry southern spawn points for 256 character seeds")
	print("SOUTH STARTS distinct=",starts.size())
	var fog:FogOfWar=test.game.fog
	var saved:=fog.explored_on(0).keys()
	var western:=SouthTerrain.destination("wanshe")
	var west_pos:=TerrainLayers.center(western)
	var north_pos:=TerrainLayers.center(SouthTerrain.destination("renyan"))
	fog.load_data([])
	fog.reveal(west_pos,1)
	fog.reveal(north_pos,1)
	fog.load_data(fog.explored_on(0).keys())
	test.expect(fog.discovered_on(west_pos,0) and fog.discovered_on(north_pos,0) and fog.explored_on(0).size()==2,"negative surface coordinates round-trip through the fog mask")
	var local:=western-GameData.SOUTH_RECT.position
	fog.load_data([local.y*GameData.SOUTH_RECT.size.x+local.x],GameData.SOUTH_RECT.size.x,9)
	test.expect(fog.discovered_on(west_pos,0) and not fog.discovered_on(north_pos,0),"southern v9 fog keeps its own origin when other regions are added")
	fog.load_data(saved)
	var cross:=0
	var wrong:=false
	for i in water.size():
		var m:=water[i]
		if m==0: continue
		if m&SouthTerrain.BLUE and m&SouthTerrain.YELLOW: wrong=true
		if m==3 or m==5: cross|=m
		if world.map[i]!=GameData.T_WATER and not world.bridge_tiles.has(i): wrong=true
	test.expect(not wrong and cross==7,"real river beds include both red crossings with no blue-yellow meeting or dry interruptions")
	for i in 3:
		var river:Dictionary=SouthernBorderData.RIVERS[i]
		var mask:=1<<i
		var first:=Vector2i(river.points[1])+GameData.SOUTH_RECT.position
		var start:=GameData.surface_index(first.x,first.y)
		var queue:Array[int]=[start]
		var seen:Dictionary={start:true}
		var head:=0
		while head<queue.size():
			var point:=queue[head]
			head+=1
			for step in [-1,1,-GameData.MAP_W,GameData.MAP_W]:
				var next:int=point+step
				if not seen.has(next) and water[next]&mask:
					seen[next]=true
					queue.append(next)
		var end:=Vector2i(river.points[-2])+GameData.SOUTH_RECT.position
		test.expect(seen.has(GameData.surface_index(end.x,end.y)),"connected river bed including bridges "+river.id)
		if mask==SouthTerrain.YELLOW:
			for cell in [Vector2i(-309,395),Vector2i(-192,384),Vector2i(-134,202),Vector2i(-65,9),Vector2i(248,481),Vector2i(351,493)]:
				test.expect(seen.has(GameData.surface_index(cell.x,cell.y)),"yellow river reaches "+str(cell))
	var center:=GameData.SOUTH_RECT.get_center()
	var yi:=SouthTerrain.destination("yitian")
	var wu:=SouthTerrain.destination("wuyi")
	test.expect(yi.x<center.x and yi.distance_to(center)<85 and wu.x<-180 and wu.y>450,"central-west Yi Tian and southwestern Wu Yi")
	var san:=SouthTerrain.destination("sancha")
	test.expect(SouthTerrain.destination("lengzhan").x<san.x and san.x<SouthTerrain.destination("feilai").x,"San Cha is between the two peaks")
	var plant:=SouthTerrain.destination("shihuang")
	test.expect(plant.x>112 and plant.y< -49 and water[GameData.surface_index(22,50)]==SouthTerrain.BRANCH,"northeast bank and Qing Mao tributary")
	for row in SouthernBorderData.SITES:
		var cell:=SouthTerrain.destination(row.id)
		var pos:=TerrainLayers.center(cell)
		test.expect(not world.collides(pos.x,pos.y,12) and not world.water_at(pos),"walkable atlas landing "+row.id)

func _full_chart(test:CanonTests) -> void:
	var vp:=SubViewport.new()
	vp.size=Vector2i(1402,1210)
	vp.disable_3d=true
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	test.game.add_child(vp)
	var chart:=SouthernBorderMap.new()
	chart.game=test.game
	chart.size=Vector2(vp.size)
	chart.show_clans=false
	chart.show_routes=false
	chart.selected_site=""
	vp.add_child(chart)
	await test.game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var shot:=vp.get_texture().get_image()
	test.expect(shot.get_pixel(100,100).g>0.15 and shot.save_png("res://shot_south_relief.png")==OK,"save full southern relief chart")
	test.expect(chart.label_boxes.size()==29,"each registered mountain and river is labelled on full chart")
	vp.queue_free()
