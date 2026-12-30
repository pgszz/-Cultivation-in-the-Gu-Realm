extends RefCounted

const Data := preload("res://scripts/data/EasternSeaData.gd")
var test:=CanonTests.new()
var menu:MiniMapUI
var ui:EasternSeaUI
var chart:EasternSeaMap

func run(main:Node) -> void:
	test.game=main
	main.set_process(false)
	await test.start_character(false)
	menu=main.minimap_ui
	ui=menu.eastern
	chart=ui.chart
	_check_geography()
	main.set_waypoint(Vector2(512,1040),"古月山寨",false,0)
	var state:=_navigation()
	await test.key(KEY_M)
	await test.click(menu.nav_buttons.east)
	await _capture("chart")
	test.expect(menu.mode=="east" and ui.is_visible_in_tree() and not menu.southern.visible,"M opens the separate eastern chart")
	test.expect(main.journal.panel.get_global_rect().encloses(ui.get_global_rect()) and ui.get_global_rect().encloses(ui.detail.get_global_rect()),"chart and notes fit panel")
	test.expect(chart.labels.size()==chart.markers.size() and chart.markers.size()==15,"full chart labels all 15 located entries")
	for id in chart.labels:
		var box:Rect2=chart.labels[id]
		test.expect(chart._hit(box.get_center())==id and Rect2(Vector2.ZERO,chart.size).encloses(box),"visible label "+id)
	await test.pointer(chart.global_position+chart.labels.qi.get_center(),MOUSE_BUTTON_LEFT)
	test.expect(ui.selected=="qi" and ui.detail.get_parsed_text().contains("颠簸海域"),"clicking a name opens the right record")
	await test.pointer(chart.global_position+chart.markers.merfolk,MOUSE_BUTTON_LEFT)
	test.expect(ui.selected=="merfolk","point on chart selects the court")
	var anchor:=chart.size*0.47
	var before:=chart.unproject(anchor)
	await test.pointer(chart.global_position+anchor,MOUSE_BUTTON_WHEEL_UP)
	test.expect(chart.zoom>1 and before.distance_to(chart.unproject(anchor))<0.0001,"scroll keeps point under cursor")
	var old_center:=chart.center
	await _drag()
	test.expect(chart.center!=old_center and ui.selected=="merfolk","drag pans without selecting")
	await test.click(ui.sketch)
	test.expect(not chart.markers.has("poem") and chart.markers.has("xia"),"hide inferred locations and retain relatives")
	ui.search.text="诗情海"
	ui.refresh_rows()
	await test.click(ui.rows.get_node("poem"))
	test.expect(ui.selected=="poem" and ui.sketch.button_pressed and chart.markers.has("poem"),"directory can restore a hidden location")
	ui.search.text="照影海域"
	ui.refresh_rows()
	ui.search.text_submitted.emit(ui.search.text)
	test.expect(ui.selected=="mirror" and not chart.markers.has("mirror") and ui.heading.text.contains(Data.INDEX),"search and Enter show unlocated resource without a marker")
	ui.detail.meta_clicked.emit("xia")
	test.expect(ui.selected=="xia" and ui.search.text.is_empty(),"related record clears an incompatible search")
	ui.category.select(3)
	ui.refresh_rows()
	test.expect(ui.rows.get_node("fish").visible and not ui.rows.get_node("xia").visible,"only unlocated entries in the pending category")
	ui.search.text="无此地点"
	ui.refresh_rows()
	ui.search.text_submitted.emit(ui.search.text)
	test.expect(ui.selected=="xia" and ui.rows.get_children().all(func(b):return not b.visible),"no selection on empty results")
	ui.search.clear()
	ui.category.select(0)
	ui.refresh_rows()
	chart.reset_view()
	ui.select_entry("qi")
	await _capture("qi")
	test.expect(ui.scroll.get_global_rect().grow(1).encloses(ui.rows.get_node("qi").get_global_rect()),"selected row is visible after lifting filters")
	await test.click(ui.sketch)
	test.expect(chart.markers.size()==10 and chart.labels.size()==10,"only the ten text-based relative locations remain")
	await _capture("relative")
	await test.click(ui.sketch)
	await test.click(ui.world_button)
	var world:=menu.world_atlas
	await test.pointer(world.global_position+world.regions.east.get_center(),MOUSE_BUTTON_LEFT)
	test.expect(menu.mode=="east" and ui.is_visible_in_tree(),"five regions opens the eastern chart")
	test.expect(menu.mode=="east" and ui.selected=="qi","return from five regions retains chart selection")
	await test.click(ui.local_button)
	test.expect(menu.mode=="local" and menu.atlas.is_visible_in_tree(),"return to local map")
	await test.click(menu.south_button)
	test.expect(menu.southern.is_visible_in_tree() and not menu.eastern.visible,"southern atlas remains independent")
	await test.key(KEY_ESCAPE)
	test.expect(state==_navigation() and not main.journal.visible,"read-only visit leaves character, waypoint, survey, and fog intact")
	print("EASTSEATEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	main.get_tree().quit(0 if test.failures.is_empty() else 1)

func _navigation() -> Array:
	var game:Node=test.game
	return [game.player.position,game.world.layer,game.waypoint,game.waypoint_name,game.waypoint_layer,game.visited_sites.duplicate(),game.fog.explored_on(0).duplicate(),menu.save_pins().duplicate(true)]

func _check_geography() -> void:
	var sea:=Data.ENTRIES
	test.expect(sea.bumpy.pos.x<sea.qi.pos.x and sea.qi.pos.x<sea.grill.pos.x,"west to east through Qi Sea")
	test.expect(sea.shen.pos.x<sea.merfolk.pos.x and sea.merfolk.pos.x<sea.xia.pos.x and sea.xia.pos.x>0.75,"Xia in far east, court and Shen to west")
	test.expect(sea.xie.pos.x>sea.xia.pos.x and sea.xie.pos.y<sea.xia.pos.y and sea.tang.pos.x>sea.xia.pos.x and sea.tang.pos.y>sea.xia.pos.y,"Xie northeast, Tang southeast")
	test.expect(sea.wall.pos.distance_to(sea.current.pos)<0.2,"turbulent sea near the wall")
	for id in sea:
		var row:Dictionary=sea[id]
		test.expect(not row.sources.is_empty() and row.sources.all(func(key): return Data.SOURCES.has(key)) and row.links.all(func(key): return sea.has(key)),"traceable sources and links for "+id)

func _drag() -> void:
	var start:=chart.global_position+chart.size*0.5
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		event.position=start if down else start+Vector2(30,10)
		chart.get_viewport().push_input(event,true)
		if down:
			var motion:=InputEventMouseMotion.new()
			motion.position=start+Vector2(30,10)
			motion.button_mask=MOUSE_BUTTON_MASK_LEFT
			chart.get_viewport().push_input(motion,true)
	await chart.get_tree().process_frame

func _capture(id:String) -> void:
	await chart.get_tree().process_frame
	await chart.get_tree().process_frame
	await RenderingServer.frame_post_draw
	test.expect(chart.get_viewport().get_texture().get_image().save_png("res://shot_east_"+id+".png")==OK,"screenshot "+id)
