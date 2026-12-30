class_name WildlifeTracks
extends Node2D

## 南境兽径是路旁的旧迹。只判断这一带是否还有住兽，落点、朝向和数量均不追踪个体。
## 以栖息地中心为原点，按实际林隙和进巢路布置，单位为世界像素。
const TRAILS := {
	"huanglong_deer":[Vector2(36,-194),Vector2(51,-164),Vector2(44,-129),Vector2(71,-105),Vector2(72,-71),Vector2(105,-54),Vector2(122,-22)],
	"baigu_bear":[Vector2(39,-184),Vector2(61,-151),Vector2(47,-114),Vector2(79,-85),Vector2(70,-46),Vector2(84,-12)],
	"sancha_wolf":[Vector2(-36,-9),Vector2(-68,-13),Vector2(-100,4),Vector2(-132,0),Vector2(-151,31),Vector2(-185,44)],
}
const EDGE := 16.0
const BEAR_TOES := [Vector2(-9.3,-3.4),Vector2(-5.3,-6.6),Vector2(0,-7.6),Vector2(5.3,-6.6),Vector2(9.3,-3.4)]
const WOLF_TOES := [Vector2(-7,-2),Vector2(-2.6,-6.5),Vector2(2.6,-6.5),Vector2(7,-2)]

var game:Node
var habitat_id:=""
var shown:=0

func setup(main:Node) -> void:
	game=main
	name="WildlifeTracks"
	z_index=-4
	visible=false
	game.enemies_root.add_child(self)

func clear() -> void:
	visible=false
	habitat_id=""
	shown=0

func _process(_delta:float) -> void:
	if not game.running or game.player.dead or not game.world.on_surface() or not game.wildlife.initialized:
		if visible: clear()
		return
	var eye:Vector2=game.player.position
	if eye.y<World.SouthWilds.START_Y*GameData.TILE:
		if visible: clear()
		return
	var sight:float=game.fog.radius_world()
	for h in WildlifeSystem.SOUTH_HABITATS:
		var home:=WildlifeSystem.center(h)
		var reach:float=sight+h.radius+GameData.TILE
		if eye.distance_squared_to(home)>reach*reach: continue
		if not _occupied(h,home): break
		var view:=Rect2(game.world.camera_pos,game.world.view_size)
		var trail:Array=TRAILS[h.id]
		var mask:=0
		for i in trail.size():
			var p:Vector2=home+trail[i]
			if not view.has_point(p) or eye.distance_to(p)+EDGE>=sight: continue
			if _ground(p) and _unobstructed(eye,p): mask|=1<<i
		if mask==0: break
		# 每个足印一位，同一组仍在视野内时复用已有的绘制命令。
		if shown==mask and habitat_id==h.id: return
		habitat_id=h.id
		shown=mask
		visible=true
		queue_redraw()
		return
	if visible: clear()

func _occupied(h:Dictionary,home:Vector2) -> bool:
	for i in int(h.capacity):
		var actor:Enemy=game.wildlife.actors.get(h.id+":"+str(i))
		if not is_instance_valid(actor) or actor.is_queued_for_deletion() or not actor.is_inside_tree(): continue
		if actor.dead or actor.hp<=0 or actor.habitat_id!=h.id or actor.kind!=h.species: continue
		if actor.position.distance_to(home)<=h.radius*1.8: return true
	return false

func _ground(p:Vector2) -> bool:
	var world:World=game.world
	var lo:=TerrainLayers.cell_at(p-Vector2.ONE*EDGE)
	var hi:=TerrainLayers.cell_at(p+Vector2.ONE*EDGE)
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var id:=GameData.surface_index(x,y)
			if world.road_tiles.has(id) or world.bridge_tiles.has(id): return false
			if world.tile_at(x,y) not in [GameData.T_GRASS,GameData.T_FLOWER,GameData.T_DIRT]: return false
			var cell:=Vector2i(x,y)
			if world.blocks.height_at(cell)!=0 or world.blocks.damage.has(world.blocks.key(cell,0)): return false
	return true

func _unobstructed(eye:Vector2,p:Vector2) -> bool:
	# 三处均在野外，沿视线只查跨过的地表格，不逐点查询全图房屋和战斗碰撞。
	var world:World=game.world
	var last:=TerrainLayers.cell_at(eye)
	var steps:=ceili(eye.distance_to(p)/8.0)
	for i in range(1,steps):
		var cell:=TerrainLayers.cell_at(eye.lerp(p,float(i)/steps))
		if cell==last: continue
		last=cell
		if world.tile_at(cell.x,cell.y) in [GameData.T_TREE,GameData.T_ROCK] or world.blocks.height_at(cell)>0: return false
	return true

