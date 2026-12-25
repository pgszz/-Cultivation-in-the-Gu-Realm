class_name MaterialDamageTests
extends RefCounted

var game: Node
var suite: ArtAnimationTests
var bamboo_id: String

func run(t: ArtAnimationTests) -> void:
	suite=t
	game=t.game
	var saved:Dictionary=JSON.parse_string(JSON.stringify(game._snapshot()))
	game.hud.hide()
	game.paused=true
	await _ground()
	await _tree("tree",1)
	await _tree("bamboo",-1)
	await _interior()
	game._load_save(saved)
	game.hud.show()
	game.paused=false
	game.player.atk_cd=0
	game.player.animation.restore_dead(false)
	game.fx.clear_transients()

func _frame(name: String) -> void:
	game.fx.clear_transients()
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	await suite.shot(name)

func _focus(pos: Vector2) -> void:
	game.set_camera_zoom(1.75)
	game.shake=0
	game._update_camera(0)
	game.camera.position=pos
	game.camera.reset_smoothing()
	game.camera.force_update_scroll()
	game.fog.reveal(pos,460)
	game.world.queue_redraw()

func _ground() -> void:
	var b:TerrainLayers=game.world.blocks
	var cell:=Vector2i(16,34)
	var center:=TerrainLayers.center(cell)
	game.player.position=center+Vector2(0,82)
	_focus(center)
	await _frame("earth_before")
	for i in 5:
		game.hit_terrain(cell+Vector2i(i-2,0),9+i*8,Vector2.UP,false,false)
	suite.expect(b.floor_hp(cell,0)==23 and b.height_at(cell)==0,"surface hit damages the floor before excavation")
	await _frame("earth_cracks")
	for offset:Vector2i in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.LEFT,Vector2i.DOWN,Vector2i(1,1)]:
		game.hit_terrain(cell+offset,60,Vector2.UP,false,false)
	suite.expect(b.height_at(cell)==-1 and b.floor_hp(cell+Vector2i.RIGHT,0)==0 and b.floor_hp(cell+Vector2i.UP,0)==48,"connected pits leave adjacent intact ground untouched")
	suite.expect(not game.world.collides(center.x,center.y,12) and b.speed_multiplier(center,Vector2.RIGHT)<1 and b.hit(cell,0,99).is_empty(),"pits remain walkable, slow movement and cannot be mined twice")
	await _frame("earth_pit")
	var under:=TerrainLayers.cell_at(b.portals(1)[0].pos)
	b.hit(under,1,48)
	suite.expect(b.floor_hp(under,1)==0 and b.floor_hp(under,2)==48,"cave floor excavation is local to one layer")

func _tree(kind: String, side: int) -> void:
	var world:World=game.world
	var d:DestructionSystem=world.destruction
	var obj:Dictionary={}
	for entry in d.objects.values():
		if entry.kind!=kind or entry.tile.x<42 or entry.tile.y<20 or entry.tile.x>160: continue
		var clear:=true
		for dir:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN,Vector2i(-2,0),Vector2i(2,0),Vector2i(1,1),Vector2i(-1,1)]:
			var c:Vector2i=entry.tile+dir
			if world.is_solid_tile(world.tile_at(c.x,c.y)) or world.blocks.height_at(c)>0: clear=false
		for dx in range(-2,3):
			for dy in range(2,5):
				var c:Vector2i=entry.tile+Vector2i(dx,dy)
				if world.tile_at(c.x,c.y)==GameData.T_TREE: clear=false
		if clear:
			obj=entry
			break
	suite.expect(not obj.is_empty(),"found isolated "+kind)
	if obj.is_empty(): return
	var center:Vector2=obj.rect.get_center()
	game.player.position=center-Vector2(60*side,-28)
	_focus(center-Vector2(0,40))
	await _frame(kind+"_intact")
	var prop:WorldProp=obj.visual
	var push:=Vector2(side,0)
	game.strike_world(center-push*48,55,29,"none",push,0.9,false,obj.id,false)
	prop.advance_visual(0.4)
	prop.queue_redraw()
	suite.expect(prop.wood_impact==side and obj.hp==16 and world.collides(center.x,center.y,4),"directional notch preserves standing "+kind)
	await _frame(kind+"_notch")
	game.strike_world(center-push*48,55,32,"fire" if kind=="bamboo" else "none",push,0.9,false,obj.id,false)
	suite.expect(prop.broken and not world.collides(center.x,center.y,4) and d.salvage_yield(obj.id).is_empty(),"felled "+kind+" frees its tile and consumes salvage")
	if kind=="bamboo":
		bamboo_id=obj.id
		suite.expect(prop.wood_impact==-2,"fire leaves a left-falling charred bamboo stump")
	game.fx.clear_transients()
	for i in 19:
		prop.collapse_elapsed=CollapseAnimation.DURATION*i/18.0
		prop.hit_time=maxf(0,0.28-prop.collapse_elapsed)
		prop.queue_redraw()
		await suite.shot(kind+"_fall_%02d"%i)
	var impact:=prop.wood_impact
	world._sync_prop_views(Rect2(center+Vector2(2048,2048),Vector2(500,500)))
	world._sync_prop_views(Rect2(center-Vector2(250,250),Vector2(500,500)))
	suite.expect(obj.visual!=prop and obj.visual.wood_impact==impact and obj.visual.broken and obj.visual.collapse_elapsed==CollapseAnimation.DURATION,"streamed "+kind+" restores stump without replay")

