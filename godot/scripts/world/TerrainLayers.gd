class_name TerrainLayers
extends RefCounted

# 三层俯视地形。台阶、洞网、矿脉和耐久都是自由探索游戏参数。
const UNDER_SIZE := Vector2i(128,96)
const NAMES := ["地表 · 五域","地下一层 · 岩溪洞网","地下二层 · 深岩洞窟"]
const ENTRANCES := [
	{"id":"bamboo_shaft","name":"竹林地穴","pos":Vector2(1008,1456),"landing":Vector2(528,592)},
	{"id":"bai_shaft","name":"白溪地穴","pos":Vector2(12176,2384),"landing":Vector2(3408,592)},
	{"id":"xiong_shaft","name":"山脚地穴","pos":Vector2(8592,10064),"landing":Vector2(3344,2512)},
]
const STAIRS := [
	{"id":"west_descent","name":"西侧石阶","upper":Vector2(784,1552),"lower":Vector2(592,592)},
	{"id":"east_descent","name":"东侧石阶","upper":Vector2(2896,1552),"lower":Vector2(2832,2064)},
]
const SITES := [
	{"id":"under_camp","name":"岩溪歇脚处","layer":1,"pos":Vector2(1424,528),"text":"旧行旅留下的干燥平台，可在这里整理行囊或按 J 打坐。","loot":{"bandage":2}},
	{"id":"under_river","name":"地下溪桥","layer":1,"pos":Vector2(1776,1424),"text":"流水沿裂隙穿山而过，石梁接通两岸。","loot":{}},
	{"id":"under_vein","name":"浅层玉脉","layer":1,"pos":Vector2(2448,656),"text":"岩缝中留有一份可带走的玉石。周围岩块可逐格击碎。","loot":{"jade":1}},
	{"id":"under_stone","name":"南部碎石厅","layer":1,"pos":Vector2(1936,2448),"text":"倒塌的岩柱留下碎石和可开凿的支路。","loot":{"rubble":3}},
	{"id":"deep_camp","name":"深岩避风台","layer":2,"pos":Vector2(1552,656),"text":"两处石阶通向上层，沿已探明的通路可返回地表。","loot":{"bandage":1,"bamboo_wine":1}},
	{"id":"deep_vein","name":"深层玉脉","layer":2,"pos":Vector2(2704,592),"text":"坚硬岩层中夹着玉脉，开凿会留下永久通道。","loot":{"jade":2}},
	{"id":"deep_pool","name":"暗潭石台","layer":2,"pos":Vector2(1680,1488),"text":"潭边石台潮湿，击碎岩壁可改变绕行路线。","loot":{}},
	{"id":"deep_hall","name":"层岩回廊","layer":2,"pos":Vector2(656,2128),"text":"这里是天然层岩形成的回廊，具体洞网为自由探索布局。","loot":{"rubble":4}},
]
var world: Node
var heights := PackedByteArray()
var caves: Dictionary = {}
var damage: Dictionary = {}
# 只用于地表绘制的稀疏索引。伤害、通行和存档仍读取原有的逐层记录。
var _surface_wear:Dictionary={}
var _wear_count:=0
const WEAR_SHIFT:=5
var claimed: Dictionary = {}
var visited: Dictionary = {}
var minimaps: Dictionary = {}
var minimap_images: Dictionary = {}
var mountain_cells: Dictionary = {}
var render_cache := TerrainRenderCache.new()

static func size_for(layer: int) -> Vector2i:
	return Vector2i(GameData.MAP_W,GameData.MAP_H) if layer==0 else UNDER_SIZE

static func cells(layer:int) -> Rect2i:
	return GameData.MAP_RECT if layer==0 else Rect2i(Vector2i.ZERO,UNDER_SIZE)

static func bounds(layer:int) -> Rect2:
	return Rect2(Vector2(cells(layer).position)*GameData.TILE,extent(layer))

static func extent(layer: int) -> Vector2:
	return Vector2(size_for(layer))*GameData.TILE

static func cell_at(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x/32),floori(pos.y/32))

