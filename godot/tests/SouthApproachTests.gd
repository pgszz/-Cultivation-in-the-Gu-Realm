extends SceneTree

# 在隔离窗口副本中使用 --script res://tests/SouthApproachTests.gd。
const APPROACHES:={
	"south_grove":["东南","西南","黄龙江西岸柳林"],
	"long_bridge":["东南","转南","三叉山西麓杉林"],
	"lowland_bamboo":["西南","黄龙江渡口营"],
	"south_watch":["南路","白骨山石峡口"],
}
var test:=CanonTests.new()
var game:Node
var ui:MiniMapUI
var inv:Inventory

func _initialize() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Gudao-QA-"):
		push_error("Southern approaches require isolated user data")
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
	inv=root.get_node("Inv")
	game.fog.set_process(false)
	game.fog.load_data([])
	var before:=inv.get_item_count("timber")
	var seen:={}
	for site in World.EXPLORATION_SITES:
		if not APPROACHES.has(site.id): continue
		test.expect(not seen.has(site.id) and site.has("south_hint"),"unique approach with directions "+site.id)
		seen[site.id]=true
		if not site.has("south_hint"): continue
		test.expect(_place(site.id).is_empty(),"unexplored approach stays hidden "+site.id)
		_arrive(site)
		await _map(site)
		await _interact(site)
	test.expect(seen.size()==APPROACHES.size(),"all four approaches tested")
	test.expect(game._load_save() and inv.get_item_count("timber")==before+2*GroundDrops.BASE_HARVEST,"both timber harvests survive reload")
	for id in APPROACHES:
		test.expect(game.visited_sites.has(id) and game.fog.discovered_on(_place(id).get("pos",Vector2.ZERO),0),"discovery and visit survive reload "+id)
	for id in ["south_grove","lowland_bamboo"]:
		test.expect(game.poi_cd.get(id,0)>0 and _place(id).get("gather_seconds",0)>0,"harvest cooldown survives reload "+id)
	test.expect(_south_hidden(),"no southern discoveries after reload")
	print("SOUTHAPPROACHTEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	quit(0 if test.failures.is_empty() else 1)

func _place(id:String) -> Dictionary:
	for place in MapPlaces.known(game,0):
		if place.get("site",{}).get("id")==id: return place
	return {}

func _south_hidden() -> bool:
	for key in game.fog.explored:
		if GameData.surface_cell(int(key)).y>=World.SouthWilds.START_Y: return false
	for place in MapPlaces.known(game,0):
		if place.has("symbol") or String(place.get("site",{}).get("id","")).begins_with("southland_"): return false
	return true

func _arrive(site:Dictionary) -> void:
	var point:=TerrainLayers.center(site.pos)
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

func _state() -> Dictionary:
	return {"pos":game.player.position,"waypoint":game.waypoint,"visits":game.visited_sites,
		"cooldowns":game.poi_cd,"bag":inv.items,"drops":game.ground_drops.save_data(),"fog":game.fog.explored}.duplicate(true)

func _map(site:Dictionary) -> void:
	var before:=_state()
	var place:=_place(site.id)
	test.expect(place.get("hint")==site.south_hint and place.get("visited")==false and place.get("pos")==game.player.position,"local discovery gives directions before E "+site.id)
	for word in APPROACHES[site.id]:
		test.expect(site.south_hint.contains(word),"route includes "+word+" at "+site.id)
	await test.key(KEY_M)
	ui.search.text=site.name
	ui.search.text_changed.emit(ui.search.text)
	await process_frame
	await process_frame
	var buttons:Array[Button]=[]
	for button in ui.destination_buttons.get_children():
		if button.is_visible_in_tree(): buttons.append(button)
	test.expect(game.journal.active_page=="map" and buttons.size()==1,"one visible result on the M map "+site.id)
	if buttons.size()==1:
		var button:=buttons[0]
		var motion:=InputEventMouseMotion.new()
		motion.position=button.get_global_rect().get_center()
		motion.global_position=motion.position
		root.push_input(motion,true)
		var hovered:=root.gui_get_hovered_control()
		test.expect(hovered==button or (hovered!=null and button.is_ancestor_of(hovered)),"hover the visible index button "+site.id)
		test.expect(button.get_meta("place").site.id==site.id and button.get_tooltip(button.size*0.5).count(site.south_hint)==1,"directions appear once in the tooltip "+site.id)
	await test.key(KEY_ESCAPE)
	test.expect(not game.journal.visible and _state()==before and _south_hidden(),"map does not travel, survey, harvest or reveal the far end "+site.id)

func _interact(site:Dictionary) -> void:
	var before:=_state()
	var profile:String=game.character_id
	var saved:=FileAccess.get_sha256(game.SAVE_PATH)
	var timber:=inv.get_item_count("timber")
	game.character_id="missing_profile"
	await test.key(KEY_E)
	game.character_id=profile
	var message:String=game.last_action_message
	test.expect(message.contains("保存失败") and not message.contains("已收取") and not message.contains(site.south_hint),"failed E gives only a retry notice "+site.id)
	test.expect(_state()==before and not saved.is_empty() and FileAccess.get_sha256(game.SAVE_PATH)==saved,"failed E rolls back supplies, survey and cooldown "+site.id)
	game.logs.clear()
	await test.key(KEY_E)
	message=game.last_action_message
	test.expect(game.visited_sites.has(site.id) and message.contains(site.name) and message.count(site.south_hint)==1,"retry gives directions once "+site.id)
	if site.kind=="timber":
		test.expect(inv.get_item_count("timber")==timber+GroundDrops.BASE_HARVEST and message.contains("已收取") and message.contains("木料") and game.poi_cd.get(site.id,0)>0,"real timber harvest and receipt "+site.id)
		if site.id=="lowland_bamboo": await _capture()
		var collected:=_state()
		await test.key(KEY_E)
		message=game.last_action_message
		test.expect(message.contains("秒后") and message.count(site.south_hint)==1 and not message.contains("已收取") and _state()==collected,"cooldown preserves directions without duplicate collection "+site.id)
	else:
		test.expect(site.kind=="lookout" and message.count(site.text)==1 and inv.items==before.bag and not game.poi_cd.has(site.id),"lookout keeps the full description without granting supplies "+site.id)
	test.expect(game.ground_drops.save_data()==before.drops and _south_hidden(),"E leaves G pickups and remote fog intact "+site.id)

func _capture() -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	test.expect(image.save_png("res://shot_south_approach_bamboo_%d.png"%image.get_width())==OK,"capture the bamboo harvest and directions")
