class_name SunShadows
extends Node2D

## 方向取自青茅历。投影绘在地面和人物之间，沿用物件的透明轮廓和承重段。
var world:World
var foliage:=ShaderMaterial.new()
var nearby:=ShaderMaterial.new()
var ray:=Vector2.ZERO
var density:=0.0
var _old_ray:=Vector2.INF
var _old_density:=-1.0
var _area:=Rect2()
var _low:=false

func _init() -> void:
	foliage.shader=preload("res://assets/landscape/leaves.gdshader")
	nearby.shader=preload("res://assets/landscape/foreground.gdshader")
	var ink:=ShaderMaterial.new()
	ink.shader=preload("res://assets/landscape/shadow.gdshader")
	material=ink
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	z_index=14

func invalidate() -> void:
	_area=Rect2()

static func direction(hour:float) -> Vector2:
	var phase:=clampf((hour-5.75)/13.0,0,1)*PI
	return Vector2(-cos(phase)*1.12,0.21+0.47*(1.0-sin(phase)))

func update_light() -> void:
	visible=world.on_surface() and world.visible
	if not visible: return
	var game:=world.get_parent()
	var weather:WeatherSystem=game.weather
	var hour:=MountainJourney.minute_of_day(weather.now)/60.0
	var direct:=1.0-float(WeatherView.LOOK[weather.kind][1])*0.75
	var daylight:=1.0-weather.night
	density=0.07+0.33*direct*daylight
	ray=direction(hour)
	var eye:=world.camera_pos+world.view_size*0.5
	var windy:=weather.kind in ["storm","wind","sandstorm","blizzard"]
	foliage.set_shader_parameter("eye",eye)
	nearby.set_shader_parameter("eye",eye)
	var subject:=GroundPose.project(world,world.player_pos)
	nearby.set_shader_parameter("player",subject)
	foliage.set_shader_parameter("player",subject)
	foliage.set_shader_parameter("noon",daylight*direct)
	foliage.set_shader_parameter("side",ray.x)
	foliage.set_shader_parameter("breeze",fposmod(weather.now,3600.0))
	foliage.set_shader_parameter("gust",0.0 if game.low_quality else (1.9 if windy else 0.85))
	var focus:=world.detail_view()
	if _area.encloses(focus) and ray.distance_squared_to(_old_ray)<0.000032 and absf(_old_density-density)<0.01 and _low==game.low_quality: return
	_area=focus.grow(48)
	_old_ray=ray
	_old_density=density
	_low=game.low_quality
	queue_redraw()
	if not world.details.relief.peaks.is_empty(): world.queue_redraw()

func _draw() -> void:
	if world==null or not visible: return
	var bounds:=_area.grow(192)
	for house:WorldProp in world.houses:
		if not house.broken and bounds.has_point(house.position): _project(house)
	for prop:WorldProp in world.active_props.values():
		if not prop.broken and bounds.has_point(prop.position): _project(prop)
	if world.trail_gate!=null and world.trail_gate.visible and bounds.has_point(world.trail_gate.position):
		_fixture(world.trail_gate)
	for tower in world.walls.towers:
		if bounds.has_point(tower.position): _fixture(tower)
	for street:Array in world.street_props.values():
		for prop:StreetScenery in street:
			if not bounds.has_point(prop.position): continue
			_fixture(prop)
	draw_set_transform(Vector2.ZERO)

func _fixture(prop:StreetScenery) -> void:
	draw_set_transform(prop.position,0,Vector2(1,0.22))
	draw_circle(Vector2.ZERO,prop.box.size.x*0.38,Color(1,1,1,0.26))
	if _low or density<0.08: return
	draw_set_transform_matrix(Transform2D(Vector2.RIGHT,-ray*0.82,prop.position))
	draw_texture_rect(prop.art,prop.box,false,Color(1,1,1,density))

func _project(prop:WorldProp) -> void:
	if prop.stone_pillar: return
	var tex:=prop.artwork()
	var size:=prop.draw_size
	var box:=prop.art_box(tex)
	box.position.y-=8
	var foot:=prop.position+Vector2(0,8)
	if prop.canopy:
		draw_set_transform(foot,0,Vector2(1,0.32))
		draw_circle(Vector2.ZERO,size.x*0.22,Color(1,1,1,0.19))
	if _low or density<0.08: return
	var length:=0.64 if prop.kind in ["house","cave"] else 1.0
	var projection:=Transform2D(Vector2.RIGHT,-ray*length,foot)
	draw_set_transform_matrix(projection)
	var ink:=Color(1,1,1,density*(0.82 if prop.canopy else 1.0))
	if prop.structure!=null and prop.structure.breached():
		for j in 3:
			if prop.structure.hp[j]<=0: continue
			draw_texture_rect_region(tex.atlas,HouseStructure.bay(box,j),HouseStructure.bay(tex.region,j),ink)
	else:
		draw_texture_rect(tex,box,false,ink)
