class_name SurfaceDetails
extends Node2D

## 保留草叶、岸线、沙纹的绘图命令。镜头移动时只需重画新增范围。
## 海面高光按连续水格合并成长条，着色器在世界坐标取样。
var world:World
var cover:=Rect2()
var water:=Node2D.new()
var banks:=RiverBanks.new()
var crossing:=CrossingDetails.new()
var hearths:=Node2D.new()
var understory:=Understory.new()
var relief:=RidgeLight.new()
var ripples:=ShaderMaterial.new()
var animated:Array[Vector3i]=[]
var _bands:Array[Rect2]=[]
var _focus:=Vector2.INF
var map:PackedByteArray:
	get: return world.map
var blocks:TerrainLayers:
	get: return world.blocks
var regions:RegionalTerrain:
	get: return world.regions
var north_terrain:NorthTerrain:
	get: return world.north_terrain
var south_terrain:SouthTerrain:
	get: return world.south_terrain
var road_tiles:Dictionary:
	get: return world.road_tiles
var player_pos:Vector2:
	get: return world.player_pos

func _ready() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	ripples.shader=preload("res://assets/landscape/ripples.gdshader")
	water.material=ripples
	water.draw.connect(_draw_water)
	add_child(water)
	add_child(banks)
	add_child(crossing)
	add_child(relief)
	add_child(understory)
	hearths.draw.connect(_draw_hearths)
	add_child(hearths)

# 只有柴火和火盆需要连续重绘。地表、山体和地名可以沿用上帧的绘图命令。
func _draw_hearths() -> void:
	var view:=Rect2(world.camera_pos,world.view_size).grow(100)
	var weather:WeatherSystem=world.get_parent().weather
	for metal in [true,false]:
		var id:="furnace" if metal else "bonfire"
		var pos:=GameData.FURNACE if metal else GameData.BONFIRE
		if not view.has_point(pos) or world.destruction.broken(id): continue
		var lit:=weather.flame_lit(world,pos)
		LandscapeArt.station(hearths,pos,metal,lit,weather.now)
		var text:="火盆" if metal else "篝火"
		if player_pos.distance_to(pos)<90: text+=" · 取暖照明" if lit else " · 已浇熄"
		hearths.draw_string_outline(world.font,pos+Vector2(-72,28),text,HORIZONTAL_ALIGNMENT_CENTER,144,12,4,Color("28201c"))
		hearths.draw_string(world.font,pos+Vector2(-72,28),text,HORIZONTAL_ALIGNMENT_CENTER,144,12,Color("f0d598"))

func invalidate() -> void:
	cover=Rect2()
	relief.peak_view=Rect2()

func update_view(view:Rect2) -> void:
	visible=world.on_surface()
	if not visible: return
	var game:=world.get_parent()
	var bounds:=Rect2(world.camera_pos,world.view_size).grow(100.)
	hearths.visible=bounds.has_point(GameData.FURNACE) or bounds.has_point(GameData.BONFIRE)
	if hearths.visible: hearths.queue_redraw()
	ripples.set_shader_parameter("clock",fposmod(game.weather.now,3600.0))
	ripples.set_shader_parameter("storm",game.weather.kind in ["storm","tsunami","wind"])
	water.visible=not game.low_quality
	banks.animate(game)
	if understory.layer!=null: understory.animate(game)
	relief.animate(world)
	# 前景巨草透明度还随站位变化。其它草地和礁岸与玩家无关。
	var tall_grass:=view.position.y<(NorthTerrain.PASS+3)*32 and _focus.distance_squared_to(player_pos)>576
	if not tall_grass and cover.encloses(view): return
	_focus=player_pos
	cover=view.grow(128.0)
	animated.clear()
	_bands.clear()
	var cell:=TerrainLayers.cell_at(cover.position)-Vector2i(2,2)
	var area:=Rect2i(cell,Vector2i((cover.size/32).ceil())+Vector2i(5,6)).intersection(GameData.MAP_RECT.grow(-1))
	crossing.begin()
	banks.rebuild(world,area)
	banks.animate(game)
	understory.rebuild(world,area)
	relief.rebuild(world,area)
	var tiles:=world.map
	var biome:=world.regions.biome
	var roads:=world.road_tiles
	for y in range(area.position.y,area.end.y):
		var start:=area.end.x
		var index:=GameData.surface_index(area.position.x,y)
		for x in range(area.position.x,area.end.x):
			var i:=index+x-area.position.x
			var tile:=tiles[i]
			if world.bridge_tiles.has(i): crossing.record(world,x,y,i)
			if tile==GameData.T_WATER and not roads.has(i):
				if start==area.end.x: start=x
			elif start!=area.end.x:
				_bands.append(Rect2(start*32,y*32,(x-start)*32,32))
				start=area.end.x
			if not RegionalTerrain.covers(x,y): continue
			var v:=posmod(x*3121 ^ y*2207 ^ x*y*13,1009)
			if tile==GameData.T_WATER:
				if biome[i] in [RegionalTerrain.FLOWERS,RegionalTerrain.HONEY,RegionalTerrain.BROCADE] and (v%15==0 or v%8==0 or v%23==0) or biome[i] in [RegionalTerrain.SURF,RegionalTerrain.CLOUD] and v%83==0 or biome[i]==RegionalTerrain.REEF and v%109==0:
					animated.append(Vector3i(x,y,v))
			elif tile==GameData.T_GALE and (v%33==0 or v%8==0):
				animated.append(Vector3i(x,y,v))
			elif biome[i] in [RegionalTerrain.GLASS,RegionalTerrain.GLOW,RegionalTerrain.RED_BANK] and (v%6==0 or v%4==0):
				animated.append(Vector3i(x,y,v))
		if start!=area.end.x: _bands.append(Rect2(start*32,y*32,(area.end.x-start)*32,32))
	queue_redraw()
	water.queue_redraw()

func _draw() -> void:
	if not cover.has_area() or not visible: return
	SouthTerrain.draw_ground(self,cover)
	World.NorthArt.draw(self,cover)
	RegionArt.draw_ground(self,cover)

func _draw_water() -> void:
	for band in _bands:
		water.draw_rect(band,Color.WHITE)
