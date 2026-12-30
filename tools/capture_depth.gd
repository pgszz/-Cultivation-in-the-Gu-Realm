extends SceneTree

# 仅在 check_game.py 的保留副本里录屏。两版共用同一套坐标、技能、时间轴和机位。
# Godot --fixed-fps 60 输出的是演示序列。吞吐量另由 perfscenes / weatherperf 验证。
const DT:=1.0/60.0
const SECTIONS:={"grove":222,"gate":164,"ridge":228,"village":246,"market":196,"breach":200,"guard":258,"fire":176,"water":142,"atlas":302}
var game:Node
var p:Player
var w:World
var test:=CanonTests.new()
var vfx:=GuVfxTests.new()
var args:=OS.get_cmdline_user_args()
var proof:=false
var folder:=""
var start:=Vector2.ZERO
var base_hour:=0.0
var camera_bias:=Vector2.ZERO
var checked:=0
var failed:Array[String]=[]
var draw_frames:=PackedStringArray()

func _initialize() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Gudao-QA-"):
		printerr("Use an isolated copy retained by tools/check_game.py --keep-project")
		quit(1)
		return
	_run.call_deferred()

func _require(ok:bool,message:String) -> void:
	checked+=1
	if not ok:
		push_error(message)
		failed.append(message)

func _run() -> void:
	proof=args.has("proof")
	folder="res://depth_"+("proof/" if proof else "frames/")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await game.wait_for_world()
	game.set_process(false)
	var id:String=game.character_saves.create_character("旅人"+str(Time.get_unix_time_from_system()).get_slice(".",0))
	if id.is_empty():
		printerr(game.character_saves.last_error)
		quit(1)
		return
	game.start_game(id)
	CanonTests.prepare_cultivator(game)
	p=game.player
	w=game.world
	game.dev_console.open()
	_require(game.dev_console.commands.run("sandbox").ok,"isolated game")
	game.dev_console.close()
	game.dev_console.hide()
	game.hud.hide()
	game.hud.set_process(false)
	game.fx.set_process(false)
	p.set_process(false)
	test.game=game
	vfx.game=game
	for gu in ["jade_skin","little_light","moon_blade","yellow_camel","sun_ember_scarab","stream_gu","copper_skin"]:
		vfx.instances[gu]=game.get_node("/root/Gus").add_gu(gu)
		p.owned.append(gu)
	var lane:=_forest_lane()
	print("REEL trail=",lane)
	var stage:=_arena(lane)
	print("REEL duel=",stage)
	for key:String in SECTIONS:
		if args.has("only") and not args.has(key): continue
		await _stage(key,lane,stage)
		var intact:Dictionary=w.blocks.save_data().duplicate(true) if key=="guard" else {}
		print("REEL section=",key," start=",start," zoom=",game.zoom_level)
		var n:int=SECTIONS[key]
		for f in n:
			var t:=float(f)/(n-1)
			if key=="atlas":
				await _map(f)
			else:
				_play(key,f,t)
			await process_frame
			await RenderingServer.frame_post_draw
			if f==94 and key in ["fire","water"] and not args.has("baseline"):
				var light:Node=game.weather_view.lights
				_require(light.visible and light._moving.has("jet") and light._moving.has("reflected") and light._moving.has("source"),"light follows the "+key+" stream")
				if proof:
					print("REEL ",key," sky=",game.weather.kind," night=",game.weather.night," light sources=",light._moving.keys())
					var sample:=Vector2i(root.get_canvas_transform()*(p.position+Vector2(10,45)))
					var lit:=root.get_texture().get_image().get_pixelv(sample)
					light.hide()
					await process_frame
					await RenderingServer.frame_post_draw
					var dim:=root.get_texture().get_image().get_pixelv(sample)
					light.show()
					light.queue_redraw()
					await process_frame
					await RenderingServer.frame_post_draw
					print("REEL ",key," light sample=",sample," lit=",lit," dim=",dim)
					_require(absf(lit.r-dim.r)+absf(lit.g-dim.g)+absf(lit.b-dim.b)>0.045,"visible "+key+" light on ground")
			if proof and f not in [0,12,25,35,46,62,80,94,106,123,137,160,174,189,207,226,n-1]: continue
			var file:=folder+key+"_%04d.jpg"%f
			# 菜单模拟点击和切镜需要额外绘制几帧。记下实际画面编号供引擎音轨逐段对齐。
			draw_frames.append("%s,%d,%d"%[key,f,Engine.get_frames_drawn()])
			var picture:=root.get_texture().get_image()
			_require(picture.save_jpg(file,0.986)==OK,"write "+file)
		print("REEL end=",key," foot=",p.position," frames=",n)
		if key=="grove": _require(p.position.distance_to(start)>440.0,"walk reached the other end of the lane")
		if key=="gate": _require(p.position.y<1220 and start.y-p.position.y>=110,"walk through the mountain gate")
		if key=="guard":
			# 各招在相同、完整的地面上起手。仅重置隔离场地中的前一场地表损伤。
			w.blocks.load_data(intact)
			w.queue_redraw()
		if key=="breach":
			var obj:Dictionary=w.destruction.objects["house:archive"]
			_require(obj.structure.breached() and obj.hp>0.0,"only middle of archive open")
			obj.hp=obj.max_hp
			obj.structure.restore(obj.hp)
			w.destruction._sync_visual(obj)
		if key=="atlas": game.journal.close()
	var schedule:=FileAccess.open(folder+"frames.csv",FileAccess.WRITE)
	_require(schedule!=null,"write audio frame schedule")
	if schedule!=null:
		schedule.store_string("section,frame,draw\n"+"\n".join(draw_frames)+"\n")
		schedule.close()
	await process_frame
	print("DEPTH REEL checked=",checked," failures=",failed)
	quit(0 if failed.is_empty() else 1)

