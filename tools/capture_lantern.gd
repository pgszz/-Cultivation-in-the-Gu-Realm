extends SceneTree

## 《听潮港的一盏灯》分镜录制。仅限 check_game.py 留存的隔离工程。
## 以 30 帧录制实际画面，机位、时段剪接和片头字幕只服务于录像。
## 不挪动两位街坊，不改双方行程、物件状态或对白。对白字幕只读实际说话人。
const FPS:=30
const STEP:=1.0/FPS
const AUTHOR:="neighbor_e_lantern_0"
const RECIPIENT:="neighbor_e_lantern_1"
var game:Node
var actor:WorldPerson
var friend:WorldPerson
var life:StreetLife
var fixture:=preload("res://tests/LivingTests.gd").new()
var folder:String
var proof:=false
var counter:=0
var frames:=0
var section:=""
var camera_at:=Vector2.ZERO
var grade:=2.5
var subtitles:CanvasLayer
var title:Label
var place:Label
var quote:Label
var box:Panel
var curtain:ColorRect
var heard:Dictionary={}
var chapters:Dictionary={}
var failures:PackedStringArray=[]
var inputs:PackedStringArray=[]
var handover:={"start":-1,"contact":-1,"release":-1,"samples":0}

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if not OS.get_user_data_dir().get_file().begins_with("Gudao-QA-") or args.is_empty():
		printerr("Select a retained Gudao-QA project and a new frame directory.")
		quit(1)
		return
	folder=args[0].replace("\\","/")
	proof=args.has("proof")
	if not folder.is_absolute_path() or DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		printerr("A new absolute output directory is required.")
		quit(1)
		return
	_run.call_deferred()

func _check(ok:bool,note:String) -> bool:
	if not ok:
		failures.append(note)
		push_error(note)
	return ok

func _begin(name:String,where:String="",line:String="") -> void:
	section=name
	frames=0
	chapters[name]=counter
	title.text=line
	place.text=where
	title.visible=line!=""
	place.visible=where!=""
	print("REEL ",name," #",counter," ",game.timeline.date_at(game.timeline.clock)," host=",actor.position," guest=",friend.position)

func _captions() -> void:
	subtitles=CanvasLayer.new()
	subtitles.layer=190
	root.add_child(subtitles)
	place=UIStyle.label("",17,Color("f2d499"))
	place.position=Vector2(54,39)
	title=UIStyle.title("",37)
	title.add_theme_color_override("font_color",Color("fff1d0"))
	title.position=Vector2(51,62)
	for label:Label in [title,place]:
		label.mouse_filter=Control.MOUSE_FILTER_IGNORE
		label.add_theme_color_override("font_outline_color",Color("081616ad"))
		label.add_theme_constant_override("outline_size",4)
		subtitles.add_child(label)
	box=Panel.new()
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel",UIStyle.box(Color("091a1ded"),Color("b7955d"),5))
	subtitles.add_child(box)
	quote=UIStyle.label("",23,Color("fff3df"))
	quote.mouse_filter=Control.MOUSE_FILTER_IGNORE
	quote.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	quote.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	box.add_child(quote)
	curtain=ColorRect.new()
	curtain.color=Color("061316")
	curtain.size=Vector2(1280,720)
	curtain.mouse_filter=Control.MOUSE_FILTER_IGNORE
	subtitles.add_child(curtain)

func _clock(delta:float) -> void:
	if game.paused: return
	game.social_time+=delta
	game.timeline.tick(delta)
	game.population.set_visible(game.world.on_surface())
	var people:Array=game.active_npcs()
	for p in people: p.social_tick(delta)
	game.bubbles.tick(game,people)
	game._update_night(delta)

func _skip_to(minute:float,day:int=0) -> void:
	var target:float=day*MountainJourney.DAY+minute/MountainJourney.MINUTES_PER_SECOND-game.timeline.dawn
	while target-game.timeline.clock>0.0001:
		if not _check(not game.paused and not game.player.dead,"calendar interrupted"): return
		var dt:=minf(0.2,target-game.timeline.clock)
		game.social_time+=dt
		game.timeline.tick(dt)
	for person:WorldPerson in game.population.locals: person.speech_left=0
	game.bubbles=NpcBubbles.new()
	game.logs.clear()

