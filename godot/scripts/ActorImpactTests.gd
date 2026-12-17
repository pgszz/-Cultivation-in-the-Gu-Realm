class_name ActorImpactTests
extends RefCounted

const ORIGIN := HouseInterior.ORIGIN
const WALL := "interior:clinic:wall_w"
const BOX := "interior:clinic:storage"
const DT := 0.04
var suite: ArtAnimationTests
var game: Node
var p: Player
var victim: Npc

func run(t: ArtAnimationTests) -> void:
	suite=t
	game=t.game
	p=game.player
	var saved:Dictionary=JSON.parse_string(JSON.stringify(game._snapshot()))
	_tree_collision()
	game.enter_house(World.HOUSE_DATA[0])
	victim=game.residents.clinic
	var initial:=victim.position
	game.hud.hide()
	game.vitals.set_process(false)
	game.vitals.hide()
	await _collision(true)
	await _collision(false)
	_defence_and_contact()
	victim.position=initial
	game.exit_house(false)
	suite.expect(not p.impact.active and not victim.impact.active,"leaving room clears both actors' motion")
	p.impact.launch(p,game,Vector2.RIGHT,20)
	suite.expect(game._load_save(saved) and not p.impact.active and p.impact.height==0,"load cancels transient knockback")
	game.paused=false
	game.shake=0
	game.hud.show()
	game.vitals.set_process(true)
	game.vitals.show()
	p.atk_cd=0
	p.iframes=0
	p.animation.restore_dead(false)
	game.fx.clear_transients()

func _tree_collision() -> void:
	var world:World=game.world
	var npc:Npc=game.npc
	var previous:=npc.position
	game.paused=false
	for obj in world.destruction.objects.values():
		if obj.kind!="tree" or world.blocks.walk_height(obj.tile)!=0: continue
		var center:Vector2=obj.rect.get_center()
		var clear:=true
		for dx in range(32,161,8):
			var point:=center-Vector2(dx,0)
			if world.collides(point.x,point.y,npc.radius) or world.blocks.walk_height(TerrainLayers.cell_at(point))!=0:
				clear=false
				break
		if not clear: continue
		npc.position=center-Vector2(94,0)
		p.position=npc.position-Vector2(48,0)
		game.strike_world(center,1,22,"none",Vector2.ZERO,-1,false,obj.id,false)
		npc.impact.launch(npc,game,Vector2.RIGHT,33,true)
		npc.impact.advance(npc,game,0.8)
		suite.expect(world.destruction.broken(obj.id) and npc.position.x>center.x-30,"outdoor collision fells a weakened tree and opens its tile")
		suite.expect(not world.collides(npc.position.x,npc.position.y,npc.radius),"post-impact landing is passable")
		npc.position=previous
		return
	suite.expect(false,"find a straight path into a tree")

func _collision(wall: bool) -> void:
	var d:DestructionSystem=game.world.destruction
	var label:="impact_wall_" if wall else "impact_box_"
	var push:=Vector2.LEFT if wall else Vector2.RIGHT
	if not wall:
		game.strike_world(ORIGIN+Vector2(190,100),1,32,"none",Vector2.ZERO,-1,false,BOX,false)
		suite.expect(d.health(BOX)==28,"box begins damaged but solid")
		game.world.interior._process(1.2)
	victim.position=ORIGIN+(Vector2(-249,64) if wall else Vector2(66,106))
	p.position=victim.position-push*48
	p.dir=push.angle()
	victim.facing=(-push).angle()
	p.animation.restore_dead(false)
	victim.animation.restore_dead(false)
	p.animation.advance(0,false,p.dir)
	victim.animation.advance(0,false,victim.facing)
	p.atk_cd=0
	p.gu_effects.brute_left=5.0
	game.fx.clear_transients()
	game.shake=0
	game.set_camera_zoom(1.75)
	game._update_camera(0)
	game.camera.position=ORIGIN+(Vector2(-269,31) if wall else Vector2(114,70))
	game.camera.reset_smoothing()
	game.camera.force_update_scroll()
	game.paused=true
	p.queue_redraw()
	victim.queue_redraw()
	await game.get_tree().process_frame
	await suite.shot(label+"00")
	var hp:=victim.hp
	game.paused=false
	game.basic_attack(victim.position)
	suite.expect(victim.impact.active and victim.hp==hp-33,"brute melee launches on actual damage")
	var leftmost:=victim.position.x
	var peak:=0.0
	var compression:=0.0
	for i in range(1,31):
		game.paused=false
		victim.impact.advance(victim,game,DT)
		victim.animation.advance(DT,false,victim.facing)
		p.animation.advance(DT,false,p.dir)
		game.world.interior._process(DT)
		game.fx._process(DT)
		leftmost=minf(leftmost,victim.position.x)
		if i==4:
			var screen:Vector2=game.get_viewport().get_canvas_transform()*(victim.visual_position()+Vector2.UP*34)
			suite.expect(game.person_at_screen(screen)==victim,"inspection follows the airborne body")
		peak=maxf(peak,victim.impact.height)
		compression=maxf(compression,victim.impact.squash)
		game.paused=true
		p.queue_redraw()
		victim.queue_redraw()
		await game.get_tree().process_frame
		await suite.shot(label+"%02d"%i)
	suite.expect(peak>22 and compression>0.1 and not victim.impact.active and victim.impact.height==0,"arc, landing and recovery")
	suite.expect(victim.hp==hp-33,"contact does not apply the original damage twice")
	if wall:
		suite.expect(leftmost>=ORIGIN.x-326 and victim.position.x>leftmost+5,"solid wall stops and rebounds the actor")
		suite.expect(d.health(WALL)<200 and d.health(WALL)>171.4,"one wall segment takes one impact")
	else:
		suite.expect(d.broken(BOX) and victim.position.x>ORIGIN.x+140 and victim.position.x<ORIGIN.x+181,"box breaks and actor continues with less momentum")
		suite.expect(d.salvage_yield(BOX).is_empty(),"impact consumes salvage once")

