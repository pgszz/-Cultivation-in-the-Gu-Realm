extends RefCounted

func _visible(directory:WorldDirectory) -> Array:
	return directory.rows.get_children().filter(func(button): return button.visible)

func _search(directory:WorldDirectory,text:String) -> void:
	directory.search.text=text
	directory.search.text_changed.emit(text)

func _capture(game:Node,label:String) -> void:
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image:Image=game.get_viewport().get_texture().get_image()
	var result:=image.save_png("res://shot_geography_"+label+".png")
	if result!=OK: push_error("Could not capture map check "+label)

func run(test:CanonTests) -> void:
	var game:Node=test.game
	var ui:MiniMapUI=game.minimap_ui
	var d:=ui.world_directory
	var pos:Vector2=game.player.position
	var known:Array=game.fog.explored_on(0).keys()
	var pins:=ui.save_pins().duplicate(true)
	game.set_waypoint(Vector2(672,1040),"原有标记",false)
	await test.key(KEY_M)
	await test.click(ui.organize_button)
	await _capture(game,"index")
	var book:=_visible(d)
	test.expect(ui.mode=="world" and d.is_visible_in_tree() and book.size()==140+FiveRegions.NOTES.size() and d.entries.size()==142+FiveRegions.EXTRA.size()+d.entries.filter(func(item): return item.key.begins_with("site:")).size(),"one click indexes all five regions, excluding the original and new game locations")
	var seen:={}
	var order:=0
	var valid:=true
	for button in book:
		var row:Dictionary=button.get_meta("entry")
		var key:String=row.region+"/"+row.key
		if seen.has(key) or row.kind<order or row.kind==WorldDirectory.GAME or row.fact.is_empty(): valid=false
		order=row.kind
		seen[key]=true
	test.expect(valid,"unique regional keys ordered by evidence with source summaries")
	var rects:=ui.world_atlas.regions
	test.expect(rects.west.end.x<rects.central.position.x and rects.east.position.x>rects.central.end.x and rects.north.end.y<rects.central.position.y and rects.south.position.y>rects.central.end.y,"five region cards surround the central continent without overlap")
	for group in [WorldDirectory.RELATIVE,WorldDirectory.SKETCH,WorldDirectory.INDEX,WorldDirectory.GAME]:
		d.category.select(group)
		d.category.item_selected.emit(group)
		var filtered:=_visible(d)
		test.expect(not filtered.is_empty() and filtered.all(func(button): return button.get_meta("entry").kind==group),"evidence group "+str(group))
	_search(d,"风柳滩")
	test.expect(not _visible(d).is_empty() and _visible(d)[0].get_meta("entry").key=="willow","a game-only stop ranks before related entries")
	await test.click(ui.organize_button)
	test.expect(_visible(d)==book and d.search.text=="","reorganizing restores original evidence order")
	_search(d,"夏家")
	var xia:=_visible(d)
	test.expect(xia.size()>=2 and xia[0].get_meta("entry").key=="clan:xia" and xia[1].get_meta("entry").region=="east","southern Xia and eastern Xia have different target keys")
	_search(d,"南疆夏家")
	test.expect(_visible(d).size()>0 and _visible(d)[0].get_meta("entry").key=="clan:xia","full region and family name can be entered together")
	ui.southern.search.text="商家"
	ui.southern.refresh_rows()
	ui.western.search.text="狼漠"
	ui.western.search.text_changed.emit("狼漠")
	for sample in [["白家","south","clan:bai"],["百家","south","clan:bai_hundred"],["王庭外原","north","royal_plain"],["东海夏家","east","xia"],["万龙坞","central","dragon"],["韩家村","west","han"]]:
		_search(d,sample[0])
		var hits:=_visible(d)
		if hits.is_empty():
			test.expect(false,"directory has "+sample[0])
			continue
		await test.click(hits[0])
		var selected:Dictionary={"south":ui.southern.selected_key,"north":ui.northern.chart.selected,"central":ui.central.selected_key,"east":ui.eastern.selected,"west":ui.western.map.selected}
		test.expect(ui.mode==sample[1] and selected[ui.mode]==sample[2],"direct link to "+sample[0])
		if sample[0]=="百家": test.expect(not ui.southern.local_button.visible and ui.southern.map.selected_site=="","no clan ground invented for Bai Hundred")
		ui.set_mode("world")
		await game.get_tree().process_frame
	_search(d,"风柳滩")
	d.search.text_submitted.emit("风柳滩")
	test.expect(_visible(d).is_empty() and ui.mode=="world","empty results cannot open a hidden game location")
	await test.click(ui.organize_button)
	test.expect(_visible(d)==book,"clearing previous searches preserves ordering")
	test.expect(game.player.position==pos and game.fog.explored_on(0).keys()==known and ui.save_pins()==pins and game.waypoint==Vector2(672,1040),"reading the directory changes no field state or navigation")
	ui.set_mode("local")
	await test.key(KEY_ESCAPE)
	game.clear_waypoint(false)
	await _waterfalls(test)

