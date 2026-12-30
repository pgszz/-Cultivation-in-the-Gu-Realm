extends RefCounted

const J:=preload("res://scripts/world/MountainJourney.gd")
const D:=preload("res://scripts/data/WeatherData.gd")
var test:=CanonTests.new()
var game:Node
var p:Player
var weather:WeatherSystem
var commands:DevCommands
var panel:PlayerHUD
var page:WeatherUI
var start_pos:=Vector2(512,1040)
var natural_save:=""

func run(main:Node) -> void:
	game=main
	test.game=main
	game.set_process(false)
	game.start_game()
	p=game.player
	weather=game.weather
	commands=game.dev_console.commands
	panel=game.hud.player_panel
	page=game.journal.pages.journey.weather_page
	test.expect(game.running and p.rank==0 and weather.period=="早晨" and weather.kind=="clear","fresh mortal starts in a clear morning")
	_clock()
	game.change_layer(0,start_pos,false)
	game.logs.clear()
	await _calendar()
	await _forecast_ui()
	_persistence()
	await test.key(KEY_F12)
	test.expect(game.dev_console.is_open(),"F12 initializes the sandbox tools")
	test.expect(not commands.run("weather 大雨").ok and not commands.run("time 23:45").ok,"read-only console cannot edit time or weather")
	test.expect(commands.run("sandbox").ok,"start sandbox")
	await test.key(KEY_ESCAPE)
	test.expect(not game.paused and game.in_debug_sandbox(),"close console after checkpoint")
	natural_save=FileAccess.get_file_as_string(game.SAVE_PATH)
	_audio()
	await _conditions()
	await _surface()
	await _shelter()
	await _sea()
	test.expect(game.save_game() and FileAccess.get_file_as_string(game.SAVE_PATH)==natural_save,"preview and weather tests do not write through the sandbox")
	print("WEATHERTEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	game.get_tree().quit(0 if test.failures.is_empty() else 1)

func _clock() -> void:
	var t:MountainJourney=game.timeline
	for pair in [[0,"深夜"],[359,"深夜"],[360,"早晨"],[659,"早晨"],[660,"中午"],[1019,"中午"],[1020,"傍晚"],[1319,"傍晚"],[1320,"深夜"],[1439,"深夜"],[1440,"深夜"]]:
		test.expect(J.period(float(pair[0])/8)==pair[1],"day period at minute "+str(pair[0]))
	test.expect(J.calendar(180.0*30,0)=="1年02月01日  00:00" and J.calendar(180.0*360,0)=="2年01月01日  00:00","month and year rollover")
	test.expect(J.season(90*180)=="夏" and J.season(180*180)=="秋" and J.season(270*180)=="冬" and J.season(360*180)=="春","season rollover")
	test.expect(not J.village_awake(359.9) and J.village_awake(360) and J.village_awake(1079.9) and not J.village_awake(1080),"six to eighteen village hours")
	game._process(0.125)
	test.expect(weather.now==60.125 and game.day_time==weather.now and game.population.day_clock==481 and t.date_at(t.clock).ends_with("08:01"),"live frame synchronizes villagers daylight and calendar")
	game.toggle_pause(true)
	game._process(23.75)
	test.expect(weather.now==60.125 and t.clock==0.125,"pause freezes calendar")
	game.toggle_pause(false)
	p.dead=true
	game._process(1.0)
	test.expect(t.clock==0.125,"death freezes calendar")
	p.dead=false
	game.running=false
	game._process(1.0)
	test.expect(t.clock==0.125,"roster freezes calendar")
	game.running=true
	var predicted:=weather.next_kind
	t.tick(29.875)
	test.expect(t.clock==30 and game.population.day_clock==720 and weather.period=="中午" and weather.kind==predicted and weather.remaining()==D.SLOT,"forecast becomes weather on a large step to noon")
	t.dawn=J.DAY-30.125
	t.sync_clock()
	test.expect(game.population.day_clock==1439,"last minute of day")
	t.tick(0.125)
	test.expect(t.date_at(t.clock)=="1年01月02日  00:00" and weather.period=="深夜" and game.population.day_clock==0,"midnight wraps once")
	t.dawn=J.START
	t.sync_clock()

func _calendar() -> void:
	var all:Dictionary={}
	var restricted:=true
	for area:String in D.REGIONS:
		var seen:Dictionary={}
		for index in 2160:
			var id:=D.at_slot(area,index,44130)
			seen[id]=true
			all[id]=true
			if id=="tsunami" and area!="east" or id=="sandstorm" and area!="west" or id=="blizzard" and area!="north" or id=="toxic" and area!="south": restricted=false
			if id=="heat" and index%6 not in [3,4]: restricted=false
		test.expect(seen.size()>=6 and seen.has("clear"),"variety over a year in "+area)
		print("WEATHER ",area," ",seen.keys())
	test.expect(restricted and all.size()==16 and D.TYPES.keys().all(func(id):return all.has(id)),"all sixteen occur naturally with regional and hour limits")
	var one:=WeatherSystem.new()
	var two:=WeatherSystem.new()
	one.reset("a")
	two.reset("b")
	var different:=false
	for n in 24:
		var a:=D.at_slot("north",n,one.world_seed)
		if a!=D.at_slot("north",n,two.world_seed): different=true
		test.expect(a==D.at_slot("north",n,one.world_seed),"repeatable north slot "+str(n))
	test.expect(different,"independent characters get different weather")
	var t:MountainJourney=game.timeline
	# 取本角色的下一场恶劣天气，只移动取样点，保留纪事。
	var next:=3
	while next<2160 and not D.TYPES[D.at_slot(weather.region,next,weather.world_seed)].get("danger",false): next+=1
	var original:=t.clock
	t.clock=next*D.SLOT-8.125-t.dawn
	t.sync_clock()
	test.expect(weather.warning()=="","no premature warning")
	t.clock+=0.125
	t.sync_clock()
	game._update_night(0)
	var event:=weather.next_kind
	test.expect(not weather.warning().is_empty() and weather.warning().contains(D.TYPES[event].name),"eight-second warning agrees with regional forecast")
	await _shot("warning")
	test.expect(panel.weather_notice.is_visible_in_tree() and panel.weather_notice.text.contains(weather.warning()),"warning visible on the travelling HUD")
	t.clock+=8
	t.sync_clock()
	panel.refresh()
	test.expect(weather.kind==event and weather.warning()=="","warning expires at the advertised boundary")
	test.expect(panel.weather_notice.text==D.TYPES[event].alert,"warning gives way to local effects")
	t.clock=original
	var saved_dawn:=t.dawn
	var poison:=3
	while poison<4320 and D.at_slot("south",poison,weather.world_seed)!="toxic": poison+=1
	test.expect(poison<4320,"find a natural poison shower")
	t.dawn=poison*D.SLOT-t.clock-0.125
	t.sync_clock()
	p.hp=p.max_hp
	p.gu_effects.stamina=12.0
	game._process(0.5)
	test.expect(weather.kind=="toxic" and is_equal_approx(p.hp,p.max_hp-0.6*0.375),"only time spent in toxic rain reduces HP across a slot")
	test.expect(is_equal_approx(p.gu_effects.stamina,14.5) and t.clock==original+0.5,"split stamina rate and advance time only once")
	p.hp=p.max_hp
	p.gu_effects.stamina=100.0
	p.status.wet=0.0
	t.dawn=saved_dawn
	t.clock=original
	t.sync_clock()
	game._update_night(0)

func _shot(label:String) -> void:
	panel.refresh()
	game.fog._process(0)
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var view:Viewport=game.get_viewport()
	var pic:=view.get_texture().get_image()
	test.expect(pic.save_png("res://shot_weather_"+label+".png")==OK,"window capture "+label)
	if panel.is_visible_in_tree():
		test.expect(view.get_visible_rect().encloses(panel.get_global_rect()) and panel.size.x<=351,"HUD stays compact "+label)
		test.expect(panel.weather_button.text.contains(weather.title()) and panel.weather_button.text.contains(weather.period),"HUD period and weather "+label)
		test.expect(panel.time_label.text==game.timeline.date_at(game.timeline.clock).right(5) and panel.time_label.get_global_rect().end.x<=panel.weather_button.get_global_rect().position.x,"whole minute visible "+label)

func _forecast_ui() -> void:
	var t:MountainJourney=game.timeline
	var initial:=t.clock
	await test.key(KEY_T)
	test.expect(game.paused and page.is_visible_in_tree() and game.journal.active_page=="journey","T opens world forecast")
	game._process(65.0)
	test.expect(t.clock==initial and weather.now==game.day_time,"browsing forecasts never advances time")
	for texture:Texture2D in [WeatherIcon.SUN,WeatherIcon.MOON,WeatherIcon.CLOUD,WeatherIcon.DAY_CLOUD,WeatherIcon.NIGHT_CLOUD,WeatherIcon.FLAKE,WeatherIcon.BOLT,WeatherIcon.WIND,WeatherIcon.WAVES]:
		test.expect(texture.get_size()==Vector2(24,24) and texture.get_image().get_used_rect().has_area(),"imported pixel symbol "+texture.resource_path)
	await _shot("forecast")
	var rect:Rect2=game.journal.panel.get_global_rect()
	for area:String in D.REGIONS:
		for i in WeatherUI.COLUMNS:
			var cell:Dictionary=page.cells[area][i]
			test.expect(rect.encloses(cell.button.get_global_rect()) and cell.label.text==D.TYPES[weather.forecast(area,i)].name,"forecast cell "+area+str(i))
			test.expect(cell.button.get_global_rect().encloses(cell.icon.get_global_rect()) and cell.icon.kind==weather.forecast(area,i) and cell.icon.mouse_filter==Control.MOUSE_FILTER_IGNORE,"icon does not intercept click "+area+str(i))
	await test.click(page.cells.east[4].button)
	test.expect(page.timing.text.contains("东海") and page.timing.text.contains("明日") and page.detail_name.text==D.TYPES[weather.forecast("east",4)].name and page.clock.absolute==weather.now,"preview a future time without changing the clock")
	await test.click(page.return_button)
	test.expect(not page.visible and game.journal.pages.journey.layout.visible,"back to journal")
	await test.click(game.journal.pages.journey.weather_button)
	test.expect(page.is_visible_in_tree(),"world page weather entry")
	await test.key(KEY_L)
	test.expect(game.paused and not page.visible and game.journal.pages.journey.layout.visible,"L returns to the chronicle")
	await test.key(KEY_ESCAPE)
	await test.click(panel.weather_button)
	test.expect(page.is_visible_in_tree() and game.paused and not game._world_attack_held,"HUD opens forecast without attacking")
	await test.key(KEY_T)
	test.expect(not game.paused and not game.journal.visible,"T resumes")
	await test.key(KEY_F1)
	panel.refresh()
	test.expect(panel.weather_button.is_visible_in_tree() and not panel.vitals.visible,"weather survives compact HUD")
	await test.key(KEY_F1)
	var old_dawn:=t.dawn
	t.dawn=J.DAY-0.125-t.clock
	t.sync_clock()
	game._update_night(0)
	await test.key(KEY_T)
	await _shot("midnight")
	test.expect(page.current.text.contains("23:59") and page.headers[1].text=="明日 00:00" and page.headers[4].text=="明日 12:00","next-day forecast at midnight")
	test.expect(page.cells.south[0].icon.moon and page.cells.south[2].icon.moon and not page.cells.south[3].icon.moon,"forecast sun and moon at 23:59 04:00 and 08:00")
	await test.key(KEY_ESCAPE)
	t.dawn=old_dawn
	t.sync_clock()
	game._update_night(0)

func _persistence() -> void:
	var kinds:=PackedStringArray()
	for area:String in D.REGIONS:
		for i in 5: kinds.append(weather.forecast(area,i))
	test.expect(game.save_game(),"save natural weather")
	var raw:Dictionary=game.character_saves.load_character(game.character_id)
	var before:=weather.now
	game.timeline.tick(2.0)
	test.expect(game._load_save() and weather.now==before,"restore same calendar from disk")
	var first:=0
	for area:String in D.REGIONS:
		for i in 5:
			test.expect(kinds[first]==weather.forecast(area,i),"forecast survives reload "+area+str(i))
			first+=1
	var legacy:=raw.duplicate(true)
	legacy.erase("timeline")
	legacy.day_time=192.5
	test.expect(game._load_save(legacy) and weather.period=="深夜" and weather.now==12.5 and game.population.day_clock==100,"legacy time fallback")
	test.expect(game._load_save(raw),"restore baseline")

func _command(line:String) -> void:
	var result:=commands.run(line)
	test.expect(result.ok,line+" "+str(result.text))

func _audio() -> void:
	var sound:WeatherAudio=game.weather_audio
	test.expect(sound.channels.size()==WeatherAudio.TRACKS.size(),"every weather sound has a player")
	if sound.channels.is_empty(): return
	var bus:=AudioServer.get_bus_index("SFX")
	test.expect(bus>=0,"existing SFX bus")
	for channel in sound.channels:
		var loop:AudioStreamWAV=channel.stream
		var data:=loop.data
		var total:=0.0
		for i in range(0,data.size(),64):
			total+=absi(data.decode_s16(i))
		test.expect(channel.bus=="SFX" and loop.loop_mode==AudioStreamWAV.LOOP_FORWARD and loop.loop_end*2==data.size() and total>10000 and data.decode_s16(0)==0 and data.decode_s16(data.size()-2)==0,"non-silent loop with quiet edges "+channel.name)
	_command("time 12:06")
	_command("weather 暴风雨")
	sound._process(1)
	test.expect(sound.channels[0].playing and sound.channels[1].playing and sound.channels[4].playing and not sound.channels[3].playing,"wind, rain and delayed thunder")
	game.toggle_pause(true)
	sound._process(1)
	test.expect(sound.channels[1].stream_paused,"pause freezes weather sound")
	game.toggle_pause(false)
	sound._process(1)
	test.expect(sound.channels[1].playing and not sound.channels[1].stream_paused,"weather resumes with game")
	var prefs:GameSettings=game.settings_ui.preferences
	var volume:float=prefs.volumes.SFX
	prefs.volumes.SFX=0.0
	prefs.apply_audio()
	test.expect(AudioServer.is_bus_mute(bus) and sound.channels[1].bus=="SFX","existing sound slider mutes rain")
	prefs.volumes.SFX=volume
	prefs.apply_audio()
	_command("weather 冰雹")
	sound._process(1)
	test.expect(sound.channels[2].playing and not sound.channels[4].playing,"hail replaces thunder")
	_command("time 深夜")
	_command("weather 晴")
	sound._process(1)
	test.expect(sound.channels[3].playing and not sound.channels[0].playing,"insects after a clear nightfall")
	_command("time 中")
	sound._process(1)
	test.expect(sound.channels.all(func(track): return not track.playing),"clear noon fades every channel")
	_command("weather auto")

func _conditions() -> void:
	var t:MountainJourney=game.timeline
	var w:World=game.world
	var env:=w.environment
	var baseline:=t.clock
	for invalid in ["time 25:30","time 21:60","time 12:-0","time 9:30","weather 海啸","weather other"]:
		test.expect(not commands.run(invalid).ok,"reject "+invalid)
	game.set_camera_zoom(1.18)
	game._snap_camera()
	p.gu_effects.stamina=100
	_command("weather 晴")
	for pair in [["早","早晨"],["中","中午"],["晚","傍晚"],["深夜","深夜"]]:
		_command("time "+String(pair[0]))
		test.expect(t.clock==baseline and weather.period==pair[1] and game.day_time==t.clock+t.dawn,"sandbox time leaves chronicle unchanged "+str(pair[0]))
		await _shot(["morning","noon","dusk","night"][J.PERIODS.find(pair[1])])
	test.expect(is_equal_approx(game.fog.radius_world(),430.0*0.82),"night narrows real sight")
	_command("time 12:00")
	for id:String in D.TYPES:
		if id in ["tsunami","clear"]: continue
		if id in ["flurries","snow","blizzard"]:
			_command("goto yueya")
		elif id in ["sandstorm","heat"]:
			_command("goto w_han")
		else: game.change_layer(0,start_pos,false)
		_command("weather "+String(D.TYPES[id].name))
		game.logs.clear()
		var spec:Dictionary=D.TYPES[id]
		test.expect(weather.kind==id and weather.exposed(),"active "+id)
		var factors:Array=PlayerStatus.movement(game,Vector2.RIGHT).factors
		if spec.has("pace"): test.expect(factors.has([spec.name,spec.pace]),"movement source "+id)
		var radius:float=game.fog.radius_world()
		test.expect(is_equal_approx(radius,FogOfWar.BASE_RADIUS*spec.get("sight",1.0)) and not game.fog.can_see(p.position+Vector2(radius+1,0)),"real fog range "+id)
		var snap:=PlayerStatus.snapshot(game)
		test.expect(snap.attributes[4].value==radius and (radius==430 or not snap.attributes[4].sources.is_empty()),"C page shares sight "+id)
		p.gu_effects.stamina=32
		p.gu_effects.tick(1.0,p,game.get_node("/root/Gus"))
		test.expect(p.gu_effects.stamina==32+float(spec.get("recovery",8)),"actual stamina change "+id)
		await _shot(id)
	game.change_layer(0,start_pos,false)
	_command("weather 暴风雨")
	_command("time 12:02")
	await _shot("lightning")
	test.expect(game.weather_view._flash>0.8,"lightning precedes its thunder")
	_command("time 12:00")
	_command("weather 浓雾")
	p.utility_gu.active.vision={"id":"fixture","template":"night_firefly","left":12.0}
	p.body.apply_hit("eye_l",100)
	test.expect(is_equal_approx(game.fog.radius_world(),610.0*0.5*0.6),"fog compounds with vision Gu and one eye")
	p.utility_gu.active.clear()
	p.body.reset_full()
	_command("weather 热")
	p.status.wet=4
	weather.apply(game,1.0)
	p.tick_status(1.0,game)
	test.expect(p.status.wet==2.0,"heat dries wetness twice as fast")
	_command("weather 冰雹")
	p.gu_effects.stamina=1.0
	p.gu_effects.tick(1.0,p,game.get_node("/root/Gus"))
	test.expect(p.gu_effects.stamina==0,"hail cannot make stamina negative")
	_command("weather 晴")
	var tile:=TerrainLayers.cell_at(GameData.BONFIRE)
	var obstacle:={"id":"bonfire"}
	env.react_cell(game,tile,{"gu_id":"ember_moth"},obstacle)
	test.expect(env.state(tile,0).get("burn",0)>0 and weather.flame_lit(w,GameData.BONFIRE),"light a genuine dry fire")
	_command("weather 大雨")
	p.status.burn=3.0
	p.status.wet=0.0
	var hp:=p.hp
	game._process(0.125)
	test.expect(p.status.burn==0 and p.status.wet>0 and p.hp==hp and env.state(tile,0).get("burn",0)==0,"rain extinguishes player and terrain before burn ticks")
	test.expect(not weather.flame_lit(w,GameData.BONFIRE) and not weather.flame_lit(w,GameData.FURNACE),"no decorative outdoor flames during rain")
	env.react_cell(game,tile,{"gu_id":"ember_moth"},obstacle)
	test.expect(env.state(tile,0).get("burn",0)==0,"no reignition in rain")
	var target:Enemy=game.enemies[0]
	target.status.burn=3.0
	target.status.wet=0.0
	env.react_actor(game,target,{"gu_id":"frost_midge"})
	test.expect(target.status.burn==0 and target.status.frozen==2.0,"rain sets up frost on a creature")
	env.react_actor(game,game.npc,{"gu_id":"frost_midge"})
	test.expect(p.utility_gu.person_status[game.npc.resident_id].frozen==2.0,"rain sets up frost on a person")
	_command("weather 毒雨")
	p.hp=80
	game._process(0.25)
	test.expect(is_equal_approx(p.hp,79.85),"poison rain applies exactly once and prevents passive HP regeneration")
	p.hp=25.1
	weather.apply(game,1.0)
	test.expect(p.hp==25,"toxic rain is nonlethal")
	p.hp=12.0
	weather.apply(game,1.0)
	test.expect(p.hp==12,"toxic rain cannot heal a wounded player")
	p.hp=100
	_command("weather 暴风雨")
	await test.key(KEY_F2)
	game._update_night(0)
	var pace:=weather.pace_factor()
	await _shot("storm_low")
	await test.key(KEY_F2)
	test.expect(pace==weather.pace_factor() and weather.kind=="storm","F2 is presentation only")
	_command("weather auto")
	test.expect(weather.kind==D.at_slot(weather.region,weather.slot,game.character_id.hash()),"automatic forecast resumes")

func _surface() -> void:
	var t:MountainJourney=game.timeline
	var w:World=game.world
	var view:WeatherView=game.weather_view
	var film:WeatherSurface=view.surface
	var old:=t.dawn
	game.reaction_events.clear()
	game.fx.clear_transients()
	game.logs.clear()
	p.status.wet=0.0
	p.gu_effects.stamina=100.0
	var boundary:=4
	while boundary<2160:
		var prior:=D.at_slot("south",boundary-1,weather.world_seed)
		var after:=D.at_slot("south",boundary,weather.world_seed)
		if prior in ["storm","rain"] and after in ["clear","clouds","overcast","wind","fog"]: break
		boundary+=1
	test.expect(boundary<2160,"locate natural downpour ending")
	t.dawn=boundary*D.SLOT-t.clock-0.25
	t.sync_clock()
	game._update_night(0)
	var high:=weather.ground_cover()
	test.expect(high.x>=0.85 and high.y==0 and film.visible and not view._rain_batches.is_empty(),"mature wet ground and visible rainfall")
	var pool:=Vector2.INF
	for i in 720:
		var dest:=start_pos+Vector2.from_angle(i*0.638)*(20+0.23*i)
		if film.pooled_at(dest) and not w.collides(dest.x,dest.y,p.radius):
			pool=dest
			break
	test.expect(pool.is_finite(),"walkable puddle inside sight")
	if pool.is_finite():
		var cursor:=p.position
		var shore:=pool+Vector2(16,0)
		p.position=shore
		film.refresh(0)
		p.position=pool
		film.refresh(0.05)
		test.expect(film._steps.size()==1 and film.pooled_at(pool),"stepping into a pool makes one world-anchored ring")
		film.impact(pool,0.25)
		test.expect(not film._ripples.is_empty() and not film._splashes.is_empty(),"raindrop hits the same puddle mask as a foot")
		var count:=film._ripples.size()
		film.impact(pool+Vector2(10000,0),0.25)
		test.expect(film._ripples.size()==count,"no impacts outside real sight")
		p.position=cursor
		game._snap_camera()
		test.expect(film.pooled_at(pool) and film._steps.is_empty(),"camera reset preserves world depth and clears transient rings")
	t.dawn+=0.25
	t.sync_clock()
	game._update_night(0.01)
	test.expect(not weather.rainy() and high.is_equal_approx(weather.ground_cover()),"surface stays wet at the first dry instant")
	t.dawn+=4.0
	t.sync_clock()
	game._update_night(4.0)
	test.expect(view._rain_batches.is_empty() and film.visible and film.cover.x>0.0 and film.cover.x<high.x,"residual water recedes after last visible rain")
	var resumed:=WeatherSystem.new()
	resumed.reset(game.character_id)
	resumed.sync(game)
	test.expect(resumed.ground_cover()==film.cover,"calendar alone restores residual water at the same instant")
	await _shot("after_rain")
	t.dawn+=20.0
	t.sync_clock()
	game._update_night(20.0)
	test.expect(film.cover==Vector2.ZERO and not film.visible,"surface dries within one slot")
	t.dawn=old
	t.sync_clock()
	_command("weather 暴风雪")
	test.expect(film.visible and film.cover==Vector2(0,1) and not film.pooled_at(p.position),"snow layer has no liquid footsteps")
	_command("weather auto")

func _shelter() -> void:
	_command("weather 毒雨")
	var before:=weather.now
	game.weather_audio._process(1)
	game.enter_house(J.house("home"))
	game.weather_audio._process(1)
	test.expect(game.weather_audio.channels.all(func(track): return not track.playing),"shelter fades weather sounds")
	p.status.wet=0
	game._process(0.25)
	test.expect(weather.shelter=="室内" and p.hp==100 and p.status.wet==0 and game.fog.radius_world()==430 and weather.now>before,"room keeps calendar and removes exposure")
	test.expect(not game.weather_view.surface.visible and game.weather_view._rain_batches.is_empty(),"neither sky rain nor wet floor enters a house")
	await _shot("shelter")
	game.exit_house(false)
	game.weather_audio._process(1)
	test.expect(game.weather_audio.channels[1].playing,"rain resumes on exit")
	test.expect(weather.exposed() and weather.toxic(),"immediate exposure at exit")
	for layer in [1,2]:
		game.change_layer(layer,TerrainLayers.STAIRS[0].lower if layer==2 else TerrainLayers.ENTRANCES[0].landing,false)
		before=weather.now
		game._process(0.125)
		test.expect(weather.shelter=="地下" and weather.now>before and game.fog.radius_world()==320 and weather.recovery()==8.0 and p.hp==100,"shelter underground "+str(layer))
	game.change_layer(0,start_pos,false)
	var helper:=AdventureTests.new()
	helper.game=game
	var row:=helper.mountain_row()
	test.expect(not row.is_empty(),"locate natural ridge")
	if not row.is_empty():
		var cell:Vector2i=row[2]
		game.world.blocks.hit(cell,0,1000,true)
		game.change_layer(0,TerrainLayers.center(cell),false)
		test.expect(game.world.blocks.tunnel_at(cell) and weather.shelter=="洞顶" and not weather.rains_at(game.world,cell),"real lateral bore shelters player and floor")
	game.change_layer(0,start_pos,false)
	game.shang_city.enter(true,ShangCityData.ORIGIN+ShangCityData.GATE)
	test.expect(weather.shelter=="商区" and not weather.exposed() and weather.pace_factor()==1.0,"commercial district isolated")
	game.shang_city.leave(false)
	test.expect(weather.shelter=="" and weather.toxic(),"return from commercial district")
	_command("weather auto")

func _sea() -> void:
	var w:World=game.world
	var island:=FiveRegions.destination("e_sail")
	var shore:=Vector2i.MAX
	for x in range(island.x+3,island.x+130):
		if w.tile_at(x,island.y)==GameData.T_WATER and w.tile_at(x-1,island.y)==GameData.T_GRASS:
			shore=Vector2i(x-1,island.y)
			break
	test.expect(shore!=Vector2i.MAX,"find actual shoreline")
	if shore==Vector2i.MAX: return
	var pier:=TerrainLayers.center(shore)
	var sea:=pier+Vector2(32,0)
	game.change_layer(0,pier,false)
	_command("weather 海啸")
	_command("time 深夜")
	test.expect(is_equal_approx(game.fog.radius_world(),430*0.82),"a safe shore still has night vision limits")
	_command("time 12:24")
	test.expect(weather.region=="east" and not weather.exposed() and weather.pace_factor()==1 and not weather.protection().is_empty(),"shore immunity")
	weather.apply(game,0.5)
	test.expect(p.position==pier,"no drift on shore")
	game.change_layer(0,sea,false)
	game.weather_audio._process(1)
	test.expect(game.weather_audio.channels[5].playing and game.weather_audio.levels[5]>0.3,"open-water crest drives surf volume")
	test.expect(weather.at_sea and p.swimming and weather.pace_factor()==0.55,"only vessel takes tsunami penalty")
	w.environment.react_cell(game,shore+Vector2i.RIGHT,{"gu_id":"frost_midge"})
	game.update_water_state(false)
	game._update_night(0)
	weather.apply(game,0.5)
	test.expect(not weather.at_sea and p.position==sea,"ice cancels a surge")
	w.environment.load_data({})
	game.update_water_state(false)
	game._update_night(0)
	_command("time 12:20")
	weather.apply(game,1.0)
	test.expect(not w.sailing_at(p.position) and absf(p.position.x-pier.x)<=16 and not p.swimming,"wave stops immediately on landing")
	game.change_layer(0,sea+Vector2(160,0),false)
	var before:=p.position
	_command("time 12:23")
	game.logs.clear()
	game.reaction_events.clear()
	game.fx.clear_transients()
	await _shot("tsunami")
	_command("time 12:18")
	game._process(0.25)
	var half:=p.position
	for i in 5: game._process(0.25)
	test.expect(half.x<before.x and is_equal_approx(before.x-p.position.x,84.0),"one crest moves a vessel 84 pixels in open water")
	game.change_layer(0,before,false)
	_command("time 12:18")
	for i in 90: game._process(1.0/60.0)
	test.expect(absf(before.x-p.position.x-84.0)<0.12,"wave displacement independent of frame rate")
	_command("weather auto")