func _forest_lane() -> Vector2:
	var best:=-1
	var at:=Vector2.ZERO
	for y in range(120,153):
		for x in range(103,144):
			var value:=0
			for i in 18:
				if w.tile_at(x+i,y) not in [GameData.T_FLOWER,GameData.T_GRASS,GameData.T_DIRT] or w.blocks.walk_height(Vector2i(x+i,y))!=0:
					value=-1
					break
				for offset:int in [-4,-3,-2,-1,1,2,3,4]:
					if w.tile_at(x+i,y+offset)==GameData.T_TREE: value+=3 if offset in [1,2] else 1
			if value<=best: continue
			var origin:=TerrainLayers.center(Vector2i(x,y))
			for dx in range(0,529,6):
				if w.collides(origin.x+dx,origin.y,p.radius):
					value=-1
					break
			if value>best:
				best=value
				at=origin
	_require(best>0,"find a forest path")
	return at

func _gate_lane() -> Vector2:
	# 从中线向两侧查找可供人物穿过的山道，不能从门前的实心岩石上起步。
	var base:=Vector2(World.LANDMARKS[0].pos)*32
	for spread in range(0,23,2):
		for side in [1,-1]:
			var a:=base+Vector2(spread*side,90)
			var free:=true
			var prev:=TerrainLayers.cell_at(a)
			for dy in range(0,165,2):
				var to:=a+Vector2.UP*dy
				var cell:=TerrainLayers.cell_at(to)
				if w.collides(to.x,to.y,p.radius) or not w.blocks.can_cross(prev,cell):
					free=false
					break
				prev=cell
			if free: return a
	_require(false,"walkable center of the mountain gate")
	return base+Vector2(0,78)

func _arena(lane:Vector2) -> Vector2:
	# 在实地林缘找一条完整射线，不把居民或前一段的受损建筑当作靶子。
	for offset in [Vector2(160,-96),Vector2(128,-128),Vector2(96,-160),Vector2(160,-192),Vector2(64,-224),Vector2(32,-32),Vector2(64,0)]:
		var a:Vector2=lane+offset
		if w.collides(a.x,a.y,p.radius): continue
		var ok:=true
		for y in range(-90,64,10):
			if not w.attack_trace(a,a+Vector2(260,y),8).is_empty():
				ok=false
				break
		if not ok: continue
		for actor in game.active_npcs()+game.active_enemies():
			if Rect2(a-Vector2(64,131),Vector2(523,262)).has_point(actor.position):
				ok=false
				break
		if ok: return a
	_require(false,"empty clearing with an unobstructed firing line")
	return lane+Vector2(160,-96)

