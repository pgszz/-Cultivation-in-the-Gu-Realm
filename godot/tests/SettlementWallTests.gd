class_name SettlementWallTests
extends RefCounted

static func run(game:Node,check:Callable) -> void:
	var world:World=game.world
	var walls:=world.walls
	var nav:AStarGrid2D=game.population.navigation
	var p:Player=game.player
	var inv:Inventory=game.get_node("/root/Inv")
	var start:=p.position
	var stock:=inv.items.duplicate()
	var saved:=walls.save_data()
	var repairs:int=game.timeline.tide.repairs
	var door:=TerrainLayers.cell_at(SettlementWalls.GATE)
	check.call(walls.gates.size()==13 and walls.cells.size()>300,"three walled settlements and rear mountain pass")
	for gate in walls.gates:
		var pos:=TerrainLayers.center(gate)
		check.call(not world.collides(pos.x,pos.y,14) and not nav.is_point_solid(gate),"open gate for player and walkers "+str(gate))
	for cell in [Vector2i(28,28),Vector2i(342,64),Vector2i(230,298)]:
		var center:=TerrainLayers.center(cell)
		var a:=center+Vector2.LEFT*32
		var b:=center+Vector2.RIGHT*32
		check.call(world.collides(center.x,center.y,0,true) and nav.is_point_solid(cell) and world.safe_position(center)!=center,"solid wall and legacy relocation "+str(cell))
		check.call(not world.attack_clear(a,b) and not world.conversation_clear(a,b) and not game.population.clear_line(a,b),"walls block shots, speech and patrol sight "+str(cell))
	var front:=TerrainLayers.cell_at(game.timeline.tide.post)
	var wild:=Enemy.new()
	wild.setup("moon_blade")
	wild.hp=wild.max_hp*0.2
	game.enemies_root.add_child(wild)
	game.enemies.append(wild)
	p.position=SettlementWalls.GATE-Vector2(32,0)
	wild.position=SettlementWalls.GATE+Vector2(32,0)
	game.try_capture(0.3)
	check.call(p.capture_target==wild and p.capture_progress>0,"capture through open gate")
	var wall:=TerrainLayers.center(Vector2i(28,28))
	p.position=wall-Vector2(32,0)
	wild.position=wall+Vector2(32,0)
	game._update_target_hint()
	check.call(game.target_hint!=wild,"wall hides previously selected wild gu")
	game.try_capture(0.3)
	check.call(p.capture_target==null and p.capture_progress==0,"wall interrupts capture within range")
	game.enemies.erase(wild)
	wild.queue_free()
	p.position=start
	var route:=nav.get_point_path(front,door)
	check.call(not route.is_empty() and route[-1]==SettlementWalls.GATE,"wolf road reaches the east gate")
	for house in World.HOUSE_DATA:
		var entrance:=TerrainLayers.cell_at(house.pos+Vector2.DOWN*50)
		if not GameData.SOUTH_RECT.has_point(entrance): continue
		check.call(not nav.get_id_path(door,entrance).is_empty(),"settlement entrance remains reachable "+house.id)
	walls.restore({})
	check.call(walls.hp==SettlementWalls.MAX_HP and walls.hit_gate(-10)==0 and walls.hit_gate(NAN)==0,"old saves get intact gate and reject invalid damage")
	check.call(not SettlementWalls.valid({"hp":-1}) and not SettlementWalls.valid({"hp":121}) and not SettlementWalls.valid({"hp":"120"}) and not SettlementWalls.valid({"hp":NAN}),"gate health is bounded and finite")
	check.call(walls.hit_gate(999)==SettlementWalls.MAX_HP and walls.hp==0 and walls.hit_gate(1)==0,"no negative gate health")
	p.position=SettlementWalls.GATE
	inv.items={"timber":2}
	check.call(not walls.repair(game) and inv.get_item_count("timber")==2 and walls.hp==0,"missing stone cannot consume timber")
	inv.items.rubble=2
	world.layer=1
	check.call(not walls.repair(game) and walls.hp==0,"underground cannot repair surface")
	world.layer=0
	var id:String=game.character_id
	game.character_id=""
	check.call(not walls.repair(game) and walls.hp==0 and inv.items=={"timber":2,"rubble":2} and game.timeline.tide.repairs==repairs,"save failure restores gate, supplies and credit")
	game.character_id=id
	var key:=InputEventKey.new()
	key.keycode=KEY_F
	key.pressed=true
	game._unhandled_input(key)
	var menu:VillageUI=game.village_ui
	check.call(menu.visible and menu.repair_button!=null and not menu.repair_button.disabled,"F at the gate offers a repair")
	if menu.repair_button!=null: menu.repair_button.pressed.emit()
	check.call(walls.hp==30 and inv.items=={"timber":1,"rubble":1},"repair consumes the displayed materials once")
	var record:Dictionary=game.character_saves.load_character(id)
	var stored:Dictionary=record.get("inventory",{})
	check.call(record.get("timeline",{}).get("walls",{}).get("hp",-1)==30 and stored.get("timber",0)==1 and stored.get("rubble",0)==1,"gate and materials share the saved transaction")
	menu.close()
	walls.restore({"hp":115})
	check.call(walls.repair(game) and walls.hp==SettlementWalls.MAX_HP and not walls.repair(game),"repair caps at full durability")
	walls.restore(saved)
	game.timeline.tide.repairs=repairs
	p.position=start
	inv.items=stock
	check.call(game.save_game(),"restore pre-wall-test fixture")