func _interior() -> void:
	game.enter_house(World.HOUSE_DATA[2])
	var room:HouseInterior=game.world.interior
	var p:Player=game.player
	var d:DestructionSystem=game.world.destruction
	var inv:Inventory=game.get_node("/root/Inv")
	var origin:=HouseInterior.ORIGIN
	var wall:="interior:home:wall_w"
	var gap:=origin+Vector2(-346,64)
	p.position=origin+Vector2(-74,110)
	game.set_camera_zoom(1.34)
	game._update_camera(0)
	game.camera.reset_smoothing()
	await _frame("room_intact")
	var mark:=origin+Vector2(-32,112)
	var board:=room.plank_at(mark)
	suite.expect(not d.nearby(mark,"home").any(func(it): return it.id==board),"intact planks stay out of the repair list")
	game.paused=false
	p.atk_cd=0
	game.basic_attack(mark)
	suite.expect(d.health(board)<72 and d.health(board)>0,"empty melee reaches exactly one plank")
	suite.expect(d.nearby(mark,"home").any(func(it): return it.id==board) and d.salvage_yield(board).is_empty(),"worn plank can be repaired but not farmed")
	game.spawn_projectile(p.position,Vector2(460,0),108,"none","player",{"target":mark})
	game._update_projectiles(0.18)
	game.paused=true
	suite.expect(d.broken(board) and not d.broken(board.replace(":home:",":shop:")),"aimed projectile finishes one room's plank")
	p.position=mark
	suite.expect(PlayerStatus.movement(game,Vector2.LEFT).value<p.speed and not game.world.collides(mark.x,mark.y,12),"broken boards reduce walking speed without trapping the player")
	p.position=origin+Vector2(-115,132)
	var target:Vector2=origin+HouseInterior.FIXTURES.storage.get_center()
	game.spawn_projectile(target-Vector2(90,0),Vector2(460,0),39,"none","player",{"target":target})
	game._update_projectiles(0.26)
	suite.expect(d.health("interior:home:storage")==82 and d.health(room.plank_at(target))==72,"furniture intercepts the projectile without damaging its floor")
	game.strike_world(gap,1,132,"none",Vector2.ZERO,-1,false,wall,false)
	for id in ["desk","bed"]:
		game.strike_world(origin+HouseInterior.FIXTURES[id].get_center(),1,126,"none",Vector2.ZERO,-1,false,"interior:home:"+id,false)
	await _frame("room_wear")
	game.spawn_projectile(gap+Vector2(84,0),Vector2(-460,0),126,"none","player",{"target":gap})
	game._update_projectiles(0.28)
	suite.expect(not d.broken(wall) and not game.world.collides(gap.x,gap.y,12) and game.world.collides(gap.x,gap.y-64,12),"only the struck vertical wall section opens")
	suite.expect(game.world.attack_clear(gap+Vector2(44,0),gap-Vector2(44,0)) and not game.world.attack_clear(gap+Vector2(44,-64),gap-Vector2(44,64)),"wall opening and neighbouring cover agree for attacks")
	game.strike_world(origin+Vector2(0,-209),1,258,"none",Vector2.ZERO,-1,false,"interior:home:wall_n",false)
	for id in ["desk","bed","storage"]:
		game.strike_world(origin+HouseInterior.FIXTURES[id].get_center(),1,126,"none",Vector2.ZERO,-1,false,"interior:home:"+id,false)
	game.fx.clear_transients()
	for i in 16:
		for effect in room.fixture_effects.values(): effect.elapsed=i/15.0
		room.visual_revision+=1
		room.queue_redraw()
		await game.get_tree().process_frame
		await suite.shot("room_fall_%02d"%i)
	room.fixture_effects[wall].elapsed=0.19
	game.strike_world(gap-Vector2(0,64),1,254,"none",Vector2.ZERO,-1,false,wall,false)
	var ages:Dictionary=room.fixture_effects[wall].ages
	suite.expect(ages.size()==2 and ages.get(4)==0.19 and ages.get(3)==0.0,"successive wall breaches keep independent animation ages")
	var saved:Dictionary=JSON.parse_string(JSON.stringify(game._snapshot()))
	suite.expect(game._load_save(saved) and d.broken(board) and not game.world.collides(gap.x,gap.y,12) and d.health(wall)>0,"load preserves room floor and local breaches")
	suite.expect(game.world.blocks.floor_hp(Vector2i(16,34),0)==0,"load preserves connected pits")
	suite.expect(d.wood_impacts.get(bamboo_id,0)==-2,"load preserves the scorched directional stump")
	inv.add_item("timber",10)
	inv.add_item("rubble",10)
	p.position=mark
	var wood:=inv.get_item_count("timber")
	suite.expect(game.repair_world_object(board) and inv.get_item_count("timber")==wood-1 and not d.broken(board),"one timber repairs a broken plank underfoot")
	p.position=gap
	suite.expect(not game.repair_world_object(wall),"occupied wall breach rejects repair")
	p.position=gap+Vector2(52,0)
	suite.expect(game.repair_world_object(wall) and game.world.collides(gap.x,gap.y,12),"moving clear allows repair of a wall section")
	game.exit_house(false)
