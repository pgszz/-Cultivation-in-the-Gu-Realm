extends RefCounted

var t:=CanonTests.new()
var game:Node
var pop:PopulationSystem
var world:World
var ui:VillageUI
var inv:Inventory
var p:Player
var life:StreetLife
var master:WorldPerson
var pupil:WorldPerson
var tmp:String

func _shot(id:String) -> void:
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	if is_instance_valid(ui) and ui.visible:
		t.expect(game.get_viewport_rect().grow(1).encloses(ui.panel.get_global_rect()),"visible controls "+id)
	t.expect(game.get_viewport().get_texture().get_image().save_png("res://shot_living_"+id+".png")==OK,"window "+id)

func _click(id:String) -> void:
	var button:=ui.actions.find_child(id,true,false) as Button
	t.expect(button!=null and button.is_visible_in_tree() and not button.disabled,"live button "+id)
	if button==null or button.disabled: return
	await game.get_tree().process_frame
	ui.action_scroll.ensure_control_visible(button)
	await game.get_tree().process_frame
	await t.click(button)

func _blocked(on:bool) -> void:
	if on: t.expect(DirAccess.make_dir_recursive_absolute(tmp)==OK,"blocked save fixture")
	else: t.expect(DirAccess.remove_absolute(tmp)==OK,"remove fixture")

func _here(pos:Vector2) -> void:
	p.position=pos
	game.weather.sync(game)
	game.hud.player_panel.refresh()
	game.update_water_state(false)
	game.fog.reveal(pos,game.fog.radius_world())
	pop.set_visible(true)
	game._snap_camera()
	game.logs.clear()
	game.zone_banner_time=0
	world.queue_redraw()
	p.queue_redraw()
	for who in pop.locals:
		if who.visible: who.queue_redraw()

func _people() -> void:
	master=pop.actors[StreetLife.MASTER]
	pupil=pop.actors[StreetLife.PUPIL]
	life=pop.streets

# 日程隔离测试会单独拨动街坊时刻。取景和落盘前走正式历法同步，避免时段与头顶时间不一致。
func _at(minute:float,day:int=0) -> void:
	var target:float=day*MountainJourney.DAY+minute/MountainJourney.MINUTES_PER_SECOND-game.timeline.dawn
	var line:MountainJourney=game.timeline
	while line.stage<9 and target>=line.due(line.stage+1):
		var previous:=line.stage
		line.clock=line.due(line.stage+1)-0.125
		game.paused=false
		line.tick(0.125)
		if previous==line.stage: break
	if line.tide.running():
		game.paused=false
		line.tick(target-line.clock)
	else:
		line.clock=target
		line.sync_clock()
	game.hud.player_panel.refresh()
	t.expect(is_equal_approx(pop.day_clock,minute) and MountainJourney.valid(line.save_data()),"aligned calendar "+str([minute,day]))

