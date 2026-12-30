extends SceneTree

## 在保留的 QA 工程里，以两个不同的手势时刻检视全部工种。只使用隔离角色。
## 不移动游戏中的街坊。预览由人物查看页的同一个 Figure 组件绘制。
var game:Node
var folder:String
var figures:Array[StreetStudy.Figure]=[]
var labels:Array[Label]=[]
var trades:Array[WorldPerson]=[]
var failures:PackedStringArray=[]

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if not OS.get_user_data_dir().get_file().begins_with("Gudao-QA-") or args.is_empty():
		quit(1)
		return
	folder=args[0].replace("\\","/")
	if not folder.is_absolute_path() or DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		quit(1)
		return
	_run.call_deferred()

func _capture(name:String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(folder.path_join(name+".png"))!=OK: failures.append(name)

func _run() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await game.wait_for_world()
	game.set_process(false)
	var test:=CanonTests.new()
	test.game=game
	var start:StartScreen=game.start_screen
	await test.click(start.create_button)
	start.name_input.text="工位检视"
	await test.click(start.create_confirm)
	await test.click(start.start_button)
	game.set_process(false)
	game.paused=true
	var canvas:=CanvasLayer.new()
	canvas.layer=192
	root.add_child(canvas)
	var bg:=ColorRect.new()
	bg.color=Color("203636")
	bg.size=Vector2(1280,720)
	canvas.add_child(bg)
	for person:WorldPerson in game.population.locals:
		if person.neighbor.slot!=3: trades.append(person)
	if trades.size()!=57:
		printerr("Missing working people ",trades.size())
		quit(1)
		return
	for i in 8:
		var box:=Control.new()
		box.clip_contents=true
		box.position=Vector2(i%4*320,floori(i/4.0)*360)
		box.size=Vector2(320,322)
		canvas.add_child(box)
		var figure:=StreetStudy.Figure.new()
		figure.scale=Vector2.ONE*7
		figure.position=Vector2(151,344)
		box.add_child(figure)
		figures.append(figure)
		var label:=UIStyle.label("",16,UIStyle.GOLD)
		label.position=box.position+Vector2(0,324)
		label.size=Vector2(320,30)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		canvas.add_child(label)
		labels.append(label)
	for suit:int in StreetGesture.SEAMS:
		if Geometry2D.triangulate_polygon(StreetGesture._cut(suit)).is_empty(): failures.append("tailor "+str(suit))
	for group in ceili(trades.size()/8.):
		for k in 8:
			var index:=group*8+k
			var figure:=figures[k]
			figure.visible=index<trades.size()
			labels[k].visible=figure.visible
			if not figure.visible: continue
			var actor:=trades[index]
			figure.copy_from(actor)
			figure.job_pose=true
			figure.walking=false
			figure.animation.moving=false
			figure.row=0
			figure.route_index=3
			figure.activity=actor.neighbor.work
			figure.animation.clock=0.55
			labels[k].text="%s　·　%s　%d"%[actor.npc_name,actor.neighbor.job,CharacterLibrary.parts(actor.get_appearance()).costume]
		for i in 2:
			for figure in figures:
				figure.animation.clock=0.55+0.84*i
				figure.queue_redraw()
			await _capture("work_%d_%d"%[group,i])
	for k in 8:
		var figure:=figures[k]
		var item:String=[StreetLantern.FISH,StreetLantern.SAIL,StreetLantern.HOOK,StreetLantern.BRIDGE][k%4]
		var id:=StreetFolk.key("e_lantern",(0 if k%4<2 else 2)+k/4)
		var carrier:WorldPerson=game.population.actors[id]
		figure.copy_from(carrier)
		figure.visible=true
		figure.job_pose=false
		figure.walking=false
		figure.animation.moving=false
		figure.row=0
		figure.position=Vector2(181,303)
		figure.scale=Vector2.ONE*5.65
		figure.carried=item
		labels[k].visible=true
		labels[k].text=carrier.npc_name+"　·　"+item
	await _capture("lamps")
	print("WORKSHOP checked=",trades.size()," failures=",failures)
	quit(0 if failures.is_empty() else 1)
