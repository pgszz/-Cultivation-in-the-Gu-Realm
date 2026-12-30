extends RefCounted

const Data := preload("res://scripts/data/CentralContinentData.gd")
var test:=CanonTests.new()

func run(game:Node) -> void:
	test.game=game
	game.set_process(false)
	await test.start_character(false)
	var ui:MiniMapUI=game.minimap_ui
	var page:=ui.central
	var chart:=page.map
	_geography()
	game.set_waypoint(Vector2(512,1040),"保留南疆标点",false,0)
	var before:=_state(game)
	await test.key(KEY_M)
	await test.click(ui.nav_buttons.central)
	await _capture("map")
	test.expect(page.is_visible_in_tree() and not ui.main_columns.visible and not ui.southern.visible,"M opens independent central atlas")
	test.expect(game.get_viewport_rect().encloses(game.journal.panel.get_global_rect()) and page.get_global_rect().encloses(page.detail.get_global_rect()),"central map and text fit journal")
	test.expect(chart.markers.size()==20 and not chart.markers.has("canglong"),"secrecy respected on overview")
	test.expect(chart.labels.size()==20 and page.rows.get_child_count()==31,"all mapped locations labelled, secret and sects searchable")
	for id in chart.labels:
		var rect:Rect2=chart.labels[id]
		test.expect(chart.nearest(rect.get_center())==id and Rect2(Vector2.ZERO,chart.size).encloses(rect),"clickable label "+id)
	test.expect(chart.labels.has("longhu") and chart.labels.has("feihe"),"both sects can be compared on overview")
	if chart.labels.has("longhu"):
		await test.pointer(chart.global_position+chart.labels.longhu.get_center(),MOUSE_BUTTON_LEFT)
		test.expect(page.selected_key=="longhu" and page.detail.text.contains("万龙坞"),"lake label opens headquarters record")
	await test.pointer(chart.global_position+chart.markers.feihe,MOUSE_BUTTON_LEFT)
	test.expect(page.selected_key=="feihe" and chart.zoom==1,"marker keeps current scale")
	await test.click(page.home_toggle)
	test.expect(not chart.show_sects,"hide headquarters labels")
	await test.click(page.home_toggle)
	await test.click(page.evidence)
	await game.get_tree().process_frame
	test.expect(chart.markers.has("wude") and chart.markers.has("longhu") and not chart.markers.has("dijun") and not chart.markers.has("luotian"),"evidence filter removes inferred positions")
	var anchor:=chart.size*0.48
	var point:=chart.from_map(anchor)
	var camera:float=game.zoom_level
	await test.pointer(chart.global_position+anchor,MOUSE_BUTTON_WHEEL_UP)
	test.expect(chart.zoom>1 and chart.from_map(anchor).distance_to(point)<0.1 and game.zoom_level==camera,"wheel anchors only chart")
	var origin:=chart.center
	await MapTests.new()._drag(game,chart.global_position+anchor,chart.global_position+anchor+Vector2(43,25),MOUSE_BUTTON_LEFT)
	test.expect(chart.center.distance_to(origin)>5 and chart.selected_site=="feihe","panning does not pick")
	page.filter.select(2)
	page.refresh_rows()
	test.expect(page.rows.get_child_count()==10,"ten sects in filter")
	page.search.text="仙鹤门"
	page.refresh_rows()
	await test.click(page.rows.get_node("Entry_he"))
	test.expect(page.selected_key=="he" and chart.selected_site=="feihe" and chart.zoom>=2,"sect search focuses verified headquarters")
	await _capture("sect")
	page.detail.meta_clicked.emit("source:sects")
	test.expect(page.source_back.visible and page.detail.get_parsed_text().contains("龙湖"),"chapter scope shown before optional external link")
	await test.click(page.source_back)
	test.expect(page.selected_key=="he" and not page.source_back.visible,"back restores selected sect")
	page.search.text="天妒楼"
	page.refresh_rows()
	page.search.text_submitted.emit(page.search.text)
	test.expect(page.selected_key=="envy" and chart.selected_site=="" and chart.zoom==1,"resource does not become headquarters")
	page.detail.meta_clicked.emit("entry:xuanyu")
	test.expect(chart.selected_site=="xuanyu" and not page.evidence.button_pressed and page.rows.has_node("Entry_xuanyu"),"linked inferred cave restores marker and matching directory")
	page.filter.select(3)
	page.search.text="藏龙窟"
	page.refresh_rows()
	page.search.text_submitted.emit(page.search.text)
	test.expect(chart.selected_site=="" and page.selected_key=="canglong","secret entry has no map marker")
	page.search.text="无此记载"
	page.refresh_rows()
	page.search.text_submitted.emit(page.search.text)
	test.expect(page.selected_key=="canglong","empty search does not change record")
	page.search.clear()
	page.filter.select(0)
	page.refresh_rows()
	page.search.text="中州天梯山"
	page.refresh_rows()
	page.search.text_submitted.emit(page.search.text)
	test.expect(page.selected_key=="tianti","accept common 中州 spelling in search")
	await test.click(page.world_button)
	var world:=ui.world_atlas
	await game.get_tree().process_frame
	await test.pointer(world.global_position+world.regions.central.get_center(),MOUSE_BUTTON_LEFT)
	test.expect(ui.mode=="central" and page.is_visible_in_tree(),"clicking the central region opens atlas")
	await test.click(page.back)
	test.expect(ui.mode=="local" and ui.atlas.is_visible_in_tree() and not page.visible,"back returns to local map")
	await test.key(KEY_ESCAPE)
	test.expect(before==_state(game),"browsing preserves player, navigation, discoveries, inventory and pins")
	print("CENTRALTEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	game.get_tree().quit(0 if test.failures.is_empty() else 1)

func _geography() -> void:
	var sites:=Data.SITES
	var seen:={}
	for table in [sites,Data.SECTS]:
		for key in table:
			var row:Dictionary=table[key]
			var valid:bool=not row.sources.is_empty() and not seen.has(key)
			seen[key]=true
			for source in row.sources:
				valid=valid and Data.SOURCES.has(source) and Data.source_url(source).begins_with("https://")
			for link in row.get("links",[]): valid=valid and sites.has(link)
			if row.has("pos"): valid=valid and Rect2(Vector2.ZERO,Data.EXTENT).has_point(row.pos)
			if row.has("site"): valid=valid and sites.has(row.site) and sites[row.site].has("pos")
			test.expect(valid,"valid record and references "+key)
	test.expect(sites.tianti.pos==Data.EXTENT*0.5 and sites.wugong.pos.distance_to(sites.tianti.pos)<185,"central mountain and gorge")
	test.expect(sites.diyuan.pos.x<120 and sites.beifeng.pos.y<150 and Data.site_id("soul")=="diyuan","western abyss, northern ridge")
	test.expect(sites.longhu.pos.x<sites.feihe.pos.x and sites.longhu.pos.y<sites.feihe.pos.y and Data.site_id("dragon")=="longhu" and Data.site_id("he")=="feihe","dragon lake northwest of flying crane")
	test.expect(CentralContinentMap.LUOTIAN.front()==sites.luotian.pos and CentralContinentMap.LUOTIAN.has(sites.outlet.pos) and CentralContinentMap.LUOTIAN.back().x>=Data.EXTENT.x,"river reaches east coast from inland sea")
	test.expect(CentralContinentMap.GUAN.has(sites.guan.pos) and sites.guan.pos.x>800 and sites.feishuang.pos.x>800 and sites.wude.pos.x>800,"eastern river and schools")
	test.expect(sites.zhenyang.pos.distance_to(sites.yuanyang.pos)<160,"mountain and city adjacent")
	test.expect(Data.SECTS.values().filter(func(s): return s.has("site")).size()==4 and Data.site_id("envy")=="" and Data.site_id("black")=="","four known seats, no guessed headquarters")

func _state(game:Node) -> Array:
	return [game.player.position,game.world.layer,game.waypoint,game.waypoint_name,game.waypoint_layer,
		game.fog.explored_on(0),game.visited_sites,game.minimap_ui.save_pins(),game.get_node("/root/Inv").get_item_count("bandage")].duplicate(true)

func _capture(label:String) -> void:
	await test.game.get_tree().process_frame
	await test.game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var shot:Image=test.game.get_viewport().get_texture().get_image()
	test.expect(shot.save_png("res://shot_central_"+label+".png")==OK,"screenshot "+label)