func run(main:Node) -> void:
	game=main
	game.set_process(false)
	t.game=game
	var start:StartScreen=game.start_screen
	await t.click(start.create_button)
	var unique:={}
	for key:String in PortraitArt.KEYS:
		var thumb:PaintedPortrait=start.choices[key]
		await t.click(thumb.get_parent())
		t.expect(start.guise==key and thumb.selected and start.walking.likeness==key and start.sketch.texture==PortraitArt.hero(key),"select "+key)
		var art:=PortraitArt.hero(key)
		t.expect(art.atlas.get_size()==Vector2(1024,1536) and art.atlas.get_image().has_mipmaps(),"full portrait with mipmaps "+key)
		t.expect(art.region.grow(1).encloses(PortraitArt.crop(art,0.79,true)),"contained headshot "+key)
		unique[PortraitArt.outfit(key)]=true
		if key=="straw": await _shot("choose")
	t.expect(unique.size()==12 and PortraitArt.safe(null)=="bamboo" and PortraitArt.safe("oops")=="bamboo","unique recipes and legacy default")
	start.name_input.text="临溪"
	await t.click(start.create_confirm)
	await t.click(start.start_button)
	p=game.player
	world=game.world
	pop=game.population
	ui=game.village_ui
	inv=game.get_node("/root/Inv")
	tmp=game.SAVE_PATH+".tmp"
	_people()
	t.expect(p.likeness=="berry" and p.attire==PortraitArt.outfit("berry") and not p.aperture.is_open(),"chosen mortal enters the world")
	var hud:PlayerHUD=game.hud.player_panel
	hud.refresh()
	t.expect(hud.portrait.texture==PortraitArt.hero("berry"),"actual HUD face")
	t.expect(game.save_game() and CharacterSaves.new().load_character(game.character_id).profile.likeness=="berry","persisted choice on disk")
	for key:String in PortraitArt.KEYS:
		p.likeness=key
		p.animation.play("hurt",0.0,0.3)
		p.animation.advance(0.12,false,0.0,0)
		p.queue_redraw()
		await RenderingServer.frame_post_draw
		t.expect(p.animation.action=="hurt","injured pose "+key)
		p.animation.advance(0.3,false,0.0,0)
		hud.refresh()
		t.expect(hud.portrait.texture==PortraitArt.hero(key),"HUD updates "+key)
	t.expect(game._load_save(),"profile reopens")
	_people()
	t.expect(pop.locals.size()==76 and pop.actors.size()==111 and life.stations.size()==76,"fresh neighbours")
	var looks:={}
	var jobs:={}
	var faces:={}
	var voices:={}
	var replies:={}
	var counter_tales:={}
	var silhouettes:={}
	var portraits:Array[AtlasTexture]=[]
	for town:String in StreetFolk.LIST:
		t.expect(StreetFolk.locals(town).size()==4,"four neighbours "+town)
		var local_faces:={}
		for i in 7:
			var id:=StreetFolk.key(town,i)
			var info:=StreetFolk.profile(id)
			var person:Npc=game.residents[id] if i>=4 else pop.actors[id]
			t.expect(person.npc_name==info.name and person.get_appearance()==info.look and NpcAppearance.valid(info.look),"town identity "+id)
			t.expect(not looks.has(info.look),"distinct attire "+id)
			looks[info.look]=id
			var recipe:=CharacterLibrary.parts(info.look)
			var silhouette:=Vector3i(recipe.person,recipe.costume,recipe.headdress)
			t.expect(not local_faces.has(recipe.person) and not silhouettes.has(silhouette),"distinct face on the street and visible clothing in the atlas "+id)
			local_faces[recipe.person]=true
			silhouettes[silhouette]=true
			var face:=PortraitArt.neighbour(person)
			if face!=null:
				t.expect(not faces.has(face),"independent paintings "+id)
				faces[face]=true
			var framed:=PortraitArt.framed(person)
			portraits.append(framed)
			var portrait:=PortraitArt.icon(person)
			t.expect(framed!=null and portrait!=null and portrait.atlas==framed.atlas and framed.region.encloses(portrait.region) and is_equal_approx(portrait.region.size.aspect(),1.0),"own face kept within frame "+id)
			if face==null:
				var town_area:String=TravelSettlements.near_service(town,"tea").region
				t.expect(RegionBanner.strip(town_area).encloses(PortraitArt.scenery(town_area,i,framed.region.size.aspect())) and framed.atlas.get_image().get_pixel(0,0).a>0.98,"painted local landscape behind "+id)
			if i>=4:
				for tale:String in [info.line,CounterVoices.story(info,false),CounterVoices.story(info,true)]:
					t.expect(tale.length()>8 and not counter_tales.has(tale),"specific shopkeeper story "+id)
					counter_tales[tale]=true
				t.expect(NpcConversation.greeting(game,person).contains(info.line),"keeper's own greeting "+id)
				continue
			var f:WorldPerson=pop.actors[info.friend]
			var say:=StreetVoices.noon(person)
			var reply:=StreetVoices.reply(person)
			t.expect(say.length()>4 and not voices.has(say) and reply.length()>6 and not replies.has(reply),"personal meeting and response "+id)
			voices[say]=true
			replies[reply]=true
			t.expect(f.neighbor.friend==id and info.note!="" and NpcSocial.bond(person,f)==info.bond,"local tie "+id)
			t.expect(person.route.size()==6 and person.route_names.size()==6 and person.neighbor.work!="","work on actual street "+id)
			jobs[info.work]=true
	t.expect(looks.size()==133 and faces.size()==20 and jobs.size()==76 and counter_tales.size()==171 and PortraitArt._portraits.size()<=24,"distinct crafts and faces, bounded cache")
	await _portrait_review(portraits)
	portraits.clear()
	await _visiting()
	game.weather._override_region="south"
	game.weather._local_override="clear"
	game.set_camera_zoom(1.75)
	_here(pupil.route[3]+Vector2(0,32))
	game.paused=false
	for j in 65:
		pop.day_clock=450+j*1.6
		game.social_time+=0.2
		pop.tick(0.2)
	_at(553)
	t.expect(StreetGesture.active(master) and StreetGesture.active(pupil),"two weavers at work "+str([master.activity,pupil.activity]))
	t.expect(life.lesson>0 and life.lesson<StreetLife.LESSON_TIME,"lesson in progress "+str(life.lesson))
	for worker in [master,pupil]:
		var spot:Vector2=worker.position+Vector2(0,32)
		t.expect(not world.swimming_at(spot) and not world.collides(spot.x,spot.y,p.radius),"dry approach in front of "+worker.npc_name)
	_here(pupil.position+Vector2(-40,32))
	t.expect(not p.swimming and p.status.wet==0,"workshop visitor stays dry")
	await _shot("work")
	game.inspect_person(pupil)
	await t.click(game.npc_inspect_ui.tabs.study)
	t.expect(game.npc_inspect_ui.study.figure.job_pose and not game.npc_inspect_ui.study.possession.visible,"basket lesson has no delivered goods")
	await _shot("study_pupil")
	await t.click(game.npc_inspect_ui.study.magnify)
	await _shot("study_pupil_close")
	await t.key(KEY_ESCAPE)
	t.expect(not game.npc_inspect_ui.visible and not game.paused,"escape from study")
	_here(pupil.position+Vector2(-6,32))
	await t.key(KEY_E)
	t.expect(ui.visible and ui.portrait.picture.texture==PortraitArt.atlas("neighbors_guyue",1,Vector2i(3,3)),"pupil's own portrait")
	await _click("Talk_life")
	await _shot("apprentice")
	var affinity:=pupil.social.affinity
	_blocked(true)
	var failed:=life.advise(pupil,"soft")
	t.expect(failed.contains("未能保存"),"advice save failure reported")
	t.expect(life.advice=="" and pupil.social.affinity==affinity and StreetLife.last_memory(pupil,["learn"]).is_empty(),"failed advice is rolled back")
	_blocked(false)
	await _click("Basket_soft")
	t.expect(life.advice=="soft" and pupil.social.affinity==affinity+3 and ui.description.text.contains("别告诉"),"pupil remembers player suggestion")
	ui.close()
	var progress:=life.lesson
	pupil.flee_left=3.0
	pupil.attacker_position=pupil.position+Vector2(88,0)
	pop.tick(0.1)
	t.expect(life.lesson==progress and not StreetGesture.active(pupil) and pupil.activity.contains("撤"),"pupil retreats towards teacher")
	pupil.flee_left=0
	pupil.path.clear()
	for j in 120:
		game.social_time+=0.15
		pop.tick(0.15)
	t.expect(life.lesson==StreetLife.LESSON_TIME and life.basket_reply(pupil).contains("听你的") and not StreetLife.last_memory(master,["work"]).is_empty(),"work completed and affects both characters")
	_here(master.position+Vector2(-12,32))
	await t.key(KEY_E)
	await _click("Talk_life")
	t.expect(ui.portrait.picture.texture==PortraitArt.atlas("neighbors_s_trade",5,Vector2i(3,3)) and ui.description.text.contains("牌子"),"master holds his work, mentions apprentice")
	await _shot("master")
	ui.close()
	game.inspect_person(master)
	t.expect(game.npc_inspect_ui.details.text.contains(master.activity) and game.npc_inspect_ui.details.text.contains(master.route_names[master.route_index]) and not game.npc_inspect_ui.details.text.contains("职责    篾匠"),"craftsman shows current work and destination")
	await _shot("inspect")
	game.npc_inspect_ui.close()
	await _daily()
	await _services()
	await _orders()
	await _care()
	await _letters_and_loss()
	await preload("res://tests/KeepsakeTests.gd").run(self)
	print("LIVINGTEST checked=%d failures=%s"%[t.checked,str(t.failures)])
	game.get_tree().quit(0 if t.failures.is_empty() else 1)

