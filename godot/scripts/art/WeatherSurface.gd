class_name WeatherSurface
extends Node2D

## 在地表与人物之间绘制。仅保留当前可见区域的地面遮罩，绝不改动地形和探索记录。
const GROUND:=preload("res://assets/fx/weather_ground.gdshader")
const T:=GameData.TILE
const SIDE:=56
const BASIN_SIZE:=256
var game:Node
var cover:=Vector2.ZERO
var _film:=Node2D.new()
var _wash:=ShaderMaterial.new()
var _depth:Image
var _land:Image
var _mask:ImageTexture
var _first:=Vector2i.MAX
var _revision:=-1
var _region:=""
var _foot:=Vector2.INF
var _steps:Array[Vector3]=[]
var _splashes:=PackedVector2Array()
var _ripples:=PackedVector2Array()
var _time:=0.0
var _sight_sq:=0.0

func _ready() -> void:
	z_index=-16
	_film.show_behind_parent=true
	_film.material=_wash
	_wash.shader=GROUND
	add_child(_film)
	_film.draw.connect(_paint)
	hide()

func _prepare() -> void:
	if _depth!=null: return
	var noise:=FastNoiseLite.new()
	noise.seed=3471
	noise.frequency=0.042
	noise.fractal_octaves=3
	_depth=noise.get_seamless_image(BASIN_SIZE,BASIN_SIZE)
	_wash.set_shader_parameter("basins",ImageTexture.create_from_image(_depth))
	_land=Image.create(SIDE,SIDE,false,Image.FORMAT_RG8)
	_mask=ImageTexture.create_from_image(_land)
	_wash.set_shader_parameter("exposed",_mask)
	_wash.set_shader_parameter("span",Vector2.ONE*(SIDE*T))

func _terrain(pos:Vector2) -> void:
	var w:World=game.world
	var first:=Vector2i((pos/(8*T)).floor())*8-Vector2i.ONE*(SIDE/2-4)
	var revision:=w.blocks.damage.size()
	if first==_first and revision==_revision and _region==game.weather.region: return
	_first=first
	_revision=revision
	_region=game.weather.region
	_land.fill(Color.BLACK)
	for y in SIDE:
		for x in SIDE:
			var cell:=first+Vector2i(x,y)
			var tile:=w.tile_at(cell.x,cell.y)
			if w.is_solid_tile(tile) or FiveRegions.region_at(cell)!=_region: continue
			if revision>0 and w.blocks.tunnel_at(cell): continue
			# 石路先积水，山坡排水较快。水体与洞顶沿用地形自身的画面。
			var pavement:=tile in [GameData.T_DIRT,GameData.T_RUIN]
			var wet:=1.0 if pavement else 0.78
			if w.blocks.height_at(cell)>0: wet*=0.4
			_land.set_pixel(x,y,Color(wet,0.83 if pavement else 1.0,0))
	_mask.update(_land)
	_wash.set_shader_parameter("origin",Vector2(_first*T))

func pooled_at(pos:Vector2) -> bool:
	if not visible or cover.x<0.1 or _land==null: return false
	var tile:=TerrainLayers.cell_at(pos)-_first
	if not Rect2i(0,0,SIDE,SIDE).has_point(tile): return false
	if _land.get_pixelv(tile).g<0.01: return false
	# 与 shader 使用同一张按地格中心插值的遮罩。坡地和石路之间不出现方格边线。
	var point:=pos.floor()/T-Vector2(_first)-Vector2.ONE*0.5
	var at:=Vector2i(point.floor())
	var f:=point-point.floor()
	var top:=lerpf(_weight(at),_weight(at+Vector2i.RIGHT),f.x)
	var bottom:=lerpf(_weight(at+Vector2i.DOWN),_weight(at+Vector2i.ONE),f.x)
	var water:=lerpf(top,bottom,f.y)*cover.x
	var cell:=Vector2i((pos/Vector2(3,2)).floor().posmod(BASIN_SIZE))
	return water>0.1 and _depth.get_pixelv(cell).r+water*0.40>0.96

func _weight(cell:Vector2i) -> float:
	return _land.get_pixelv(cell.clamp(Vector2i.ZERO,Vector2i.ONE*(SIDE-1))).r

