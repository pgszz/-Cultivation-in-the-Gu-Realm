extends RefCounted

## 以角色中心在格心、半径 12 的初始地表为准。第一轮必须干脚可达，第二轮仅放行东海的水。
## 首次生成没有穿山隧道。墙、房屋、炉火等轮廓格使用游戏碰撞查询，其余格直接取实图地物。
const W:=GameData.MAP_W
const H:=GameData.MAP_H
const DRY:=1
const SEA:=2
const WALKED:=3
const SAILED:=4
var state:=PackedByteArray()
var reached:=0
var water_count:=0
var queue:=PackedInt32Array()
var head:=0
var tail:=0

func build(world:World,start:Vector2i) -> void:
	var cells:=world.map
	var size:=W*H
	state.resize(size)
	queue.resize(size)
	var first_shore:=GameData.EAST_RECT.position.x-GameData.MAP_MIN.x
	for y in range(1,H-1):
		var row:=y*W
		for x in range(1,W-1):
			var i:=row+x
			var tile:=cells[i]
			if tile in [GameData.T_ROCK,GameData.T_TREE,GameData.T_GALE]: continue
			if tile==GameData.T_WATER:
				if x>=first_shore: state[i]=SEA
			else: state[i]=DRY
	for p:Vector2i in world.walls.cells:
		state[GameData.surface_index(p.x,p.y)]=0
	for h in World.HOUSE_DATA: _probe(world,h.pos)
	for pos in [GameData.BONFIRE,GameData.FURNACE]: _probe(world,pos)
	var origin:=GameData.surface_index(start.x,start.y)
	if state[origin]!=DRY: return
	queue[0]=origin
	tail=1
	state[origin]=WALKED
	var steps:=[-1,1,-W,W]
	while head<tail:
		var i:=queue[head]
		head+=1
		for d:int in steps:
			var q:=i+d
			if state[q]!=DRY: continue
			state[q]=WALKED
			queue[tail]=q
			tail+=1
	reached=tail
	# 从已经走到的东海浅岸继续。不会用游泳跨过任何陆域封水或山墙。
	head=0
	while head<tail:
		var i:=queue[head]
		head+=1
		if i%W<first_shore-1: continue
		for d:int in steps:
			var q:=i+d
			if state[q]!=SEA and state[q]!=DRY: continue
			if state[q]==SEA: water_count+=1
			state[q]=SAILED
			queue[tail]=q
			tail+=1
	print("SURFACE ROUTES dry=",reached," sea=",water_count," landfall=",tail-reached-water_count)

func _probe(world:World,pos:Vector2) -> void:
	var center:=TerrainLayers.cell_at(pos)
	for x in range(center.x-4,center.x+5):
		for y in range(center.y-4,center.y+5):
			var at:=TerrainLayers.center(Vector2i(x,y))
			if world.collides(at.x,at.y,12,x>=GameData.EAST_RECT.position.x):
				state[GameData.surface_index(x,y)]=0

func has(cell:Vector2i) -> bool:
	if not GameData.MAP_RECT.has_point(cell): return false
	var code:=state[GameData.surface_index(cell.x,cell.y)]
	return code==WALKED or (code==SAILED and GameData.EAST_RECT.has_point(cell))