# 将各街的四名行人和三位店主放在同一行，能直接检查不同取景的冠帽、肩颈和衣领。
func _portrait_review(frames:Array[AtlasTexture]) -> void:
	var overlay:=CanvasLayer.new()
	overlay.layer=150
	game.add_child(overlay)
	var paper:=ColorRect.new()
	paper.color=Color("09191b")
	overlay.add_child(paper)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var slot:=Vector2(180,238)
	var towns:=StreetFolk.LIST.keys()
	for first in range(0,towns.size(),3):
		for row in mini(3,towns.size()-first):
			var town:String=towns[first+row]
			for i in 7:
				var who:=StreetFolk.profile(StreetFolk.key(town,i))
				var photo:=PaintedPortrait.new()
				photo.texture=frames[(first+row)*7+i]
				photo.size=Vector2(174,206)
				photo.position=Vector2(13,6)+Vector2(i,row)*slot
				paper.add_child(photo)
				var tag:=UIStyle.label(who.name+" · "+who.job,14,UIStyle.INK)
				tag.size=Vector2(slot.x-6,26)
				tag.position=photo.position+Vector2(0,207)
				tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
				paper.add_child(tag)
		await _shot("cast_"+str(first/3))
		for item in paper.get_children(): item.free()
	overlay.free()

func _visiting() -> void:
	var origin:=p.position
	var explored:Array=game.fog.explored_on(0).keys()
	await t.key(KEY_M)
	var map:MiniMapUI=game.minimap_ui
	await t.click(map.nav_buttons.world)
	var dir:=map.world_directory
	var chart:=map.world_atlas
	dir.category.select(WorldDirectory.ALL)
	dir.search.grab_focus()
	await t.key(KEY_C)
	await t.key(KEY_T)
	t.expect(dir.search.has_focus() and game.journal.active_page=="map" and map.mode=="world","typing in the atlas cannot change pages")
	for term in ["篾匠","阿箬"]:
		dir.search.grab_focus()
		dir.search.text=term
		dir.search.text_changed.emit(term)
		await t.key(KEY_ENTER)
		t.expect(chart.chosen.get("id")=="house:road_guyue_post","name or job goes to actual postal counter "+term)
		for id:String in StreetFolk.locals("guyue"):
			t.expect(map.info.text.contains(StreetFolk.profile(id).name),"counter announces "+id)
	dir.search.clear()
	dir.category.select(WorldDirectory.NEIGHBOURS)
	dir.category.item_selected.emit(WorldDirectory.NEIGHBOURS)
	t.expect(dir.folk_doors.size()==133 and chart.matches.size()==57 and dir.summary.text.contains("133 / 133"),"living directory maps all people to the right doors")
	for id:String in dir.folk_doors:
		var data:=StreetFolk.profile(id.trim_prefix("folk:"))
		var door:Dictionary=dir.doors[dir.folk_doors[id]]
		t.expect(data.town==door.house.clan and (door.house.id==data.id if data.resident else door.house.service=="post"),"desk in own district "+id)
	for query in [["西漠 修井匠","road_w_han_post","韩逐砂"],["古月山寨 掌茶人","road_guyue_tea","桂娘"],["阿箬","road_guyue_post","阿箬"]]:
		dir.search.grab_focus()
		dir.search.text=query[0]
		dir.search.text_changed.emit(query[0])
		await t.key(KEY_ENTER)
		t.expect(chart.chosen.get("id")=="house:"+query[1] and map.info.text.contains(query[2]) and map.site_art.visible and map.site_art.texture!=null,"person, name and counter "+query[0])
	await _shot("find")
	dir.search.text="古月山寨"
	dir.search.text_changed.emit(dir.search.text)
	t.expect(dir.summary.text.contains("7 / 133") and chart.matches.size()==3 and chart.chosen.is_empty(),"one street with three counters and seven people")
	await t.click(dir.rows.get_child(1))
	t.expect(chart.chosen.get("visitor")==StreetLife.PUPIL and map.site_mark.text=="标记驿站","selected from street list")
	await _shot("roster")
	await t.click(map.site_mark)
	t.expect(map.mode=="local" and game.waypoint==dir.doors["house:road_guyue_post"].target and game.waypoint_name.contains("山南驿"),"post doorstep instead of private location")
	t.expect(p.position==origin and explored==game.fog.explored_on(0).keys(),"visiting lookup never moves the player or reveals fog")
	game.clear_waypoint(false)
	dir.category.select(WorldDirectory.ALL)
	dir.search.clear()
	await t.key(KEY_ESCAPE)