static func center(cell: Vector2i) -> Vector2:
	return Vector2(cell)*32+Vector2(16,16)

func setup(owner: Node,bake:bool=true) -> void:
	world=owner
	heights=world.south_terrain.relief.duplicate()
	for i in World.MOUNTAINS.size():
		var mountain:Dictionary=World.MOUNTAINS[i]
		var origin:Vector2=mountain.pos-Vector2(0,mountain.size.y*0.28)
		var radius:Vector2=mountain.size*Vector2(0.5,0.4)
		mountain_cells[str(i)]=[]
		for y in range(maxi(GameData.MAP_MIN.y+1,floori((origin.y-radius.y)/32)),mini(GameData.MAP_END.y-1,ceili((origin.y+radius.y)/32))):
			for x in range(maxi(GameData.MAP_MIN.x+1,floori((origin.x-radius.x)/32)),mini(GameData.MAP_END.x-1,ceili((origin.x+radius.x)/32))):
				var cell:=Vector2i(x,y)
				var p:=center(cell)
				var d:=((p-origin)/radius).length()
				if d>=1 or world.road_tiles.has(GameData.surface_index(x,y)): continue
				if world.south_terrain.rivers[GameData.surface_index(x,y)]!=0: continue
				var protected:=false
				for house in World.HOUSE_DATA:
					if p.distance_to(house.pos)<150: protected=true; break
				for gate in ENTRANCES:
					if p.distance_to(gate.pos)<100: protected=true; break
				if protected: continue
				var height:=maxi(1,ceili((1-d)*5))
				heights[GameData.surface_index(x,y)]=maxi(heights[GameData.surface_index(x,y)],height)
				world.map[GameData.surface_index(x,y)]=GameData.T_GRASS
				mountain_cells[str(i)].append(cell)
	for layer in [1,2]:
		var grid:=PackedByteArray()
		grid.resize(UNDER_SIZE.x*UNDER_SIZE.y)
		grid.fill(1 if layer==1 else 4)
		caves[layer]=grid
		var rooms:Array=[Vector2i(16,18),Vector2i(44,16),Vector2i(76,20),Vector2i(106,18),Vector2i(104,78),Vector2i(60,76),Vector2i(22,78),Vector2i(24,48),Vector2i(55,44),Vector2i(90,48)] if layer==1 else [Vector2i(18,18),Vector2i(48,20),Vector2i(84,18),Vector2i(110,36),Vector2i(88,64),Vector2i(52,72),Vector2i(20,66),Vector2i(52,46)]
		# Pools remain beside connected, dry corridors; no swimming is required.
		for y in range(UNDER_SIZE.y):
			for x in range(UNDER_SIZE.x):
				if Vector2(x-65,y-53).length()<9: caves[layer][y*UNDER_SIZE.x+x]=2
		for j in rooms.size():
			carve(layer,rooms[j],5+(j%3))
			corridor(layer,rooms[j],rooms[(j+1)%rooms.size()])
		corridor(layer,rooms[1],rooms[rooms.size()-2])
		corridor(layer,rooms[2],rooms[rooms.size()-1])
		for site in SITES:
			if site.layer==layer: carve(layer,cell_at(site.pos),3)
		for y in range(2,UNDER_SIZE.y-2):
			for x in range(2,UNDER_SIZE.x-2):
				if caves[layer][y*UNDER_SIZE.x+x] in [1,4] and posmod(x*37+y*71+layer*19,47)==0:
					caves[layer][y*UNDER_SIZE.x+x]=3
		for portal in portals(layer):
			var cell:=cell_at(portal.pos)
			carve(layer,cell,3)
			var nearest:Vector2i=rooms[0]
			for room:Vector2i in rooms:
				if Vector2(room-cell).length()<Vector2(nearest-cell).length(): nearest=room
			corridor(layer,cell,nearest)
		if bake: bake_minimap(layer)

