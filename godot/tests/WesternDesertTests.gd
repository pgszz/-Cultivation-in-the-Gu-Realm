extends RefCounted

const Data := preload("res://scripts/data/WesternDesertData.gd")
const Terrain := preload("res://scripts/world/WesternDesertTerrain.gd")
var test:=CanonTests.new()

func _capture(name:String) -> void:
	await test.game.get_tree().process_frame
	await test.game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var shot:Image=test.game.get_viewport().get_texture().get_image()
	test.expect(shot.save_png("res://shot_west_"+name+".png")==OK,"save west "+name)

func _geography(t:WesternDesertTerrain) -> void:
	var other:=Terrain.new()
	other.generate()
	test.expect(t.image.get_size()==Data.SIZE and t.surface==other.surface and t.elevation==other.elevation and t.roads==other.roads,"independent runs yield identical terrain and roads")
	var clear:=true
	for x in Terrain.W:
		for dy in range(-8,9):
			if t.surface[(Terrain.ridge_y(x)+dy)*Terrain.W+x]!=Terrain.RIDGE: clear=false
	test.expect(clear,"no lake, rock or grove can interrupt the migrating dunes")
	test.expect(t.surface[Terrain.index(Data.SITES.zendu.pos)]==Terrain.RIDGE,"Zendu marker lies on its migration corridor")
	test.expect(t.surface[Terrain.index(Data.SITES.tianlu.pos+Vector2i(-12,0))]==Terrain.LAKE and t.surface[Terrain.index(Data.SITES.tianlu.pos)]==Terrain.REEDS,"Tianlu lake sits within its grove and the stop is on shore")
	test.expect(t.surface[Terrain.index(Data.SITES.han.pos)]==Terrain.GRASS and t.surface[Terrain.index(Data.SITES.shajing.pos)]==Terrain.GROVE,"Han village red grass and Huang family center are distinct")
	test.expect(t.surface[Terrain.index(Data.SITES.han.pos+Vector2i(-12,5))]==Terrain.COTTON,"cotton fields west of Han village")
	test.expect(t.surface[Terrain.index(Data.SITES.shalang.pos)]==Terrain.GROVE and t.surface[Terrain.index(Data.SITES.langmo.pos)]==Terrain.WOLF,"stone city rises in a large oasis near the Wolf Desert")
	for pair in [["gaosong","fengsun"],["baoyue","fantian"]]:
		var pos:Vector2=Data.SITES[pair[0]].pos
		var zone:Array=Terrain.BASINS[pair[1]]
		test.expect(((pos-Vector2(Data.SITES[pair[1]].pos))/zone[1]).length()<1,"oasis within the correct desert "+pair[0])
	for id:String in Data.SITES:
		var d:Dictionary=Data.SITES[id]
		test.expect(Rect2i(Vector2i.ZERO,Data.SIZE).has_point(d.pos) and Data.SOURCES.has(d.source) and not d.fact.is_empty() and not d.layout.is_empty(),"bounds and provenance "+id)
		var valid:=true
		for end:String in Data.SITES:
			if id==end: continue
			var path:=t.route(id,end)
			if path.size()<2 or path[0]!=Vector2(d.pos) or path[-1]!=Vector2(Data.SITES[end].pos):
				valid=false
				break
			for i in range(1,path.size()):
				var idx:=Terrain.index(path[i])
				if path[i].distance_to(path[i-1])>1.415 or t.surface[idx]==Terrain.LAKE or t.roads[idx]==0: valid=false
		test.expect(valid,"connected by dry adjacent road cells from "+id)
	print("WESTDESERT sites=%d paths=%d road_cells=%d"%[Data.SITES.size(),t.paths.size(),t.roads.count(1)])