func _daily() -> void:
	game.paused=false
	_at(695)
	for area:String in WeatherData.REGIONS: game.weather._regional[area]="clear"
	for j in 140:
		game.social_time+=0.2
		if is_instance_valid(game.bubbles.speaker): game.bubbles.speaker.social_tick(0.2)
		pop.day_clock=695+j*1.6
		pop.tick(0.2)
	var visits:=0
	for who in pop.locals:
		if not StreetLife.last_memory(who,["visit"],who.neighbor.friend).is_empty(): visits+=1
		else: t.expect(false,"missed tea "+who.npc_name+str([who.activity,who.position,who.route[2]]))
	t.expect(visits==76,"all pairs can meet during midday "+str(visits))
	var calendar_time:float=game.day_time
	t.expect(StreetServices.news(game,"guyue",0).contains("今天午后"),"day of actual service")
	game.day_time+=MountainJourney.DAY
	t.expect(StreetServices.news(game,"guyue",1).contains("昨天午后"),"a calendar day later without social time")
	game.day_time=calendar_time
	for town:String in StreetFolk.LIST:
		var shopkeeper:Npc=game.residents[StreetFolk.key(town,4)]
		var records:=shopkeeper.social.history.filter(func(e): return e.kind=="served")
		t.expect(not shopkeeper.social.met and records.size()==2,"keeper saw two parties, no encounter with player "+town)
		for guest_index in 4:
			var visitor:WorldPerson=pop.actors[StreetFolk.key(town,guest_index)]
			var remark:=StreetServices.news(game,town,guest_index)
			t.expect(remark.contains(visitor.npc_name) and remark.contains(life.friend_of(visitor).npc_name) and not remark.contains(StreetVoices.noon(visitor)),"public tea visit, no private words "+visitor.resident_id)
	t.expect(master.activity=="和阿箬说话" and pupil.activity=="和林正青说话","two-way tea conversation")
	_at(918)
	_here(master.position+Vector2(12,72))
	t.expect(not world.collides(p.position.x,p.position.y,p.radius),"walkable tea audience")
	for visitor in StreetFolk.locals("guyue"):
		var at:Vector2=pop.actors[visitor].position
		for house:Dictionary in World.HOUSE_DATA:
			t.expect(not Rect2(house.pos-Vector2(93,162),Vector2(186,162)).has_point(at),"no hidden guests "+visitor+" "+house.id)
	game.bubbles=NpcBubbles.new()
	game.bubbles.tick(game,game.active_npcs())
	t.expect(game.bubbles.speaker==master and master.speech==StreetVoices.noon(master) and game.bubbles.answering==pupil,"master opens conversation at tea")
	t.expect(pupil.speech_left==0 and game.hud.player_panel.time_label.text=="15:18","finished work line and correct afternoon time")
	await _shot("tea_meet")
	game.social_time+=6.5
	master.social_tick(6.5)
	game.bubbles.tick(game,game.active_npcs())
	t.expect(game.bubbles.speaker==pupil and pupil.speech==StreetVoices.noon(pupil) and master.speech_left==0,"the other person answers")
	await _shot("tea_reply")
	game.bubbles=NpcBubbles.new()
	game.bubbles.talk_at_tea(game,master,pupil)
	pupil.flee_left=1
	master.social_tick(0.1)
	game.social_time+=6.5
	game.bubbles.tick(game,game.active_npcs())
	t.expect(game.bubbles.answering==null and master.speech_left==0 and game.bubbles.speaker!=pupil,"danger interrupts conversation")
	pupil.flee_left=0
	pupil.speech_left=0
	game.bubbles=NpcBubbles.new()
	game.weather._local_override="hail"
	pop.tick(0.2)
	t.expect(master.route_index==0 and master.activity.contains("避风雨"),"weather changes plans")
	game.weather._local_override="clear"
	pop.day_clock=500
	var shop:Npc=game.residents.road_guyue_atelier
	shop.hostile=true
	pop.tick(0.2)
	t.expect(master.route_index!=3 and master.activity=="改道歇脚","inactive store causes detour")
	shop.hostile=false
	pop.day_clock=1370
	for i in 120: pop.tick(0.2)
	t.expect(master.route_index==0 and master.activity=="归家歇息" and pop.actors.neighbor_guyue_3.activity=="值夜巡街","night rest and watch")
	_at(1370)
	var guest:WorldPerson=pop.actors.neighbor_w_han_0
	_here(guest.position+Vector2(0,38))
	game.talk_to_person(guest)
	t.expect(ui.visible and ui.portrait.fallback.visible,"local attire in lieu of another person's face")
	await _shot("resident")
	ui.close()
	for item in ["neighbor_c_yuanyang_1","neighbor_yueya_0","neighbor_ge_camp_3","neighbor_w_baoyue_1"]:
		var local:WorldPerson=pop.actors[item]
		_here(local.position+Vector2(0,30))
		game.talk_to_person(local)
		t.expect(ui.visible and ui.portrait.fallback.visible and ui.portrait.bust!=null,"portrait outfit "+item)
		await _shot(item)
		ui.close()
	game.set_camera_zoom(1.0)

func _enter(id:String) -> void:
	var house:Dictionary=TravelSettlements.by_id()[id]
	_here(house.pos+Vector2(0,50))
	await t.key(KEY_E)
	t.expect(world.in_interior and game.current_house_id==id,"entered "+id)
	p.position=HouseInterior.ORIGIN+Vector2(144,-36)
	await t.key(KEY_E)
	t.expect(ui.visible and ui.mode==id,"actual counter "+id)

func _leave() -> void:
	ui.close()
	game.exit_house(false)