func _frame(alpha:float=0.0) -> void:
	curtain.modulate.a=clampf(alpha,0.0,1.0)
	game.camera.position=camera_at
	game.camera.zoom=Vector2.ONE*grade
	game.camera.force_update_scroll()
	game.world.view_size=Vector2(1280,720)/grade
	game.world.camera_pos=camera_at-game.world.view_size/2
	game.world.queue_redraw()
	box.visible=false
	if not game.village_ui.visible and not game.npc_inspect_ui.visible:
		var person:Npc=game.bubbles.speaker
		if is_instance_valid(person) and person.speech_left>0 and (person==actor or person==friend):
			var words:String=person.speech
			heard[words]=true
			quote.text=person.npc_name+"     "+words
			var width:=maxf(348,quote.get_combined_minimum_size().x+66)
			box.size=Vector2(width,58)
			box.position=Vector2(640-width*0.5,611)
			quote.size=box.size
			box.visible=true
	await process_frame
	await RenderingServer.frame_post_draw
	if not proof or frames%24==9 or (section=="04_visit" and handover.start>=0 and counter-handover.start<65 and (counter-handover.start)%5==0):
		var shot:=root.get_texture().get_image()
		var label:=section+"_%04d"%frames if proof else "%05d"%counter
		_check(shot.save_jpg(folder.path_join(label+".jpg"),0.981)==OK,"frame "+label)
	frames+=1
	counter+=1

func _take(n:int,play:bool,enter:int=0,leave:int=0,drift:Vector2=Vector2.ZERO) -> void:
	var anchor:=camera_at
	for i in n:
		if play: _clock(STEP)
		camera_at=anchor+drift*smoothstep(0,n-1,i)
		var shade:=1.0-smoothstep(0,enter,i) if enter>0 else 0.0
		if leave>0: shade=maxf(shade,smoothstep(n-leave,n-1,i))
		await _frame(shade)

func _visit(spot:Vector2,focus:Vector2,zoom:float) -> void:
	fixture._here(game.world.safe_position(spot))
	camera_at=focus
	grade=zoom
	game.camera.position_smoothing_enabled=false
	game.camera.reset_smoothing()
	game.player.dir=(focus-game.player.position).angle()
	game.hud.hide()
	game.vitals.set_process(false)
	game.vitals.hide()
	game.bubbles=NpcBubbles.new()
	game.bubbles.next_at=game.social_time+18

func _listen_from(first:Vector2,second:Vector2) -> Vector2:
	for offset:Vector2 in [Vector2(-48,18),Vector2(-42,56),Vector2(-54,-3),Vector2(-24,69),Vector2(42,69),Vector2(-31,-30)]:
		var spot:=first+offset
		if game.world.collides(spot.x,spot.y,game.player.radius) or game.world.swimming_at(spot): continue
		if game.world.conversation_clear(spot,first) and game.world.conversation_clear(spot,second):
			return spot
	_check(false,"no listening position at "+str(first))
	return first

func _inspect(person:WorldPerson) -> bool:
	var camera:Camera2D=game.camera
	camera.position=camera_at
	camera.zoom=Vector2.ONE*grade
	camera.force_update_scroll()
	await process_frame
	var at:=root.get_canvas_transform()*(person.visual_position()+person.inspection_rect().get_center())
	if not _check(game.person_at_screen(at)==person,"actor visible at pointer "+person.npc_name): return false
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=at
		event.alt_pressed=true
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=pressed
		root.push_input(event,true)
	await process_frame
	var ui:NpcInspectUI=game.npc_inspect_ui
	if not _check(ui.visible and ui.person==person and ui.tabs.study.visible,"Alt+click "+person.npc_name): return false
	await fixture.t.click(ui.tabs.study)
	if not _check(ui.study.visible and ui.study.figure.resident_id==person.resident_id,"study "+person.npc_name): return false
	inputs.append("Alt+左键 · "+person.npc_name+" · 近看")
	return true

func _talk(person:WorldPerson) -> bool:
	await fixture.t.key(KEY_E)
	if _check(game.village_ui.visible and game.village_ui.mode=="conversation" and game.village_ui.speaker_name.text==person.npc_name,"E · "+person.npc_name):
		inputs.append("E · "+person.npc_name)
		return true
	return false

