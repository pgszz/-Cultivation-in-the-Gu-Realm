extends RefCounted

## livingtest 的当面交付、消息来源与跨日回访。实机测试只使用主检查创建的临时人物。
const MAKER:="neighbor_e_lantern_0"
const FRIEND:="neighbor_e_lantern_1"

static func run(s:RefCounted) -> void:
	var t:CanonTests=s.t
	var game:Node=s.game
	var pop:PopulationSystem=game.population
	var life:StreetLife=pop.streets
	var ui:VillageUI=game.village_ui
	var gifts:=life.keepsakes
	var maker:WorldPerson=pop.actors[MAKER]
	var other:WorldPerson=pop.actors[FRIEND]
	var friend_names:={}
	var options:={}
	var jobs:={}
	var lines:={}
	var trades:={}
	for kind:String in StreetWorkshop.CRAFTS:
		for job:String in StreetWorkshop.CRAFTS[kind]:
			t.expect(not trades.has(job) and StreetWorkshop.kind(job)==kind,"one gesture for trade "+job)
			trades[job]=true
	for person in pop.locals:
		if person.neighbor.slot==3: continue
		var suit:int=CharacterLibrary.parts(person.get_appearance()).costume
		t.expect(trades.erase(person.neighbor.job) and (StreetGesture.SEAMS.has(suit)!=StreetGesture.WIDE.has(suit)),"garment and hands mapped "+person.npc_name)
	t.expect(trades.is_empty(),"all craft poses used by working residents "+str(trades))
	for town:String in StreetFolk.LIST:
		for index in [0,2]:
			var who:WorldPerson=pop.actors[StreetFolk.key(town,index)]
			var pair:=KeepsakeStories.pair(who.neighbor)
			if who.resident_id==StreetLife.MASTER:
				t.expect(pair.is_empty() and not Keepsakes.is_maker(who),"basket order retains its own story")
				continue
			var friend:=life.friend_of(who)
			t.expect(pair.size()==4 and pair==KeepsakeStories.pair(friend.neighbor),"shared story "+who.npc_name)
			t.expect(pair[0]!=who.neighbor.line and pair[1]!=friend.neighbor.line and pair[0]!=pair[1],"new replies after a greeting "+town)
			for k in [0,1]:
				var item:Array=pair[2+k]
				var again:Array=KeepsakeStories.LATER.get(item[1],[])
				t.expect(again.size()==2 and again[0].length()<=22 and again[1].length()<=22 and again[0]!=item[3] and again[1]!=item[4],"later conversation fits the bubble "+item[1])
				t.expect(item.size()==5 and not options.has(item[0]) and not friend_names.has(item[1]) and not jobs.has(item[2]),"independent craft and advice "+who.npc_name)
				t.expect(not lines.has(item[3]) and not lines.has(item[4]) and item[3]!=item[4],"individual replies "+who.npc_name)
				t.expect(item[3].length()<=22 and item[4].length()<=22 and item[0].length()<=22,"fits speech and buttons "+item[1])
				options[item[0]]=1
				friend_names[item[1]]=1
				jobs[item[2]]=1
				lines[item[3]]=1
				lines[item[4]]=1
	t.expect(friend_names.size()==74 and lines.size()==148,"37 pairs, two different objects and both voices")
	var broken:=Keepsakes.new()
	broken.restore({MAKER:{"choice":2,"day":-1,"progress":0},"neighbor_bai_0":{"choice":1,"day":2,"progress":0.1},
		FRIEND:{"choice":0,"day":-1,"progress":0},"bogus":{},"neighbor_xiong_2":{"choice":0,"day":-1,"progress":NAN},
		"road_guyue_tea":{"choice":1,"day":-1,"progress":0},"neighbor_yueya_0":{"choice":0,"day":-1,"progress":"3"},
		StreetLife.MASTER:{"choice":0,"day":-1,"progress":0}})
	t.expect(broken.plans.is_empty(),"bad plans cannot create a gift")
	for variant in [0,1]:
		var data:={MAKER:{"choice":variant,"day":-1,"own":false,"progress":3.25}}
		broken.restore(JSON.parse_string(JSON.stringify(data)))
		t.expect(broken.plans==data,"both choices read from numeric JSON "+str(variant)+" "+str(broken.plans))
	s._at(490,3)
	game.paused=false
	game.weather._local_override="clear"
	for area:String in WeatherData.REGIONS: game.weather._regional[area]="clear"
	maker.position=maker.route[3]
	maker.route_index=3
	other.position=other.route[3]
	other.route_index=3
	s._here(maker.position+Vector2(0,36))
	t.expect(not gifts.can_offer(maker) and not gifts.can_offer(other) and gifts.design_for(other).is_empty(),"hear the wish before advising")
	var preview:=life.answer(maker,"life",false)
	t.expect(preview.contains("照水") and not maker.conversation.has("keepsake") and not gifts.can_offer(maker),"previewing the line cannot start an order")
	game.set_camera_zoom(1.80)
	game.talk_to_person(maker)
	var old_memory:=maker.social.save_data(maker)
	s._blocked(true)
	await s._click("Talk_life")
	t.expect(not gifts.can_offer(maker) and maker.social.save_data(maker)==old_memory and not maker.conversation.has("life"),"failed conversation cannot trigger work")
	s._blocked(false)
	await s._click("Talk_life")
	t.expect(gifts.can_offer(maker) and ui.description.text.contains("照水") and ui.actions.find_child("Street_idea_own",true,false)!=null,"two designs or leave the choice with the lantern maker")
	t.expect(ui.actions.find_child("Talk_life",true,false)==null and ui.actions.find_child("Talk_road",true,false)!=null,"no duplicate invitation, other topics remain available")
	await s._shot("lantern_choice")
	s._blocked(true)
	old_memory=maker.social.save_data(maker)
	await s._click("Street_idea_1")
	t.expect(not gifts.plans.has(MAKER) and maker.social.save_data(maker)==old_memory and ui.description.text.contains("保存"),"failed promise restores history as well as the idea")
	s._blocked(false)
	await s._click("Talk_life")
	await s._click("Street_idea_0")
	t.expect(gifts.plans.has(MAKER) and gifts.design_for(maker)[1]=="摇尾鱼灯" and ui.description.text.contains("摇尾鱼灯"),"the chosen fish lamp")
	t.expect(gifts.design_for(other).is_empty() and gifts.account(other)=="" and not gifts.can_offer(maker),"private intention and no repeat")
	ui.close()
	var state:Dictionary=gifts.plans[MAKER]
	maker.position+=Vector2(14,0)
	gifts.work(maker,other,0.2)
	maker.position=maker.route[3]
	maker.flee_left=0.8
	gifts.work(maker,other,0.2)
	maker.flee_left=0
	var shop:Npc=game.residents[life.stations[MAKER][3]]
	shop.hostile=true
	gifts.work(maker,other,0.2)
	shop.hostile=false
	t.expect(state.progress==0,"work requires arrival, safety and a functioning workplace")
	for i in 20: life.follow(maker,0.2)
	t.expect(state.progress>2 and state.progress<Keepsakes.SECONDS and maker.activity.contains("鱼尾"),"the actual work shift advances the fish lamp")
	other.activity=other.neighbor.work
	for worker:WorldPerson in [maker,other]:
		worker.animation.advance(0.2,false,PI/2)
		worker.queue_redraw()
		t.expect(StreetGesture.active(worker),"craft gesture "+worker.npc_name)
	s._here(maker.position+Vector2(-53,29))
	t.expect(not game.world.collides(s.p.position.x,s.p.position.y,s.p.radius) and game.person_talk_blocker(maker)=="","stand beside the lantern bench")
	game.set_camera_zoom(2.10)
	await s._shot("lantern_work")
	game.inspect_person(maker)
	var inspector:NpcInspectUI=game.npc_inspect_ui
	var saved_time:float=game.timeline.clock
	var live_frame:=maker.animation.clock
	var live_work:float=state.progress
	var memories:=maker.social.save_data(maker)
	await t.click(inspector.tabs.study)
	var panel:StreetStudy=inspector.study
	t.expect(panel.visible and panel.figure.job_pose and panel.figure.resident_id==maker.resident_id and panel.figure!=maker and panel.work.text.contains("鱼尾"),"live craft gesture in a separate figure")
	var first_frame:=panel.figure.animation.clock
	await s._shot("study")
	await t.click(panel.magnify)
	await s._shot("study_close")
	t.expect(panel.enlarged and panel.figure.animation.clock>first_frame and panel.painting.texture==PortraitArt.framed(maker),"magnified animated craft with own face")
	var render:Texture2D=panel.figure.poses.get(0)
	t.expect(render!=null and render.get_width()==576 and render.get_image().has_mipmaps() and panel.figure.poses.size()<=2,"study uses a separate full-resolution pose")
	t.expect(panel.words.get_visible_line_count()==panel.words.get_line_count() and panel.words.get_rect().end.y<=panel.work.position.y-9,"work quote fully visible")
	t.expect(game.paused and game.timeline.clock==saved_time and maker.animation.clock==live_frame and state.progress==live_work and maker.social.save_data(maker)==memories,"preview cannot advance work or write memories")
	t.expect(not game.active_npcs().has(panel.figure) and not inspector.identity_panel.visible and inspector.get_viewport_rect().grow(1).encloses(inspector.panel.get_global_rect()),"figure isolated and fits window")
	await t.click(inspector.tabs.attributes)
	t.expect(not panel.visible and inspector.identity_panel.visible and panel.figure.game==null and panel.figure.poses.is_empty(),"return from inspection releases study frames")
	inspector.close()
	var partial:=float(state.progress)
	var before_save:=gifts.plans.duplicate(true)
	t.expect(game.save_game() and game._load_save(),"reopen unfinished work")
	s._people()
	life=pop.streets
	gifts=life.keepsakes
	maker=pop.actors[MAKER]
	other=pop.actors[FRIEND]
	t.expect(gifts.plans.has(MAKER) and gifts.plans.size()==before_save.size() and is_equal_approx(gifts.plans[MAKER].progress,partial) and gifts.design_for(other).is_empty(),"work persists without telling the other person")
	for id in before_save:
		var old:Dictionary=before_save[id]
		var restored:Dictionary=gifts.plans.get(id,{})
		t.expect(not restored.is_empty() and restored.choice==old.choice and restored.day==old.day and restored.own==old.own and absf(restored.progress-old.progress)<0.00001,"exact saved decision, ownership and day, JSON roundoff in time only "+id)
	if not gifts.plans.has(MAKER): return
	game.paused=false
	game.weather._local_override="clear"
	s._here(maker.position+Vector2(0,36))
	for j in 30: life.follow(maker,0.2)
	state=gifts.plans[MAKER]
	t.expect(state.progress==Keepsakes.SECONDS and state.day<0 and gifts.carried(maker)=="摇尾鱼灯" and gifts.carried(other)=="","exactly one person carries the completed lantern")
	s._at(740,3)
	maker.position=maker.route[2]
	maker.route_index=2
	other.position=other.route[2]+Vector2(25,0)
	other.route_index=2
	t.expect(not gifts.exchange(maker,other) and state.day<0,"both must reach the table")
	other.position=other.route[2]
	other.flee_left=0.5
	t.expect(not gifts.exchange(maker,other),"flight prevents the exchange")
	other.flee_left=0
	other.dead=true
	t.expect(not gifts.exchange(maker,other) and gifts.design_for(other).is_empty(),"death cannot complete a promise")
	other.dead=false
	other.hostile=true
	t.expect(not gifts.exchange(maker,other),"hostilities suspend exchange")
	other.hostile=false
	# 茶桌移到北侧廊下。旧观察位在棕榈树根里，必须被挡住，不能隔着树干听见。
	s._here(maker.position+Vector2(-42,56))
	t.expect(not game.bubbles.can_hear(game,maker,other),"a palm trunk blocks the old listening angle")
	s._here(maker.position+Vector2(-48,18))
	t.expect(not game.world.collides(s.p.position.x,s.p.position.y,s.p.radius) and not game.world.swimming_at(s.p.position) and game.bubbles.can_hear(game,maker,other) and game.bubbles.can_hear(game,other,maker),"both voices audible from dry ground beside the tea shop")
	game.set_camera_zoom(2.05)
	game.bubbles=NpcBubbles.new()
	game.social_time+=MountainJourney.DAY
	life._reunion(maker,other)
	life._reunion(other,maker)
	for guest:WorldPerson in [maker,other]:
		guest.animation.advance(0.2,false,guest.facing,ActorMotion.npc_manner(guest.get_appearance()))
		guest.queue_redraw()
	t.expect(state.day==3 and not gifts.exchange(maker,other) and gifts.carried(other)=="摇尾鱼灯" and gifts.carried(maker)=="","handover once, either arrival order")
	t.expect(gifts.account(maker).contains("慢一点走") and gifts.account(other).contains("尾巴") and gifts.noon(maker).contains("尾巴") and gifts.noon(other).contains("慢一点走"),"both sides remember their own conversation")
	t.expect(StreetLife.last_memory(other,["received"],MAKER).count==1 and StreetLife.last_memory(maker,["given"],FRIEND).count==1,"no repeat history after two callbacks")
	t.expect(game.bubbles.speaker==maker and maker.speech==gifts.noon(maker),"the giver speaks at a meeting")
	t.expect(not StreetServices.news(game,"e_lantern",0).contains("鱼灯"),"tea owner did not eavesdrop")
	t.expect(StreetOffering.progress(maker)==0. and StreetOffering.progress(other)==0.,"nearby actors begin one handover")
	var handed_at:float=game.social_time
	game.social_time+=StreetOffering.DURATION*0.5
	var pass_time:=StreetOffering.progress(other)
	t.expect(is_equal_approx(pass_time,0.5) and StreetOffering.extend(pass_time,true)>0.99 and StreetOffering.extend(pass_time,false)>0.99,"both hands reach for the handle")
	var first:=maker.visual_position()+StreetOffering.contact(maker)*StreetGesture.build(maker)
	var second:=other.visual_position()+StreetOffering.contact(other)*StreetGesture.build(other)
	t.expect(first.distance_to(second)<0.1 and first.distance_to(other.visual_position())>16.,"same handover position with different heights")
	var light:=StreetLantern.mount(other,1,0,pass_time)
	t.expect(Vector2(light.z,light.w).distance_to(StreetOffering.contact(other))<0.1 and light.y>light.w,"lantern hangs below joined hands")
	await s._shot("lantern_pass")
	game.inspect_person(other)
	await t.click(inspector.tabs.study)
	t.expect(game.paused and StreetOffering.progress(panel.figure)<0. and StreetOffering.progress(other)==pass_time and panel.words.text.contains(other.neighbor.line),"preview is not an extra participant and cannot anticipate the answer")
	inspector.close()
	other.flee_left=0.5
	t.expect(StreetOffering.progress(other)<0. and StreetOffering.progress(maker)<0.,"flight interrupts both hands")
	other.flee_left=0.
	game.social_time=handed_at+StreetOffering.DURATION
	t.expect(StreetOffering.progress(other)<0. and gifts.carried(other)=="摇尾鱼灯","motion ends without affecting ownership")
	await s._shot("lantern_give")
	game.social_time+=6.5
	maker.social_tick(6.5)
	game.bubbles.tick(game,game.active_npcs())
	t.expect(game.bubbles.speaker==other and other.speech==gifts.noon(other),"the recipient answers at the same meeting")
	await s._shot("lantern_reply")
	s._here(other.position+Vector2(0,34))
	game.talk_to_person(other)
	await s._click("Talk_life")
	t.expect(ui.description.text.contains("摇尾鱼灯") and ui.description.text.contains("尾巴"),"can ask the recipient after the meeting")
	await s._shot("lantern_memory")
	ui.close()
	t.expect(game.save_game() and game._load_save(),"reopen completed gift")
	s._people()
	life=pop.streets
	gifts=life.keepsakes
	maker=pop.actors[MAKER]
	other=pop.actors[FRIEND]
	t.expect(gifts.plans.has(MAKER) and gifts.plans[MAKER].day==3 and gifts.account(maker).contains("慢一点走") and not gifts.can_offer(maker),"saved outcome does not award a second gift")
	t.expect(gifts.handovers.is_empty(),"reload does not replay old handovers")
	if not gifts.plans.has(MAKER): return
	s._at(1260,3)
	game.bubbles=NpcBubbles.new()
	var shore:=other.position+Vector2(68,-20)
	if game.world.collides(shore.x,shore.y,game.player.radius): shore=game.world.safe_position(shore)
	s._here(shore)
	game.set_camera_zoom(2.05)
	t.expect(not game.world.swimming_at(shore) and shore.distance_to(other.position)>=50 and shore.distance_to(other.position)<125,"dry viewing point with a clear view of the light")
	t.expect(gifts.carried(other)=="摇尾鱼灯","a lamp is still there after dark")
	await s._shot("lantern_night")
	game.inspect_person(other)
	await t.click(inspector.tabs.study)
	t.expect(panel.figure.carried=="摇尾鱼灯" and panel.possession.text.contains("摇尾鱼灯") and not panel.enlarged,"live carried lamp with a fresh view")
	await s._shot("study_gift")
	t.expect(panel.detail.text.contains("何明烛") and panel.possession.is_visible_in_tree() and not panel.detail.get_rect().intersects(panel.possession.get_rect()),"bond and keepsake have independent lines")
	for label:Label in [panel.detail,panel.possession,panel.work,panel.words]:
		t.expect(panel.get_global_rect().grow(1).encloses(label.get_global_rect()) and label.get_visible_line_count()==label.get_line_count() and label.get_visible_line_count()>0,"no clipping on "+label.text+" "+str(label.get_rect()))
		if label!=panel.words: t.expect(label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x<=label.size.x,"enough room for "+label.text)
	await t.click(panel.magnify)
	await s._shot("study_gift_close")
	inspector.close()
	s._at(480,4)
	t.expect(gifts.noon(maker)=="" and gifts.noon(other)=="" and gifts.account(other).contains("尾巴"),"the conversation changes next day while the keepsake remains")
	t.expect(gifts.later(maker)=="" and not gifts.revisit(maker,other),"morning alone cannot reveal the outcome")
	s._at(740,4)
	maker.position=maker.route[2]
	other.position=other.route[2]
	maker.route_index=2
	other.route_index=2
	var host:Npc=game.residents[StreetFolk.key(maker.neighbor.town,4)]
	host.hostile=true
	t.expect(not gifts.revisit(maker,other),"closed tea shop postpones the second meeting")
	host.hostile=false
	other.hurt_timer=0.25
	t.expect(not gifts.revisit(maker,other) and gifts.later(maker)=="","no news when a guest is hurt")
	other.hurt_timer=0
	game.paused=false
	game.social_time+=MountainJourney.DAY
	game.bubbles=NpcBubbles.new()
	s._here(maker.position+Vector2(-48,18))
	life._reunion(maker,other)
	life._reunion(other,maker)
	t.expect(gifts.later(maker).contains("窗下") and gifts.noon(maker).contains("后来") and not gifts.revisit(other,maker),"one new conversation the next time they meet")
	for guest:WorldPerson in [maker,other]:
		guest.animation.advance(0.2,false,guest.facing,ActorMotion.npc_manner(guest.get_appearance()))
		guest.queue_redraw()
	t.expect(game.bubbles.speaker==maker and game.bubbles.answering==other,"question only at the table")
	await s._shot("lantern_again")
	game.social_time+=6.5
	maker.social_tick(6.5)
	game.bubbles.tick(game,game.active_npcs())
	t.expect(game.bubbles.speaker==other and other.speech==gifts.later(other),"personal story continues at tea")
	await s._shot("lantern_after")
	s._here(other.position+Vector2(0,34))
	game.talk_to_person(other)
	await s._click("Street_follow")
	t.expect(ui.description.text.contains("那条鱼") and ui.description.text.contains("窗下") and ui.actions.find_child("Street_follow",true,false)==null,"retell both parts without a duplicate question")
	await s._shot("lantern_follow")
	ui.close()
	s._at(480,5)
	t.expect(gifts.noon(maker)=="" and gifts.later(maker).contains("窗下") and gifts.account(other).contains("尾巴"),"return to daily life, retaining both conversations")
	var artist:WorldPerson=pop.actors.neighbor_w_baoyue_0
	var pupil:=life.friend_of(artist)
	artist.position=artist.route[3]
	artist.route_index=3
	s._here(artist.position+Vector2(0,36))
	game.paused=false
	game.talk_to_person(artist)
	await s._click("Talk_life")
	t.expect(ui.description.text.contains("气纹") and gifts.can_offer(artist),"a different craft in the western desert")
	await s._shot("glass_choice")
	ui.close()
	life.follow(artist,0.2)
	t.expect(gifts.plans.has(artist.resident_id) and gifts.plans[artist.resident_id].own and gifts.design_for(artist)[1]=="月牙珠","workers make a personal choice when the player walks away")
	t.expect(gifts.design_for(pupil).is_empty(),"apprentice does not know the master's decision")
	var result:=gifts.plans.duplicate(true)
	var reopened:=Keepsakes.new()
	reopened.restore(JSON.parse_string(JSON.stringify(result)))
	t.expect(reopened.plans==result,"both projects survive JSON")
	game.set_camera_zoom(1.0)
	_all_pairs(s)
	_thanks(s)

