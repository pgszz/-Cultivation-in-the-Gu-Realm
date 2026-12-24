class_name SurfaceObstacles
extends RefCounted

## 地表建筑与行人避让的山脚。只索引固定轮廓，墙段耐久和缺口仍实时查询。
## 每个分区预留一个格子的半径，常规角色和弹道只需查询所在分区。
const SPAN := 8 * GameData.TILE
const MARGIN := GameData.TILE
var _houses:Dictionary={}
var _mountains:Dictionary={}
var _all_houses:Array=[]
var _all_mountains:Array=[]

func _init() -> void:
	for house in World.HOUSE_DATA:
		var entry:={"id":"house:"+house.id,
			"body":Rect2(house.pos+Vector2(-54,-40),Vector2(108,40)),
			"attack":attack_rect(house.pos)}
		_all_houses.append(entry)
		_index(_houses,entry.attack,entry)
	for i in World.MOUNTAINS.size():
		var rect:=World.mountain_footprint(World.MOUNTAINS[i])
		var entry:={"id":"mountain:"+str(i),"rect":rect}
		_all_mountains.append(entry)
		_index(_mountains,rect,entry)

static func _key(pos:Vector2) -> Vector2i:
	return Vector2i(floori(pos.x/SPAN),floori(pos.y/SPAN))

static func _index(buckets:Dictionary,rect:Rect2,entry:Dictionary) -> void:
	var lo:=_key(rect.position-Vector2.ONE*MARGIN)
	var hi:=_key(rect.end+Vector2.ONE*MARGIN)
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var key:=Vector2i(x,y)
			if not buckets.has(key): buckets[key]=[]
			buckets[key].append(entry)

static func attack_rect(pos:Vector2) -> Rect2:
	return Rect2(pos+Vector2(-64,-42),Vector2(128,48))

func blocking_house(damage:DestructionSystem,pos:Vector2,radius:float,attack:bool=false) -> String:
	var candidates:Array=_houses.get(_key(pos),[]) if radius<=MARGIN else _all_houses
	for house in candidates:
		if damage.structure_blocks(house.id,house.attack if attack else house.body,pos,radius):
			return house.id
	return ""

func blocks_mountain(damage:DestructionSystem,pos:Vector2,radius:float) -> bool:
	var candidates:Array=_mountains.get(_key(pos),[]) if radius<=MARGIN else _all_mountains
	for mountain in candidates:
		if mountain.rect.grow(radius).has_point(pos) and not damage.broken(mountain.id): return true
	return false
