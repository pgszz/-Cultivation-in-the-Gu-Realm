class_name ShangStreets
extends RefCounted

## 商区与五域地表使用独立坐标。取仍然承重的墙段，沿其外角规划半径 12 的行程。
## 目的地、局部坍塌或修缮发生改变时更新障碍。相邻两次绘制复用同一条线。
var _mask:=-1
var _start:=Vector2.INF
var _end:=Vector2.INF
var _route:=PackedVector2Array()
var _walls:Array[Rect2]=[]
var _corners:=PackedVector2Array()

func _sections(city:ShangCity) -> int:
	var flags:=0
	for prop:WorldProp in city.props:
		for health:float in prop.structure.hp:
			flags=flags*2+int(health>0.0)
	return flags

func _build(city:ShangCity) -> void:
	_walls.clear()
	_corners.clear()
	for i in city.props.size():
		var house:HouseStructure=city.props[i].structure
		var rect:=ShangCityData.body_rect(ShangCityData.BUILDINGS[i].id)
		if not house.breached():
			_walls.append(rect.grow(12))
			continue
		for j in house.hp.size():
			if house.hp[j]>0: _walls.append(house.section_rect(rect,j).grow(12))
	for wall in _walls:
		var bounds:=wall.grow(8)
		for p:Vector2 in [bounds.position,bounds.end,Vector2(bounds.end.x,bounds.position.y),Vector2(bounds.position.x,bounds.end.y)]:
			if not city.collides(p,12): _corners.append(p)

func _clear(a:Vector2,b:Vector2) -> bool:
	# 与游戏的矩形碰撞一致。对 x/y 各裁一次，即可发现很短的穿角。
	var step:=b-a
	for wall in _walls:
		var enter:=0.0
		var leave:=1.0
		for axis in 2:
			if is_zero_approx(step[axis]):
				if a[axis]<wall.position[axis] or a[axis]>=wall.end[axis]:
					leave=-1
					break
				continue
			var lo:float=(wall.position[axis]-a[axis])/step[axis]
			var hi:float=(wall.end[axis]-a[axis])/step[axis]
			enter=maxf(enter,minf(lo,hi))
			leave=minf(leave,maxf(lo,hi))
			if enter>leave: break
		if enter<=leave and leave>0 and enter<1: return false
	return true

func path(city:ShangCity,start:Vector2,id:String) -> PackedVector2Array:
	if city.bout or not ShangCityData.SERVICES.has(id): return PackedVector2Array()
	var finish:=ShangCityData.destination(id)
	var mask:=_sections(city)
	if mask!=_mask:
		_mask=mask
		_build(city)
	elif _start==start and _end==finish:
		return _route
	_start=start
	_end=finish
	if _clear(start,finish):
		_route=PackedVector2Array([start,finish])
		return _route
	var points:=PackedVector2Array([start,finish])
	points.append_array(_corners)
	var costs:=PackedFloat64Array()
	costs.resize(points.size())
	costs.fill(INF)
	costs[0]=0.0
	var via:=PackedInt32Array()
	via.resize(points.size())
	var done:=PackedByteArray()
	done.resize(points.size())
	_route=PackedVector2Array()
	for turn in points.size():
		var next:=-1
		for i in points.size():
			if done[i]==0 and costs[i]<INF and (next<0 or costs[i]<costs[next]): next=i
		if next<0: break
		if next==1:
			while next>0:
				_route.append(points[next])
				next=via[next]
			_route.append(start)
			_route.reverse()
			break
		done[next]=1
		for i in points.size():
			if done[i]: continue
			var cost:=costs[next]+points[next].distance_to(points[i])
			if cost<costs[i] and _clear(points[next],points[i]):
				costs[i]=cost
				via[i]=next
	return _route