func carve(layer: int, at: Vector2i, radius: int) -> void:
	for y in range(at.y-radius,at.y+radius+1):
		for x in range(at.x-radius,at.x+radius+1):
			if x>0 and y>0 and x<UNDER_SIZE.x-1 and y<UNDER_SIZE.y-1 and Vector2(x-at.x,y-at.y).length()<=radius:
				caves[layer][y*UNDER_SIZE.x+x]=0

func corridor(layer: int, a: Vector2i, b: Vector2i) -> void:
	var steps:=maxi(absi(a.x-b.x),absi(a.y-b.y))
	for i in steps+1:
		carve(layer,Vector2i(Vector2(a).lerp(Vector2(b),float(i)/maxi(1,steps)).round()),2)

func valid(cell: Vector2i, layer: int) -> bool:
	return cells(layer).has_point(cell)

func key(cell: Vector2i, layer: int, height: int = 0) -> String:
	return "%d:%d:%d:%d"%[layer,cell.x,cell.y,height]

func height_at(cell: Vector2i) -> int:
	if not valid(cell,0) or heights.is_empty(): return 0
	var h:int=heights[GameData.surface_index(cell.x,cell.y)]
	if damage.is_empty(): return h
	while h>=0 and float(damage.get(key(cell,0,h),1))<=0: h-=1
	return h

# 横凿只去掉高度 1，仍有上层岩块时保留洞顶。沿用原有分块 HP 存档。
func tunnel_at(cell: Vector2i) -> bool:
	return float(damage.get(key(cell,0,1),1))<=0 and height_at(cell)>1

func walk_height(cell: Vector2i) -> int:
	var h:=height_at(cell)
	if h>1 and float(damage.get(key(cell,0,1),1))<=0: return 0
	return h

func can_cross(from: Vector2i, to: Vector2i) -> bool:
	if from==to: return true
	# 洞内不能挤进侧壁或直接翻上洞顶。未开洞的山坡仍可自由攀爬。
	if tunnel_at(from): return walk_height(to)<=0
	if tunnel_at(to): return walk_height(from)<=0
	return true

func kind_at(cell: Vector2i, layer: int) -> int:
	if not valid(cell,layer): return 4
	if layer==0: return 1 if height_at(cell)>0 else 0
	var kind:int=caves[layer][cell.y*UNDER_SIZE.x+cell.x]
	return 0 if float(damage.get(key(cell,layer),1))<=0 else kind

func info(cell: Vector2i, layer: int, lateral: bool = false) -> Dictionary:
	if not valid(cell,layer): return {}
	var h:=height_at(cell) if layer==0 else 0
	var tunnel:=layer==0 and tunnel_at(cell)
	if tunnel: h=0
	elif lateral and h>0: h=1
	if h<0: return {}
	var kind:=0 if tunnel else kind_at(cell,layer)
	if kind==2 or (layer==0 and world.map[GameData.surface_index(cell.x,cell.y)]==GameData.T_WATER): return {}
	# Removing a cave wall exposes a separate floor block underneath it.
	if layer>0 and caves[layer][cell.y*UNDER_SIZE.x+cell.x] in [1,3,4] and kind==0: h=-1
	var id:=key(cell,layer,h)
	if float(damage.get(id,1))<=0: return {}
	var maximum:=48.0 if kind==0 else (96.0 if kind==3 else (120.0 if kind==4 else 72.0))
	var side:=lateral and layer==0 and h==1
	var title:String={0:"山洞底板" if tunnel else "土石地块",1:"山岩方块" if layer==0 else "洞壁岩块",3:"含玉岩块",4:"深层岩块"}.get(kind,"岩块")
	return {"id":id,"cell":cell,"layer":layer,"height":h,"kind":kind,"lateral":side,"name":"山脚岩壁" if side else title,"hp":float(damage.get(id,maximum)),"max_hp":maximum,"hardness":1.0 if kind==0 else (3.0 if kind==4 else 2.0),"pos":center(cell)}

func solid(cell: Vector2i, layer: int) -> bool:
	return not valid(cell,layer) or (walk_height(cell)>0 if layer==0 else kind_at(cell,layer) in [1,2,3,4])

