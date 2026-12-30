class_name FogOfWar
extends ColorRect

const BASE_RADIUS := 430.0
const RANGE_THRESHOLD:=16384
const SURFACE_SIZE:=GameData.MAP_W*GameData.MAP_H
var _range_count:=-1
var _ranges:Array=[]
var game: Node
var explored: Dictionary = {}
var overlay: ImageTexture
var mask_image: Image
var elapsed := 0.0
var fog_material: ShaderMaterial
var layer := 0
var layer_explored: Dictionary = {}
var layer_images: Dictionary = {}
var layer_textures: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.fill(self)
	mask_image = Image.create(GameData.MAP_W,GameData.MAP_H,false,Image.FORMAT_RGBA8)
	mask_image.fill(Color(0.025,0.045,0.045,0.97))
	overlay = ImageTexture.create_from_image(mask_image)
	layer_explored[0]=explored
	layer_images[0]=mask_image
	layer_textures[0]=overlay
	var shader:=preload("res://assets/landscape/veil.gdshader")
	fog_material = ShaderMaterial.new()
	fog_material.shader = shader
	fog_material.set_shader_parameter("explored_mask",overlay)
	fog_material.set_shader_parameter("map_extent",Vector2(GameData.MAP_W,GameData.MAP_H)*GameData.TILE)
	material = fog_material

func radius_world() -> float:
	return ((BASE_RADIUS if layer==0 else 320.0)+game.player.utility_gu.vision_bonus()) * game.player.body.get_vision_multiplier() * game.weather.sight_factor()

func can_see(pos: Vector2) -> bool:
	return game.player.position.distance_to(pos)<radius_world()

func _process(delta: float) -> void:
	if game!=null and game.shang_city!=null and game.shang_city.active:
		visible=false
		return
	visible = game!=null and game.running
	if not visible: return
	for enemy in game.enemies:
		if is_instance_valid(enemy): enemy.visible=game.world.on_surface() and can_see(enemy.position)
	for person in game.active_npcs(): person.visible=can_see(person.position)
	var vp := get_viewport_rect().size
	var transform: Transform2D = game.get_viewport().get_canvas_transform()
	var inverse := transform.affine_inverse()
	fog_material.set_shader_parameter("player_screen",transform*game.player.position)
	fog_material.set_shader_parameter("screen_size",vp)
	fog_material.set_shader_parameter("radius",radius_world()*game.camera.zoom.x)
	fog_material.set_shader_parameter("world_origin",inverse*Vector2.ZERO-TerrainLayers.bounds(layer).position)
	fog_material.set_shader_parameter("world_span",inverse*vp-inverse*Vector2.ZERO)
	fog_material.set_shader_parameter("indoors",game.world.in_interior)
	fog_material.set_shader_parameter("surface",layer==0)
	fog_material.set_shader_parameter("low_detail",game.low_quality)
	fog_material.set_shader_parameter("clock",fposmod(game.weather.now,3600.0))
	fog_material.set_shader_parameter("night",game.weather.night)
	var hour:=MountainJourney.minute_of_day(game.weather.now)/60.0
	fog_material.set_shader_parameter("evening",smoothstep(15.0,18.6,hour)*(1.0-smoothstep(18.6,20.5,hour)))
	elapsed += delta
	if elapsed>=0.15 and not game.paused and not game.world.in_interior:
		elapsed=0.0
		reveal(game.player.position,radius_world())

func reveal(pos: Vector2, radius: float) -> void:
	var changed := false
	var cells:=TerrainLayers.cells(layer)
	var first:=TerrainLayers.cell_at(pos-Vector2.ONE*radius).max(cells.position)
	var last:=TerrainLayers.cell_at(pos+Vector2.ONE*radius).min(cells.end-Vector2i.ONE)
	for y in range(first.y,last.y+1):
		for x in range(first.x,last.x+1):
			var pixel:=Vector2i(x,y)-cells.position
			var id:=pixel.y*cells.size.x+pixel.x
			if not explored.has(id) and pos.distance_to(Vector2(x*32+16,y*32+16))<radius:
				explored[id]=true
				mask_image.set_pixel(pixel.x,pixel.y,Color(0,0,0,0))
				changed=true
	if changed: overlay.update(mask_image)

func discovered(pos: Vector2) -> bool:
	return discovered_on(pos,layer)

func _ensure_layer(value: int) -> void:
	if layer_explored.has(value): return
	var size:=TerrainLayers.size_for(value)
	var img:=Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
	img.fill(Color(0.025,0.045,0.045,0.97))
	layer_explored[value]={}
	layer_images[value]=img
	layer_textures[value]=ImageTexture.create_from_image(img)

func set_layer(value: int) -> void:
	layer=clampi(value,0,2)
	_ensure_layer(layer)
	explored=layer_explored[layer]
	mask_image=layer_images[layer]
	overlay=layer_textures[layer]
	elapsed=0
	if fog_material!=null:
		fog_material.set_shader_parameter("explored_mask",overlay)
		fog_material.set_shader_parameter("map_extent",TerrainLayers.extent(layer))

func explored_on(value: int) -> Dictionary:
	_ensure_layer(value)
	return layer_explored[value]

func overlay_on(value: int) -> ImageTexture:
	_ensure_layer(value)
	return layer_textures[value]