# 每个分支各开一个隔离街区状态，只预置谈过的做法。行走、到岗、完工、交接和记忆都由正式日程推进。
static func _all_pairs(s:RefCounted) -> void:
	var t:CanonTests=s.t
	var game:Node=s.game
	var pop:PopulationSystem=game.population
	for branch in 2:
		pop.load_data(null,true)
		s._people()
		s._at(300,6+branch*2)
		game.bubbles=NpcBubbles.new()
		game.paused=false
		game.weather._local_override="clear"
		for area:String in WeatherData.REGIONS: game.weather._regional[area]="clear"
		var life:=pop.streets
		var gifts:=life.keepsakes
		var makers:Array[WorldPerson]=[]
		for p in pop.locals:
			if not Keepsakes.is_maker(p): continue
			makers.append(p)
			p.social.conversation_event(p,"life")
			p.conversation={"life":true,"keepsake":true}
			gifts._begin(p,branch,true)
		t.expect(makers.size()==37 and gifts.plans.size()==37,"all makers branch "+str(branch))
		for step in 244:
			pop.day_clock=300.0+step*1.6
			game.social_time+=0.2
			pop.tick(0.2)
		for p in makers:
			var f:=life.friend_of(p)
			var plan:Dictionary=gifts.plans[p.resident_id]
			t.expect(plan.progress==Keepsakes.SECONDS and plan.day<0 and p.route_index==3 and p.position.distance_to(p.route[3])<6,"reached job, finished "+p.npc_name+str([p.activity,plan.progress]))
			t.expect(gifts.design_for(f).is_empty() and gifts.account(f)=="" and not gifts.exchange(p,f),"never hand over at work "+p.npc_name)
		for step in 144:
			pop.day_clock=690.0+step*1.6
			game.social_time+=0.2
			pop.tick(0.2)
		var copy:=Keepsakes.new()
		copy.restore(JSON.parse_string(JSON.stringify(gifts.plans)))
		for p in makers:
			var f:=life.friend_of(p)
			var design:Array=KeepsakeStories.pair(p.neighbor)[2+branch]
			var gift:String=design[1]
			t.expect(StreetLife.can_meet(p,f) and gifts.plans[p.resident_id].day==6+branch*2,"met in person "+gift+str([p.activity,f.activity]))
			t.expect(copy.design_for(f)==design and copy.account(p).contains(design[4]) and copy.account(f).contains(design[3]),"distinct memories after reload "+gift)
			t.expect(not gifts.exchange(f,p) and not gifts.exchange(p,f) and not StreetLife.last_memory(p,["given"],f.resident_id).is_empty() and not StreetLife.last_memory(f,["received"],p.resident_id).is_empty(),"one handover with two records "+gift)
			t.expect(p.social.affinity==2 and f.social.affinity==0 and p.social.met and not f.social.met,"delivery keeps the one conversation reward, friend remains a stranger "+gift)
			t.expect(gifts.later(p)=="" and not gifts.revisit(f,p),"no same-day account "+gift)
		s._at(710,7+branch*2)
		game.social_time+=MountainJourney.DAY
		for p in makers:
			var f:=life.friend_of(p)
			var gift:String=gifts.design_for(p)[1]
			var lines:Array=KeepsakeStories.LATER[gift]
			life._reunion(f,p)
			life._reunion(p,f)
			t.expect(gifts.noon(p)==lines[0] and gifts.noon(f)==lines[1] and not gifts.revisit(p,f),"one follow-up, either arrival order "+gift)
		copy.restore(JSON.parse_string(JSON.stringify(gifts.plans)))
		for p in makers:
			var f:=life.friend_of(p)
			t.expect(copy.later(f)!="" and copy.later(p).contains(copy.later(f)) and copy.later(f)==gifts.later(f),"retained answers "+p.npc_name)

