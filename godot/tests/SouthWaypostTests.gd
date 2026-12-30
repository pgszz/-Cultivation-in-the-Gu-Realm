extends SceneTree

# --script res://tests/SouthWaypostTests.gd，仅在隔离窗口项目中使用。
const Art:=preload("res://scripts/art/SouthWildsArt.gd")
const South:=preload("res://scripts/world/SouthWilds.gd")
const EXPECTED:=[
	{"西北":"西岸柳林","西南":"下游木桥","东":"江心洲"},
	{"西":"江心洲","西北":"渡口营","南":"黄龙江下滩","东":"白骨山"},
	{"东北":"崖下营","西":"枯松坳","东南":"东石门"},
	{"西北":"石峡口","东":"西麓杉林","西":"崖下营","南":"东石门"},
	{"西":"东石门","东北":"西麓杉林","东南":"望谷台"},
	{"西北":"西麓杉林","东":"东崖","西南":"望谷台"},
	{"东北":"江心洲","东":"沙洲弯","东南":"下游木桥"},
	{"西":"西岸旧路","北":"沙洲弯","东":"黄龙江下滩"},
	{"西":"黄龙江东岸","东北":"石峡口","西南":"枯松径"},
]
var game:Node
var world:World
var hud:HUD
var test:=CanonTests.new()