func _check_handover(day:int) -> void:
	var giving:=StreetOffering.progress(actor)
	var taking:=StreetOffering.progress(friend)
	var giver_has:=life.keepsakes.carried(actor)==StreetLantern.FISH
	var guest_has:=life.keepsakes.carried(friend)==StreetLantern.FISH
	_check(not (giver_has and guest_has),"only one lantern at frame "+str(counter))
	if day>0:
		_check(giving<0 and taking<0,"no repeated exchange")
		return
	if giving>=0 or taking>=0:
		_check(actor.animation.facing_row()==3 and friend.animation.facing_row()==1,"both people turn before offering")
		_check(giving>=0 and is_equal_approx(giving,taking),"hands in sync")
		_check(guest_has and not giver_has,"recipient has the only fish")
		_check(handover.release<0,"uninterrupted exchange")
		if handover.start<0: handover.start=counter
		handover.samples+=1
		if giving>=0.50 and giving<=0.55:
			if handover.contact<0: handover.contact=counter
			var point:=actor.visual_position()+StreetOffering.contact(actor)*StreetGesture.build(actor)
			var hand:=StreetLantern.mount(friend,friend.animation.facing_row(),friend.animation.frame(false),taking)
			var handle:=friend.visual_position()+Vector2(hand.z,hand.w)*StreetGesture.build(friend)
			_check(point.distance_to(handle)<0.1,"grasp the handle at the meeting point")
	elif handover.start>=0 and handover.release<0:
		handover.release=counter
		_check(guest_has and not giver_has,"walk away holding the light")

func _meeting(day:int) -> void:
	_skip_to(689,day)
	var goal:Vector2=actor.route[2]
	_visit(_listen_from(goal,friend.route[2]),goal+Vector2(5,-33),2.63)
	# 客人自己走来。镜头始终放在茶楼，不从地图中显示未知的行踪。
	game.bubbles.next_at=game.social_time+0.3
	# 录两位街坊之间的交谈，避免路过的行人同时向摄影位置的玩家问好。
	for id:String in StreetFolk.locals("e_lantern"): game.bubbles.next_by_id[id]=game.social_time+45
	var begun:=false
	var met:=false
	var said:=false
	var waited:=0
	for i in 780:
		_clock(STEP)
		var shut:=false
		if not begun:
			if actor.position.distance_to(goal)<168 or friend.position.distance_to(goal)<168:
				begun=true
			else:
				await process_frame
				continue
		_check_handover(day)
		grade=lerpf(2.63,4.24,smoothstep(13,85,frames))
		camera_at=goal+Vector2(5,-33).lerp(Vector2(14,-22),smoothstep(13,85,frames))
		if not met and StreetLife.can_meet(actor,friend):
			met=true
			print("TABLE ",game.player.position," ",actor.position," ",friend.position," visible=",[actor.visible,friend.visible]," hear=",[game.bubbles.can_hear(game,actor,friend),game.bubbles.can_hear(game,friend,actor)]," now=",game.social_time," ready=",game.bubbles.next_at," speaker=",game.bubbles.speaker.npc_name if game.bubbles.speaker else "-")
		if game.bubbles.speaker==friend and friend.speech_left>0 and friend.speech==life.keepsakes.noon(friend) and friend.speech!="": said=true
		if said and friend.speech_left<=0: shut=true
		if shut or waited>0: waited+=1
		await _frame(maxf(1.0-smoothstep(0,14,frames),smoothstep(6,19,waited)))
		if waited>=20: break
	_check(said,"both sides of tea conversation "+str(day))
	_check(heard.has(life.keepsakes.noon(actor)) and heard.has(life.keepsakes.noon(friend)),"two audible neighbours "+str(day))

