extends SceneTree

# 固定路线仅用于同机前后对照。断言检查结果，不对机器速度设门槛。
var suite:=CanonTests.new()

func _initialize() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Gudao-QA-"):
		quit(1)
		return
	_run.call_deferred()

func _run() -> void:
	var game:Node=load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await game.wait_for_world()
	game.set_process(false)
	var world:World=game.world
	var points:Array[Vector2]=[]
	for house in World.HOUSE_DATA:
		for offset in [Vector2(-64,-42),Vector2(-54,-40),Vector2.ZERO,Vector2(54,-1),Vector2(61,6),Vector2(0,40)]:
			points.append(house.pos+offset)
	for i in 100:
		points.append(TerrainLayers.center(GameData.MAP_MIN+Vector2i((i*71)%GameData.MAP_W,(i*53)%GameData.MAP_H)))
	var collisions:=0
	var obstacles:=0
	var nearby_count:=0
	var start:=Time.get_ticks_usec()
	for i in 20:
		for p in points:
			if world.collides(p.x,p.y,12): collisions+=1
	var movement:=Time.get_ticks_usec()-start
	start=Time.get_ticks_usec()
	for i in 20:
		for p in points:
			if not world.attack_obstacle(p).is_empty(): obstacles+=1
	var projectiles:=Time.get_ticks_usec()-start
	start=Time.get_ticks_usec()
	for i in World.HOUSE_DATA.size():
		nearby_count+=world.destruction.nearby(points[i*6],"").size()
	print("WORLD_QUERY movement_us=%d projectiles_us=%d nearby_us=%d counts=%s map=%d"%[
		movement,projectiles,Time.get_ticks_usec()-start,[collisions,obstacles,nearby_count],world.minimap_image.get_data().hex_encode().hash()])
	suite.expect(collisions>0 and obstacles>0 and nearby_count>=World.HOUSE_DATA.size(),"sample covers all three query types")
	_check_obstacles(world,points)
	_check_area(world)
	await _check_minimap(world)
	print("WORLDQUERYTEST checked=%d failures=%s"%[suite.checked,suite.failures])
	quit(0 if suite.failures.is_empty() else 1)

# 用全表扫描作参照，分别检查行走、弹道和行人山脚避让。大半径也要遵守注册顺序。
func _check_obstacles(world:World,points:Array[Vector2]) -> void:
	for mountain in World.MOUNTAINS:
		var footprint:=World.mountain_footprint(mountain)
		points.append(footprint.position)
		points.append(footprint.end)
	for radius in [0.0,12.0,32.0,46.0]:
		for pos in points:
			var body:=""
			var attack:=""
			for house in World.HOUSE_DATA:
				var id:String="house:"+house.id
				var rect:=Rect2(house.pos+Vector2(-54,-40),Vector2(108,40))
				if body=="" and world.destruction.structure_blocks(id,rect,pos,radius): body=id
				if attack=="" and world.destruction.structure_blocks(id,world.destruction.objects[id].rect,pos,radius): attack=id
			var mountain_hit:=false
			for i in World.MOUNTAINS.size():
				if World.mountain_footprint(World.MOUNTAINS[i]).grow(radius).has_point(pos) and not world.destruction.broken("mountain:"+str(i)):
					mountain_hit=true
					break
			suite.expect(world.obstacles.blocking_house(world.destruction,pos,radius)==body,"walk %s radius %s"%[pos,radius])
			suite.expect(world.obstacles.blocking_house(world.destruction,pos,radius,true)==attack,"attack %s radius %s"%[pos,radius])
			suite.expect(world.obstacles.blocks_mountain(world.destruction,pos,radius)==mountain_hit,"navigation %s radius %s"%[pos,radius])

func _check_area(world:World) -> void:
	var d:=world.destruction
	var empty_square:=Vector2(512,1024)
	var samples:=[Vector2(320,860),empty_square,GameData.BAI_VILLAGE,GameData.XIONG_VILLAGE,HouseInterior.ORIGIN]
	for id in d.objects:
		if id.begins_with("tile:"):
			# 恰好与触及半径相切，不能遗漏前一格。
			samples.append(d.objects[id].rect.end+Vector2.RIGHT*DestructionSystem.REACH)
			break
	for pos:Vector2 in samples:
		var room:="home" if pos==HouseInterior.ORIGIN else ""
		var expected:=[]
		for id in d.objects:
			if d.within_reach(id,pos,room): expected.append(id)
		var actual:=[]
		for id in d._candidates(pos,DestructionSystem.REACH,room):
			if d.within_reach(id,pos,room): actual.append(id)
		suite.expect(expected==actual and actual.is_empty()==(pos==empty_square),"area contacts and order at "+str(pos))
	var door:Vector2=World.HOUSE_DATA[0].pos-Vector2(0,16)
	var building:String="house:"+World.HOUSE_DATA[0].id
	d.hit_area(door,2,780,1,"",Vector2.ZERO,-1,building)
	suite.expect(world.obstacles.blocking_house(d,door,0)=="" and world.obstacles.blocking_house(d,door-Vector2(40,0),0)==building,"live breach only opens the center bay")
	d.load_data({},[],{},{},false)
	suite.expect(world.obstacles.blocking_house(d,door,0)==building,"restoring the same building closes the breach")

func _check_minimap(world:World) -> void:
	var original:=world.minimap_image.get_data()
	var tile_id:=""
	for id in world.destruction.objects:
		if id.begins_with("tile:"):
			tile_id=id
			break
	var cell:Vector2i=world.blocks.mountain_cells["0"][0]
	var height:=world.blocks.height_at(cell)
	var tile:Vector2i=world.destruction.objects[tile_id].tile
	world.destruction.load_data({tile_id:0.0},[],{},{},false)
	suite.expect(world.tile_at(tile.x,tile.y)==GameData.T_GRASS,"destroyed surface object clears collision at its world tile")
	world.blocks.load_data({"damage":{world.blocks.key(cell,0,height):0.0}})
	await world.bake_loaded_map()
	var expected:=Image.create(GameData.MAP_W,GameData.MAP_H,false,Image.FORMAT_RGBA8)
	for y in GameData.MAP_H:
		for x in GameData.MAP_W:
			# 小地图像素从零开始，世界坐标可以为负。
			var point:=GameData.MAP_MIN+Vector2i(x,y)
			expected.set_pixel(x,y,world._minimap_color(point.x,point.y))
	suite.expect(world.minimap_image.get_data()==expected.get_data() and original!=expected.get_data(),"incremental restore matches full surface raster")
	world.blocks.load_data({})
	world.destruction.load_data({})
	suite.expect(original==world.minimap_image.get_data(),"a pristine save does not inherit changes")
