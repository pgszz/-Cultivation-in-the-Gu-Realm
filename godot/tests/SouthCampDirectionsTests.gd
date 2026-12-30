extends SceneTree

# 只在 check_game.py 生成的窗口副本中运行 --script res://tests/SouthCampDirectionsTests.gd。
const South = preload("res://scripts/world/SouthWilds.gd")
# 从营地到问路页上每个目的地的中间弯道。两端点直接取地表数据。
const TURNS := {
	"southland_ferry":{
		"southland_willow":[],
		"southland_isle":[Vector2i(114,403),Vector2i(132,417)],
		"southland_shoal":[Vector2i(114,403),Vector2i(132,417),Vector2i(137,435)],
	},
	"southland_ledge":{
		"southland_scree":[Vector2i(237,400)],
		"southland_drift":[Vector2i(226,440)],
		"southland_gate":[Vector2i(271,413),Vector2i(308,404),Vector2i(315,426)],
	},
	"southland_hollow":{
		"southland_fir":[Vector2i(374,402)],
		"southland_talus":[Vector2i(422,417)],
		"southland_overlook":[Vector2i(389,443)],
	},
}
var test:=CanonTests.new()
var game:Node
var ui:VillageUI
var places:Dictionary={}

func _initialize() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Gudao-QA-"):
		push_error("Camp directions require isolated user data")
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
	ui=game.village_ui
	test.expect(game.running and game.player.rank==0,"independent mortal can ask for directions")
	game.set_waypoint(game.player.position,"返寨",false)
	var old_camps:=0
	var travel_camps:=0
	for place in World.EXPLORATION_SITES:
		places[place.id]=place
		if place.kind!="camp" or place in South.SITES: continue
		ui.show_camp(place)
		if place.has("region") or FiveRegions.TOWNS.has(place.id):
			var junction:bool=FiveRegions.TOWNS.has(place.id)
			var expected:=7 if junction else 7+TravelSettlements.connections(place.id).size()
			test.expect(ui.actions.get_child_count()==expected and ui.actions.find_child("CampRoads",true,false)==null and ui.camp_claim!=null and ui.camp_treat!=null,"street directions or real connections along with supplies "+place.id)
			if not junction:
				test.expect(not ui.direction_buttons.is_empty(),"the roadside camp links to a neighboring stop "+place.id)
			travel_camps+=1
			ui.close()
			continue
		test.expect(ui.actions.get_child_count()==6 and ui.actions.find_child("CampRoads",true,false)==null and ui.camp_claim!=null and ui.camp_treat!=null,"unchanged camp "+place.id)
		old_camps+=1
		ui.close()
	test.expect(old_camps==9,"all nine original camps checked")
	test.expect(travel_camps==16,"all additional camp menus checked separately")
	for site in South.SITES:
		if site.kind=="camp": await _visit(site)
	test.expect(game.claimed_camps.size()==3 and game.visited_sites.size()==3 and game.player.rank==0,"only three explicitly visited and claimed camps")
	print("SOUTHCAMPTEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	quit(0 if test.failures.is_empty() else 1)

func _state() -> Array:
	return [game.player.position,game.waypoint,game.waypoint_name,game.waypoint_layer,game.fog.explored,
		game.visited_sites,game.claimed_camps,game.poi_cd,game.commissions.save_data(),game.timeline.clock,
		game.player.aperture.save_data(),game.player.crystals,root.get_node("Inv").items,
		FileAccess.get_sha256(game.SAVE_PATH)].duplicate(true)

func _connected(a:Vector2i,b:Vector2i) -> bool:
	for road in South.ROUTES:
		for i in range(1,road.size()):
			if (road[i-1]==a and road[i]==b) or (road[i-1]==b and road[i]==a): return true
	return false

# 只读当前卡片上的方向与正文，按行路顺序找关键提示，避免别处提到地名就算通过。
func _mentions(id:String,cues:Array) -> bool:
	for card in ui.actions.get_children():
		if not card is PanelContainer or not card.is_visible_in_tree(): continue
		var labels:=card.find_children("*","Label",true,false)
		if labels.size()!=3 or labels[0].text!=places[id].name: continue
		if not labels.all(func(label): return label.is_visible_in_tree()): return false
		var words:String=labels[1].text+" "+labels[2].text
		var cursor:=0
		for cue:String in cues:
			var start:=words.find(cue,cursor)
			if start<0: return false
			cursor=start+cue.length()
		return true
	return false

# 逐段确认口述路线在生成的地表有连续路面，实际行走和旧档迁移由 southwildstest 覆盖。
func _road_length(route:Array) -> float:
	var distance:=0.0
	for i in range(1,route.size()):
		var a:=Vector2(route[i-1])
		var b:=Vector2(route[i])
		var steps:=ceili(a.distance_to(b))
		if steps==0: return INF
		distance+=a.distance_to(b)
		for j in range(steps+1):
			var cell:=Vector2i(a.lerp(b,float(j)/steps).round())
			if not game.world.road_tiles.has(GameData.surface_index(cell.x,cell.y)): return INF
			if game.world.blocks.height_at(cell)!=0 or game.world.is_solid_tile(game.world.tile_at(cell.x,cell.y)): return INF
	return distance

# 枯松径的两头是问路依据，途中弯道随地形取自实际路网。
func _check_pine_path() -> void:
	var bank:Vector2i=TURNS.southland_ferry.southland_isle.back()
	var fork:=Vector2i(158,427)
	var old:=Vector2i(185,397)
	var hollow:Vector2i=places.southland_drift.pos
	var trail:Array=[]
	for road in South.ROUTES:
		if road.size()<2: continue
		if road.front()==fork and road.back()==hollow:
			trail=road
			break
		if road.front()==hollow and road.back()==fork:
			trail=road.duplicate()
			trail.reverse()
			break
	var back:=bank-fork
	test.expect(back.y<0 and back.x<back.y and old.x>fork.x and old.y<fork.y and _connected(bank,fork) and _connected(fork,old) and is_finite(_road_length([bank,fork,old])),"pine junction keeps the west by north river approach and northeast post road")
	var south_then_east:=false
	for i in range(2,trail.size()):
		if trail[i-1].y>trail[1].y and trail[i].x>trail[i-1].x: south_then_east=true
	test.expect(south_then_east and trail[1].x<fork.x and trail[1].y>fork.y and trail[-2].x<hollow.x and trail[-2].y<hollow.y and is_finite(_road_length([bank]+trail)),"pine trail starts southwest, runs south then east and can be entered northwest from the hollow")

func _check_fork(site:Dictionary) -> void:
	test.expect(ui.actions.find_children("*","PanelContainer",false,false).size()==3,"three direction cards "+site.id)
	match site.id:
		"southland_ferry":
			test.expect(_mentions("southland_isle",["南下","东岸路口","往西","第一座短桥","洲头","第二座桥通西岸","东偏南","岔口","东北","旧驿路","西南","枯松径","南行转东","枯松坳"]),"island card separates the western bridges from the pine trail and northeast post road")
			_check_pine_path()
			test.expect(_mentions("southland_shoal",["东岸","往南","江心洲岔口","继续往南","圆石","往西过下游木桥","向北上沙洲","西岸旧路"]),"east bank, westbound lower bridge and northbound sandbar are on the shoal card")
			var bank:=South.BANK_ROUTE.duplicate()
			bank.reverse()
			var shoal:Vector2i=places.southland_shoal.pos
			var landing:Vector2i=bank.front()
			var bend:Vector2i=bank.back()
			var bridge:=false
			for x in range(landing.x+1,shoal.x):
				if game.world.bridge_tiles.has(GameData.surface_index(x,landing.y)): bridge=true
			test.expect(landing.y==shoal.y and bridge and bank[1].y<landing.y and bend.x<landing.x and is_finite(_road_length([shoal]+bank)),"cross west from shoal before turning north onto the sandbar")
			var corner:=Vector2i(36,452)
			test.expect(_connected(shoal,corner) and _connected(corner,bend) and _connected(bend,Vector2i(40,417)) and is_finite(_road_length([shoal,corner,bend])),"old west bank road still meets the sandbar at the bend")
		"southland_ledge":
			test.expect(_mentions("southland_drift",["西南下坡","往西","风折的老松","往西","黄龙江下滩","西北","枯松径","岔口","西偏北","江心洲东岸","东北","旧驿路"]),"fallen-pine card keeps the shoal road and directs walkers west by north from the fork to the east bank")
			test.expect(_mentions("southland_gate",["东南","近路","石板路","山隘","两座石峰","旧路","东偏北","东南","西南","三叉山"]),"stone pass and old northern detour are both on the gate card")
			var gate:Vector2i=places.southland_gate.pos
			var route:=South.PASS_ROUTE
			var old:=_road_length([site.pos]+TURNS[site.id].southland_gate+[gate])
			var stone:Vector2i=route[route.size()/2]
			test.expect(route.front()==site.pos and route.back()==gate and stone.x>site.pos.x and stone.y>site.pos.y and game.world.tile_at(stone.x,stone.y)==GameData.T_RUIN,"southeast stone paving leads from camp to the gate")
			test.expect(is_finite(old) and _road_length(route)<old,"pass is shorter than the intact northern detour")
		"southland_hollow":
			test.expect(_mentions("southland_talus",["往东","岔口","直路","东南","碎石","岔口","东北","花径","外圈路","往南到东崖","往西回杉林"]),"straight road and flower fork are both on the eastern cliff card")
			var trail:=South.FOREST_ROUTE
			var fork:Vector2i=TURNS[site.id].southland_talus.front()
			var outer:Vector2i=trail.back()
			var cliff:Vector2i=places.southland_talus.pos
			test.expect(trail.front()==fork and fork.x>site.pos.x and cliff.x>fork.x and cliff.y>fork.y and is_finite(_road_length([site.pos,fork,cliff])),"direct trail continues east and slightly south from the fork")
			test.expect(outer.x>fork.x and outer.y<fork.y and _connected(outer,cliff) and _connected(outer,Vector2i(425,377)) and is_finite(_road_length(trail+[cliff])),"northeast flower trail joins the outer road north of the cliff")

func _capture(label:String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var bounds:=ui.action_scroll.get_global_rect().grow(1)
	var fits:=root.get_visible_rect().encloses(ui.panel.get_global_rect())
	for control in ui.actions.find_children("*","Control",true,false):
		if control is Button or control is Label:
			fits=fits and bounds.encloses(control.get_global_rect())
	test.expect(fits,"all choices and text fit without clipping "+label)
	var image:=root.get_texture().get_image()
	var path:="res://shot_camp_%s_%d.png"%[label,image.get_width()]
	test.expect(image.save_png(path)==OK,"capture "+label)

func _visit(site:Dictionary) -> void:
	# 定点布置角色，交互用真实 E、鼠标与 Esc。逐格行走另由 southwildstest 覆盖。
	game.player.position=TerrainLayers.center(site.pos)
	game.fog.reveal(game.player.position,game.fog.radius_world())
	game._update_camera(0)
	game.camera.reset_smoothing()
	game.camera.force_update_scroll()
	await test.key(KEY_E)
	var ask:Button=ui.actions.find_child("CampRoads",true,false)
	test.expect(ui.visible and ui.mode=="camp" and ask!=null and game.visited_sites.has(site.id),"E opens optional directions at "+site.id)
	if ask==null: return
	if site.id=="southland_ferry": await _capture("menu")
	var before:=_state()
	await test.click(ask)
	test.expect(ui.mode=="camp_roads" and game.paused and ui.title.text.contains(site.name),"local directions page "+site.id)
	await _capture(site.id)
	var names:Array[String]=[]
	for label in ui.actions.find_children("*","Label",true,false): names.append(label.text)
	for id in TURNS[site.id]:
		var path:Array=[site.pos]+TURNS[site.id][id]+[places[id].pos]
		var linked:=true
		for i in range(1,path.size()): linked=linked and _connected(path[i-1],path[i])
		test.expect(names.count(places[id].name)==1 and linked,"named destination follows real trail bends "+id)
	_check_fork(site)
	var back:Button=ui.actions.find_child("CampRoadsBack",true,false)
	test.expect(back!=null and ui.actions.find_children("*","Button",true,false).size()==1,"routes are read-only "+site.id)
	if back==null: return
	await test.click(back)
	test.expect(ui.mode=="camp" and ui.visible and game.paused and _state()==before,"reading and returning leave exploration, character and save untouched "+site.id)
	var inv:Inventory=root.get_node("Inv")
	var bandages:=inv.get_item_count("bandage")
	var wine:=inv.get_item_count("bamboo_wine")
	await test.click(ui.camp_claim)
	test.expect(ui.camp_claim.disabled and inv.get_item_count("bandage")==bandages+2 and inv.get_item_count("bamboo_wine")==wine+1,"original camp supplies survive round-trip "+site.id)
	before=_state()
	await test.click(ui.actions.find_child("CampRoads",true,false))
	test.expect(ui.mode=="camp_roads","directions still available after claiming "+site.id)
	await test.key(KEY_ESCAPE)
	test.expect(not ui.visible and not game.paused and _state()==before,"Esc resumes without side effects "+site.id)