func _clock(hour:float) -> void:
	game.timeline.dawn=hour*60./MountainJourney.MINUTES_PER_SECOND-game.timeline.clock
	game.timeline.sync_clock()

func _stage(key:String,lane:Vector2,stage:Vector2) -> void:
	game.streams.stop(game,false)
	vfx.reset()
	p.skill_slots.fill("")
	p.utility_gu.cooldowns.clear()
	p.rank=4
	p.aperture.stage=2
	p.yuan=44
	p.atk_cd=0.
	p.dir=0.
	game.logs.clear()
	game.zone_banner_time=0
	game.shake=0.
	game.low_quality=false
	var zoom:=1.43
	start=Vector2(506,1030)
	base_hour=8.
	camera_bias=Vector2(0,-26)
	match key:
		"grove":
			start=lane
			base_hour=8.38
			camera_bias=Vector2(81,-30)
			zoom=1.66
		"gate":
			start=_gate_lane()
			camera_bias=Vector2(0,-42)
			p.dir=-PI*0.5
			base_hour=8.4
			zoom=1.68
		"ridge":
			# 从西南麓步行到山腰，前 90 帧的位移也要经过实地碰撞。
			start=Vector2(1008,1132)
			p.dir=-PI*0.25
			base_hour=8.02
			zoom=1.40
			camera_bias=Vector2(0,-116)
		"village":
			base_hour=6.85
			zoom=1.28
		"market":
			start=TerrainLayers.center(FiveRegions.destination("c_dijun")+Vector2i.DOWN)
			zoom=1.29
			base_hour=17.8
		"breach":
			start=World.HOUSE_DATA[3].pos+Vector2(0,54)
			camera_bias=Vector2(0,-75)
			zoom=1.72
			p.dir=-PI*0.5
			base_hour=22.0
		"guard","fire","water":
			start=stage
			camera_bias=Vector2(80 if key=="guard" else 92,-18)
			zoom=1.75
			base_hour=21.1 if key!="water" else 17.6
	game.change_layer(0,start,false)
	if key in ["guard","fire","water"]:
		_require(not w.collides(start.x,start.y,p.radius),"combat footing")
	p.position=start
	p._last_position=p.position
	_clock(base_hour)
	_require(game.weather.preview(game,"clear"),"clear "+key)
	game.set_camera_zoom(zoom)
	game._snap_camera()
	game.camera.position_smoothing_enabled=false
	game.camera.position=p.position+camera_bias
	game.camera.force_update_scroll()
	game._update_night(0)
	game.fog.reveal(p.position,game.fog.radius_world())
	game.fx._process(0)
	p._process(0)
	for i in 8: await process_frame
	if key=="atlas":
		game.open_journal("map")
		await test.click(game.minimap_ui.nav_buttons.world)
		for i in 6: await process_frame

func _map(f:int) -> void:
	var ui=game.minimap_ui
	if f==63:
		if args.has("baseline"):
			if ui.world_atlas.painted: await test.click(ui.art_button)
		else:
			await test.pointer(ui.territories.south.get_global_rect().get_center(),MOUSE_BUTTON_LEFT)
	if f==126:
		var query:LineEdit=ui.world_directory.search
		query.text="商量山"
		query.text_changed.emit(query.text)
	if f==159:
		for pin in ui.world_atlas.hit_points:
			if pin.site.id=="shangliang":
				await test.pointer(ui.world_atlas.global_position+pin.at,MOUSE_BUTTON_LEFT)
				break
	if f==232:
		await test.click(ui.art_button)
	if f==271 and not args.has("baseline"):
		_require(ui.world_atlas.chosen.get("id","")=="shangliang","painted to field selection")