func _index_wear(cell:Vector2i) -> void:
	var block:=Vector2i(cell.x>>WEAR_SHIFT,cell.y>>WEAR_SHIFT)
	if not _surface_wear.has(block): _surface_wear[block]={}
	_surface_wear[block][cell]=true

func _reindex_wear() -> void:
	_surface_wear.clear()
	for id:String in damage:
		if not id.begins_with("0:"): continue
		_index_wear(Vector2i(id.get_slice(":",1).to_int(),id.get_slice(":",2).to_int()))
	_wear_count=damage.size()

func surface_wear(area:Rect2i) -> Array[Vector2i]:
	var result:Array[Vector2i]=[]
	if _wear_count!=damage.size(): _reindex_wear()
	if _surface_wear.is_empty() or not area.has_area(): return result
	for y in range(area.position.y>>WEAR_SHIFT,((area.end.y-1)>>WEAR_SHIFT)+1):
		for x in range(area.position.x>>WEAR_SHIFT,((area.end.x-1)>>WEAR_SHIFT)+1):
			var block:=Vector2i(x,y)
			if not _surface_wear.has(block): continue
			for cell:Vector2i in _surface_wear[block]:
				if area.has_point(cell): result.append(cell)
	return result

func hit(cell: Vector2i, layer: int, amount: float, lateral: bool = false) -> Dictionary:
	var data:=info(cell,layer,lateral)
	if data.is_empty() or amount<=0: return {}
	var dealt:=amount/float(data.hardness)
	if dealt<float(data.hardness): dealt=0
	dealt=minf(dealt,float(data.hp))
	data.hp=maxf(0,float(data.hp)-dealt)
	var old_height:=height_at(cell) if layer==0 else 0
	if _wear_count!=damage.size(): _reindex_wear()
	damage[data.id]=data.hp
	if layer==0: _index_wear(cell)
	_wear_count=damage.size()
	if layer!=0: world.light_revision+=1
	render_cache.invalidate(cell,layer,old_height,data.hp<=0)
	data["destroyed"]=data.hp<=0
	data["blocked"]=dealt<=0
	data["damage"]=dealt
	data["loot"]={"jade":1} if data.destroyed and data.kind==3 else ({"rubble":1} if data.destroyed and data.kind!=0 else {})
	if layer==0:
		world.refresh_terrain_tile(cell)
		world.flush_terrain_changes()
	else:
		minimap_images[layer].set_pixel(cell.x,cell.y,color_at(cell,layer))
		minimaps[layer].update(minimap_images[layer])
	world.queue_redraw()
	return data

# A cave wall and its newly exposed floor have distinct save keys.
func floor_hp(cell: Vector2i, layer: int) -> float:
	if not valid(cell,layer): return 48.0
	var h:=0
	if layer>0 and caves[layer][cell.y*UNDER_SIZE.x+cell.x] in [1,3,4]: h=-1
	return float(damage.get(key(cell,layer,h),48.0))

func speed_multiplier(pos: Vector2, direction: Vector2) -> float:
	if floor_hp(cell_at(pos),world.layer)<=0:
		return 0.62 if world.layer>0 else 0.72
	if world.layer>0: return 0.82 if kind_at(cell_at(pos),world.layer)==0 else 1.0
	var height:=walk_height(cell_at(pos))
	var ahead:=walk_height(cell_at(pos+direction.normalized()*24))
	return 0.48 if ahead>height else (0.72 if height>0 else (0.8 if height<0 else 1.0))

func portals(layer: int) -> Array:
	var result:Array=[]
	if layer in [0,1]:
		for gate in ENTRANCES:
			result.append({"id":gate.id,"name":gate.name+(" · 下到岩溪洞网" if layer==0 else " · 返回地表"),"pos":gate.pos if layer==0 else gate.landing,"to_layer":1 if layer==0 else 0,"to_pos":gate.landing if layer==0 else gate.pos})
	if layer in [1,2]:
		for stair in STAIRS:
			result.append({"id":stair.id,"name":stair.name+(" · 下到深岩洞窟" if layer==1 else " · 返回岩溪洞网"),"pos":stair.upper if layer==1 else stair.lower,"to_layer":2 if layer==1 else 1,"to_pos":stair.lower if layer==1 else stair.upper})
	return result