func _services() -> void:
	var tea:="road_guyue_tea"
	var work:="road_guyue_atelier"
	var post:="road_guyue_post"
	p.gu_effects.stamina=42
	p.gu_effects.strain=37
	var money:=p.crystals
	t.expect(StreetServices.tea(game,tea).contains("柜前") and p.crystals==money,"no remote counter")
	await _enter(tea)
	var holder:Npc=game.residents[tea]
	holder.ensure_possessions()
	var fund:=holder.carried_crystals
	var unserved:=holder.social.save_data(holder)
	_blocked(true)
	t.expect(StreetServices.tea(game,tea).contains("失败") and p.gu_effects.stamina==42 and p.gu_effects.strain==37 and p.crystals==money and holder.carried_crystals==fund,"recover failed tea payment")
	t.expect(holder.social.save_data(holder)==unserved,"rejected payment cannot create acquaintance or preference")
	_blocked(false)
	t.expect(game.person_talk_blocker(holder)!="" and game.person_talk_blocker(holder,true)=="" and PersonExchange.blocker(game,holder)!="","chat over counter distinguishes personal items")
	var spot:=p.position
	p.position=HouseInterior.ORIGIN+Vector2(0,150)
	t.expect(game.person_talk_blocker(holder,true)!="","conversation cannot use the counter from the exit")
	p.position=spot
	await _click("CounterChat")
	t.expect(ui.mode=="conversation" and ui.description.text.contains("矮凳"),"first words at a real counter")
	_blocked(true)
	var before_story:=holder.social.save_data(holder)
	await _click("Talk_life")
	t.expect(not holder.conversation.has("life") and holder.social.save_data(holder)==before_story,"failed story restores social state")
	t.expect(ui.description.text.contains("保存") and ui.description.text.contains("恢复"),"save failure and rollback visible to player")
	_blocked(false)
	await _click("Talk_life")
	t.expect(ui.description.text.contains("孩子") and holder.conversation.has("life"),"why leave the stool there")
	await _shot("keeper")
	await _click("Talk_life")
	t.expect(ui.description.text.contains("半支"),"keeper continues the story")
	await _click("Talk_life")
	t.expect(ui.description.text.contains("孩子") and ui.description.text.contains("半支") and holder.social.affinity==2,"revisit the whole story without a second reward")
	ui.close()
	game.inspect_person(holder)
	var inspector:NpcInspectUI=game.npc_inspect_ui
	t.expect(inspector.visible and not inspector.talk_button.disabled and inspector.context_label.text.contains("隔柜"),"counter chat through an inspected portrait")
	await t.click(inspector.tabs.study)
	t.expect(inspector.study.visible and inspector.study.painting.texture==PortraitArt.framed(holder) and inspector.study.work.text.contains("茶楼") and not inspector.study.figure.job_pose,"keeper has a portrait and a counter, no made up craft")
	await _shot("study_keeper")
	await t.click(inspector.talk_button)
	t.expect(not inspector.visible and ui.visible and ui.mode=="conversation","portrait talk opens the same counter dialogue")
	await _click("Talk_service")
	t.expect(ui.mode==tea,"resume tea service across the counter")
	await _click("Street_tea")
	t.expect(p.gu_effects.stamina==82 and p.gu_effects.strain==17 and p.crystals==money-1 and holder.carried_crystals==fund+1,"tea changes actual state once")
	t.expect(holder.social.tea_style=="house" and game.residents.road_bai_tea.social.tea_style=="","each keeper remembers their own customers")
	p.gu_effects.stamina=20
	p.gu_effects.strain=3
	ui.show_service(tea)
	t.expect(ui.description.text.contains("清饮") and ui.description.text.contains("常沏"),"keeper weighs current fatigue against old order")
	await _click("Street_brew_1")
	t.expect(p.crystals==money-1 and holder.social.tea_style=="house" and ui.actions.find_child("Street_tea",true,false).text.contains("55.0"),"tea preview is free and displays effective benefit")
	await _shot("brew")
	await _click("Street_tea")
	t.expect(holder.social.tea_style=="light" and p.gu_effects.stamina==75 and p.gu_effects.strain==0 and p.crystals==money-2 and holder.carried_crystals==fund+2,"light tea and clamped relief")
	var served:=holder.social.save_data(holder)
	_blocked(true)
	t.expect(StreetServices.tea(game,tea,2).contains("失败") and holder.social.save_data(holder)==served and p.gu_effects.stamina==75 and p.crystals==money-2,"prior order survives failed change")
	_blocked(false)
	p.gu_effects.stamina=96
	p.gu_effects.strain=40
	ui.show_service(tea)
	t.expect(ui.description.text.contains("浓煎") and ui.actions.find_child("Street_brew_1",true,false).button_pressed,"suggest stronger tea without changing the guest's usual order")
	await _click("Street_brew_2")
	await _click("Street_tea")
	t.expect(holder.social.tea_style=="strong" and p.gu_effects.stamina==100 and p.gu_effects.strain==5 and p.crystals==money-3,"strong tea and clamped stamina")
	await _click("Street_news_0")
	t.expect(ui.message.text.contains("林正青和阿箬") and ui.message.text.contains("上过茶"),"tea keeper recalls her table")
	await _shot("tea_shop")
	_leave()
	inv.items.rabbit_skin=4
	await _enter(work)
	var worker:Npc=game.residents[work]
	var prior_job:=worker.social.save_data(worker)
	var n:=inv.get_item_count("bandage")
	inv.items.bandage=Inventory.MAX_STACK*10
	t.expect(StreetServices.forge(game,work,0).contains("装不下") and inv.items.rabbit_skin==4,"capacity checked before crafting")
	inv.items.bandage=n
	_blocked(true)
	t.expect(StreetServices.forge(game,work,0).contains("失败") and inv.items.rabbit_skin==4 and inv.items.bandage==n and worker.social.save_data(worker)==prior_job,"craft and keeper memory rollback")
	_blocked(false)
	await _click("Street_forge_0")
	t.expect(inv.items.rabbit_skin==2 and inv.items.bandage==n+2,"workshop input and output")
	t.expect(NpcConversation.greeting(game,worker).contains("缝护腕"),"keeper remembers work actually carried out")
	await _shot("workshop")
	_leave()
	await _enter(post)
	var courier:Npc=game.residents[post]
	var prior_mail:=courier.social.save_data(courier)
	_blocked(true)
	t.expect(StreetServices.take_letter(game,post,StreetLife.MASTER).contains("失败") and life.mail.is_empty() and courier.social.save_data(courier)==prior_mail,"failed letter stays at counter")
	_blocked(false)
	await _shot("station")
	await _click("Street_letter_0")
	t.expect(life.mail.get("to","")==StreetLife.PUPIL and game.waypoint_name=="阿箬 · 行踪","pick up and locate recipient")
	t.expect(NpcConversation.greeting(game,courier).contains("林正青写给阿箬"),"courier remembers the envelope, not its contents")
	var held:=courier.social.save_data(courier)
	_blocked(true)
	t.expect(StreetServices.give_back(game,post).contains("失败") and courier.social.save_data(courier)==held and life.mail.get("to","")==StreetLife.PUPIL,"failed return restores the errand and memory")
	_blocked(false)
	t.expect(not StreetServices.take_letter(game,post,StreetLife.PUPIL).is_empty() and life.mail.get("to","")==StreetLife.PUPIL,"cannot stack deliveries")
	await _click("Street_return")
	t.expect(life.mail.is_empty() and game.waypoint_name.is_empty() and NpcConversation.greeting(game,courier).contains("退回"),"return at post")
	await _click("Street_letter_0")
	_leave()
	t.expect(game.save_game() and game._load_save(),"reopen in-progress world")
	_people()
	t.expect(life.mail.get("to","")==StreetLife.PUPIL and life.advice=="soft" and life.lesson==StreetLife.LESSON_TIME,"letter, advice and craft progress on disk")
	t.expect(game.residents[tea].social.tea_style=="strong" and game.residents.road_bai_tea.social.tea_style=="" and NpcConversation.greeting(game,game.residents[work]).contains("缝护腕"),"separate shopkeeper memories persist")
	await _enter(tea)
	t.expect(ui.actions.find_child("Street_brew_2",true,false).button_pressed and game.residents[tea].conversation.has("shop_story"),"restored local preference and story at next visit")
	await _shot("usual")
	_leave()
	await t.key(KEY_C)
	t.expect(game.character_ui.letter.is_visible_in_tree(),"letter is visible from C")
	await t.click(game.character_ui.letter)
	await _shot("letter")
	await t.click(game.character_ui.contacts)
	var contacts:StreetJournal=game.character_ui.acquaintances
	t.expect(contacts.is_visible_in_tree() and not contacts.people.is_empty() and contacts.people.front().id==StreetLife.PUPIL and contacts.people.front().carrying,"recipient first in C contacts")
	var expected:=[StreetLife.MASTER,StreetLife.PUPIL,"neighbor_w_han_0","neighbor_c_yuanyang_1","neighbor_yueya_0","neighbor_ge_camp_3","neighbor_w_baoyue_1",tea,work,post]
	var met:=contacts.people.map(func(entry): return entry.id)
	t.expect(met.size()==expected.size() and expected.all(func(id): return id in met),"two weavers, five travellers and three keepers met in person")
	t.expect(contacts.people.all(func(entry): return not " ".join(entry.notes).contains("午后碰见")),"never include unseen visits")
	for entry in contacts.people:
		if entry.id==tea:
			t.expect(entry.notes.size()==2 and entry.notes[0].contains("浓煎") and entry.notes[1].contains("店里的旧事"),"latest order leaves room for a different shared moment")
			t.expect(game.residents[tea].social.history.filter(func(e): return e.kind=="drink").size()==3,"journal summary keeps the actual orders")
			t.expect(StreetLife.last_memory(game.residents[tea],["served"]).has("served_day"),"keeper recalls the actual date after loading")
	await t.click(contacts.following)
	t.expect(contacts.page==1 and contacts.rows.get_child_count()==4,"last page contains remaining four contacts")
	await t.click(contacts.previous)
	t.expect(contacts.page==0 and contacts.rows.get_child_count()==6,"first page restored")
	await _shot("contacts")
	await t.click(contacts.search)
	for code in [KEY_C,KEY_M,KEY_T,KEY_I]:
		await t.key(code)
	t.expect(contacts.search.has_focus() and contacts.is_visible_in_tree() and game.journal.active_page=="character","input method keystrokes cannot leave contacts")
	contacts.search.text="古月　篾匠"
	contacts.search.text_changed.emit(contacts.search.text)
	await t.key(KEY_ENTER)
	t.expect(contacts.rows.get_child_count()==1 and not contacts.search.has_focus(),"filter personal history by district and craft, then release text input")
	await t.click(contacts.rows.find_child("Visit_"+StreetLife.MASTER,true,false))
	t.expect(game.journal.active_page=="map" and game.minimap_ui.world_atlas.chosen.get("visitor")==StreetLife.MASTER and game.waypoint_name=="阿箬 · 行踪","revisit a contact without changing mail guidance")
	await t.key(KEY_ESCAPE)
	_here(master.position+Vector2(0,36))
	t.expect(not StreetServices.hand_over(game,master).is_empty() and not life.mail.is_empty(),"wrong recipient keeps letter")
	_here(pupil.position+Vector2(0,36))
	game._update_waypoint()
	t.expect(game.waypoint==pupil.position,"follow actual movement")
	await t.key(KEY_E)
	t.expect(ui.visible and ui.mode=="conversation","priority on a marked person")
	var before:=pupil.social.affinity
	var purse:=pupil.carried_crystals
	var cash:=p.crystals
	_blocked(true)
	t.expect(StreetServices.hand_over(game,pupil).contains("失败") and pupil.social.affinity==before and not life.mail.is_empty() and not life.delivered.has(StreetLife.MASTER) and p.crystals==cash and pupil.carried_crystals==purse,"letter rollback and money conservation")
	_blocked(false)
	await _click("Street_deliver")
	t.expect(life.mail.is_empty() and life.delivered.has(StreetLife.MASTER) and pupil.social.affinity==before+6 and p.crystals==cash+1 and pupil.carried_crystals==purse-1,"one handover")
	t.expect(ui.description.text.contains("歪篓子") and game.waypoint==Vector2.ZERO,"answer from the right person")
	await _shot("delivered")
	StreetServices.hand_over(game,pupil)
	t.expect(p.crystals==cash+1 and pupil.social.affinity==before+6,"no repeat reward")
	ui.close()
	t.expect(game._load_save(),"load after handover")
	_people()
	t.expect(life.delivered.has(StreetLife.MASTER) and life.mail.is_empty(),"letter remains delivered")
	t.expect(life.waiting_for_word(master) and not life.confirmed.has(StreetLife.MASTER),"sender does not know yet")
	_here(master.position+Vector2(-10,35))
	game.talk_to_person(master)
	_blocked(true)
	await _click("Street_answer")
	t.expect(life.waiting_for_word(master) and StreetLife.last_memory(master,["answer"]).is_empty(),"failed report rolls back")
	_blocked(false)
	await _click("Street_answer")
	t.expect(life.confirmed.has(StreetLife.MASTER) and ui.description.text.contains("找出来"),"player can report delivery in person")
	await _shot("reply")
	ui.close()

