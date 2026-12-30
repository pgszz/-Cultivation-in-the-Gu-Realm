class_name TravelGuide
extends RefCounted

## 地表行路用实图路格，海路取浮标两侧的水道。只为本次目的地保存回指方向。
## 不读取或写入探索迷雾，不接管角色移动。找不到安全路线时保留原直线标点。
const W:=GameData.MAP_W
const H:=GameData.MAP_H
const LO:=GameData.MAP_MIN
const FIRST_SEA:=GameData.EAST_RECT.position.x-LO.x
const STEP:=[-1,1,-W,W]
const BARRIER:=1
const ROAD:=2
const LINKED:=3
const PREV:=4
const STOP:=8
const LIMIT:=220000
var enabled:=true
var path:=PackedVector2Array()
var cursor:=0
var road_count:=0
var water_passage:=false
var _grid:=PackedByteArray()
var _field:=PackedByteArray()
var _queue:=PackedInt32Array()
var _from:=Vector2i.MAX
var _end:=Vector2.INF
var _tail:=PackedInt32Array()
var _remaining:=PackedFloat32Array()
var _next_sign:=PackedInt32Array()
var _signs:Dictionary={}
var _name:Dictionary={}
var _live:=false

func reset() -> void:
	_grid.clear()
	_queue.clear()
	_signs.clear()
	road_count=0
	clear()

func clear() -> void:
	path.clear()
	_remaining.clear()
	_next_sign.clear()
	_name.clear()
	_field.clear()
	_tail.clear()
	cursor=0
	_live=false
	water_passage=false
	_from=Vector2i.MAX
	_end=Vector2.INF

static func _id(cell:Vector2i) -> int:
	return (cell.y-LO.y)*W+cell.x-LO.x

static func _cell(i:int) -> Vector2i:
	return Vector2i(i%W,i/W)+LO

static func _ground(tiles:PackedByteArray,i:int) -> bool:
	var t:=tiles[i]
	return t!=GameData.T_TREE and t!=GameData.T_ROCK and t!=GameData.T_GALE and (t!=GameData.T_WATER or i%W>=FIRST_SEA)

func _barriers(w:Node,pos:Vector2) -> void:
	var anchor:=TerrainLayers.cell_at(pos)
	for y in range(anchor.y-3,anchor.y+4):
		for x in range(anchor.x-4,anchor.x+5):
			var center:=TerrainLayers.center(Vector2i(x,y))
			if w.collides(center.x,center.y,12,true): _grid[_id(Vector2i(x,y))]=BARRIER