static func _thanks(s:RefCounted) -> void:
	var pop:PopulationSystem=s.game.population
	pop.load_data(null,true)
	s._people()
	var life:=pop.streets
	var gifts:=life.keepsakes
	var p:WorldPerson=pop.actors[MAKER]
	var f:=life.friend_of(p)
	s._at(490,11)
	p.position=p.route[3]
	p.route_index=3
	f.position=p.position+Vector2(20,0)
	p.hp=p.max_hp*0.55
	f.ensure_possessions()
	f.carried_items.bandage=1
	gifts.work(p,f,0.2)
	s.t.expect(gifts.plans.is_empty(),"neither a visit nor an injury alone causes a thank-you gift")
	s.t.expect(life._aid(f,p,0.2) and not f.carried_items.has("bandage"),"partner actually spends the bandage")
	gifts.work(p,f,0.2)
	s.t.expect(gifts.plans.get(MAKER,{}).get("thanks",false) and gifts.account(p).contains("谢礼") and gifts.design_for(f).is_empty(),"a rescued person makes a private choice")
	var copy:=Keepsakes.new()
	copy.restore(JSON.parse_string(JSON.stringify(gifts.plans)))
	s.t.expect(copy.account(p).contains("谢礼") and p.conversation.is_empty() and not p.social.met and not f.social.met and p.social.affinity==0 and f.social.affinity==0,"mutual aid is independent of the player")