func discovered_on(pos: Vector2, value: int) -> bool:
	if not TerrainLayers.bounds(value).has_point(pos): return false
	var pixel:=TerrainLayers.cell_at(pos)-TerrainLayers.cells(value).position
	return explored_on(value).has(pixel.y*TerrainLayers.size_for(value).x+pixel.x)

func save_layers() -> Dictionary:
	return {"1":explored_on(1).keys(),"2":explored_on(2).keys()}

func load_layers(data: Dictionary) -> void:
	for value in [1,2]:
		_ensure_layer(value)
		layer_explored[value].clear()
		var img:Image=layer_images[value]
		img.fill(Color(0.025,0.045,0.045,0.97))
		var size:=TerrainLayers.size_for(value)
		for raw in data.get(str(value),[]):
			var id:=int(raw)
			if id<0 or id>=size.x*size.y: continue
			layer_explored[value][id]=true
			img.set_pixel(id%size.x,id/size.x,Color(0,0,0,0))
		layer_textures[value].update(img)

# 已探索格在一次游玩中只增不减。短途仍写旧数组，长途按连续编号压缩，重新读档时废弃缓存。
func save_surface(target:Dictionary) -> void:
	var seen:=explored_on(0)
	if seen.size()<=RANGE_THRESHOLD:
		target.explored=seen.keys()
		return
	if _range_count!=seen.size():
		_range_count=seen.size()
		_ranges=[]
		if seen.size()==SURFACE_SIZE:
			_ranges=[0,SURFACE_SIZE]
		else:
			var ids:=seen.keys()
			ids.sort()
			var start:int=ids[0]
			var next:=start
			for id:int in ids:
				if id!=next:
					_ranges.append(start)
					_ranges.append(next-start)
					start=id
				next=id+1
			_ranges.append(start)
			_ranges.append(next-start)
	if _ranges.size()<seen.size():
		target.explored=[]
		target.explored_runs=_ranges.duplicate()
	else:
		target.explored=seen.keys()

static func valid_runs(runs:Variant) -> bool:
	if not runs is Array or runs.size()%2!=0 or runs.size()>SURFACE_SIZE: return false
	var end:=0
	for i in range(0,runs.size(),2):
		for n in [runs[i],runs[i+1]]:
			if typeof(n) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(n)) or n<0 or n>SURFACE_SIZE or int(n)!=n: return false
		if runs[i]<end or runs[i+1]<1 or runs[i]+runs[i+1]>SURFACE_SIZE: return false
		end=int(runs[i]+runs[i+1])
	return true

func load_surface(data:Dictionary) -> void:
	var width:=int(data.get("map_width",80))
	var version:=int(data.get("map_version",1))
	var ids:Array=data.get("explored",[])
	var runs:Variant=data.get("explored_runs",[])
	if version!=GameData.MAP_VERSION or width!=GameData.MAP_W or not ids.is_empty() or not valid_runs(runs) or runs.is_empty():
		load_data(ids,width,version)
		return
	set_layer(0)
	var complete:bool=runs.size()==2 and runs[0]==0 and runs[1]==SURFACE_SIZE
	if complete:
		if explored.size()!=SURFACE_SIZE:
			explored.clear()
			for id in SURFACE_SIZE: explored[id]=true
		mask_image.fill(Color.TRANSPARENT)
	else:
		explored.clear()
		mask_image.fill(Color(0.025,0.045,0.045,0.97))
		for i in range(0,runs.size(),2):
			var start:=int(runs[i])
			for id in range(start,start+int(runs[i+1])):
				explored[id]=true
				mask_image.set_pixel(id%GameData.MAP_W,id/GameData.MAP_W,Color.TRANSPARENT)
	_ranges=runs.duplicate()
	_range_count=explored.size()
	overlay.update(mask_image)

func load_data(data: Array, source_width: int = GameData.MAP_W, source_version: int = GameData.MAP_VERSION) -> void:
	set_layer(0)
	_range_count=-1
	_ranges=[]
	explored.clear()
	mask_image.fill(Color(0.025,0.045,0.045,0.97))
	for raw in data:
		var old_id := int(raw)
		if old_id<0 or source_width<=0: continue
		var cell:=Vector2i(old_id%source_width,old_id/source_width)
		if source_version>=11 and source_width==GameData.MAP_W: cell+=GameData.MAP_MIN
		elif source_version==10 and source_width==1152:
			if old_id>=1152*1472: continue
			cell=RegionMigration.from_v10(cell+Vector2i(-384,-896))
		elif source_version==9 and source_width==GameData.SOUTH_RECT.size.x:
			if old_id>=GameData.SOUTH_RECT.get_area(): continue
			cell+=GameData.SOUTH_RECT.position
		elif source_version==9 and source_width==704:
			if old_id>=704*704: continue
			cell=NorthTerrain.legacy_cell(cell)
		if not GameData.MAP_RECT.has_point(cell): continue
		_load_cell(cell)
		if source_version<5:
			var old_pos:=TerrainLayers.center(cell)
			var migrated:=World.migrate_outdoor_position(old_pos,source_version)
			if migrated!=old_pos: _load_cell(TerrainLayers.cell_at(migrated))
	overlay.update(mask_image)

func _load_cell(cell:Vector2i) -> void:
	var pixel:=cell-GameData.MAP_MIN
	explored[GameData.surface_index(cell.x,cell.y)]=true
	mask_image.set_pixel(pixel.x,pixel.y,Color.TRANSPARENT)