func _build(w:Node) -> void:
	var tiles:PackedByteArray=w.map
	_grid.resize(W*H)
	_grid.fill(0)
	for i:int in w.road_tiles:
		if _ground(tiles,i): _grid[i]=ROAD
	for lane in RegionalTerrain.LANES:
		for j in range(1,lane.size()):
			var a:=Vector2(FiveRegions.destination(lane[j-1]))
			var b:=Vector2(FiveRegions.destination(lane[j]))
			var n:=ceili(a.distance_to(b))
			for k in range(n+1):
				var p:=Vector2i(a.lerp(b,float(k)/n).round())
				for y in range(p.y-2,p.y+3):
					for x in range(maxi(GameData.EAST_RECT.position.x,p.x-2),p.x+3):
						var i:=_id(Vector2i(x,y))
						if _ground(tiles,i): _grid[i]=ROAD
	# 房后与门前要能绕路。只将街心与门口接入，不用房屋中心代替门前。
	for district in w.regions.districts:
		var r:Rect2i=district.rect
		for y in range(r.position.y,r.end.y):
			for x in range(r.position.x,r.end.x):
				var i:=_id(Vector2i(x,y))
				if _ground(tiles,i): _grid[i]=ROAD
	for p:Vector2i in w.walls.cells: _grid[_id(p)]=BARRIER
	for house in w.HOUSE_DATA: _barriers(w,house.pos)
	for pos in [GameData.BONFIRE,GameData.FURNACE]: _barriers(w,pos)
	for key:String in w.blocks.damage:
		if not key.begins_with("0:") or not key.ends_with(":1"): continue
		var p:=Vector2i(key.get_slice(":",1).to_int(),key.get_slice(":",2).to_int())
		if GameData.MAP_RECT.has_point(p) and w.blocks.tunnel_at(p): _grid[_id(p)]=BARRIER
	for x in W:
		_grid[x]=BARRIER
		_grid[(H-1)*W+x]=BARRIER
	for y in H:
		_grid[y*W]=BARRIER
		_grid[y*W+W-1]=BARRIER
	for site in w.EXPLORATION_SITES:
		var p:Vector2i=site.pos
		for y in range(p.y-3,p.y+4):
			for x in range(p.x-3,p.x+4):
				_signs[_id(Vector2i(x,y))]=site.name.get_slice(" · ",0)
	# 从铜铃关走遍贯通的商路，孤立的小段不会截走野外接入线。
	_queue.resize(maxi(LIMIT,w.road_tiles.size()+120000))
	var start:=_id(FiveRegions.destination("c_bell"))
	_grid[start]=LINKED
	_queue[0]=start
	var first:=0
	road_count=1
	while first<road_count:
		var i:=_queue[first]
		first+=1
		for delta:int in STEP:
			var j:=i+delta
			if _grid[j]!=ROAD: continue
			_grid[j]=LINKED
			if road_count==_queue.size(): _queue.resize(road_count*2)
			_queue[road_count]=j
			road_count+=1

# 短途时直接找可以通过的地面。远途从野外走到贯通路，经过桥渡才能跨内陆水面。
func _link(tiles:PackedByteArray,start:int,end:int=-1,budget:int=LIMIT) -> PackedInt32Array:
	if _grid[start]==BARRIER or not _ground(tiles,start): return PackedInt32Array()
	if (end<0 and _grid[start]==LINKED) or start==end: return PackedInt32Array([start])
	var visited:=_grid.duplicate()
	visited[start]=STOP
	_queue[0]=start
	var first:=0
	var last:=1
	while first<last and last<budget-4:
		var i:=_queue[first]
		first+=1
		for k in 4:
			var j:int=i+STEP[k]
			var kind:=visited[j]
			if kind==BARRIER or kind>=PREV: continue
			if not _ground(tiles,j):
				visited[j]=BARRIER
				continue
			visited[j]=PREV+(k^1)
			if j==end or (end<0 and kind==LINKED):
				var line:=PackedInt32Array([j])
				while j!=start:
					j+=STEP[visited[j]-PREV]
					line.append(j)
				line.reverse()
				return line
			_queue[last]=j
			last+=1
	return PackedInt32Array()

func _point_to_goal(tiles:PackedByteArray,goal:int) -> void:
	_tail=_link(tiles,goal)
	if _tail.is_empty(): return
	_tail.reverse()
	var start:=_tail[0]
	_field=_grid.duplicate()
	_field[start]=STOP
	_queue[0]=start
	var first:=0
	var last:=1
	while first<last:
		var i:=_queue[first]
		first+=1
		for k in 4:
			var j:int=i+STEP[k]
			if _field[j]!=LINKED: continue
			_field[j]=PREV+(k^1)
			_queue[last]=j
			last+=1

func _plan(tiles:PackedByteArray,a:Vector2i,b:Vector2i) -> PackedInt32Array:
	var start:=_id(a)
	var goal:=_id(b)
	var dist:=a.distance_to(b)
	if dist<76:
		var nearby:=_link(tiles,start,goal,clampi(ceili(dist*dist*5.5),600,39000))
		if not nearby.is_empty(): return nearby
	if _field.is_empty(): _point_to_goal(tiles,goal)
	if _tail.is_empty(): return PackedInt32Array()
	var line:=_link(tiles,start)
	if line.is_empty(): return line
	var i:=line[-1]
	while _field[i]!=STOP:
		if _field[i]<PREV or line.size()>road_count+LIMIT: return PackedInt32Array()
		i+=STEP[_field[i]-PREV]
		line.append(i)
	for j in range(1,_tail.size()): line.append(_tail[j])
	return line