func _play(key:String,f:int,t:float) -> void:
	var h:=base_hour+f*DT*MountainJourney.MINUTES_PER_SECOND/60.0
	var settle:=smoothstep(0.,1.,t)
	if key=="village": h=lerpf(6.85,21.62,settle)
	elif key=="market": h=lerpf(17.8,22.4,settle)
	elif key=="ridge": h=lerpf(8.02,17.68,smoothstep(0.,0.56,t))
	_clock(h)
	if key in ["village","market"]: game.population.tick(DT)
	if key=="grove":
		var speed:=153.*smoothstep(0.,0.073,t)*(1.-smoothstep(0.87,0.99,t))
		w.move_body(p,speed*DT,0,p.radius)
	elif key=="gate":
		var speed:=79.*smoothstep(0.,0.18,t)*(1.-smoothstep(0.71,0.94,t))
		w.move_body(p,0,-speed*DT,p.radius)
	elif key=="ridge":
		if f<=90:
			var step:=144.*(smoothstep(0.,90.,f)-smoothstep(0.,90.,f-1))
			w.move_body(p,step,-step,p.radius)
		if f==90:
			_require(p.position.distance_to(Vector2(1152,988))<0.1 and w.blocks.walk_height(TerrainLayers.cell_at(p.position))>2,"walk up the slope from level ground")
		if f in [94,128,162]:
			p.dir=(Vector2(1136,944)-p.position).angle()
			p.animation.play("strike",p.dir,0.43)
		if f in [101,135,169]:
			var result:Dictionary=game.hit_terrain(Vector2i(35,29),50.,Vector2.from_angle(p.dir),true,false)
			_require(result.get("destroyed",false)==(f==169),"three lateral strikes")
	elif key=="breach":
		if f==8:
			vfx.aim_point=p.position+Vector2.UP*140
			vfx.cast("little_light",1)
		if f==63: p.animation.play("strike",-PI*0.5,0.44)
		if f==70:
			var hits:Array=game.strike_world(p.position,62,830.,"none",Vector2.UP,0.85,false,"house:archive",false)
			_require(not hits.is_empty() and hits[0].breach,"archive breach")
		if f>114 and f<=151:
			p.dir=0.
			w.move_body(p,1.18,0,p.radius)
	elif key=="guard":
		vfx.aim_point=p.position+Vector2(255,-3)
		if f==5: vfx.cast("jade_skin")
		if f==28: vfx.cast("little_light",1)
		if f==40: _require(game.fx.gu.snapshot(game).get("guard","")=="jade_skin","active shield")
		if f in [52,102,154]:
			p.iframes=0.
			game.damage_player(9.)
		if f in [73,132,185]:
			vfx.aim_point=p.position+Vector2(220,[-10.,-70.,48.][[73,132,185].find(f)])
			vfx.cast("moon_blade",2)
			_require(not game.projectiles.is_empty(),"live crescent "+str(f))
		if f==216:
			p.iframes=0.
			p.yuan=0.
			game.damage_player(9.)
	elif key=="fire" or key=="water":
		var id:="stream_gu" if key=="water" else "sun_ember_scarab"
		if f==6:
			p.skill_slots[0]=vfx.instances[id].id
			vfx.instances[id].cast_left=0
			game.streams.press(game,0)
		if f==52: _require(game.streams.hero!=null,"active "+id)
		if f==int(SECTIONS[key])-21: game.streams.release(game,0)
		var aim:=p.position+Vector2(250,-15.+sin(f*0.052)*74.)
		game.streams.tick(game,DT,aim)
		if f==94 and game.streams.hero!=null:
			_require(game.streams.hero.start.distance_to(game.streams.hero.tip)>140.0,"long jet "+key)
	game._update_projectiles(DT)
	game._update_owned_gu(DT)
	p.iframes=maxf(0.,p.iframes-DT)
	p._process(DT)
	game.fx._process(DT)
	game._update_camera(DT)
	var shift:=camera_bias
	if key=="ridge": shift.x=lerpf(-72.,66.,settle)
	elif key=="market": shift.x=lerpf(-45.,46.,settle)
	elif key=="village": shift.y=lerpf(34.,-51.,settle)
	game.camera.position=p.position+shift
	game.camera.force_update_scroll()
	game._update_night(DT)
