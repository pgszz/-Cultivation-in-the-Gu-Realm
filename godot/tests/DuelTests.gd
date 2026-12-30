extends "res://tests/ShangCityTests.gd"

var review:DuelRules

func run(main:Node) -> void:
	game=main
	city=game.shang_city
	test.game=game
	game.set_process(false)
	_contacts()
	_defence()
	_resources()
	_replay()
	_pressure()
	_precision()
	_gu_arts()
	_waves()
	_stream_rules()
	_matchups()
	await test.start_character(false)
	game.player.position=Vector2(512,1040)
	test.expect(city.enter(),"enter city")
	approach("arena")
	await _practice()
	print("DUELTEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	game.get_tree().quit(0 if test.failures.is_empty() else 1)

func _practice() -> void:
	await test.key(KEY_E)
	await shot("training_menu")
	await click_action("Practice")
	var room:=city.ui.practice
	test.expect(room!=null and game.paused and not city.bout,"practice without starting paid bout")
	if room==null: return
	await shot("training")
	room.set_process(false)
	test.expect(room.duel.fighters[0].essence==0 and room.duel.fighters[1].essence==0,"mortals train without essence")
	await test.key(KEY_1)
	test.expect(not room.started and room.pending=="","mortals cannot cast")
	await test.key(KEY_ESCAPE)
	test.expect(city.ui.visible and city.ui.practice==null and game.paused and city.ui.panel.visible,"leave to arena")
	CanonTests.prepare_cultivator(game)
	var book:GuManager=game.get_node("/root/Gus")
	var ids:=["stream_gu","moon_blade","white_boar","ice_lance","wind_shear"]
	for j in ids.size():
		var item:=book.add_gu(ids[j])
		item.location="bag" if j==1 else "aperture"
		game.player.skill_slots[GuBar.WIDTH-1-j]=item.id
	game.player.rank=1
	var before:Dictionary=game._snapshot().duplicate(true)
	var path:String=game.character_saves.path_for(game.character_id)
	var on_disk:=FileAccess.get_file_as_string(path)
	await click_action("Practice")
	room=city.ui.practice
	room.set_process(false)
	test.expect(room.duel.fighters[0].essence==60 and room.duel.fighters[1].essence==60,"both practice profiles have equal essence")
	await test.key(KEY_TAB)
	test.expect(not game.journal.visible and game.paused,"modal consumes tab")
	_mouse(room,MOUSE_BUTTON_LEFT,true)
	room._process(12.0/60)
	test.expect(room.duel.fighters[0].action=="heavy" and room.duel.fighters[1].action=="moon","shift-click winds up, partner casts by same rules")
	_mouse(room,MOUSE_BUTTON_RIGHT)
	room._process(1.0/60)
	test.expect(room.duel.fighters[0].action=="recover" and room.duel.fighters[0].guard_ready==0,"right press feints instead of blocking")
	room._process(22.0/60)
	await test.key(KEY_SPACE)
	room._process(1.0/60)
	test.expect(room.duel.fighters[0].action=="dash","space spent on movement")
	room._process(18.0/60)
	await test.key(KEY_1)
	room._process(1.0/60)
	test.expect(room.duel.fighters[0].essence==45,"one practice blade spent")
	room._process(25.0/60)
	for frame in 300:
		if room.duel.winner!=DuelRules.PLAYING: break
		room._process(0.1)
	test.expect(room.duel.winner==1 and room.duel.fighters[0].hp==0,"partner can actually finish an inactive player")
	await shot("training_result")
	await test.key(KEY_R)
	test.expect(room.duel.tick==0 and room.duel.fighters[0].hp==100 and not room.started,"restart resets only the sparring actors")
	room.duel=_pair()
	room.duel.fighters[1].hp=9
	_mouse(room,MOUSE_BUTTON_LEFT)
	for j in 18: room._process(1.0/60)
	test.expect(room.duel.winner==0 and room.duel.fighters[0].hp==91,"left click finishes a practice round and still takes the simultaneous reply")
	test.expect(game._snapshot()==before and FileAccess.get_file_as_string(path)==on_disk,"no prize, score or save on practice victory")
	await test.key(KEY_R)
	_mouse(room,MOUSE_BUTTON_RIGHT)
	room._process(1.0/60)
	test.expect(room.duel.fighters[0].action=="guard" and room.duel.fighters[0].stamina==85,"right click guard in the viewport")
	room._restart()
	for i in 2: room.duel.equip(i,DuelGu.SETS["月刃守势"])
	_aim_at_partner(room)
	await test.key(KEY_1)
	for j in 38: room._process(1.0/60)
	test.expect(room.duel.blades.size()==2,"real simultaneous casts in flight")
	await shot("training_moon")
	for j in 13: room._process(1.0/60)
	test.expect(room.clashes.bursts.size()==1 and room.duel.blades.is_empty(),"one clash at the actual contact")
	await shot("training_clash")
	room._restart()
	await test.key(KEY_G)
	test.expect(room.loadout.open and not room.started,"pre-match loadout")
	await _pick(room,"set","湿身追冻")
	await _pick(room,"slot",GuBar.WIDTH)
	await _pick(room,"set","风卷流焰")
	await _pick(room,"slot",1)
	await shot("training_loadout")
	await _pick(room,"confirm",0)
	test.expect(not room.loadout.open and room.duel.fighters[0].slots==DuelGu.row(DuelGu.SETS["湿身追冻"]) and room.duel.fighters[1].slots==DuelGu.row(DuelGu.SETS["风卷流焰"]),"set both sides without throwing a punch")
	await test.key(KEY_G)
	await _pick(room,"slot",2)
	await _pick(room,"gu","stone_pellet")
	await _pick(room,"slot",GuBar.WIDTH-1)
	await _pick(room,"gu","wind_shear")
	await test.key(KEY_ENTER)
	_aim_at_partner(room)
	await test.key(KEY_3)
	room._process(1.0/60)
	test.expect(room.duel.fighters[0].action=="stone_pellet" and room.duel.fighters[0].essence==43,"custom third slot pays its own cost")
	await test.key(KEY_G)
	test.expect(not room.loadout.open,"no mid-duel swaps")
	for j in 80:
		room._process(1.0/60)
		if room.clashes.bursts.size()>0: break
	test.expect(room.duel.fighters[0].clashes>0,"equipped third slot meets real partner shot")
	room._restart()
	await test.key(KEY_G)
	await test.key(KEY_Q)
	var copied:Array=room.loadout.picks[0]
	test.expect(copied.size()==GuBar.WIDTH and copied[8]=="stream_gu" and copied[4]=="wind_shear" and copied[5]=="" and copied[6]=="" and copied[7]=="","copy including ninth slot, omitting above-rank, noncombat and external instances")
	test.expect(game._snapshot()==before,"reading shortcuts leaves real equipment untouched")
	await test.key(KEY_ESCAPE)
	_aim_at_partner(room)
	await test.key(KEY_2)
	room._process(1.0/60)
	test.expect(room.duel.fighters[0].action=="ice_lance","restart preserves chosen second slot, cancel discards pending changes")
	room._restart()
	_aim_at_partner(room)
	await test.key(KEY_9)
	room._process(1.0/60)
	test.expect(room.duel.fighters[0].action=="wind_shear" and room.duel.fighters[0].cooldowns.has("wind_shear"),"ninth slot takes independent input")
	await shot("training_nine")
	if OS.get_environment("GUDAO_DUEL_PREVIEW")=="1": await _capture_waves(room)
	await _practice_streams(room)
	room._restart()
	room.duel=_pair(118)
	room.duel.fighters[1].cooldowns["moon_blade"]=100
	_mouse(room,MOUSE_BUTTON_LEFT,true)
	for j in 19: room._process(1.0/60)
	await shot("training_melee")
	room._restart()
	room.duel=_pair()
	room.duel.fighters[0].hp=21
	room.started=true
	_press(room.duel,"","heavy")
	room._after_step()
	_wait(room.duel,24)
	_press(room.duel,"dash","",Vector2.DOWN)
	_wait(room.duel,8)
	room._after_step()
	room._render(1.0/60)
	test.expect(room.duel.fighters[0].evades==1 and room.impact_kind[0]=="evade","dodge feedback from the actual resolved exchange")
	await shot("training_evade")
	room.duel=review
	room._render(0.25)
	await shot("training_review")
	room._restart()
	_mouse(room,MOUSE_BUTTON_LEFT)
	room._process(1.0/60)
	await test.key(KEY_ESCAPE)
	test.expect(city.ui.visible and city.ui.practice==null and not game._world_attack_held,"exit mid-action without leaking clicks")
	test.expect(game._snapshot()==before and not game.player.dead,"world state, currency, Gu, stamina, body and arena scores unchanged")
	test.expect(not on_disk.is_empty() and FileAccess.get_file_as_string(path)==on_disk and not game.character_saves.is_dead(game.character_id),"no save rewrite or death lock from practice")
	await test.key(KEY_ESCAPE)
	test.expect(not game.paused and not city.ui.visible,"return to open world")
	city.ui.open("arena")
	await click_action("Practice")
	city.ui.close()
	test.expect(city.ui.practice==null and not game.paused and city.ui.panel.visible,"external close cleans up the practice")
	city.bout=true
	city.ui.open("arena")
	city.ui.start_practice()
	test.expect(city.ui.practice==null and not city.ui.buttons.has("Practice"),"cannot overlay practice on a paid bout")
	city.ui.close()
	city.bout=false
	game.player.position=ShangCityData.ORIGIN+ShangCityData.GATE
	city.ui.open("arena")
	city.ui.start_practice()
	test.expect(city.ui.practice==null and city.ui.buttons.Practice.disabled,"training cannot start remotely")
	city.ui.close()

func _mouse(room:DuelPractice, button:int, shift:=false) -> void:
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=button
		event.pressed=pressed
		event.shift_pressed=shift
		event.position=room._origin()+room.duel.fighters[1].pos
		game.get_viewport().push_input(event,true)

func _pair(gap:=72.0) -> DuelRules:
	var d:=DuelRules.new()
	d.fighters[0].pos=Vector2(400,190)
	d.fighters[1].pos=Vector2(400+gap,190)
	return d

func _press(d:DuelRules, left:="", right:="", move:=Vector2.ZERO, other:=Vector2.ZERO) -> void:
	d.step(DuelRules.Intent.new(move,Vector2.RIGHT,left),DuelRules.Intent.new(other,Vector2.LEFT,right))

func _wait(d:DuelRules, frames:int) -> void:
	for j in frames: _press(d)

func _contacts() -> void:
	var d:=_pair()
	_press(d,"light","light")
	_wait(d,16)
	test.expect(d.fighters[0].hp==100 and d.fighters[1].hp==100,"no damage before the advertised light impact")
	_press(d)
	test.expect(d.fighters[0].hp==91 and d.fighters[1].hp==91,"both punches connect on one tick")
	_wait(d,90)
	test.expect(d.fighters[0].hits==1 and d.fighters[1].hits==1,"no repeated attacks or bonus without a fresh press")
	var reverse:=_pair()
	reverse.fighters.reverse()
	d=_pair()
	for j in 34:
		var light:=DuelRules.Intent.new(Vector2.ZERO,Vector2.RIGHT,"light" if j==16 else "")
		var heavy:=DuelRules.Intent.new(Vector2.ZERO,Vector2.LEFT,"heavy" if j==0 else "")
		d.step(light,heavy)
		reverse.step(heavy,light)
	test.expect(d.fighters[0].hp==81 and d.fighters[1].hp==91 and _state(d.fighters[0])==_state(reverse.fighters[1]) and _state(d.fighters[1])==_state(reverse.fighters[0]),"simultaneous different moves exchange damage and push identically in either order")
	d=_pair(42)
	for f in d.fighters: f.hp=19
	_press(d,"heavy","heavy")
	_wait(d,33)
	test.expect(d.fighters[0].pos.x<d.fighters[1].pos.x and d.fighters[0].pos.distance_to(d.fighters[1].pos)>=41.99,"lunges cannot cross through each other")
	test.expect(d.winner==DuelRules.DRAW and d.fighters[0].hp==0 and d.fighters[1].hp==0,"simultaneous final blows draw")
	_press(d,"moon","guard")
	test.expect(d.tick==34 and d.events.is_empty() and d.blades.is_empty(),"finished round is sealed")
	d=_pair()
	d.tick=DuelRules.LIMIT-1
	_press(d)
	test.expect(d.winner==DuelRules.DRAW,"equal time-out")
	d=_pair()
	d.tick=DuelRules.LIMIT-18
	_press(d,"","light")
	_wait(d,17)
	test.expect(d.winner==1,"apply both hits before time-out verdict")
	d=_pair()
	_press(d,"heavy","light")
	_wait(d,17)
	test.expect(d.fighters[0].action=="stun" and d.fighters[0].hp==91,"fast jab interrupts telegraphed heavy")
	_wait(d,8)
	_press(d,"heavy")
	_wait(d,6)
	_press(d,"","light")
	_wait(d,17)
	test.expect(d.fighters[0].hp==82 and d.fighters[0].action=="heavy","one second protection prevents repeat control but allows damage")
	_wait(d,10)
	test.expect(d.fighters[1].hp==81,"protected fighter can actually finish a heavy")
	d=_pair()
	_press(d,"heavy")
	_wait(d,15)
	_press(d,"","dash",Vector2.ZERO,Vector2.DOWN)
	_wait(d,17)
	test.expect(d.fighters[1].hp==100 and d.fighters[0].feedback=="落空","committed heavy can be sidestepped")
	d=_pair()
	_press(d,"light")
	_wait(d,15)
	_press(d,"","dash",Vector2.ZERO,Vector2.LEFT)
	_press(d)
	test.expect(d.fighters[1].hp==91,"dash inside strike is not invulnerable")
	d=_pair(185)
	_press(d,"heavy")
	_wait(d,33)
	test.expect(d.fighters[1].hp==100,"range uses actual positions at contact")

func _defence() -> void:
	var d:=_pair()
	_press(d,"light")
	_wait(d,11)
	_press(d,"","guard")
	_wait(d,5)
	test.expect(d.fighters[1].parries==1 and d.fighters[1].hp==100 and d.fighters[0].ready==34,"sixth tick parries without clearing the attacker's recovery")
	_wait(d,4)
	_press(d,"","light")
	test.expect(d.fighters[1].counter and d.fighters[1].counter_until==0,"counter requires a separate light input and consumes the token")
	_wait(d,10)
	_press(d,"guard")
	_wait(d,6)
	test.expect(d.fighters[0].hp==95,"defender of a counter still gets to block it")
	d=_pair()
	_press(d,"light")
	_wait(d,10)
	_press(d,"","guard")
	_wait(d,6)
	test.expect(d.fighters[1].hp==96 and d.fighters[1].parries==0,"seventh tick is ordinary guard")
	d=_pair()
	_press(d,"light")
	_wait(d,13)
	d.step(DuelRules.Intent.new(),DuelRules.Intent.new(Vector2.ZERO,Vector2.RIGHT,"guard"))
	_wait(d,3)
	test.expect(d.fighters[1].hp==91,"guard has a blind side")
	d=_pair()
	_press(d,"heavy")
	_wait(d,16)
	_press(d,"","guard")
	_wait(d,16)
	test.expect(d.fighters[1].hp==81 and d.fighters[1].action=="stun","heavy breaks a held ordinary guard")
	d=_pair()
	_press(d,"heavy")
	_wait(d,30)
	_press(d,"","guard")
	_wait(d,2)
	test.expect(d.fighters[1].hp==100 and d.fighters[1].parries==1,"well timed guard beats a heavy")
	_wait(d,4)
	_press(d,"","light")
	_wait(d,17)
	test.expect(d.fighters[0].hp==87,"bounded 9+4 counter, no instant stun or combo multiplier")
	d=_pair()
	_press(d,"heavy","guard")
	_wait(d,13)
	_press(d,"guard","moon")
	test.expect(d.fighters[0].action=="recover" and d.fighters[0].stamina==77 and d.fighters[0].guard_ready==0,"early feint costs the heavy and never provides a free guard")
	test.expect(d.fighters[1].essence==60 and d.fighters[1].action=="guard","cannot cast while guarding")
	_press(d,"light")
	test.expect(d.fighters[0].action=="recover","feint recovery cannot be cancelled")
	_wait(d,19)
	_press(d,"","guard")
	test.expect(d.fighters[1].action=="" and d.fighters[1].guard_ready>36,"empty guard has a vulnerable cooldown")
	d=_pair()
	_press(d,"heavy")
	_wait(d,14)
	_press(d,"guard")
	test.expect(d.fighters[0].action=="heavy","no last-instant feint")
	_wait(d,18)
	_press(d,"guard")
	test.expect(d.fighters[0].action=="recover","cannot guard during committed recovery")
	d=_pair()
	_press(d,"light")
	_wait(d,27)
	_press(d,"guard")
	_wait(d,4)
	test.expect(d.fighters[0].action=="recover" and d.fighters[0].guard_ready==0,"buffer never shortens recovery or spends early")
	d.step(DuelRules.Intent.new(Vector2.ZERO,Vector2.LEFT),DuelRules.Intent.new())
	test.expect(d.fighters[0].action=="guard" and d.fighters[0].facing==Vector2.RIGHT and d.fighters[0].guard_ready==94,"last five ticks buffer exactly one action with the original aim")
	_wait(d,75)
	test.expect(d.fighters[0].action=="" and d.fighters[0].guard_ready==94,"buffer cannot replay")
	d=_pair()
	_press(d,"light")
	_wait(d,26)
	_press(d,"guard")
	_wait(d,6)
	test.expect(d.fighters[0].action=="","earlier presses expire instead of auto-defending")

func _resources() -> void:
	var d:=_pair(300)
	_press(d,"moon")
	_wait(d,23)
	test.expect(d.blades.is_empty() and d.fighters[0].essence==45,"cast spends once before release")
	_wait(d,2)
	test.expect(d.blades.size()==1 and d.fighters[1].hp==100,"visible projectile needs flight time")
	_wait(d,17)
	_press(d,"moon")
	test.expect(d.fighters[0].essence==45 and d.fighters[0].action=="","cast cooldown enforced after recovery")
	_wait(d,40)
	test.expect(d.fighters[1].hp==86 and d.blades.is_empty(),"one blade strikes only once")
	d=_pair(300)
	for f in d.fighters: f.hp=14
	_press(d,"moon","moon")
	_wait(d,75)
	test.expect(d.winner==DuelRules.PLAYING and d.blades.is_empty() and d.fighters[0].hp==14 and d.fighters[1].hp==14 and d.fighters[0].clashes==1,"equal head-on blades cancel before either knockout")
	d=_pair(300)
	_press(d,"moon")
	_wait(d,28)
	_press(d,"","dash",Vector2.ZERO,Vector2.UP)
	_wait(d,70)
	test.expect(d.fighters[1].hp==100 and d.blades.is_empty(),"sidestep live projectile")
	d=_pair(72)
	_press(d,"moon")
	_wait(d,28)
	_press(d,"","guard")
	_wait(d,5)
	test.expect(d.fighters[1].hp==95 and d.fighters[1].parries==0,"moon can be reduced but never grants a counter")
	d=_pair()
	_press(d,"moon","light")
	_wait(d,35)
	test.expect(d.blades.is_empty() and d.fighters[0].essence==45 and d.fighters[1].hp==100,"interrupted cast loses its payment")
	d=_pair()
	d.fighters[0].stamina=0
	_press(d,"light","unknown",Vector2(8,6))
	test.expect(d.fighters[0].action=="" and d.fighters[1].action=="" and is_equal_approx(d.fighters[0].pos.distance_to(Vector2(400,190)),3.5),"no stamina still permits walking, move vector bounded, unknown intent ignored")
	_wait(d,74)
	_press(d,"dash")
	test.expect(d.fighters[0].action=="dash","regenerate to dodge")
	_wait(d,35)
	_press(d,"dash")
	test.expect(d.fighters[0].action=="","no chain dash")
	d=_pair(580)
	for j in 5:
		_press(d,"moon")
		_wait(d,107)
	test.expect(d.fighters[0].essence==0 and d.fighters[1].hp==100 and d.fighters[0].cooldowns.moon_blade==433,"four casts only, finite reach and no negative resources")

func _state(f:DuelRules.Fighter) -> Array:
	return [f.pos,f.facing,f.hp,f.stamina,f.essence,f.action,f.ready,f.began,f.guard_ready,f.cooldowns.duplicate(),f.effects.duplicate(),f.primed.duplicate(),f.dash_ready,f.counter_until,f.protected_until,f.parries,f.hits,f.evades,f.misses,f.interrupts,f.breaks,f.counters,f.dash_origin,f.dash_clean,f.last_hit,f.last_hurt_tick]

func _script(d:DuelRules) -> Array:
	var t:=d.tick%240
	var a:={0:"moon",49:"dash",72:"light",108:"heavy",119:"guard",141:"light",188:"guard"}
	var b:={0:"dash",23:"heavy",88:"guard",123:"light",160:"moon",208:"light"}
	var face:=d.fighters[0].pos.direction_to(d.fighters[1].pos)
	return [DuelRules.Intent.new(face if t<140 else -face,face,a.get(t,"")),DuelRules.Intent.new(face.orthogonal() if t<=24 else -face,-face,b.get(t,""))]

func _replay() -> void:
	var d:=DuelRules.new()
	var swapped:=DuelRules.new()
	swapped.fighters.reverse()
	var equal:=true
	for i in 1800:
		var pair:=_script(d)
		d.step(pair[0],pair[1])
		swapped.step(pair[1],pair[0])
		for side in 2:
			if _state(d.fighters[side])!=_state(swapped.fighters[1-side]): equal=false
		if d.winner!=DuelRules.PLAYING: break
	test.expect(equal and d.fighters[0].hits>0 and d.fighters[1].hits>0,"independent input streams still match each tick after reversing seat order")
	test.expect(d.winner==swapped.winner if d.winner in [DuelRules.PLAYING,DuelRules.DRAW] else d.winner==1-swapped.winner,"swapped outcome")
	print("DUEL mirrored ticks=%d hp=%d/%d hits=%d/%d"%[d.tick,d.fighters[0].hp,d.fighters[1].hp,d.fighters[0].hits,d.fighters[1].hits])
	for fps in [30,60,120]:
		var other:=DuelRules.new()
		for j in 30*fps: other.advance(1.0/fps,_script.bind(other))
		test.expect(other.tick==d.tick and other.winner==d.winner and _state(other.fighters[0])==_state(d.fighters[0]) and _state(other.fighters[1])==_state(d.fighters[1]),"same per-tick inputs at %d FPS"%fps)
	for mortal in [true,false]:
		d=DuelRules.new(mortal)
		var partner:=DuelPartner.new()
		for i in 1800:
			d.step(DuelRules.Intent.new(),partner.intent(d,1))
			if d.winner!=DuelRules.PLAYING: break
		test.expect(d.winner==1 and d.tick>300,"standing still is dangerous but never a one-shot")
		print("DUEL mortal=%s idle defeated tick=%d hits=%d"%[mortal,d.tick,d.fighters[1].hits])

# 固定策略试打，使用与界面完全相同的陪练和按键意图。
func _pressure() -> void:
	for mortal in [true,false]:
		for style in ["jab","heavy","guard","retreat","read"]:
			var d:=DuelRules.new(mortal)
			var bot:=DuelPartner.new()
			while d.winner==DuelRules.PLAYING:
				var me:=d.fighters[0]
				var foe:=d.fighters[1]
				var face:=me.pos.direction_to(foe.pos)
				var gap:=me.pos.distance_to(foe.pos)
				var motion:=face if gap>70 else Vector2.ZERO
				var key:=""
				match style:
					"jab","heavy":
						if d.tick%7==0 and gap<110: key="light" if style=="jab" else "heavy"
					"guard":
						motion=Vector2.ZERO
						if d.tick%60==0: key="guard"
					"retreat":
						motion=-face
						if gap<150 and d.tick%6==0: key="dash"
						elif gap>230 and d.tick%108==0: key="moon"
					"read":
						if me.counter_until>d.tick: key="light"
						elif foe.action in ["heavy","light"] and d.tick-foe.began==DuelRules.MOVES[foe.action].wind-4: key="guard"
						elif foe.action=="recover" and gap<115 and me.ready<=d.tick+1: key="light"
				d.step(DuelRules.Intent.new(motion,face,key),bot.intent(d,1))
			var hero:=d.fighters[0]
			var partner:=d.fighters[1]
			if style=="jab":
				test.expect(partner.parries>0 and partner.counters>0 and d.winner==1,"partner can punish repeated light pressure")
			elif style=="read":
				test.expect(hero.parries>0 and hero.counters>0 and d.winner==0,"timed guards and counters can defeat the same partner")
				if not mortal: review=d
			else:
				test.expect(partner.hits>0 and hero.hp<100,"fixed %s policy does not prevent retaliation"%style)
			print("DUEL pressure mortal=%s strategy=%s t=%.2f hp=%d/%d parries=%d/%d"%[mortal,style,d.tick/60.0,d.fighters[0].hp,d.fighters[1].hp,d.fighters[0].parries,d.fighters[1].parries])

func _precision() -> void:
	var d:=_pair()
	_press(d,"heavy")
	_wait(d,24)
	_press(d,"","dash",Vector2.ZERO,Vector2.UP)
	_wait(d,8)
	var a:=d.fighters[0]
	var b:=d.fighters[1]
	test.expect(b.hp==100 and b.evades==1 and b.stamina==85 and b.counter_until==79,"last moment dash clears the arc, refunds eight and opens one counter")
	test.expect(a.misses==1 and a.ready==70,"whiffed heavy has extra recovery")
	_wait(d,8)
	var back:=b.pos.direction_to(a.pos)
	for j in 18: d.step(DuelRules.Intent.new(),DuelRules.Intent.new(back,back,"light" if j==0 else ""))
	test.expect(a.hp==87 and b.counters==1 and b.counter_until==0,"return to reach after dodge and hit exactly once")
	d=_pair()
	_press(d,"light")
	_wait(d,11)
	_press(d,"","guard")
	_wait(d,5)
	test.expect(d.fighters[1].stamina==93,"well timed parry refunds eight")
	_wait(d,4)
	_press(d,"","light")
	_wait(d,10)
	_press(d,"light")
	_wait(d,6)
	test.expect(d.fighters[0].hp==87 and d.fighters[0].action=="stun" and d.fighters[1].interrupts==1,"unblocked counter interrupts an unfinished jab")
	_wait(d,12)
	test.expect(d.fighters[1].hp==100,"cancelled jab cannot deal damage")
	d=_pair(200)
	_press(d,"light")
	_wait(d,11)
	_press(d,"","dash",Vector2.ZERO,Vector2.DOWN)
	_wait(d,5)
	test.expect(d.fighters[1].evades==0 and d.fighters[1].stamina==77 and d.fighters[0].ready==40,"already safe before dash gives no bonus and jab whiff is punishable")
	d=_pair()
	_press(d,"heavy")
	_wait(d,22)
	_press(d,"","dash",Vector2.ZERO,Vector2.DOWN)
	_wait(d,10)
	test.expect(d.fighters[1].hp==100 and d.fighters[1].evades==0,"early reposition is safe without refund")
	for straight in [false,true]:
		d=_pair(300)
		_press(d,"moon")
		_wait(d,53)
		_press(d,"","dash",Vector2.ZERO,Vector2.RIGHT if straight else Vector2.UP)
		_wait(d,7)
		test.expect(d.blades.size()==1 and d.fighters[1].evades==(0 if straight else 1),"only crossing out of a real projectile path gets rewarded")
		_wait(d,30)
		test.expect(d.fighters[1].hp==(86 if straight else 100),"fleeing along the moon path can still get hit")
	test.expect(DuelRules._crosses(Vector2(-30,0),Vector2(30,0)) and not DuelRules._crosses(Vector2(30,0),Vector2(30,0)),"relative sweep catches crossing and tolerates zero velocity")

	d=_pair()
	_press(d,"heavy")
	_wait(d,23)
	_press(d,"","dash",Vector2.ZERO,Vector2.UP)
	_wait(d,9)
	test.expect(d.fighters[1].evades==0,"first recovery tick is outside the dodge reward window")
	d=_pair()
	_press(d,"heavy")
	_wait(d,24)
	_press(d,"","dash",Vector2.ZERO,Vector2.UP)
	_wait(d,7)
	var blade:=DuelRules.Blade.new()
	blade.owner=0
	blade.pos=d.fighters[1].pos
	blade.direction=Vector2.RIGHT
	d.blades.append(blade)
	_press(d)
	test.expect(d.fighters[1].hp==86 and d.fighters[1].evades==0 and d.fighters[1].counter_until==0,"no clean dodge when a second threat lands on the same tick")
	d=_pair()
	_press(d,"heavy")
	_wait(d,21)
	_press(d,"","guard")
	_wait(d,11)
	test.expect(d.fighters[0].breaks==1 and d.fighters[1].last_damage==19 and d.fighters[1].last_hit=="heavy","break and impact statistics match actual damage")
	d=_pair()
	var bot:=DuelPartner.new()
	bot.turn=4
	d.fighters[0].parries=1
	for j in 13: d.step(DuelRules.Intent.new(),bot.intent(d,1))
	test.expect(d.fighters[1].action=="recover" and d.fighters[1].stamina==77 and d.fighters[1].guard_ready==0,"partner can precommit a paid feint under the same rules")

func _aim_at_partner(room:DuelPractice) -> void:
	var event:=InputEventMouseMotion.new()
	event.position=room._origin()+room.duel.fighters[1].pos
	game.get_viewport().push_input(event,true)

func _pick(room:DuelPractice,kind:String,value:Variant) -> void:
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	for b in room.loadout.buttons:
		if b.kind!=kind or b.value!=value: continue
		for pressed in [true,false]:
			var event:=InputEventMouseButton.new()
			event.position=room.loadout.origin+b.rect.get_center()
			event.button_index=MOUSE_BUTTON_LEFT
			event.pressed=pressed
			game.get_viewport().push_input(event,true)
		return
	test.expect(false,"loadout control missing "+kind+str(value))

func _gu_arts() -> void:
	var d:=_pair(240)
	test.expect(not d.equip(0,["moon_blade","moon_blade",""]) and not d.equip(0,["white_boar","",""]) and not d.equip(1,["little_light","",""]),"no duplicate, non-combat or unusable standalone support")
	test.expect(not DuelRules.new(true).equip(0,DuelGu.SETS["月刃守势"]),"mortals cannot borrow a spell set")
	_press(d,"ember_moth")
	test.expect(d.fighters[0].essence==60 and d.fighters[0].action=="" and not d.equip(0,DuelGu.SETS["风卷流焰"]),"unbound spell and changing a locked loadout both rejected")
	for id in GameData.GU_ORDER:
		if GameData.GU[id].skill.kind in ["proj","utility_projectile"]:
			test.expect(id in DuelGu.SHOTS,"all projectile templates are playable "+id)
	for id in DuelGu.book:
		d=_pair(300)
		var f:=d.fighters[0]
		f.hp=60
		f.stamina=55
		f.effects={"slow":90,"burn":90,"poison":90}
		var ok:=d.equip(0,[id,"moon_blade" if id=="little_light" else "",""])
		if ElementJet.only(id):
			for frame in range(DuelGu.book[id].wind+1):
				d.step(DuelRules.Intent.new(Vector2.ZERO,Vector2.RIGHT,id if frame==0 else "",id),DuelRules.Intent.new())
			test.expect(ok and f.channel==id and f.essence==60-DuelGu.book[id].price and d.blades.is_empty(),"paid stream-only release of "+id)
			continue
		_press(d,DuelGu.key(id))
		var item:Dictionary=DuelGu.book[id]
		_wait(d,item.wind)
		var released:bool=f.cooldowns.has(id) and f.essence==60-item.price and f.action=="recover"
		if item.shot: released=released and d.blades.size()==GameData.GU[id].skill.get("count",1)
		elif item.duration>0: released=released and f.has(id)
		elif id in DuelGu.HEALS: released=released and f.hp>60
		elif id in DuelGu.CLEAN: released=released and f.effects.size()<3
		elif id=="dragon_cricket": released=released and is_equal_approx(f.pos.x,400+108*0.62)
		elif id=="vigor_grub": released=released and f.stamina>=85
		test.expect(ok and released,"paid release of "+id)
	d=_pair(300)
	d.equip(0,["dragon_cricket","",""])
	_press(d,"dragon_cricket")
	_wait(d,10)
	test.expect(d.fighters[0].pos.x==508,"unhindered leap travels full 108")
	d=_pair(64)
	for i in 2: d.equip(i,["dragon_cricket","",""])
	_press(d,"dragon_cricket","dragon_cricket")
	_wait(d,10)
	test.expect(d.fighters[1].pos.x-d.fighters[0].pos.x>=41.99,"opposed leaps cannot tunnel or exchange seats")
	for art in NpcGuArts.ARTS.values():
		d=_pair(350)
		d.equip(0,[art.support,art.main,""])
		_press(d,DuelGu.key(art.support))
		_wait(d,50)
		_press(d,DuelGu.key(art.main))
		_wait(d,DuelGu.book[art.main].wind)
		var found:=false
		for b in d.blades:
			if b.combo==art.name and b.force>GuClash.force(art.main,false): found=true
		test.expect(found and d.fighters[0].arts==1 and d.fighters[0].primed.is_empty(),"one paid combo "+art.name)
	d=_pair(300)
	d.equip(0,DuelGu.SETS["月刃守势"])
	_press(d,"little_light")
	_wait(d,191)
	_press(d,"moon")
	_wait(d,24)
	test.expect(d.fighters[0].arts==0 and d.blades[0].damage==14,"expired support cannot boost")
	d=_pair(180)
	d.equip(0,DuelGu.SETS["湿身追冻"])
	d.equip(1,["warm_pupa","",""])
	_press(d,"stream_gu")
	_wait(d,45)
	test.expect(d.fighters[1].has("wet") and d.fighters[1].has("slow"),"water applies before the follow-up")
	_press(d,"ice_lance")
	_wait(d,44)
	test.expect(d.fighters[1].has("frozen") and not d.fighters[1].has("wet"),"frost consumes wet and roots")
	_press(d,"","warm_pupa")
	_wait(d,5)
	test.expect(d.fighters[1].speed()==1.0,"root leaves cleansing available")
	for move in ["moon_blade","iron_drill"]:
		d=_pair(180)
		d.equip(0,[move,"",""])
		d.equip(1,["mirror_scale","",""])
		_press(d,DuelGu.key(move),"mirror_scale")
		_wait(d,65)
		test.expect(d.fighters[1].hp==(100 if move=="moon_blade" else 87) and d.fighters[1].shell==(3 if move=="moon_blade" else 17),"shell vs "+move)
	d=_pair(175)
	d.equip(0,["venom_gnat","",""])
	d.equip(1,["dew_moth","rain_pearl",""])
	_press(d,"venom_gnat","rain_pearl")
	_wait(d,51)
	var target:=d.fighters[1]
	test.expect(target.has("poison") and target.essence==60,"invalid cleanse costs nothing")
	_press(d,"","dew_moth")
	_wait(d,150)
	test.expect(target.hp==94 and not target.has("poison"),"antidote before first poison pulse")
	d=_pair(165)
	d.equip(0,["ember_moth","",""])
	d.equip(1,["cinder_coat","rain_pearl",""])
	_press(d,"ember_moth","cinder_coat")
	_wait(d,50)
	test.expect(d.fighters[1].hp==95 and d.fighters[1].has("burn"),"resistance reduces direct hit only")
	_press(d,"","rain_pearl")
	_wait(d,100)
	test.expect(d.fighters[1].hp==95 and not d.fighters[1].has("burn"),"rain stops later burn ticks")
	d=_pair(190)
	d.fighters[1].hp=75
	d.equip(1,["spring_cocoon","",""])
	_press(d,"moon","spring_cocoon")
	_wait(d,120)
	test.expect(d.fighters[1].hp==61 and d.fighters[1].healing=="","damage breaks regrowth")
	print("DUEL book=%d shots=%d sets=%d arts=%d"%[DuelGu.book.size(),DuelGu.SHOTS.size(),DuelGu.SETS.size(),NpcGuArts.ARTS.size()])

func _waves() -> void:
	test.expect(GuClash.crossing(Vector2(-120,0),Vector2(105,0),Vector2(-105,0),12)<0.6,"fast beams cannot pass through")
	test.expect(GuClash.crossing(Vector2(-120,27),Vector2(105,0),Vector2(-105,0),24)==INF and GuClash.crossing(Vector2(-120,0),Vector2(160,0),Vector2(10,0),24)==INF,"near miss and co-direction do not clash")
	var d:=_pair(320)
	d.equip(0,["stream_gu","",""])
	d.equip(1,["ember_moth","",""])
	_press(d,"stream_gu","ember_moth")
	_wait(d,100)
	test.expect(d.fighters[0].hp==100 and d.fighters[1].hp==95 and d.fighters[0].wins==1 and d.fighters[1].effects.is_empty(),"water over fire leaves half damage and no status")
	d=_pair(300)
	d.step(DuelRules.Intent.new(Vector2.ZERO,Vector2(1,0.25),"moon"),DuelRules.Intent.new(Vector2.ZERO,Vector2.LEFT,"moon"))
	_wait(d,95)
	test.expect(d.fighters[0].hp==86 and d.fighters[1].hp==100 and d.fighters[0].clashes==0,"off axis casts do not collide by timestamp alone")
	d=_pair(300)
	d.equip(0,DuelGu.SETS["月刃守势"])
	_press(d,"little_light")
	_wait(d,22)
	_press(d,"moon","moon")
	_wait(d,80)
	test.expect(d.fighters[0].wins==1 and d.fighters[1].hp==90 and d.fighters[0].essence==38,"assisted moon pierces basic moon and spends both costs")
	var pairs:=0
	var mismatches:=[]
	for a in DuelGu.SHOTS:
		for b in DuelGu.SHOTS:
			d=_pair(310)
			var other:=_pair(310)
			other.fighters.reverse()
			for side in 2:
				var id:String=a if side==0 else b
				d.equip(side,[id,"",""])
				other.equip(1-side,[id,"",""])
			for j in 125:
				var left:=DuelRules.Intent.new(Vector2.ZERO,Vector2.RIGHT,DuelGu.key(a) if j==0 else "")
				var right:=DuelRules.Intent.new(Vector2.ZERO,Vector2.LEFT,DuelGu.key(b) if j==0 else "")
				d.step(left,right)
				other.step(right,left)
			for side in 2:
				var one:=d.fighters[side]
				var two:=other.fighters[1-side]
				if _state(one)!=_state(two) or one.clashes!=two.clashes or one.wins!=two.wins: mismatches.append([a,b])
			pairs+=1
	test.expect(mismatches.is_empty(),"all ranged matchups swap symmetrically "+str(mismatches.slice(0,5)))
	print("DUEL swapped projectile pairs=%d mismatches=%d"%[pairs,mismatches.size()])

# 可选逐帧录制。左右各自按时间表提交意图，碰撞和伤害仍走同一套规则。
func _capture_waves(room:DuelPractice) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://duel_frames"))
	room._restart()
	room.duel.equip(0,["moon_blade","little_light","stream_gu"])
	room.duel.equip(1,["moon_blade","ember_moth","iron_skin"])
	room.started=true
	var left:={0:"moon",76:"little_light",112:"moon",200:"stream_gu"}
	var right:={0:"moon",112:"moon",200:"ember_moth"}
	for frame in 158:
		for j in 2:
			_press(room.duel,left.get(room.duel.tick,""),right.get(room.duel.tick,""))
			room._after_step()
		room._render(1.0/30)
		await game.get_tree().process_frame
		RenderingServer.force_draw()
		var result:=game.get_viewport().get_texture().get_image().save_png("res://duel_frames/%03d.png"%frame)
		if result!=OK:
			test.expect(false,"record clash sequence")
			return
	test.expect(room.duel.fighters[0].clashes==3 and room.duel.fighters[1].hp==85,"preview reproduces draw, supported moon and water over fire")

func _matchups() -> void:
	var results:={}
	for a in DuelGu.SETS:
		var wins:=PackedStringArray()
		var losses:=PackedStringArray()
		for b in DuelGu.SETS:
			var battle:=DuelRules.new()
			battle.equip(0,DuelGu.SETS[a])
			battle.equip(1,DuelGu.SETS[b])
			var left:=DuelPartner.new()
			var right:=DuelPartner.new()
			while battle.winner==DuelRules.PLAYING:
				battle.step(left.intent(battle,0),right.intent(battle,1))
			var first:=battle.fighters[0]
			var second:=battle.fighters[1]
			var result:=[first.hp,second.hp,battle.tick,first.clashes]
			if a==b:
				test.expect(battle.winner==DuelRules.DRAW,"mirror "+a)
			elif results.has(b+a):
				test.expect(results[b+a]==[second.hp,first.hp,battle.tick,second.clashes],"swap preset roles "+a+" "+b)
			results[a+b]=result
			if battle.winner==0: wins.append(b)
			elif battle.winner==1: losses.append(b)
		print("DUEL set=%s wins=%s losses=%s"%[a,str(wins),str(losses)])
	var duel:=_pair(215)
	duel.equip(0,DuelGu.SETS["解控回春"])
	duel.fighters[0].hp=60
	var healer:=DuelPartner.new()
	for j in 84: duel.step(healer.intent(duel,0),DuelRules.Intent.new())
	test.expect(duel.fighters[0].hp>60 and duel.fighters[0].pos.distance_to(duel.fighters[1].pos)>215,"regrowth partner protects the first healing pulse by making space")

func _stream_rules() -> void:
	var d:=_pair(300)
	d.equip(0,["sun_ember_scarab","red_lotus_moth",""])
	_press(d,"sun_ember_scarab")
	_wait(d,40)
	test.expect(d.fighters[0].essence==60 and d.blades.is_empty() and d.jets[0]==null,"sustained-only tap is free and creates no blade")
	for j in 30:
		d.step(DuelRules.Intent.new(Vector2.ZERO,Vector2.RIGHT,"red_lotus_moth" if j==0 else "","red_lotus_moth"),DuelRules.Intent.new())
	test.expect(d.blades.size()==5 and d.jets[0]==null,"red lotus remains a single fan while held")
	d=_pair(300)
	d.equip(0,["stream_gu","",""])
	d.equip(1,["ember_moth","",""])
	var meeting:=0.0
	for j in 120:
		d.step(DuelRules.Intent.new(Vector2.ZERO,Vector2.RIGHT,"stream_gu" if j==0 else "","stream_gu"),
			DuelRules.Intent.new(Vector2.ZERO,Vector2.LEFT,"ember_moth" if j==0 else "","ember_moth"))
		if j==26 and d.jets[0]!=null: meeting=d.jets[0].tip.x
	var a:=d.fighters[0]
	var b:=d.fighters[1]
	test.expect(a.hp==100 and b.hp==100 and a.clashes==1 and b.clashes==1 and d.clash_ticks>90,"sustained clash protects both and scores once")
	test.expect(d.jets[0]!=null and d.jets[1]!=null and d.jets[0].tip==d.jets[1].tip and d.jets[0].tip.x>meeting+45,"water drives shared contact toward fire")
	test.expect(a.essence==42 and b.essence==39 and d.blades.is_empty(),"paid opening and 12-tick renewals during clash")
	for j in 16:
		d.step(DuelRules.Intent.new(Vector2.ZERO,Vector2.RIGHT,"","stream_gu"),DuelRules.Intent.new())
	test.expect(b.hp<100 and b.has("wet") and d.jets[1]==null and d.clash_ticks==0,"release exposes caster to opposing water")
	a.essence=0
	for j in 13: d.step(DuelRules.Intent.new(Vector2.ZERO,Vector2.RIGHT,"","stream_gu"),DuelRules.Intent.new())
	test.expect(d.jets[0]==null and a.essence==0 and a.cooldowns.stream_gu>d.tick,"empty essence ends flow without debt")
	var first:=ElementJet.new("ember_moth",Vector2.ZERO,Vector2.RIGHT,180)
	var offset:=ElementJet.new("stream_gu",Vector2(170,27),Vector2.LEFT,180)
	test.expect(not ElementJet.meet(first,offset,1),"parallel but separate jets do not clash")
	var cross:=ElementJet.new("stream_gu",Vector2(80,-100),Vector2.DOWN,180)
	test.expect(ElementJet.meet(first,cross,0) and first.tip.distance_to(Vector2(80,0))<8,"oblique crossing meets at the intersection")

func _practice_streams(room:DuelPractice) -> void:
	room._restart()
	room.duel.equip(0,["ember_moth","red_lotus_moth","sun_ember_scarab"])
	room.duel.equip(1,["stream_gu","rain_needle",""])
	_aim_at_partner(room)
	var event:=InputEventKey.new()
	event.keycode=KEY_1
	event.pressed=true
	game.get_viewport().push_input(event,true)
	var record:=OS.get_environment("GUDAO_STREAM_PREVIEW")=="1"
	if record: DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://stream_frames"))
	for frame in 91:
		if frame==67:
			event.pressed=false
			game.get_viewport().push_input(event,true)
		room._process(1.0/30)
		if frame==44:
			test.expect(room.duel.clash_ticks>50 and room.attacks.layers.jet.quads.size()==2 and room.attacks.layers.steam.visible,"held practice key against real partner AI")
			await shot("stream_duel")
		if record:
			await game.get_tree().process_frame
			RenderingServer.force_draw()
			var err:=game.get_viewport().get_texture().get_image().save_png("res://stream_frames/%03d.png"%frame)
			if err!=OK:
				test.expect(false,"recorded practice streams")
				return
	test.expect(room.duel.jets[0]==null and room.duel.fighters[0].hp<100 and not room.attacks.layers.steam.visible,"physical key release stops flow while partner still fires")