func _waterfalls(test:CanonTests) -> void:
	var game:Node=test.game
	var world:World=game.world
	var pos:Vector2=game.player.position
	var known:Array=game.fog.explored_on(0).keys()
	var pool:=TerrainLayers.center(World.BAI_POOL)
	var gate:=Vector2i(GameData.BAI_VILLAGE/GameData.TILE)+Vector2i(-5,-20)
	test.expect(world.walls.gates.has(gate) and gate.distance_to(World.BAI_POOL)<12 and world.swimming_at(pool) and world.water_speed(pool)==0.5,"Bai north gate overlooks swimmable deep water")
	# 从深潭到巨石旁逐格核对真实溪床。跨路只能由桥梁接续。
	var queue:Array[Vector2i]=[World.BAI_POOL]
	var seen:={World.BAI_POOL:true}
	var head:=0
	while head<queue.size():
		var cell:=queue[head]
		head+=1
		for dir:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var q:=cell+dir
			if seen.has(q) or not GameData.MAP_RECT.has_point(q): continue
			var idx:=GameData.surface_index(q.x,q.y)
			if not (world.south_terrain.rivers[idx]&SouthTerrain.BAI_STREAM): continue
			if not world.bridge_tiles.has(idx) and not world.water_at(TerrainLayers.center(q)): continue
			seen[q]=true
			queue.append(q)
	test.expect(seen.has(Vector2i(33,12)),"water and bridge cells join the deep pool to the small waterfall")
	game.player.position=TerrainLayers.center(gate+Vector2i.DOWN*7)
	for i in range(10): world.move_body(game.player,0,-GameData.TILE,game.player.radius)
	test.expect(TerrainLayers.cell_at(game.player.position)==World.BAI_BANK and not world.water_at(game.player.position),"walk north from the Bai street through its gate to the dry bank")
	for label in ["bai_falls","pond"]:
		if label=="pond": game.player.position=TerrainLayers.center(Vector2i(31,10))
		game.fog.reveal(game.player.position,game.fog.radius_world())
		game._update_camera(0)
		game.camera.reset_smoothing()
		game.camera.force_update_scroll()
		game._update_camera(0)
		world.queue_redraw()
		var lm:=world.poi_at(game.player.position)
		await test.key(KEY_E)
		test.expect(lm.get("type")==label and game.last_action_message.contains("深潭" if label=="bai_falls" else "缝隙"),"interact at correct waterfall "+label)
		await _capture(game,label)
	var falls:=MapPlaces.known(game,0).filter(func(place): return place.name in ["后山大瀑布","巨石支瀑"])
	test.expect(falls.size()==2 and falls[0].pos!=falls[1].pos,"discover and index the two distinct waterfalls")
	game.player.position=pos
	game.fog.load_data(known)
	game._update_camera(0)