func run(game:Node) -> void:
	test.game=game
	game.set_process(false)
	await test.start_character(false)
	var ui:MiniMapUI=game.minimap_ui
	var position:Vector2=game.player.position
	var layer:int=game.world.layer
	var fog:Dictionary=game.fog.explored.duplicate(true)
	game.set_waypoint(Vector2(512,1040),"原有路标",false)
	var waypoint:Vector2=game.waypoint
	var initial:PackedByteArray=game.world.map.duplicate()
	await test.key(KEY_M)
	await test.click(ui.nav_buttons.world)
	var atlas:=ui.world_atlas
	var west:=ui.western
	var chart:=west.map
	test.expect(chart.texture==null,"opening the world overview does not generate the desert")
	await test.pointer(atlas.global_position+atlas.regions.west.get_center(),MOUSE_BUTTON_LEFT)
	await _capture("overview")
	test.expect(ui.mode=="west" and west.is_visible_in_tree() and not ui.main_columns.visible,"western label opens its independent atlas")
	test.expect(game.get_viewport_rect().encloses(game.journal.panel.get_global_rect()) and west.get_global_rect().encloses(chart.get_global_rect()),"map and journal remain within viewport")
	if chart.texture!=null:
		_geography(chart.terrain)
		test.expect(chart.labels.size()==Data.SITES.size(),"all names visible at full extent")
		for id in chart.labels:
			var rect:Rect2=chart.labels[id]
			var ok:bool=chart.hit(rect.get_center())==id
			for other in chart.labels:
				if other!=id and rect.intersects(chart.labels[other]): ok=false
			test.expect(ok,"non-overlapping clickable caption "+id)
		await test.pointer(chart.global_position+chart.to_map(Data.SITES.qinggui.pos),MOUSE_BUTTON_LEFT)
		await test.click(west.route_button)
		await test.pointer(chart.global_position+chart.to_map(Data.SITES.yiwei.pos),MOUSE_BUTTON_LEFT)
		test.expect(chart.origin=="qinggui" and chart.selected=="yiwei" and chart.preview.size()>100 and west.status.text.contains("格"),"two map clicks preview the selected road")
		await _capture("route")
		await test.click(west.route_button)
		await test.click(west.routes)
		test.expect(not chart.show_roads and chart.preview.is_empty(),"turn off route layers")
		west.search.text="房家"
		west.search.text_changed.emit("房家")
		test.expect(west.rows.get_node("qinggui").visible and west.rows.get_node("tianlu").visible and not west.rows.get_node("han").visible,"family filter uses the textual record")
		west.search.text="韩家村"
		west.search.text_changed.emit("韩家村")
		test.expect(west.rows.get_child(0).name=="han","exact place precedes mentions in the surrounding oasis record")
		west.search.grab_focus()
		await test.key(KEY_ENTER)
		test.expect(chart.selected=="han" and chart.zoom>1 and west.detail.text.contains("匕首草") and west.detail.text.contains("磐石气运"),"index focuses village and chapter record")
		var anchor:=chart.to_map(Data.SITES.shajing.pos)
		await test.pointer(chart.global_position+anchor,MOUSE_BUTTON_WHEEL_UP)
		test.expect(chart.zoom>2 and anchor.distance_to(chart.to_map(Data.SITES.shajing.pos))<1,"wheel keeps the oasis under pointer")
		await _capture("village")
		var old_center:=chart.center
		var drag:=chart.global_position+chart.size*0.5
		for down in [true,false]:
			var e:=InputEventMouseButton.new()
			e.button_index=MOUSE_BUTTON_LEFT
			e.position=drag if down else drag+Vector2(48,0)
			e.pressed=down
			game.get_viewport().push_input(e,true)
			if down:
				var motion:=InputEventMouseMotion.new()
				motion.position=drag+Vector2(48,0)
				motion.button_mask=MOUSE_BUTTON_MASK_LEFT
				game.get_viewport().push_input(motion,true)
		test.expect(chart.center.x<old_center.x and chart.selected=="han","drag pans without picking a different site")
		west.search.text="无此地名"
		west.search.text_changed.emit(west.search.text)
		test.expect(west.rows.get_node("Empty").visible,"empty search shows an explicit result")
	await test.click(west.back)
	test.expect(ui.mode=="world" and not west.visible and ui.world_atlas.is_visible_in_tree(),"return to five-region overview")
	test.expect(game.player.position==position and game.world.layer==layer and game.world.map==initial and game.fog.explored==fog and game.waypoint==waypoint,"browsing preserves the playable world, player, fog and waypoint")
	print("WESTDESERTTEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	game.get_tree().quit(0 if test.failures.is_empty() else 1)
