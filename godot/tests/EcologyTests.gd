extends RefCounted

var game:Node
var world:World
var wild:WildlifeSystem
var t:=CanonTests.new()
var guide:=TravelGuide.new()

func run(main:Node) -> void:
	game=main
	game.set_process(false)
	game.start_game()
	WildlifeTests.initial_population(game)
	t.game=game
	world=game.world
	wild=game.wildlife
	guide._build(world)
	game.camera.position_smoothing_enabled=false
	game.set_camera_zoom(1.5)
	_habitats()
	if t.failures.is_empty():
		game.paused=false
		await _family()
		await _hunt()
		_memory()
	print("ECOLOGYTEST checked=%d failures=%s"%[t.checked,t.failures])
	game.get_tree().quit(0 if t.failures.is_empty() else 1)

func _visit(pos:Vector2) -> void:
	game.player.position=pos
	game._snap_camera()
	game.fog.reveal(pos,game.fog.radius_world())

func _habitats() -> void:
	var places:={}
	var domains:={}
	var normal:=0
	var beasts:=0
	t.expect(wild.slots.size()==102 and wild.actors.size()==35,"only historical dens initialized globally")
	for h in WildlifeSystem.HABITATS:
		t.expect(not places.has(h.id),"unique den key "+h.id)
		places[h.id]=true
		if WildlifeData.MONSTERS.has(h.species): beasts+=1
		else: normal+=1
	for h in WildlifeSystem.REGIONAL_HABITATS:
		var home:=WildlifeSystem.center(h)
		var c:Vector2i=h.tile
		domains[h.region]=domains.get(h.region,0)+1
		t.expect(FiveRegions.region_at(c)==h.region and not world.water_at(home) and not wild.is_safe_area(home),"habitat on land "+h.id)
		var center_index:=GameData.surface_index(c.x,c.y)
		t.expect(world.south_terrain.relief[center_index]==0,"habitat at ground level "+h.id)
		var link:=guide._link(world.map,center_index)
		var walk:=not link.is_empty()
		var last:=c
		for index in link:
			var next:=GameData.surface_cell(index)
			var pt:=TerrainLayers.center(next)
			var mid:=pt.lerp(TerrainLayers.center(last),0.5)
			if world.collides(pt.x,pt.y,12,true) or world.collides(mid.x,mid.y,12,true) or not world.blocks.can_cross(last,next): walk=false
			last=next
		t.expect(walk,"connected on foot "+h.id+" "+str(c))
		_visit(home)
		t.expect(not wild.spawn_allowed(home,h),"never spawn under visitor "+h.id)
		_visit(home+Vector2(1320 if c.x<900 else -1320,0))
		wild.try_spawns()
		for i in int(h.capacity):
			var slot:String=h.id+":"+str(i)
			var actor:Enemy=wild.actors.get(slot)
			t.expect(actor!=null and actor.kind==h.species,"populate "+slot)
			if actor==null: continue
			t.expect(not world.water_at(actor.position) and not wild.is_safe_area(actor.position) and not world.collides(actor.position.x,actor.position.y,actor.data.radius+3),"dry spawn "+slot)
			var tile:=TerrainLayers.cell_at(actor.position)
			t.expect(not world.road_tiles.has(GameData.surface_index(tile.x,tile.y)),"clear roads "+slot)
	t.expect(domains=={"south":5,"north":5,"central":5,"east":5,"west":5},"five regional groups "+str(domains))
	t.expect(places.size()==41 and normal==32 and beasts==9,"bestiary lists "+str([places.size(),normal,beasts]))
	t.expect(wild.actors.size()==95,"35 historical plus 60 regional, southern dens still asleep "+str(wild.actors.size()))
	print("ECOLOGY habitats=",places.size()," domains=",domains," active=",wild.actors.size())

func _shot(id:String) -> void:
	for e:Enemy in wild.actors.values():
		e.visible=game.fog.can_see(e.position)
		if e.visible:
			e.wildlife_animation.sync_pose(e.radius)
			e.queue_redraw()
	game.logs.clear()
	game.zone_banner_time=0
	world.queue_redraw()
	game.player.queue_redraw()
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	t.expect(game.get_viewport().get_texture().get_image().save_png("res://shot_ecology_"+id+".png")==OK,"window "+id)

