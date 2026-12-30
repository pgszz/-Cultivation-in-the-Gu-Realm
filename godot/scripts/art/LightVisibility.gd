class_name LightVisibility
extends RefCounted

## 在二维碰撞平面上求灯火可见多边形。各象限只查迎光面。
## 角点正中和两侧各一条射线，让被照物边缘到远端投影之间有明确断面。
const CORNER_EPSILON:=0.00045
var _vertical:Array[Vector3]=[]
var _horizontal:Array[Vector3]=[]
var _angles:=PackedFloat64Array()
var origin:Vector2
var radius:float

func _init(source:Vector2,reach:float) -> void:
	origin=source
	radius=reach

func _edge(edges:Array[Vector3],at:float,lo:float,hi:float,vertical:bool) -> void:
	if absf(at)>=radius: return
	edges.append(Vector3(at,lo,hi))
	for end in [lo,hi]:
		var angle:=atan2(end,at) if vertical else atan2(at,end)
		_angles.append(angle-CORNER_EPSILON)
		_angles.append(angle)
		_angles.append(angle+CORNER_EPSILON)

func block(rect:Rect2) -> void:
	var a:=rect.position-origin
	var b:=rect.end-origin
	if a.x>radius or b.x< -radius or a.y>radius or b.y< -radius: return
	if a.x>=0.0: _edge(_vertical,a.x,a.y,b.y,true)
	elif b.x<=0.0: _edge(_vertical,b.x,a.y,b.y,true)
	if a.y>=0.0: _edge(_horizontal,a.y,a.x,b.x,false)
	elif b.y<=0.0: _edge(_horizontal,b.y,a.x,b.x,false)

func obstacle(obj:Dictionary) -> void:
	if obj.is_empty() or obj.hp<=0: return
	var shape:HouseStructure=obj.get("structure")
	if shape==null or not shape.breached():
		block(obj.rect)
		return
	for j in shape.hp.size():
		if shape.hp[j]>0: block(shape.section_rect(obj.rect,j))

func collect(game:Node) -> void:
	var w:World=game.world
	var objects:=w.destruction.objects
	if w.in_interior:
		for key in HouseInterior.FIXTURES:
			obstacle(objects.get("interior:"+game.current_house_id+":"+key,{}))
		return
	var city:bool=w.shang!=null and w.shang.active
	if city or w.on_surface():
		var houses:Array=w.shang.props if city else w.houses
		var reach:=radius+(250 if city else 98)
		for house:WorldProp in houses:
			if not house.broken and origin.distance_squared_to(house.position)<reach*reach:
				obstacle(objects.get(house.object_id,{}))
		if city: return
	var lo:=TerrainLayers.cell_at(origin-Vector2.ONE*radius)
	var hi:=TerrainLayers.cell_at(origin+Vector2.ONE*radius)
	var level:=w.blocks.walk_height(TerrainLayers.cell_at(origin)) if w.layer==0 else 0
	for y in range(lo.y,hi.y+1):
		var start:=hi.x+1
		for x in range(lo.x,hi.x+1):
			var cell:=Vector2i(x,y)
			var solid:=false
			if w.layer>0:
				solid=w.blocks.kind_at(cell,w.layer) in [1,3,4]
			elif w.walls.cells.has(cell):
				solid=true
			elif w.blocks.walk_height(cell)>level+1:
				solid=true
			elif w.tile_at(x,y)==GameData.T_TREE:
				block(Rect2(x*32+11,y*32+16,10,12))
			elif w.tile_at(x,y)==GameData.T_ROCK:
				block(Rect2(x*32+4,y*32+9,24,20))
			if solid:
				if start>hi.x: start=x
			elif start<=hi.x:
				block(Rect2(start*32,y*32,(x-start)*32,32))
				start=hi.x+1
		if start<=hi.x: block(Rect2(start*32,y*32,(hi.x+1-start)*32,32))

func reach_along(dir:Vector2) -> float:
	var best:=radius
	if absf(dir.x)>0.000001:
		var inv:=1.0/dir.x
		for edge:Vector3 in _vertical:
			var t:=edge.x*inv
			if t>=0 and t<best and dir.y*t>=edge.y and dir.y*t<=edge.z: best=t
	if absf(dir.y)>0.000001:
		var inv:=1.0/dir.y
		for edge:Vector3 in _horizontal:
			var t:=edge.x*inv
			if t>=0 and t<best and dir.x*t>=edge.y and dir.x*t<=edge.z: best=t
	return best

func mesh() -> ArrayMesh:
	var angles:=_angles.duplicate()
	for j in 32: angles.append(j*TAU/32-PI)
	for i in angles.size(): angles[i]=wrapf(angles[i],-PI,PI)
	angles.sort()
	var prev:=-INF
	var points:=PackedVector2Array([Vector2.ZERO])
	var uv:=PackedVector2Array([Vector2(0.5,0.5)])
	for angle in angles:
		if angle-prev<0.00001: continue
		prev=angle
		var dir:=Vector2.from_angle(angle)
		var delta:=dir*reach_along(dir)
		points.append(delta)
		uv.append(Vector2(0.5,0.5)+delta/(radius*2))
	var ids:=PackedInt32Array()
	for i in range(1,points.size()):
		ids.append(0)
		ids.append(i)
		ids.append(1 if i+1==points.size() else i+1)
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=ids
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result