func portal_at(pos: Vector2, layer: int) -> Dictionary:
	for portal in portals(layer):
		if pos.distance_to(portal.pos)<55: return portal
	return {}

func site_at(pos: Vector2, layer: int) -> Dictionary:
	for site in SITES:
		if site.layer==layer and pos.distance_to(site.pos)<60: return site
	return {}

func navigation_portal(pos: Vector2, layer: int, target_layer: int, target: Vector2) -> Dictionary:
	var next_layer:=layer+signi(target_layer-layer)
	var chosen:Dictionary={}
	var best:=INF
	for portal in portals(layer):
		if portal.to_layer!=next_layer: continue
		var cost:=pos.distance_to(portal.pos)
		if next_layer==target_layer: cost+=Vector2(portal.to_pos).distance_to(target)
		if cost<best: best=cost; chosen=portal
	return chosen

func color_at(cell: Vector2i, layer: int) -> Color:
	if layer==0:
		if tunnel_at(cell): return Color("e6b778")
		if RegionalTerrain.covers(cell.x,cell.y): return world.regions.color(GameData.surface_index(cell.x,cell.y),GameData.T_GRASS,height_at(cell))
		if GameData.SOUTH_RECT.has_point(cell): return world.south_terrain.hill_color(GameData.surface_index(cell.x,cell.y),height_at(cell))
		return Color("697c52").lerp(Color("b9b7a3"),clampf(height_at(cell)/5.0,0,1))
	var kind:=kind_at(cell,layer)
	return {0:Color("697471") if layer==1 else Color("626679"),1:Color("a4a48c"),2:Color("275564"),3:Color("639c81"),4:Color("818496")}[kind]

func bake_minimap(layer: int) -> void:
	var img:=Image.create(UNDER_SIZE.x,UNDER_SIZE.y,false,Image.FORMAT_RGBA8)
	for y in UNDER_SIZE.y:
		for x in UNDER_SIZE.x: img.set_pixel(x,y,color_at(Vector2i(x,y),layer))
	minimap_images[layer]=img
	if minimaps.has(layer): minimaps[layer].update(img)
	else: minimaps[layer]=ImageTexture.create_from_image(img)

func draw(canvas: Node2D, view: Rect2, layer: int) -> void:
	render_cache.draw(canvas,view,layer,self)
	draw_markers(canvas,view,layer)

func draw_cells(canvas: Node2D, cells: Rect2i, layer: int) -> void:
	if layer==0:
		MountainRelief.paint(canvas,self,cells)
		return
	for y in range(cells.position.y,cells.end.y):
		for x in range(cells.position.x,cells.end.x):
			var cell:=Vector2i(x,y)
			var floor_health:=floor_hp(cell,layer)
			var kind:=kind_at(cell,layer)
			var rect:=Rect2(Vector2(cell)*32,Vector2(32,32))
			var color:=color_at(cell,layer).lightened(float(posmod(x*13+y*7,5))*0.012)
			_draw_cave_block(canvas,rect,cell,layer,kind,color)
			if kind==0 and floor_health<48: GroundDamage.draw(canvas,self,cell,layer,floor_health)