func _orders() -> void:
	var client:WorldPerson=pop.actors[BasketOrders.CLIENT]
	_at(480,1)
	_here(pupil.position+Vector2(0,36))
	game.paused=false
	game.talk_to_person(pupil)
	await _click("Talk_basket")
	await _shot("order")
	var before:=pupil.social.affinity
	_blocked(true)
	t.expect(life.advise(pupil,"rack").contains("未能保存") and life.orders.request=="" and pupil.social.affinity==before,"no half-committed order")
	_blocked(false)
	await _click("Basket_rack")
	t.expect(life.orders.request=="rack" and pupil.social.affinity==before+2,"late visitor gets a new decision")
	ui.close()
	pop.day_clock=480
	game.weather._local_override="clear"
	for i in 180: pop.tick(0.2)
	t.expect(life.orders.progress==BasketOrders.WORK_SECONDS and life.orders.count==0 and pupil.activity==BasketOrders.JOBS[2],"weave first, no remote handoff")
	t.expect(StreetGesture.pack(pupil)=="rack" and StreetGesture.pack(client)=="","pupil carries product before exchange")
	var saved:=life.orders.save_data()
	var again:=BasketOrders.new()
	again.restore(JSON.parse_string(JSON.stringify(saved)))
	t.expect(again.progress==BasketOrders.WORK_SECONDS and again.style=="rack" and again.request=="rack","order and pending design in save")
	_at(730,1)
	client.hp=20
	for i in 120: pop.tick(0.2)
	t.expect(life.orders.count==0 and life.orders.progress==BasketOrders.WORK_SECONDS,"keep completed basket if customer misses tea")
	client.hp=client.max_hp
	for i in 145: pop.tick(0.2)
	t.expect(life.orders.count==1 and life.orders.receipt=="rack" and life.orders.request=="" and life.orders.progress==0,"both present, hand over just once")
	t.expect(StreetGesture.pack(pupil)=="" and StreetGesture.pack(client)=="rack","herbalist takes basket")
	t.expect(not StreetLife.last_memory(client,["basket"]).is_empty() and not StreetLife.last_memory(pupil,["handoff"]).is_empty(),"both remember the exchange")
	_here(client.position+Vector2(-37,48))
	game.set_camera_zoom(1.75)
	await _shot("handoff")
	_here(client.position+Vector2(0,35))
	game.talk_to_person(client)
	await _click("Talk_life")
	t.expect(ui.description.text.contains("竹隔"),"harvester can describe the actual design")
	t.expect(not life.keepsakes.can_offer(client) and not client.conversation.has("keepsake"),"talking about the basket does not start another story")
	await _shot("receipt")
	ui.close()
	_at(500,2)
	for i in 165: pop.tick(0.2)
	t.expect(life.orders.progress==BasketOrders.WORK_SECONDS and life.orders.style=="lining","next order proceeds without player")
	_here(pupil.position+Vector2(0,36))
	life.advise(pupil,"lining")
	t.expect(life.orders.deferred and pupil.social.affinity==before+2,"deferred request, no affinity farming")
	_at(750,2)
	for i in 135: pop.tick(0.2)
	t.expect(life.orders.count==2 and life.orders.request=="lining" and not life.orders.deferred and life.orders.review().contains("带子"),"finishing the current weave does not consume next request")
	t.expect(game.save_game() and game._load_save(),"world reopens with baskets")
	_people()
	t.expect(life.orders.count==2 and life.orders.request=="lining" and life.orders.receipt=="lining","basket history persisted on disk")