func _defence_and_contact() -> void:
	game.paused=false
	p.gu_effects.brute_left=0
	p.iframes=0
	p.position=ORIGIN+Vector2(-90,90)
	victim.position=p.position+Vector2.RIGHT*56
	var hp:=p.hp
	p.shield=20
	game.damage_player(20,"none",Vector2.RIGHT)
	suite.expect(not p.impact.active and p.hp==hp and p.shield==0,"shield absorbs the full impulse")
	game.damage_player(2,"fire")
	game.damage_player(25,"none",Vector2.RIGHT)
	suite.expect(not p.impact.active and p.hp==hp-2,"damage over time and invulnerable hits cannot launch")
	p.iframes=0
	p.shield=10
	game.damage_player(21,"none",Vector2.LEFT)
	var start:=p.position
	game._update_player(0.08)
	suite.expect(p.position.x<start.x and p.impact.height==0,"partial shield reduces a heavy hit to ground recoil")
	game._update_player(0.4)
	p.iframes=0
	p.dash_t=0.1
	game.damage_player(20,"none",Vector2.RIGHT)
	game._update_player(0.08)
	suite.expect(p.impact.height>0 and p.dash_t==0 and not game._can_act(),"player launch interrupts dash and blocks input")
	game.paused=true
	var held:=p.position
	var lift:=p.impact.height
	p.impact.advance(p,game,0.8)
	suite.expect(p.position==held and p.impact.height==lift,"pause freezes flight")
	game.paused=false
	var other_hp:=victim.hp
	var other_pos:=victim.position
	game._update_player(0.8)
	victim.impact.advance(victim,game,0.8)
	suite.expect(victim.position.x>other_pos.x and victim.hp==other_hp and p.position.x<other_pos.x-25,"encounter pushes bystander without secondary damage")
	victim.position=ORIGIN+Vector2(-240,70)
	game.spawn_projectile(victim.position+Vector2(72,0),Vector2(-460,0),26,"none","player",{})
	game._update_projectiles(0.2)
	suite.expect(victim.impact.active and victim.impact.direction==Vector2.LEFT,"projectile carries its travel direction")
	var start_pos:=victim.position
	victim.impact.advance(victim,game,1.0)
	var end_pos:=victim.position
	victim.position=start_pos
	victim.impact.launch(victim,game,Vector2.LEFT,26)
	for i in 60: victim.impact.advance(victim,game,1.0/60)
	suite.expect(end_pos.x>=ORIGIN.x-326 and victim.position.distance_to(end_pos)<4,"large delta respects thin wall and agrees with small steps")
	# The eastern wall is intact. An enemy projectile should rebound the player once.
	p.body.reset_full()
	p.iframes=0
	p.position=ORIGIN+Vector2(271,0)
	p.shield=6
	hp=p.hp
	game.spawn_projectile(p.position-Vector2(72,0),Vector2(460,0),32,"none","enemy",{})
	game._update_projectiles(0.2)
	game._update_player(0.14)
	suite.expect(p.impact.height>0 and p.position.x>ORIGIN.x+300,"enemy projectile lifts player along its direction")
	game._update_player(0.65)
	suite.expect(p.hp==hp-26 and p.position.x<ORIGIN.x+325 and not p.impact.active,"player rebounds from wall, no extra damage")
	suite.expect(game.world.destruction.health("interior:clinic:wall_e")==200,"enemy impact cannot award salvage")
	p.impact.launch(p,game,Vector2.RIGHT,22)
	victim.impact.launch(victim,game,Vector2.LEFT,22)