func refresh(delta:float) -> void:
	var w:WeatherSystem=game.weather
	cover=w.ground_cover()
	var pos:Vector2=game.player.position
	_splashes.clear()
	_ripples.clear()
	visible=game.started and w.shelter.is_empty() and (cover.length_squared()>0.0001 or w.rainy())
	_film.visible=visible and cover.length_squared()>0.0001
	if not visible or delta<=0 or pos.distance_to(_foot)>96 or w.now<_time:
		_foot=pos
		_steps.clear()
		_revision=-1
	_time=w.now
	if not visible: return
	_prepare()
	_sight_sq=pow(game.fog.radius_world(),2)
	_terrain(pos)
	_wash.set_shader_parameter("clock",fposmod(_time,3600.0))
	_wash.set_shader_parameter("night",w.night)
	_wash.set_shader_parameter("cover",cover)
	_wash.set_shader_parameter("simple",game.low_quality)
	if pos.distance_squared_to(_foot)>=14.0*14.0:
		_foot=pos
		if pooled_at(pos) and not game.player.swimming:
			_steps.append(Vector3(pos.x,pos.y,_time))
	while not _steps.is_empty() and _time-_steps.front().z>0.46: _steps.pop_front()
	_film.queue_redraw()
	queue_redraw()

func impact(pos:Vector2,t:float) -> void:
	if not visible or game.low_quality or game.player.position.distance_squared_to(pos)>=_sight_sq: return
	var tile:=TerrainLayers.cell_at(pos)
	var w:World=game.world
	var water:=w.swimming_at(pos)
	if FiveRegions.region_at(tile)!=_region or w.blocks.tunnel_at(tile): return
	if not water and (w.is_solid_tile(w.tile_at(tile.x,tile.y)) or w.obstacles.blocking_house(w.destruction,pos,0)!=""): return
	if water or pooled_at(pos):
		_ring(_ripples,pos,2.0+t*10.0)
		if t>0.35: return
	if t>0.60: return
	var r:=1.0+7.0*t
	var y:=sin(t*PI/0.60)*2.9
	for sign_x in [-1,1]:
		var at:=pos+Vector2(r*sign_x,-y)
		_splashes.append(at.round())
		_splashes.append((at+Vector2(1.8*sign_x,-1)).round())

static func _ring(lines:PackedVector2Array,center:Vector2,r:float) -> void:
	# 左右留出缺口，远近两弧在像素网格上展开。
	for side:int in [-1,1]:
		var y:=r*0.34*side
		var left:=center+Vector2(-r*0.55,y)
		var right:=center+Vector2(r*0.55,y)
		lines.append((center+Vector2(-r,y*0.23)).round())
		lines.append(left.round())
		lines.append(left.round())
		lines.append(right.round())
		lines.append(right.round())
		lines.append((center+Vector2(r,y*0.23)).round())

func _draw() -> void:
	var color:=Color("bcf787") if game.weather.kind=="toxic" else Color("d8f7ff")
	if not _ripples.is_empty(): draw_multiline(_ripples,Color(color,0.43),1)
	if not _splashes.is_empty(): draw_multiline(_splashes,Color(color,0.70),1.25)
	for p in _steps:
		var age:=clampf((_time-p.z)/0.46,0,1)
		var lines:=PackedVector2Array()
		_ring(lines,Vector2(p.x,p.y),4.0+17.0*sqrt(age))
		if age<0.56: _ring(lines,Vector2(p.x,p.y),2.0+11.0*age)
		draw_multiline(lines,Color(color,0.86*(1.0-age)),1.6)

func _paint() -> void:
	_film.draw_rect(Rect2(Vector2(_first*T),Vector2.ONE*(SIDE*T)),Color.WHITE)
	if game.low_quality or cover.x<0.14: return
	var w:World=game.world
	var radius:float=game.fog.radius_world()
	for house:WorldProp in w.houses:
		if house.kind!="house" or house.broken or house.hp<house.max_hp: continue
		if house.position.distance_to(game.player.position)>=radius: continue
		var texture:=house.artwork()
		var rect:=PaintedArt.fit(texture,Rect2(Vector2(-house.draw_size.x*0.5,-house.draw_size.y),house.draw_size))
		_film.draw_set_transform(house.position+Vector2(0,8),0,Vector2(1,-0.66))
		_film.draw_texture_rect(texture,rect,false,Color(0,1,1,0.65*house.opacity))
	_film.draw_set_transform(Vector2.ZERO)