func _care() -> void:
	master.position=master.route[3]
	pupil.position=pupil.route[3]
	_here(master.position+Vector2(0,48))
	master.ensure_possessions()
	pupil.hp=40
	pupil.bandaged=false
	master.carried_items.bandage=2
	pop.day_clock=530
	game.paused=false
	for j in 20: pop.tick(0.1)
	t.expect(pupil.hp==58 and master.carried_items.bandage==1 and not StreetLife.last_memory(pupil,["share"]).is_empty(),"real bandage helps once")
	var before:=master.social.affinity
	_here(pupil.position+Vector2(0,38))
	inv.items.bandage=3
	_blocked(true)
	t.expect(NpcConversation.reply(game,pupil,"care").contains("失败") and pupil.hp==58 and inv.items.bandage==3 and master.social.affinity==before,"undo failed witnessed care")
	_blocked(false)
	NpcConversation.reply(game,pupil,"care")
	t.expect(master.social.affinity==before+3 and inv.items.bandage==2,"witnessed care")
	await _help_returned()
	life.witness(pupil,"theft")
	t.expect(master.flee_left>0 and master.social.affinity==before-6 and StreetLife.mood(master)=="戒备","theft after care still noticed")
	master.position=master.route[2]
	before=master.social.affinity
	game.social_time+=90
	life.witness(pupil,"hit")
	t.expect(master.social.affinity==before,"no telepathic witness")
	pupil.dead=true
	NpcSocial.died(pupil,game.player)
	t.expect(not StreetLife.knows_loss(master,pupil),"unknown death not shared")
	master.position=pupil.position+Vector2(-36,0)
	master.flee_left=0
	life.follow(master,0.1)
	t.expect(StreetLife.knows_loss(master,pupil) and StreetLife.mood(master)=="悲痛" and master.social.affinity==before,"found later without assigning blame")
	for i in NpcSocial.HISTORY_LIMIT+2: master.social.record(master,"talk",str(i))
	t.expect(StreetLife.last_memory(master,["found"]).is_empty() and StreetLife.knows_loss(master,pupil),"history rolls over without forgetting loss")
	t.expect(game.save_game() and game._load_save(),"reopen after loss")
	_people()
	t.expect(StreetLife.knows_loss(master,pupil) and life.greeting(master).contains("篾条") and life.confirmed.has(StreetLife.MASTER),"loss and receipt in long-term memory")