# 俯视剖面。相邻洞格共用地板，岩壁和透光的入口只画在通道边缘。
func _draw_tunnel(canvas: Node2D, cell: Vector2i) -> void:
	var mid:=center(cell)
	var dug:=float(damage.get(key(cell,0,0),1))<=0
	# 第一凿在岩壁里留下拱形凹口。继续横向掘进后改用连通的俯视剖面。
	var isolated:=true
	for dir:Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN]:
		if tunnel_at(cell+dir) or height_at(cell+dir)<=0:
			isolated=false
			break
	if isolated:
		MountainRelief.recess(canvas,mid,dug)
		return
	var floor_rect:=Rect2(mid-Vector2(16,16),Vector2(32,32))
	canvas.draw_rect(floor_rect,Color("192124") if dug else Color("32393a"))
	var source:=Rect2(Vector2(posmod(cell.x,4)*128,512+posmod(cell.y,4)*128),Vector2(128,128))
	canvas.draw_texture_rect_region(PaintedArt.TERRAIN,floor_rect,source,Color(0.43,0.40,0.35,0.5))
	var rng:=RandomNumberGenerator.new()
	rng.seed=GameData.surface_index(cell.x,cell.y)
	for dir:Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN]:
		var next:=cell+dir
		if tunnel_at(next): continue
		var normal:=Vector2(dir)
		var tangent:=normal.orthogonal()
		var edge:=mid+normal*16
		if height_at(next)>0:
			var width:=7.0 if dir==Vector2i.UP else 4.0
			var cut:=-16.0
			while cut<16:
				var stop:=minf(16,cut+rng.randf_range(5,12))
				var a:=edge+tangent*cut
				var b:=edge+tangent*stop
				var toe:=a.lerp(b,rng.randf_range(0.25,0.75))-normal*rng.randf_range(width,width+3)
				var ridge:=a.lerp(toe,0.38)
				var shade:=Color("898374").darkened(rng.randf_range(0,0.35))
				canvas.draw_colored_polygon(PackedVector2Array([a,b,b-normal*width,toe-normal*3,a-normal*width]),Color("161e20"))
				canvas.draw_colored_polygon(PackedVector2Array([a,b,b-normal*width*0.6,toe,a-normal*width*0.5]),shade.darkened(0.3))
				canvas.draw_colored_polygon(PackedVector2Array([a,b,ridge,a-normal*2]),shade.lightened(0.15))
				canvas.draw_colored_polygon(PackedVector2Array([ridge,toe,b-normal*width*0.6,b]),shade)
				cut=stop
		else:
			# 洞口向内渐暗，留下碎岩边框和外界透入的暖光。
			for i in 14:
				var at:=edge-normal*(1+i*2)
				var spread:=tangent*(15-i*0.58)
				canvas.draw_line(at-spread,at+spread,Color(0.98,0.75,0.41,0.55-i*0.04),2)
			var rim:=PackedVector2Array([edge-tangent*14,edge-tangent*11-normal*7,edge-tangent*6-normal*10,edge+tangent*5-normal*11,edge+tangent*12-normal*6,edge+tangent*14])
			canvas.draw_polyline(rim,Color("151e1d"),5,true)
			canvas.draw_polyline(rim,Color("cfbd93"),2.5,true)
	for i in 8:
		var chip:=mid+Vector2(rng.randf_range(-14,14),rng.randf_range(-12,12))
		var size:=rng.randf_range(0.5,1.9)
		canvas.draw_circle(chip+Vector2(0,1),size,Color("222828"))
		canvas.draw_line(chip,chip+Vector2(size,0.4),Color("a6987c").darkened(rng.randf_range(0,0.58)),size,true)

func draw_markers(canvas: Node2D, view: Rect2, layer: int) -> void:
	for portal in portals(layer):
		if not view.grow(90).has_point(portal.pos): continue
		var p:Vector2=portal.pos
		LandscapeArt.stairs(canvas,p,portal.to_layer>layer,portal.name)
	for site in SITES:
		if site.layer!=layer or not view.grow(80).has_point(site.pos): continue
		var p:Vector2=site.pos
		canvas.draw_rect(Rect2(p-Vector2(18,12),Vector2(36,24)),Color("68533b"))
		canvas.draw_rect(Rect2(p-Vector2(18,12),Vector2(36,24)),UIStyle.GOLD,false,2)
		canvas.draw_string(ThemeDB.fallback_font,p+Vector2(-100,-23),site.name+(" · 已取" if claimed.has(site.id) else " · E"),HORIZONTAL_ALIGNMENT_CENTER,200,13,UIStyle.GOLD)