func _trace(tiles:PackedByteArray,ids:PackedInt32Array) -> void:
	_name.clear()
	path.clear()
	cursor=0
	water_passage=false
	var k:=0
	while k<ids.size():
		var i:=ids[k]
		if tiles[i]==GameData.T_WATER: water_passage=true
		if _signs.has(i): _name[path.size()]=_signs[i]
		path.append(TerrainLayers.center(_cell(i)))
		# 对角线只有两侧均能容纳人物时才可合并，避免在城门与房角斜穿障碍。
		if k+2<ids.size():
			var d:=ids[k+2]-i
			if absi(d)==W-1 or absi(d)==W+1:
				var other:=i+ids[k+2]-ids[k+1]
				if _grid[other]!=BARRIER and _ground(tiles,other): k+=1
		k+=1
	_remaining.resize(path.size())
	_next_sign.resize(path.size())
	var remaining:=0.0
	var signpost:=-1
	for j in range(path.size()-1,-1,-1):
		if j+1<path.size(): remaining+=path[j].distance_to(path[j+1])/GameData.TILE
		_remaining[j]=remaining
		if _name.has(j): signpost=j
		_next_sign[j]=signpost
	_live=path.size()>1

func update(game:Node) -> bool:
	var w:Node=game.world
	if not enabled or game.waypoint==Vector2.ZERO or game.waypoint_layer!=0 or not w.on_surface() or game.waypoint_name.ends_with(" · 行踪") or game.waypoint_name=="寒潮将至": return false
	var pos:Vector2=game.player.position
	if pos.distance_to(game.waypoint)<=48: return false
	var a:=TerrainLayers.cell_at(pos)
	var b:=TerrainLayers.cell_at(game.waypoint)
	if not GameData.MAP_RECT.grow(-1).has_point(a) or not GameData.MAP_RECT.grow(-1).has_point(b): return false
	if _end!=game.waypoint:
		clear()
		_end=game.waypoint
	if a==_from: return _live
	if _from==Vector2i.MAX and a.distance_to(b)<10: return false
	_from=a
	if _live:
		var nearest:=INF
		var match_index:=cursor
		for j in range(maxi(0,cursor-6),mini(path.size(),cursor+13)):
			var d:=path[j].distance_squared_to(pos)
			if d<nearest:
				match_index=j
				nearest=d
		if nearest<=pow(GameData.TILE*1.65,2):
			cursor=match_index
			return true
	if _grid.is_empty(): _build(w)
	_trace(w.map,_plan(w.map,a,b))
	return _live

func details(pos:Vector2) -> Dictionary:
	if not _live: return {}
	var ahead:=mini(cursor+5,path.size()-1)
	var sign_index:=_next_sign[mini(cursor+9,path.size()-1)]
	var label:String=_name.get(sign_index,"")
	var delta:=path[ahead]-pos
	var dirs:=["东","东南","南","西南","西","西北","北","东北"]
	return {"next":path[ahead],"via":label,"steps":_remaining[ahead]+delta.length()/GameData.TILE,
		"direction":dirs[posmod(roundi(delta.angle()/(PI/4)),8)]}

func draw_route(canvas:Control,origin:Vector2,scale:Vector2,thickness:float=2.4) -> void:
	if not _live: return
	var points:=PackedVector2Array()
	for i in range(cursor,path.size()):
		var pt:=origin+path[i]*scale
		if points.is_empty() or points[-1].distance_squared_to(pt)>1.3 or i==path.size()-1: points.append(pt)
	if points.size()<2: return
	canvas.draw_polyline(points,Color("182725"),thickness+2.0,true)
	canvas.draw_polyline(points,Color("ffdc6b"),thickness,true)