func _family() -> void:
	var fawn:Enemy=wild.actors["moon_deer:0"]
	var sister:Enemy=wild.actors["moon_deer:1"]
	var doe:Enemy=wild.actors["moon_deer:2"]
	var home:=doe.instincts.home
	_visit(home+Vector2(10,275))
	game.weather._override_region="central"
	game.weather._local_override="clear"
	game.day_time=60
	doe.position=home+Vector2(53,-4)
	fawn.position=home+Vector2(-64,12)
	sister.position=home+Vector2(-12,-65)
	WildInstinct.sense(wild)
	var old:=doe.position.distance_to(fawn.position)
	doe.instincts.next_browse=0
	sister.instincts.next_browse=0
	for member in [fawn,sister,doe]: game.update_enemy(member,0.1)
	t.expect(fawn.state=="follow" and fawn.position.distance_to(doe.position)<old,"juvenile follows living adult "+fawn.state)
	t.expect(doe.state=="browse" and doe.instincts.browse_left>0 and doe.wildlife_animation.behaviour=="browse","foraging reaches visible pose")
	wild.footprints.clear()
	fawn.instincts.trail_origin=fawn.position
	wild.footprints.advance(wild,0.25)
	var before:=wild.footprints.marks.size()
	for i in 5: game.update_enemy(fawn,0.1)
	wild.footprints.advance(wild,0.25)
	t.expect(wild.footprints.marks.size()>before,"following leaves a footprint")
	_visit(home+Vector2(8,80))
	await _shot("deer")
	wild.footprints.advance(wild,15.0)
	t.expect(wild.footprints.marks.is_empty(),"marks weather away")
	_visit(home+Vector2(0,285))
	game.day_time=161.0
	WildInstinct.sense(wild)
	game.update_enemy(doe,0.1)
	t.expect(doe.state=="sleep","night rest, deer "+doe.state)
	game.day_time=60
	game.weather._local_override="hail"
	WildInstinct.sense(wild)
	game.update_enemy(doe,0.1)
	t.expect(doe.state=="cover","local weather changes behaviour "+doe.state)
	game.weather._local_override="clear"
	# 选择无遮挡的观察方向，幼鹿离访客 254 像素，只有成年鹿能看见靠近的访客。
	var axis:=Vector2.ZERO
	for direction:Vector2 in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
		var visitor:=home+direction*184
		var adult:=home+direction*60
		var juvenile:=home-direction*70
		var sibling:=home-direction*45-direction.orthogonal()*55
		if world.collides(visitor.x,visitor.y,12) or world.collides(sibling.x,sibling.y,12): continue
		if world.collides(adult.x,adult.y,12) or world.collides(juvenile.x,juvenile.y,12): continue
		var retreat:=juvenile-direction*12
		if world.collides(retreat.x,retreat.y,12): continue
		if not WildInstinct.visible(world,adult,visitor) or not WildInstinct.visible(world,adult,juvenile): continue
		axis=direction
		doe.position=adult
		fawn.position=juvenile
		sister.position=sibling
		_visit(visitor)
		break
	t.expect(axis!=Vector2.ZERO,"clear line of sight for warning test")
	if axis==Vector2.ZERO: return
	t.expect(fawn.position.distance_to(game.player.position)>207 and sister.position.distance_to(game.player.position)>207,"outside direct warning range")
	WildInstinct.sense(wild)
	game.update_enemy(fawn,0.1)
	t.expect(fawn.state=="warn" and (home-fawn.position).dot(axis)>70,"fawn hears danger outside personal range "+fawn.state)
	var obstacle:=world._idx(TerrainLayers.cell_at(home).x,TerrainLayers.cell_at(home).y)
	var original:int=world.map[obstacle]
	world.map[obstacle]=GameData.T_TREE
	fawn.instincts.alarm_left=0
	WildInstinct.sense(wild)
	t.expect(fawn.instincts.alarm_left==0 and fawn.instincts.herd=="","wall blocks warning and following")
	world.map[obstacle]=original
	await _shot("alarm")