func _draw() -> void:
	if not visible or shown==0: return
	var home:=WildlifeSystem.center(WildlifeSystem.habitat_for(habitat_id))
	var trail:Array=TRAILS[habitat_id]
	var hoof:=habitat_id=="huanglong_deer"
	var bear:=habitat_id=="baigu_bear"
	var soil:=Color("261909") if hoof else (Color("302319") if bear else Color("0d1511"))
	var dust:=Color("b19a60") if hoof else (Color("c3b292") if bear else Color("ae8956"))
	# 局部随机序列按落点重置。重新进入视野后仍是同一处缺口，不消耗生态随机数。
	var grain:=RandomNumberGenerator.new()
	for i in trail.size():
		if (shown & (1<<i))==0: continue
		var axis:Vector2=trail[mini(i+1,trail.size()-1)]-trail[maxi(0,i-1)]
		var p:Vector2=home+trail[i]
		grain.seed=int(p.y)*GameData.MAP_W*GameData.TILE+int(p.x)
		var angle:=axis.angle()+PI*0.5+(-0.11 if i%2 else 0.11)+grain.randf_range(-0.08,0.08)
		var size:float=(0.61 if bear else 0.67)*grain.randf_range(0.91,1.04)
		var pressure:=grain.randf_range(0.66,0.85)-(0.13 if bear else 0.0)
		var ink:=Color(soil,pressure)
		var light:=Vector2(0.4,0.92).rotated(-angle)
		draw_set_transform(p,angle,Vector2(size,size*0.94))
		if hoof:
			for side in [-1.0,1.0]:
				var cleft:=PackedVector2Array([Vector2(side,-10),Vector2(5*side,-6),Vector2(7*side,0),Vector2(6*side,5),Vector2(3.5*side,6),Vector2(1.4*side,4)])
				_press(cleft,ink,dust,light,grain)
				draw_circle(Vector2(6*side,9),1.3,Color(soil,pressure*grain.randf_range(0.35,0.85)),true,-1,true)
		else:
			var pad:PackedVector2Array
			if bear:
				pad=PackedVector2Array([Vector2(-10,3),Vector2(-6,0),Vector2(-1,1),Vector2(5,0),Vector2(10,3),
					Vector2(8,8),Vector2(4,10),Vector2(0,9),Vector2(-5,10),Vector2(-9,7)])
			else:
				pad=PackedVector2Array([Vector2(0,-1),Vector2(3,1),Vector2(7,7),Vector2(5,9),
					Vector2(0,8),Vector2(-5,9),Vector2(-7,7),Vector2(-3,1)])
			_press(pad,ink,dust,light,grain)
			for toe:Vector2 in (BEAR_TOES if bear else WOLF_TOES):
				var depth:=pressure*grain.randf_range(0.76,1.14)
				draw_circle(toe,grain.randf_range(1.8,2.2),Color(soil,depth),true,-1,true)
				if grain.randf()<0.72:
					var tip:=toe+Vector2(toe.x*0.08,-2.8)
					draw_line(tip,tip+Vector2(-toe.x*0.12,grain.randf_range(-2.5,-1.3)),Color(soil,depth*0.73),1.1,true)
		# 足缘带出的零星沙粒，保留印心原本的地面纹理。
		for j in 6:
			var pos:=Vector2.from_angle(grain.randf()*TAU)*grain.randf_range(8,15)
			draw_circle(pos,grain.randf_range(0.5,1.2),Color(soil if j%3 else dust,pressure*0.52),true,-1,true)
	draw_set_transform(Vector2.ZERO)

func _press(points:PackedVector2Array,ink:Color,dust:Color,light:Vector2,grain:RandomNumberGenerator) -> void:
	# 压实的一侧较深，另一侧偶尔露出松土。每枚只磨去一角。
	var worn:=grain.randi_range(0,points.size()-1)
	var shades:=PackedColorArray()
	for j in points.size():
		points[j]*=grain.randf_range(0.91,1.08) if j!=worn else 0.73
		var depth:=ink.a-points[j].dot(light)*0.023
		shades.append(Color(ink,minf(depth,0.93)*(0.46 if j==worn else 1.0)))
	draw_polygon(points,shades)
	for j in points.size():
		var a:=points[j]
		if j==worn or a.dot(light)<2 or grain.randf()<0.4: continue
		var b:=points[(j+1)%points.size()]
		draw_line(a+light*0.6,a.lerp(b,0.68)+light*0.6,Color(dust,0.37),1.1,true)