func _run() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await game.wait_for_world()
	game.set_process(false)
	fixture.game=game
	fixture.t.game=game
	var screen:StartScreen=game.start_screen
	await fixture.t.click(screen.create_button)
	await fixture.t.click(screen.choices.straw.get_parent())
	screen.name_input.text="听澜"+str(Time.get_unix_time_from_system()).get_slice(".",0)
	await fixture.t.click(screen.create_confirm)
	await fixture.t.click(screen.start_button)
	game.set_process(false)
	if not _check(game.running and game.player.likeness=="straw","choose traveller"):
		quit(1)
		return
	fixture.pop=game.population
	fixture.p=game.player
	fixture.world=game.world
	fixture.ui=game.village_ui
	life=game.population.streets
	actor=game.population.actors[AUTHOR]
	friend=game.population.actors[RECIPIENT]
	game.weather._override_region="east"
	game.weather._local_override="clear"
	_captions()
	_skip_to(572)
	_visit(actor.route[3]+Vector2(-53,29),actor.route[3]+Vector2(35,-49),2.20)
	_begin("01_street","东海    ·    听潮港","一盏鱼灯")
	await _take(102,true,20,0,Vector2(-25,14))
	_check(StreetGesture.active(actor),"at the workstation "+str([actor.position,actor.route[3],actor.activity]))
	_begin("02_question")
	if not await _talk(actor):
		quit(1)
		return
	await fixture._click("Talk_life")
	if not _check(game.village_ui.visible and life.keepsakes.can_offer(actor),"hear the wish"):
		quit(1)
		return
	await _take(130,false)
	await fixture._click("Street_idea_0")
	await _take(85,false,0,10)
	await fixture.t.key(KEY_ESCAPE)
	game.bubbles=NpcBubbles.new()
	game.bubbles.next_at=game.social_time+30
	actor.speech_left=0
	_begin("03_lantern","早晨    ·    扎灯坊","何明烛在接鱼尾")
	camera_at=actor.position+Vector2(28,-27)
	grade=3.02
	await _take(69,true,13,0,Vector2(-18,0))
	_begin("03_study")
	var progress:float=life.keepsakes.plans[AUTHOR].progress
	var clock:float=game.timeline.clock
	if not await _inspect(actor):
		quit(1)
		return
	var study:StreetStudy=game.npc_inspect_ui.study
	_check(study.figure.job_pose and study.work.text.contains("鱼尾"),"craft preview")
	await _take(53,false)
	await fixture.t.click(study.magnify)
	inputs.append("拉近")
	await _take(93,false)
	_check(study.enlarged and game.timeline.clock==clock and life.keepsakes.plans[AUTHOR].progress==progress,"no simulated time in study")
	await fixture.t.key(KEY_ESCAPE)
	_check(not game.paused and not study.visible and study.figure.poses.is_empty(),"resume after viewing")
	_begin("03_work","早晨    ·    扎灯坊","何明烛在接鱼尾")
	await _take(60,true,0,15,Vector2(-6,0))
	_check(life.keepsakes.working(actor) and life.keepsakes.design_for(friend).is_empty(),"private work")
	_skip_to(680)
	_check(life.keepsakes.plans[AUTHOR].progress==Keepsakes.SECONDS,"finish before tea")
	_begin("04_visit","午后    ·    灯影茶楼","等一个人来")
	await _meeting(0)
	_check(life.keepsakes.plans[AUTHOR].day==0,"first handover")
	_check(handover.start>=0 and handover.start<handover.contact and handover.contact<handover.release,"full exchange in frame")
	_check(absi(handover.samples-roundi(StreetOffering.DURATION*FPS))<=1,"exchange duration")
	_skip_to(1249)
	var home:Vector2=friend.route[0]
	_visit(home+Vector2(145,-60),home+Vector2(18,-38),2.46)
	_begin("05_walk","夜归    ·    听潮港","提灯回家")
	# 找到真实归家行程的末段，保留灯在移动中的样子。
	var lit_walk:=false
	var arrived:=0
	for i in 690:
		_clock(STEP)
		if friend.position.distance_to(home)>143 and frames==0:
			await process_frame
			continue
		if friend.animation.moving and life.keepsakes.carried(friend)=="摇尾鱼灯": lit_walk=true
		if friend.position.distance_to(home)<6: arrived+=1
		camera_at=camera_at.lerp(friend.position+Vector2(16,-41),0.15)
		await _frame(maxf(1.0-smoothstep(0,12,frames),smoothstep(72,87,arrived)))
		if arrived>=88: break
	_check(lit_walk and arrived>0,"walk home with the light "+str([lit_walk,arrived,friend.position,home]))
	_begin("06_again","翌日    ·    灯影茶楼","鱼游到哪儿了")
	await _meeting(1)
	_check(life.keepsakes.later(friend).contains("窗下"),"subsequent meeting")
	_begin("07_memory")
	_visit(friend.position+Vector2(0,34),friend.position,2.3)
	if not await _talk(friend):
		quit(1)
		return
	await fixture._click("Street_follow")
	_check(game.village_ui.description.text.contains("那条鱼") and game.village_ui.description.text.contains("窗下"),"retelling")
	await _take(143,false,12,22)
	_check(fixture.t.failures.is_empty(),str(fixture.t.failures))
	var result:={"fps":FPS,"frames":counter,"chapters":chapters,"lines":heard.keys(),"inputs":inputs,"failures":failures,"proof":proof,
		"project":ProjectSettings.globalize_path("res://").simplify_path(),"handover":handover}
	var file:=FileAccess.open(folder.path_join("take.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(result,"  "))
	file.close()
	print("LANTERN ",result)
	quit(0 if failures.is_empty() else 1)