func _hunt() -> void:
	var predator:Enemy=wild.actors["steppe_wolf:1"]
	var victim:Enemy=wild.actors["steppe_deer:0"]
	var home:=predator.instincts.home
	game.weather._override_region="north"
	game.weather._local_override="clear"
	game.day_time=60
	_visit(home+Vector2(266,10))
	predator.position=home
	victim.position=home+Vector2(-61,0)
	predator.instincts.full_left=0
	predator.atk_cd=0
	WildInstinct.sense(wild)
	t.expect(predator.instincts.quarry==victim.wildlife_slot and victim.instincts.evading,"hunt and prey notice each other")
	var previous:=predator.position
	game.update_enemy(predator,0.1)
	game.update_enemy(victim,0.1)
	t.expect(predator.state=="hunt" and predator.position.x<previous.x and victim.state=="evade","real pursuit and escape")
	var hunter:WorldPerson=game.population.actors["neighbor_ge_camp_0"]
	var saved_position:=hunter.position
	hunter.position=home+Vector2(56,0)
	WildInstinct.sense(wild)
	t.expect(hunter.flee_left>0 and not StreetLife.last_memory(hunter,["beast"],predator.habitat_id).is_empty(),"local notices dangerous beast")
	t.expect(game.population.streets.answer(hunter,"terrain",false).contains("野狼"),"eyewitness can warn visitor")
	hunter.position=saved_position
	predator.position=home
	victim.position=home+Vector2(-30,0)
	predator.instincts.quarry=victim.wildlife_slot
	game.update_enemy(predator,0.01)
	t.expect(predator.state=="pounce" and predator.wildlife_animation.action=="attack","attack starts after closing in")
	var hp:=victim.hp
	var health:float=game.player.hp
	game.player.position=victim.position
	victim.position=home+Vector2(-105,0)
	game.update_enemy(predator,0.30)
	t.expect(victim.hp==hp and game.player.hp==health,"missed pounce cannot damage nearby player")
	_visit(home+Vector2(260,0))
	game.update_enemy(predator,0.5)
	predator.position=home
	victim.position=home+Vector2(-30,0)
	predator.atk_cd=0
	game.update_enemy(predator,0.01)
	var cell:=TerrainLayers.cell_at(home+Vector2(-21,0))
	var index:=world._idx(cell.x,cell.y)
	var previous_tile:int=world.map[index]
	world.map[index]=GameData.T_ROCK
	game.update_enemy(predator,0.30)
	t.expect(victim.hp==hp,"obstacle during windup blocks predation")
	world.map[index]=previous_tile
	game.update_enemy(predator,0.5)
	predator.position=home
	predator.atk_cd=0
	victim.position=home+Vector2(-29,0)
	victim.hp=2
	predator.instincts.quarry=victim.wildlife_slot
	game.update_enemy(predator,0.01)
	game.update_enemy(predator,0.18)
	_visit(home+Vector2(120,60))
	await _shot("hunt")
	var old_kills:int=game.kills
	var drops:Array=game.ground_drops.save_data()
	var wealth:int=game.player.crystals
	var cultivation:float=game.player.aperture.wall_progress
	game.player.position=home+Vector2(297,0)
	game._update_enemies(0.13)
	game._update_spawn(0.13)
	t.expect(victim.dead and not wild.actors.has(victim.wildlife_slot) and not game.enemies.has(victim),"natural death retired outside enemy iteration")
	t.expect(predator.instincts.feed_left>0 and predator.instincts.full_left>90 and not WildInstinct.awake_to_hunt(predator),"satiation interrupts hunting")
	t.expect(game.kills==old_kills and game.ground_drops.save_data()==drops and game.player.crystals==wealth and game.player.aperture.wall_progress==cultivation,"no player loot, kill or cultivation")
	t.expect(wild.slots[victim.wildlife_slot].generation==1 and wild.slots[victim.wildlife_slot].cooldown>290,"natural death leaves habitat cooldown")
	var full:=predator.instincts.full_left
	game.paused=true
	wild.tick(3)
	t.expect(predator.instincts.full_left==full,"pause holds satiation")
	game.paused=false

func _memory() -> void:
	var saved:=wild.save_data()
	var full:float=wild.actors["steppe_wolf:1"].instincts.full_left
	var n:=wild.actors.size()
	wild.load_data(JSON.parse_string(JSON.stringify(saved)))
	var hunter:Enemy=wild.actors["steppe_wolf:1"]
	t.expect(wild.actors.size()==n and is_equal_approx(hunter.instincts.full_left,full) and hunter.instincts.striking=="" and hunter.instincts.quarry=="","reload meal without replaying attack")
	t.expect(not wild.actors.has("steppe_deer:0") and wild.slots["steppe_deer:0"].cooldown>290,"natural loss survives reload")
	var old:=saved.duplicate(true)
	old.slots["steppe_wolf:1"].actor.erase("instinct")
	old.slots["moon_deer:0"].actor.instinct={"meal":"string","full":null,"browse":-123,"next":1200000}
	wild.load_data(old)
	var mind:WildInstinct=wild.actors["moon_deer:0"].instincts
	t.expect(mind.feed_left==0 and mind.next_browse==40 and mind.browse_left==0 and wild.actors["steppe_wolf:1"].instincts.full_left>0,"malformed and absent optional fields")