func _draw_cave_block(canvas: Node2D, rect: Rect2, cell: Vector2i, layer: int, kind: int, color: Color) -> void:
	var origin:=rect.position
	var raised:=kind in [1,3,4]
	var depth:=11.0 if raised and kind_at(cell+Vector2i.DOWN,layer) not in [1,3,4] else 0.0
	var side:=5.0 if raised and kind_at(cell+Vector2i.RIGHT,layer) not in [1,3,4] else 0.0
	var grain:=posmod(cell.x*127+cell.y*311+layer*41,97)
	# A continuous top surface with exposed layered south/east walls, inside each
	# collision footprint. No art-only displacement of the playable cells.
	var relief:=sin(cell.x*0.42+cell.y*0.26)*0.035+cos(cell.y*0.53)*0.025
	color=color.lightened(relief)
	canvas.draw_rect(rect,color.darkened(0.42))
	var top:=Rect2(origin,Vector2(32-side,32-depth))
	canvas.draw_rect(top,color)
	if kind!=2:
		var source:=Rect2(Vector2(posmod(cell.x,4)*128,posmod(cell.y,4)*128+512),Vector2(128,128))
		var tint:=Color("737e7b") if kind==0 else (Color("9ea6b7") if kind==4 else Color("c4c8b7"))
		canvas.draw_texture_rect_region(PaintedArt.TERRAIN,top,source,tint)
	canvas.draw_rect(top,Color(color.darkened(0.35),0.24),false,0.8)
	if depth>0:
		var face:=PackedVector2Array([origin+Vector2(0,32-depth),origin+Vector2(32-side,32-depth),origin+Vector2(32,32),origin+Vector2(0,32)])
		canvas.draw_colored_polygon(face,color.darkened(0.32))
		canvas.draw_texture_rect_region(PaintedArt.TERRAIN,Rect2(origin+Vector2(0,32-depth),Vector2(32-side,depth)),Rect2(Vector2(posmod(cell.x,4)*128,512+posmod(cell.y,4)*128),Vector2(128,128)),Color("848771"))
		for band in range(1,ceili(depth/5.0)):
			var yy:=32-depth+band*5
			canvas.draw_line(origin+Vector2(1,yy),origin+Vector2(31,yy),color.darkened(0.46),1,true)
		canvas.draw_line(origin+Vector2(1,32-depth),origin+Vector2(31-side,32-depth),color.lightened(0.3),1.5,true)
		canvas.draw_line(origin+Vector2(2,31),origin+Vector2(31,31),Color("38463b"),1.5)
	if side>0:
		canvas.draw_colored_polygon(PackedVector2Array([origin+Vector2(32-side,0),origin+Vector2(32,3),origin+Vector2(32,32),origin+Vector2(32-side,32-depth)]),color.darkened(0.48))
		canvas.draw_line(origin+Vector2(31-side,1),origin+Vector2(31-side,30-depth),color.lightened(0.15),1)
	if kind!=2:
		for fleck in 5:
			var at:=origin+Vector2(3+posmod(grain+fleck*11,maxi(4,int(top.size.x)-7)),3+posmod(grain*3+fleck*7,maxi(4,int(top.size.y)-6)))
			canvas.draw_line(at,at+Vector2(2+fleck%3,1),Color(color.lightened(0.2) if fleck%2==0 else color.darkened(0.22),0.65),1)
	else:
		canvas.draw_texture_rect_region(PaintedArt.TERRAIN,rect,Rect2(Vector2(1024+posmod(cell.x,4)*128,posmod(cell.y,4)*128),Vector2(128,128)),Color("6491a2"))
		canvas.draw_line(origin+Vector2(4,12),origin+Vector2(24,12),Color("518d9a"),1.2,true)
		canvas.draw_line(origin+Vector2(12,24),origin+Vector2(29,24),Color("3d7a8a"),1.2,true)
	if kind==3:
		canvas.draw_polyline(PackedVector2Array([origin+Vector2(5,5),origin+Vector2(15,13),origin+Vector2(23,8)]),Color("b5e3c6"),2.6,true)
	_draw_fracture(canvas,cell,layer,0,kind,color)