func _initialize() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Gudao-QA-"):
		push_error("Waypost checks require an isolated project")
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
	world=game.world
	hud=game.hud
	game.logs.clear()
	game.fog.set_process(false)
	var mouse:=root.get_mouse_position()
	var home:Vector2=game.player.position
	var before:=_state()
	await _west_bank()
	test.expect(_state()==before,"moving the mouse at the west bank does not change state")
	game.set_waypoint(home,"返寨",false)
	var original:=_state()
	var originals:=[Vector2i(40,417),Vector2i(132,417),Vector2i(226,440),Vector2i(308,404),Vector2i(332,438),Vector2i(397,425)]
	test.expect(game.running and game.player.rank==0 and Art.FORKS.slice(0,6).size()==6,"mortal start and six original forks")
	for i in originals.size(): test.expect(Art.FORKS[i][0]==originals[i],"preserve original fork "+str(i+1))
	test.expect(Art.FORKS.size()==EXPECTED.size() and Art.FORKS[6][0]==South.BANK_ROUTE.front() and Art.FORKS[7][0]==South.BANK_ROUTE.back(),"signs at both ends of the sandbank")
	test.expect(Art.FORKS[8][0]==South.WEST_GORGE_ROUTE.front() and South.WEST_GORGE_ROUTE.back()==Vector2i(182,448),"pine path joins the old bend to the drift")
	for i in Art.FORKS.size(): await _fork(i)
	await _bridge_walk()
	await _controls()
	test.expect(_state()==original,"reading leaves navigation, supplies, visits, aperture, clock and save untouched")
	await _camp()
	await _layers()
	root.warp_mouse(mouse)
	print("SOUTHWAYPOSTTEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	quit(0 if test.failures.is_empty() else 1)

func _state() -> Array:
	return [game.waypoint,game.waypoint_name,game.waypoint_layer,game.visited_sites,game.claimed_camps,
		game.commissions.save_data(),game.timeline.clock,game.player.aperture.save_data(),game.player.crystals,
		root.get_node("Inv").items,FileAccess.get_sha256(game.SAVE_PATH)].duplicate(true)

func _look(pos:Vector2,zoom:float) -> void:
	game.player.position=pos
	game.set_camera_zoom(zoom)
	game._update_camera(0)
	game.camera.reset_smoothing()
	game.camera.force_update_scroll()
	game._update_camera(0)
	world.queue_redraw()
	game.fog.reveal(pos,game.fog.radius_world())
	game.fog._process(0)
	await process_frame
	await process_frame

func _point(pos:Vector2=Vector2.INF) -> void:
	var motion:=InputEventMouseMotion.new()
	motion.position=root.get_canvas_transform()*pos if pos.is_finite() else root.get_visible_rect().size*Vector2(0.27,0.71)
	motion.global_position=motion.position
	root.push_input(motion,true)
	await process_frame
	await RenderingServer.frame_post_draw

func _capture(label:String) -> void:
	var image:=root.get_texture().get_image()
	test.expect(image.save_png("res://shot_waypost_%s_%d.png"%[label,image.get_width()])==OK,"save "+label)

func _move_mouse(target:Vector2) -> void:
	# 主动检查读取窗口鼠标，指牌读取输入事件，两者要落在同一格。
	root.warp_mouse(root.get_canvas_transform()*target)
	await process_frame
	await _point(target)
	test.expect(not hud.block_rect.has_area(),"mouse motion never opens a terrain card at "+str(target))

func _same_pixels(a:Image,b:Image,rect:Rect2) -> bool:
	var scale:=Vector2(a.get_size())/root.get_visible_rect().size
	var area:=Rect2i(rect.position*scale,rect.size*scale)
	return area.has_area() and Rect2i(Vector2i.ZERO,a.get_size()).encloses(area) and a.get_region(area).get_data()==b.get_region(area).get_data()

func _silent_tile(cell:Vector2i,label:String) -> void:
	# 镜头固定，实际移动鼠标，比较原地块框和血条区域的渲染像素。
	var view:=root.get_canvas_transform()
	await _move_mouse(view.affine_inverse()*(root.get_visible_rect().size*Vector2(0.27,0.71)))
	var before:=root.get_texture().get_image()
	await _move_mouse(TerrainLayers.center(cell))
	var after:=root.get_texture().get_image()
	var mouse:Vector2=game.get_global_mouse_position()
	if TerrainLayers.cell_at(mouse)!=cell:
		print("WAYPOST CURSOR target=",cell," mouse=",mouse," viewport=",root.get_mouse_position()," wanted=",view*TerrainLayers.center(cell)," focus=",root.has_focus()," window=",root.size)
	test.expect(TerrainLayers.cell_at(mouse)==cell,"cursor actually reached "+label)
	var block:Dictionary=world.aimed_block(game.player.position,mouse,640)
	test.expect(block.is_empty() if world.in_interior else block.get("cell")==cell,"valid inspection target "+label)
	var tile:Rect2=view*Rect2(Vector2(cell)*GameData.TILE,Vector2.ONE*GameData.TILE)
	var origin:=(tile.position+Vector2(tile.size.x+8,-16)).clamp(Vector2(12,196),root.get_visible_rect().size-Vector2(224,155))
	var frame_clear:=_same_pixels(before,after,tile.grow(3))
	var card_clear:=_same_pixels(before,after,Rect2(origin,Vector2(224,79)))
	print("MOUSE ",label," cell=",cell," frame_clear=",frame_clear," card_clear=",card_clear)
	test.expect(frame_clear,"no automatic aim outline "+label)
	test.expect(card_clear,"no terrain numbers or health bar "+label)
	_capture(label)

func _inspect(label:String) -> void:
	await test.key(KEY_F)
	await RenderingServer.frame_post_draw
	var ui:VillageUI=game.village_ui
	var mode:="destruction" if world.in_interior else "block"
	test.expect(ui.visible and ui.mode==mode and (world.in_interior or ui.description.text.contains("血量")),"F still opens inspection "+label)
	if label=="west": test.expect(ui.description.text.contains("地表 · 黄龙江"),"western shore inspection names the river region")
	if not ui.visible: return
	_capture(label+"_inspect")
	await test.key(KEY_F)
	test.expect(not ui.visible and not game.paused,"F closes inspection "+label)

func _sign_rect(foot:Vector2i) -> Rect2:
	var p:=TerrainLayers.center(foot)
	return root.get_canvas_transform()*Rect2(p-Vector2(39,91),Vector2(78,97))

func _west_bank() -> void:
	var time:float=game.day_time
	var foot:=Vector2i(46,415)
	var p:=TerrainLayers.center(foot)
	# 西路实走第 8043 帧。向西停步后镜头尚在跟随，箭尖落在地块卡左边缘。
	await _look(Vector2(1486.66,13358.046),1.0)
	game.camera.offset=Vector2(11,0)
	game.camera.force_update_scroll()
	game.day_time=MountainJourney.DAY*3.78/24
	game._update_night(0)
	game.fog._process(0)
	var tile:=Vector2i(46,412)
	await _silent_tile(tile,"west_near")
	var view:=root.get_canvas_transform()
	var tip:=view*(p+Vector2(34,-44))
	var sign:=_sign_rect(foot)
	var label:=hud.post_rect
	print("WEST BANK foot=",view*p," tip=",tip," sign=",sign," label=",label," block=",hud.block_rect)
	test.expect(TerrainLayers.cell_at(game.player.position)==Vector2i(46,417) and hud.post_foot==foot and label.has_area(),"west approach reads the real post")
	test.expect(Rect2(654,196,224,79).has_point(tip) and not label.intersects(sign),"reproduce old east arrow overlap at the same camera position")
	var ground:=root.get_texture().get_image()
	await _move_mouse(p+Vector2.UP*44)
	test.expect(hud._near_post().get("pointed",false) and hud.post_rect==label,"hover reads the same west board")
	test.expect(_same_pixels(ground,root.get_texture().get_image(),sign),"west arrow tip and entire sign stay unobstructed")
	_capture("west_hover")
	await _move_mouse(TerrainLayers.center(tile))
	test.expect(hud.post_rect==label and not hud._near_post().get("pointed",false),"leaving the board preserves near reading")
	await _inspect("west")
	game.day_time=time
	game._update_night(0)
	game.camera.offset=Vector2.ZERO

func _check_panel(foot:Vector2i,label:String) -> void:
	var rect:=hud.post_rect
	if not rect.has_area():
		print("WAYPOST missing ",label," cursor=",hud._post_cursor," near=",hud._near_post()," player=",game.player.position," foot=",foot)
	test.expect(hud.post_foot==foot and rect.has_area() and root.get_visible_rect().encloses(rect),"readable plaque at actual foot "+label)
	test.expect(not game.vitals.overlaps(rect) and not hud.block_rect.has_area(),"clear of actors, vitals and no tile card "+label)
	var sign:=_sign_rect(foot)
	test.expect(not sign.intersects(rect),"plaque clears the physical sign "+label)
	var guide:=hud.waypoint_indicator()
	test.expect(not guide.is_empty() and not rect.has_point(guide.screen) and not rect.intersects(hud.waypoint_banner()),"waypoint still clear "+label)

func _fork(i:int) -> void:
	var fork:Array=Art.FORKS[i]
	var junction:Vector2i=fork[0]
	var foot:=Art.post_foot(world,fork)
	var name:="fork_%d"%(i+1)
	test.expect(foot!=Art.NO_FOOT and foot in fork.slice(1),"usable shoulder "+name)
	if foot==Art.NO_FOOT: return
	var words:={}
	for arm in Art.branches(junction):
		var linked:=false
		for route in South.ROUTES:
			var k:int=route.find(junction)
			if k>=0 and route.has(arm.next) and absi(k-route.find(arm.next))==1: linked=true
			# 桥头在原东西向道路中段，独立核对共线、两端邻接及实铺格。
			if junction!=Vector2i(78,452) or k>=0: continue
			for j in range(1,route.size()):
				var a:Vector2i=route[j-1]
				var b:Vector2i=route[j]
				if a.y!=junction.y or b.y!=junction.y or arm.next not in [a,b]: continue
				if mini(a.x,b.x)<junction.x and junction.x<maxi(a.x,b.x):
					linked=true
					for tx in range(mini(a.x,b.x),maxi(a.x,b.x)+1):
						if not world.road_tiles.has(GameData.surface_index(tx,junction.y)): linked=false
		test.expect(linked and arm.axis.is_equal_approx(Vector2(arm.next-junction).normalized()),"painted arrow follows road "+str(arm.next))
		words[arm.direction]=arm.place
	test.expect(words==EXPECTED[i] and words.size()==Art.branches(junction).size(),"all destinations and compass headings "+name)
	for shoulder:Vector2i in fork.slice(1):
		test.expect(Art.post_foot(world,[junction,shoulder])==shoulder,"dry non-road shoulder "+str(shoulder))
	test.expect(world.road_tiles.has(GameData.surface_index(junction.x,junction.y)),"branch meets the main road "+name)
	var p:=TerrainLayers.center(foot)
	var stand:=p+Vector2.DOWN*64
	for axis in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
		var candidate:Vector2=p+axis*64
		if not world.collides(candidate.x,candidate.y,game.player.radius) and world.attack_clear(candidate,p):
			stand=candidate
			break
	print("WAYPOST ",name," at ",foot," from ",stand," ",words)
	await _look(stand,1.25)
	var fog:Dictionary=game.fog.explored.duplicate()
	await _point()
	_check_panel(foot,name)
	_capture(name)
	await _point(p+Vector2.UP*44)
	_check_panel(foot,name+" hover")
	test.expect(not hud.block_rect.has_area() and game.fog.explored==fog,"pointing does not expose terrain behind the sign "+name)
	if i==8:
		await _pine_entry(fork)
	elif i>=6:
		var approach:=Vector2i(foot.x,junction.y)
		test.expect(world.road_tiles.has(GameData.surface_index(approach.x,approach.y)),"approach on the actual west bank road "+name)
		await _look(TerrainLayers.center(approach),1.0)
		await _point()
		_check_panel(foot,name+" from road")
		_capture("bank_bend" if i==6 else "bridge_west")
		# 返寨在画面外，箭头和步数曾盖住桥头木牌。与无导航时的同一帧区域比较。
		var marked:=root.get_texture().get_image()
		var target:Vector2=game.waypoint
		var title:String=game.waypoint_name
		var guide:=hud.waypoint_indicator()
		var sign:=_sign_rect(foot)
		test.expect(guide.offscreen and hud._covers_readable_post(sign.get_center()) and not hud._covers_readable_post(Vector2(80,300)),"only overlapping guidance yields to the board "+name)
		game.clear_waypoint(false)
		await _point()
		test.expect(_same_pixels(marked,root.get_texture().get_image(),sign),"guidance leaves the physical board unobstructed "+name)
		game.set_waypoint(target,title,false)
		await _point()

func _pine_entry(fork:Array) -> void:
	var junction:Vector2i=fork[0]
	await _look(TerrainLayers.center(junction),1.0)
	for i in [1,2]:
		var shoulder:Vector2i=fork[i]
		var name:="pine_entry" if i==1 else "pine_backup"
		await _point()
		var distance:float=game.player.position.distance_to(TerrainLayers.center(shoulder))
		print("PINE ",name," at ",shoulder," distance=",distance," shown=",hud.post_foot)
		test.expect(distance<=Art.READ_RANGE and not hud._near_post().get("pointed",false),"automatic reading at pine entrance "+name)
		_check_panel(shoulder,name)
		_capture(name)
		test.expect(world.blocks.hit(shoulder,0,100).get("destroyed",false),"dig through pine post foot "+name)
	await _point()
	test.expect(Art.post_foot(world,fork)==Art.NO_FOOT and not hud.post_rect.has_area(),"pine board disappears when both shoulders collapse")

func _bridge_walk() -> void:
	var fork:Array=Art.FORKS[7]
	var foot:=Art.post_foot(world,fork)
	var junction:Vector2i=fork[0]
	var sign:=TerrainLayers.center(foot)
	test.expect(Art.READ_RANGE==3*GameData.TILE and Art.POINT_RANGE==7*GameData.TILE,"unchanged global reading distances")
	await _look(TerrainLayers.center(Vector2i(82,452)),1.0)
	await _move_mouse(game.player.position+Vector2(250,120))
	test.expect(not hud.post_rect.has_area(),"no automatic board halfway across the bridge")
	var path:=[Vector2i(79,452),junction,Vector2i(78,449),Vector2i(83,449)]
	for cell:Vector2i in path:
		var goal:=TerrainLayers.center(cell)
		while game.player.position.distance_to(goal)>0.1:
			var step:Vector2=game.player.position.direction_to(goal)*8
			var start:Vector2=game.player.position
			world.move_body(game.player,step.x,step.y,game.player.radius)
			if not game.player.position.is_equal_approx(start+step):
				test.expect(false,"bridge walk blocked at "+str(start))
				return
			var pos:Vector2=game.player.position
			var at:=TerrainLayers.cell_at(pos)
			if pos!=TerrainLayers.center(at): continue
			var shown:=not Art.readable_post(game,Vector2.INF).is_empty()
			test.expect(world.road_tiles.has(GameData.surface_index(at.x,at.y)) and not world.water_at(pos),"walk the dry bridge and bank "+str(at))
			test.expect(shown==(at==junction or at==Vector2i(79,452)),"read only at the visible turn off the bridge "+str(at))
		await _look(game.player.position,1.0)
		await _point()
		print("BRIDGE ",cell," distance=",goal.distance_to(sign)," shown=",hud.post_foot)
		if cell.y==junction.y:
			test.expect(not hud._near_post().get("pointed",false) and goal.distance_to(sign)>Art.READ_RANGE,"landing reads without a pointer "+str(cell))
			_check_panel(foot,"bridge exit on foot")
			_capture("bridge_exit" if cell==junction else "bridge_landing")
		else:
			test.expect(not hud.post_rect.has_area(),"board closes after walking away "+str(cell))
			_capture("bridge_north" if cell.x==78 else "bridge_departed")
	for pos in [Vector2(2511.905,14480),Vector2(2519.144,14479.316)]:
		await _look(pos,1.0)
		await _point()
		_check_panel(foot,"recorded stop "+str(pos))
		test.expect(not hud._near_post().get("pointed",false),"both measured stops read automatically")
	var explored:Dictionary=game.fog.explored.duplicate()
	game.fog.explored.erase(GameData.surface_index(foot.x,foot.y))
	await _point()
	test.expect(not hud.post_rect.has_area() and not game.fog.discovered(sign),"bridge approach never reveals a hidden sign")
	game.fog.explored.merge(explored)

func _controls() -> void:
	var fork:Array=Art.FORKS[0]
	var foot:=Art.post_foot(world,fork)
	if foot==Art.NO_FOOT: return
	var p:=TerrainLayers.center(foot)
	var face:=p+Vector2.UP*44
	var approach:=p+Vector2.DOWN*64
	await _look(p+Vector2.DOWN*128,1.0)
	# 西岸用例的窗口鼠标可能恰好停在这个新镜头的箭板上。同步移开窗口与事件坐标。
	var away:=p+Vector2(192,160)
	await _move_mouse(away)
	test.expect(not hud.post_rect.has_area(),"outside automatic reading range")
	await _move_mouse(face)
	_check_panel(foot,"pointer only")
	_capture("point")
	await _move_mouse(away)
	var screen:=root.get_canvas_transform()*away
	test.expect(root.get_mouse_position().distance_to(screen)<3 and hud._post_cursor.distance_to(screen)<3,"window and HUD cursors moved away together")
	test.expect(not hud.post_rect.has_area(),"moving pointer away closes sign")
	_capture("away")
	world.move_body(game.player,0,-64,game.player.radius)
	test.expect(game.player.position.is_equal_approx(approach),"walk up to the post from the road")
	await _look(game.player.position,1.0)
	game.reaction_events.append({"title":"火势蔓延","time":2.5})
	await _point()
	_check_panel(foot,"walk up")
	test.expect(not hud.post_rect.intersects(Rect2(root.get_visible_rect().size.x*0.5-150,164,300,30)),"reaction warning remains clear")
	_capture("walk")
	game.reaction_events.clear()
	await _look(p+Vector2.DOWN*256,0.8)
	await _point(face)
	test.expect(game.fog.can_see(p) and not hud.post_rect.has_area(),"a distant visible sign cannot be read by pointing")
	await _look(approach,1.75)
	await _point(face)
	_check_panel(foot,"near")
	hud.minimal=true
	await _point(face)
	test.expect(not hud.post_rect.has_area(),"minimal HUD hides sign")
	hud.minimal=false
	hud.hide()
	await _point(face)
	test.expect(not hud.post_rect.has_area() and hud._near_post().is_empty(),"hidden HUD disables inspection")
	hud.show()
	game.paused=true
	await _point(face)
	test.expect(not hud.post_rect.has_area(),"pause hides sign")
	game.paused=false
	var key:=GameData.surface_index(foot.x,foot.y)
	game.fog.explored.erase(key)
	await _point(face)
	test.expect(not hud.post_rect.has_area() and not game.fog.discovered(p),"undiscovered shoulder remains undiscovered")
	game.fog.reveal(approach,game.fog.radius_world())
	var board:=TerrainLayers.cell_at(face)
	game.fog.explored.erase(GameData.surface_index(board.x,board.y))
	await _point(face)
	test.expect(not hud.post_rect.has_area() and not game.fog.discovered(face),"a revealed foot alone cannot expose an undiscovered board")
	game.fog.reveal(approach,game.fog.radius_world())
	for id in ["eye_l","eye_r"]: game.player.body.parts[id].destroyed=true
	game.fog._process(0)
	await _point(face)
	test.expect(game.fog.discovered(p) and not game.fog.can_see(p) and not hud.post_rect.has_area(),"discovery cannot bypass reduced current visibility")
	_capture("fog")
	for id in ["eye_l","eye_r"]: game.player.body.parts[id].destroyed=false
	game.fog._process(0)
	var obstacle:=foot+Vector2i.DOWN
	var index:=GameData.surface_index(obstacle.x,obstacle.y)
	var previous:int=world.blocks.heights[index]
	world.blocks.heights[index]=2
	await _point(face)
	test.expect(not world.attack_clear(approach,p) and not hud.post_rect.has_area(),"raised intervening rock prevents reading")
	world.blocks.heights[index]=previous
	await _point(face)
	_check_panel(foot,"visible again")
	var hit:=world.blocks.hit(foot,0,100)
	var backup:Vector2i=fork[2]
	test.expect(hit.get("destroyed",false) and Art.post_foot(world,fork)==backup,"digging the real foot selects the next valid shoulder")
	await _point(TerrainLayers.center(backup)+Vector2.UP*44)
	_check_panel(backup,"fallback")
	_capture("fallback")
	world.blocks.hit(backup,0,100)
	await _point(TerrainLayers.center(backup)+Vector2.UP*44)
	test.expect(Art.post_foot(world,fork)==Art.NO_FOOT and not hud.post_rect.has_area(),"no floating plaque after both shoulders collapse")
	_capture("dug")

func _camp() -> void:
	var fork:Array=Art.FORKS[5]
	var foot:=Art.post_foot(world,fork)
	var camp:=TerrainLayers.center(fork[0])
	await _look(camp,1.0)
	await _point(TerrainLayers.center(foot)+Vector2.UP*44)
	_check_panel(foot,"camp")
	test.expect(world.interaction_prompt(camp).contains("谷底营"),"camp action stays available")
	_capture("camp")
	await test.key(KEY_E)
	await RenderingServer.frame_post_draw
	test.expect(game.village_ui.visible and game.village_ui.mode=="camp" and not hud.post_rect.has_area(),"E opens camp while pointing at the sign")
	await test.key(KEY_ESCAPE)
	test.expect(not game.village_ui.visible and not game.paused,"Esc leaves camp")

func _layers() -> void:
	var fork:Array=Art.FORKS[1]
	var peak:=Vector2i.ZERO
	for cell:Vector2i in world.blocks.mountain_cells["0"]:
		if world.blocks.height_at(cell)>world.blocks.height_at(peak): peak=cell
	await _look(TerrainLayers.center(peak+Vector2i.LEFT),1.25)
	test.expect(world.blocks.height_at(peak)>0,"target is a raised mountain")
	await _silent_tile(peak,"mountain")
	await _inspect("mountain")
	for layer in [1,2]:
		var origin:=Vector2i(44,16) if layer==1 else Vector2i(48,20)
		game.change_layer(layer,TerrainLayers.center(origin),false)
		await _look(game.player.position,1.0)
		await _silent_tile(origin+Vector2i.RIGHT,"cave_%d"%layer)
		test.expect(world.layer==layer and not hud.post_rect.has_area() and Art.post_foot(world,fork)==Art.NO_FOOT,"underground excludes surface posts")
		await _inspect("cave_%d"%layer)
	game.change_layer(0,World.HOUSE_DATA[1].pos+Vector2(0,50),false)
	game.enter_house(World.HOUSE_DATA[1])
	await _look(game.player.position,1.0)
	await _silent_tile(TerrainLayers.cell_at(game.player.position)+Vector2i.RIGHT*2,"interior")
	test.expect(world.in_interior and not hud.post_rect.has_area() and Art.post_foot(world,fork)==Art.NO_FOOT,"interior excludes surface posts")
	await _inspect("interior")
