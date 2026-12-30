extends SceneTree

# 在隔离窗口副本中使用 --script res://tests/SouthLandmarkTests.gd。
const TRAILS:={"bank":Vector2i(94,440),"pine":Vector2i(166,442),"pass":Vector2i(268,433),"flowers":Vector2i(436,399)}
const RIVER_VIEW:=["江心洲西短桥","江心洲东短桥","黄龙江沙洲弯","黄龙江下游木桥"]
var test:=CanonTests.new()
var game:Node
var ui:MiniMapUI
var atlas:AtlasMap
var landmarks:Dictionary={}

func _initialize() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Gudao-QA-"):
		push_error("Southern landmarks require isolated user data")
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
	ui=game.minimap_ui
	atlas=ui.atlas
	game.fog.set_process(false)
	for mark in MapPlaces.SOUTH_LANDMARKS: landmarks[mark.name]=mark
	var before:=_state()
	_discovery()
	await test.key(KEY_M)
	test.expect(atlas.is_visible_in_tree() and atlas.display_layer==0 and game.journal.active_page=="map","M opens the local surface atlas")
	await _scales()
	await _navigation()
	await _pine_navigation()
	await test.key(KEY_ESCAPE)
	test.expect(not game.journal.visible and _state()==before,"viewing and marking leave position, time, surveys, commissions and supplies unchanged")
	for symbol in TRAILS: await _field(symbol)
	print("SOUTHLANDMARKTEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	quit(0 if test.failures.is_empty() else 1)

func _state() -> Array:
	return [game.player.position,game.world.layer,game.timeline.clock,game.visited_sites,game.claimed_camps,
		game.poi_cd,game.commissions.save_data(),game.player.crystals,root.get_node("Inv").items,
		game.ground_drops.save_data(),game.player.aperture.save_data()].duplicate(true)

func _known(layer:int) -> Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for place in MapPlaces.known(game,layer):
		if landmarks.has(place.name): result.append(place)
	return result

func _discovery() -> void:
	test.expect(MapPlaces.SOUTH_LANDMARKS.size()==8 and landmarks.size()==8 and _known(0).is_empty(),"eight distinct landmarks are unknown at mortal start")
	var bridges:=0
	var routes:={}
	for mark in MapPlaces.SOUTH_LANDMARKS:
		var pos:=TerrainLayers.center(mark.pos)
		var index:int=GameData.surface_index(mark.pos.x,mark.pos.y)
		if mark.symbol=="bridge":
			bridges+=1
			test.expect(game.world.bridge_tiles.has(index),"real bridge at "+mark.name)
			var deck:Color=game.world.minimap_image.get_pixel(mark.pos.x-GameData.MAP_MIN.x,mark.pos.y-GameData.MAP_MIN.y)
			var approach:Color=game.world.minimap_image.get_pixel(40-GameData.MAP_MIN.x,mark.pos.y-GameData.MAP_MIN.y)
			test.expect(deck!=approach,"bridge deck contrasts with river road "+mark.name)
		else: routes[mark.symbol]=mark.pos
		test.expect(game.world.road_tiles.has(index) and not game.world.water_at(pos) and not game.world.collides(pos.x,pos.y,game.player.radius),"walkable road at "+mark.name)
		game.fog.load_data([])
		game.fog.reveal(pos,1.0)
		var found:=_known(0)
		test.expect(found.size()==1 and found[0].name==mark.name and found[0].pos==pos,"a single revealed cell discloses only "+mark.name)
		if found.size()==1:
			var place:Dictionary=found[0]
			test.expect(place.kind=="地标" and place.get("symbol")==mark.symbol and place.get("hint")==mark.hint and not mark.hint.is_empty() and not place.has("site") and place.get("supplies",{}).is_empty(),"navigation information without site rewards "+mark.name)
	test.expect(bridges==4 and routes==TRAILS,"four crossings and four distinct backroad landmarks")
	for mark in MapPlaces.SOUTH_LANDMARKS: game.fog.reveal(TerrainLayers.center(mark.pos),1.0)
	test.expect(_known(0).size()==8 and _known(1).is_empty() and _known(2).is_empty(),"the eight surface landmarks never enter either cave index")

func _marker(title:String) -> Dictionary:
	for marker in atlas.markers:
		if marker.name==title: return marker
	return {}

func _scales() -> void:
	await process_frame
	for mark in MapPlaces.SOUTH_LANDMARKS:
		var point:=TerrainLayers.center(mark.pos)
		atlas.fit_world()
		atlas.focus_position(point,AtlasMap.DETAIL_ZOOM-0.01)
		await RenderingServer.frame_post_draw
		test.expect(atlas._on_map(atlas.world_to_map(point)) and _marker(mark.name).is_empty(),"no overview icon for "+mark.name)
		atlas.focus_position(point,AtlasMap.DETAIL_ZOOM)
		await RenderingServer.frame_post_draw
		var drawn:=_marker(mark.name)
		test.expect(drawn.get("pos")==point and drawn.get("symbol")==mark.symbol and drawn.get("screen")==atlas.world_to_map(point),"icon appears at the detail threshold "+mark.name)

func _search(query:String) -> Array[Button]:
	ui.search.text=query
	ui.search.text_changed.emit(query)
	ui.search.grab_focus()
	await process_frame
	await process_frame
	var result:Array[Button]=[]
	for button in ui.destination_buttons.get_children():
		if button.is_visible_in_tree(): result.append(button)
	return result

func _navigation() -> void:
	# 测试档只揭开黄龙江附近，地图截图保留其余区域迷雾。
	game.fog.load_data([])
	game.fog.reveal(TerrainLayers.center(Vector2i(83,420)),64*GameData.TILE)
	ui.refresh()
	var before:=_state()
	var explored:Dictionary=game.fog.explored.duplicate()
	var bridges:=await _search("木桥")
	var names:Array[String]=[]
	for button in bridges: names.append(button.get_meta("place").name)
	test.expect(names.size()==2 and names.has("黄龙江上游木桥") and names.has("黄龙江下游木桥"),"bridge search returns exactly the upper and lower wooden bridges")
	if not bridges.is_empty():
		var bridge:Dictionary=bridges[0].get_meta("place")
		await test.click(bridges[0])
		test.expect(game.waypoint==bridge.pos and game.waypoint_name==bridge.name and atlas.focus_anchor==bridge.pos and _state()==before,"clicking a search result focuses the bridge without travel")
	var banks:=await _search("沙洲")
	var bank:=TerrainLayers.center(TRAILS.bank)
	test.expect(banks.size()==1 and banks[0].get_meta("place").pos==bank and ui.search.has_focus(),"sandbank is a unique search result")
	test.expect(banks.size()==1 and banks[0].tooltip_text.contains("西岸") and banks[0].tooltip_text.contains("下游桥头"),"bend tooltip describes both exits")
	await test.key(KEY_ENTER)
	test.expect(not ui.search.has_focus() and game.waypoint==bank and game.waypoint_layer==0 and game.waypoint_name=="黄龙江沙洲弯" and atlas.focus_anchor==bank and atlas._on_map(atlas.world_to_map(bank)) and _state()==before,"Enter locates the bend without moving or claiming a site")
	await test.pointer(atlas.get_global_rect().get_center(),MOUSE_BUTTON_RIGHT)
	test.expect(game.waypoint==Vector2.ZERO and game.waypoint_name.is_empty() and ui.clear_button.disabled,"right-click removes the destination")
	atlas.fit_world()
	atlas.focus_position(TerrainLayers.center(Vector2i(84,434)),8.0)
	await _capture("river")
	for title in RIVER_VIEW:
		var marker:=_marker(title)
		test.expect(not marker.is_empty() and Rect2(Vector2.ZERO,atlas.size).encloses(marker.bounds),"visible in the same river view "+title)
	var west:=_marker("江心洲西短桥")
	if not west.is_empty():
		var point:Vector2=atlas.global_position+west.screen
		await test.pointer(point,MOUSE_BUTTON_LEFT)
		test.expect(game.waypoint==west.pos and game.waypoint_name==west.name,"left-click the west short bridge icon")
		await test.pointer(point,MOUSE_BUTTON_RIGHT)
	test.expect(game.waypoint==Vector2.ZERO and game.fog.explored==explored and _state()==before,"clicking and clearing icons cannot reveal fog or collect supplies")

func _pine_navigation() -> void:
	var before:=_state()
	var pine:=TerrainLayers.center(TRAILS.pine)
	var woods:=TerrainLayers.center(Vector2i(182,448))
	game.fog.load_data([])
	game.fog.reveal(woods,1.0)
	ui.refresh()
	var matches:=await _search("枯松径")
	test.expect(matches.is_empty() and not game.fog.discovered_on(pine,0),"knowing the timber site alone does not disclose the trail")
	game.fog.reveal(TerrainLayers.center(Vector2i(157,433)),37*GameData.TILE)
	ui.refresh()
	var explored:Dictionary=game.fog.explored.duplicate()
	matches=await _search("枯松径")
	test.expect(matches.size()==1 and matches[0].get_meta("place").pos==pine and matches[0].tooltip_text.contains("枯松坳") and matches[0].tooltip_text.contains("江心洲东岸"),"pine trail index and directions at both ends")
	await test.key(KEY_ENTER)
	test.expect(game.waypoint==pine and game.waypoint_name=="白骨山枯松径" and atlas.focus_anchor==pine,"pine search targets the trail and not the harvest site")
	await test.pointer(atlas.get_global_rect().get_center(),MOUSE_BUTTON_RIGHT)
	atlas.fit_world()
	atlas.focus_position(TerrainLayers.center(Vector2i(157,432)),10.0)
	await _capture("pine_map")
	var mark:=_marker("白骨山枯松径")
	var site:=_marker("白骨山枯松坳")
	test.expect(mark.get("symbol")=="pine" and site.get("pos")==woods and not mark.bounds.intersects(site.bounds),"trail and harvest have separate visible icons")
	if not mark.is_empty():
		test.expect(atlas._get_tooltip(mark.screen)==mark.hint and atlas._get_tooltip(mark.screen).contains("枯松坳"),"hover the actual icon for walking directions")
		await test.pointer(atlas.global_position+mark.screen,MOUSE_BUTTON_LEFT)
		test.expect(game.waypoint==pine and game.waypoint_layer==0,"clicking the actual pine icon marks that bend")
		await test.pointer(atlas.global_position+mark.screen,MOUSE_BUTTON_RIGHT)
	test.expect(game.waypoint==Vector2.ZERO and game.fog.explored==explored and _state()==before,"pine navigation does not travel, harvest or reveal more terrain")

func _field(symbol:String) -> void:
	var point:=TerrainLayers.center(TRAILS[symbol])
	game.fog.load_data([])
	game.player.position=point
	game.logs.clear()
	game.last_action_message=""
	game.last_zone=game.world.zone_at(point)
	game.zone_banner_text=game.world.zone_name(game.last_zone)
	game.zone_banner_time=1.8
	game.set_camera_zoom(1.0)
	game._update_camera(0)
	game.camera.reset_smoothing()
	game.camera.force_update_scroll()
	game._update_camera(0)
	game.world.queue_redraw()
	game.player.queue_redraw()
	game.fog.reveal(point,game.fog.radius_world())
	game.fog._process(0)
	await _capture(symbol)
	await test.key(KEY_M)
	for entry in MapPlaces.SOUTH_LANDMARKS:
		if entry.symbol==symbol: ui._mark(point,entry.name)
	test.expect(ui.info.text.contains("已到地标附近") and not ui.info.text.contains("按 E"),"landmark arrival offers no fictional E action "+symbol)
	ui._clear()
	await test.key(KEY_ESCAPE)
	# 沙洲弯与下游木桥仅相隔 13 格，普通视野能同时看到两处。
	var seen:={}
	for place in _known(0): seen[place.pos]=true
	var local:=seen.has(point)
	for mark in MapPlaces.SOUTH_LANDMARKS:
		var pos:=TerrainLayers.center(mark.pos)
		if seen.has(pos)!=game.fog.can_see(pos): local=false
	test.expect(game.camera.get_screen_center_position().distance_to(point)<2.0 and game.fog.visible and local and game.world.on_surface(),"normal local visibility on the "+symbol+" path")

func _capture(label:String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	test.expect(image.save_png("res://shot_south_landmark_%s_%d.png"%[label,image.get_width()])==OK,"capture "+label)