func _draw_fracture(canvas:Node2D,cell:Vector2i,layer:int,height:int,kind:int,color:Color) -> void:
	var origin:=Vector2(cell)*32
	var block:=info(cell,layer)
	if layer==0 and height>1 and float(damage.get(key(cell,0,1),72))<72:
		var depth_ratio:=1.0-float(damage[key(cell,0,1)])/72.0
		var fissure:=PackedVector2Array([origin+Vector2(1,24),origin+Vector2(12,19),origin+Vector2(16,24),origin+Vector2(23,17),origin+Vector2(31,19)])
		canvas.draw_polyline(fissure,Color("232821"),1.5+depth_ratio*3,true)
		canvas.draw_line(origin+Vector2(12,20),origin+Vector2(14,9),Color("30352e"),depth_ratio*3,true)
	if kind!=0 and not block.is_empty() and float(block.hp)<float(block.max_hp):
		var fraction:=1.0-float(block.hp)/float(block.max_hp)
		canvas.draw_polyline(PackedVector2Array([origin+Vector2(10,2),origin+Vector2(17,10),origin+Vector2(11,19),origin+Vector2(22,28)]),color.darkened(0.65),1+fraction*1.5,true)
		if fraction>0.4:
			canvas.draw_polyline(PackedVector2Array([origin+Vector2(17,10),origin+Vector2(25,13),origin+Vector2(31,8)]),color.darkened(0.6),1.4,true)
		if fraction>0.7:
			canvas.draw_polyline(PackedVector2Array([origin+Vector2(11,19),origin+Vector2(4,23),origin+Vector2(0,20)]),color.darkened(0.65),1.7,true)

# 解析已校验的存档键，同一个地表格的不同岩层只需重画一次。
func surface_changes() -> Dictionary:
	var cells:Dictionary={}
	for id:String in damage:
		if id.begins_with("0:"):
			cells[GameData.surface_index(id.get_slice(":",1).to_int(),id.get_slice(":",2).to_int())]=true
	return cells

func save_data() -> Dictionary:
	return {"damage":damage,"claimed":claimed,"visited":visited}

func load_data(data: Dictionary, legacy_damage: Dictionary = {}) -> void:
	render_cache.clear()
	if world!=null and world.details!=null: world.details.invalidate()
	damage.clear()
	for id in data.get("damage",{}):
		var parts:=String(id).split(":")
		if parts.size()!=4: continue
		var layer:=int(parts[0])
		var cell:=Vector2i(int(parts[1]),int(parts[2]))
		if layer not in [0,1,2] or not valid(cell,layer): continue
		var height:=int(parts[3])
		if String(id)!=key(cell,layer,height): continue
		var kind:=0
		if layer==0:
			if height<0 or height>heights[GameData.surface_index(cell.x,cell.y)]: continue
			kind=1 if height>0 else 0
		else:
			kind=caves[layer][cell.y*UNDER_SIZE.x+cell.x]
			if kind==2 or height not in [0,-1] or (height==-1 and kind not in [1,3,4]): continue
			if height==-1: kind=0
		var maximum:=48.0 if kind==0 else (96.0 if kind==3 else (120.0 if kind==4 else 72.0))
		var hp:float=float(data.damage[id])
		if is_finite(hp): damage[id]=clampf(hp,0,maximum)
	if data.is_empty():
		for index in mountain_cells:
			var old_id:String="mountain:"+index
			if not legacy_damage.has(old_id): continue
			var ratio:=clampf(float(legacy_damage[old_id])/900.0,0,1)
			for cell:Vector2i in mountain_cells[index]:
				for h in range(1,heights[GameData.surface_index(cell.x,cell.y)]+1): damage[key(cell,0,h)]=72.0*ratio
	_reindex_wear()
	claimed=data.get("claimed",{}).duplicate()
	visited=data.get("visited",{}).duplicate()
	for layer in [1,2]: bake_minimap(layer)