func _help_returned() -> void:
	game.social_time+=15
	t.expect(pupil.social.bandage_due and not master.social.bandage_due and life.offered_dressing(pupil)=="","no treatment when healthy and no favour for mere witness")
	var original:=p.body.save_data()
	p.body.parts.leg_l.hp=6.0
	p.body.blood=71
	p.body.recovery_delay=4.0
	var hp:=p.hp
	pupil.ensure_possessions()
	pupil.carried_items.erase("bandage")
	t.expect(life.offered_dressing(pupil)=="" and pupil.social.bandage_due,"empty bag preserves willingness without creating a bandage")
	pupil.carried_items.bandage=1
	pupil.flee_left=1
	t.expect(life.offered_dressing(pupil)=="","no help during retreat")
	pupil.flee_left=0
	p.body.neck_timer=1.0
	t.expect(life.offered_dressing(pupil)=="neck","prioritise urgent neck wound")
	p.body.neck_timer=-1
	var visitor:=p.position
	p.position+=Vector2(200,0)
	t.expect(life.offered_dressing(pupil)=="","no remote healing")
	p.position=visitor
	t.expect(game.save_game() and game._load_save(),"save pending kindness")
	_people()
	_here(pupil.position+Vector2(0,36))
	t.expect(pupil.social.bandage_due and life.offered_dressing(pupil)=="leg_l","remember past help after reload")
	var before:=p.body.save_data()
	var history:=pupil.social.save_data(pupil)
	var items:=inv.items.duplicate()
	game.paused=false
	game.talk_to_person(pupil)
	t.expect(ui.description.text.contains("左腿") and ui.actions.find_child("Street_help",true,false)!=null,"specific offer before acceptance")
	await _shot("offer")
	_blocked(true)
	await _click("Street_help")
	t.expect(ui.description.text.contains("保存失败") and p.body.save_data()==before and pupil.social.save_data(pupil)==history and pupil.carried_items.get("bandage")==1 and inv.items==items,"failed kindness rolls back both parties")
	_blocked(false)
	await _click("Street_help")
	t.expect(p.body.parts.leg_l.hp==18 and p.body.parts.leg_l.bandaged and p.body.total_bleed_rate()==0 and p.body.blood==71 and p.hp==hp,"stop bleeding and repair 12 local points only")
	t.expect(inv.items==items and not pupil.carried_items.has("bandage") and not pupil.social.bandage_due and ui.description.text.contains("侧边"),"one bandage from actual helper and customised reply")
	await _shot("kindness")
	ui.close()
	t.expect(game._load_save(),"load returned kindness")
	_people()
	t.expect(not pupil.social.bandage_due and not pupil.carried_items.has("bandage") and p.body.parts.leg_l.hp==18 and not StreetLife.last_memory(pupil,["repaid"]).is_empty(),"repayment and wound saved together")
	await t.key(KEY_C)
	await t.click(game.character_ui.contacts)
	var contacts:StreetJournal=game.character_ui.acquaintances
	t.expect(contacts.people.any(func(entry): return entry.id==StreetLife.PUPIL and " ".join(entry.notes).contains("左腿")),"personal account of the wound")
	await _shot("memories")
	await t.key(KEY_ESCAPE)
	pupil.carried_items.bandage=1
	t.expect(not game._save_treatment("leg_l",pupil) and p.body.parts.leg_l.hp==18 and pupil.carried_items.bandage==1,"no second treatment from same favour")
	p.body.load_data(original)
	pupil.social.bandage_due=true
	pupil.social.theft_event(pupil,"绷带",1,12)
	t.expect(not pupil.social.bandage_due,"discovered theft breaks trust")
	pupil.social.load_data(pupil,history)
	pupil.social.bandage_due=false

func _letters_and_loss() -> void:
	var sender:WorldPerson=pop.actors.neighbor_guyue_2
	var recipient:WorldPerson=pop.actors.neighbor_guyue_3
	var post:="road_guyue_post"
	await _enter(post)
	await _click("Street_letter_2")
	_leave()
	recipient.dead=true
	game._update_waypoint()
	t.expect(game.waypoint_name==recipient.npc_name+" · 遗体" and life.mail.to==recipient.resident_id,"preserve undeliverable letter")
	t.expect(StreetServices.hand_over(game,recipient).contains("死亡") and life.mail.size()>0,"cannot deliver to remains")
	game.residents[post].hostile=true
	t.expect(StreetServices.return_desk(game).id!=post,"closed post not recommended")
	var desks:Array=[]
	for town in StreetFolk.LIST:
		var keeper:Npc=game.residents[StreetFolk.key(town,6)]
		desks.append(keeper)
		keeper.hostile=true
	var target:String=game.waypoint_name
	t.expect(StreetServices.mark_letter(game).contains("停业") and game.waypoint_name==target and not life.mail.is_empty(),"no desks, no lost letter")
	for keeper in desks: keeper.hostile=false
	_here(TravelSettlements.by_id()[post].pos+Vector2(0,75))
	await t.key(KEY_C)
	t.expect(game.character_ui.letter.text.contains("找驿站"),"return shortcut after death")
	await t.click(game.character_ui.letter)
	t.expect(game.waypoint_name.begins_with("还信 · "),"redirect to return desk")
	await t.key(KEY_ESCAPE)
	await _enter(post)
	_blocked(true)
	await _click("Street_return")
	t.expect(not life.mail.is_empty() and game.waypoint_name.begins_with("还信 · "),"failed return keeps letter and guidance")
	_blocked(false)
	await _click("Street_return")
	t.expect(life.mail.is_empty() and game.waypoint==Vector2.ZERO and not life.delivered.has(sender.resident_id),"return after death with no rewards")
	t.expect(StreetServices.letter_blocker(game,post,sender.resident_id).contains("已故"),"cannot take a new letter for a dead person")
	_leave()
	var a:WorldPerson=pop.actors.neighbor_bai_0
	var b:WorldPerson=pop.actors.neighbor_bai_1
	await _enter("road_bai_post")
	await _click("Street_letter_0")
	_leave()
	a.dead=true
	b.social.record(b,"found","在溪边找到了白松砚。",a.resident_id)
	_here(b.position+Vector2(0,40))
	b.ensure_possessions()
	b.carried_crystals=0
	var balance:=p.crystals
	var message:=StreetServices.hand_over(game,b)
	t.expect(message.contains("笔字") and not message.contains("回礼") and p.crystals==balance and life.mail.is_empty(),"last letter to living recipient with empty purse: "+message)
	var c:WorldPerson=pop.actors.neighbor_e_sail_2
	var d:WorldPerson=pop.actors.neighbor_e_sail_3
	for guest in [c,d]:
		guest.route_index=2
		guest.position=guest.route[2]
		guest.flee_left=0
	life.delivered[c.resident_id]=true
	d.social.record(d,"theft","发现失窃。","player")
	var old:=c.social.affinity
	d.position+=Vector2(12,0)
	life._reunion(c,d)
	t.expect(life.waiting_for_word(c),"travelling through stall is not a meeting")
	d.position=d.route[2]
	game.social_time+=MountainJourney.DAY*0.76
	life._reunion(c,d)
	t.expect(not life.waiting_for_word(c) and StreetLife.last_memory(c,["answer"]).actor==d.resident_id,"recipient can confirm at tea")
	t.expect(life.greeting(c).contains("听说") and StreetLife.last_memory(c,["witness"]).is_empty() and c.social.affinity==old,"secondhand knowledge carries no guilt")
