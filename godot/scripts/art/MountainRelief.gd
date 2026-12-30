class_name MountainRelief
extends RefCounted

## 地面缝合、岩组、洞口/裂纹分三遍烘焙。主峰单独跟人物一起按脚底排序。
## 每块独立读取同一圈邻格，SubViewport 裁切越界部分，跨块不重复混合。
const CREST_SPACING:=2

static func contributors(area:Rect2i) -> Rect2i:
	# 矮岩最大 142×108，脚点横向偏移至多 8，纵向偏移 9–19，另留 1px 抗锯齿。
	return area.grow_individual(3,1,3,4).intersection(GameData.MAP_RECT)

static func peak_contributors(area:Rect2i) -> Rect2i:
	return area.grow_individual(4,2,4,8).intersection(GameData.MAP_RECT)

static func affected(cell:Vector2i,old_height:int,removed:bool) -> Rect2i:
	var tile:=Rect2i(cell,Vector2i.ONE)
	# 主峰选址、法线网格与洞口蒙版由 RidgeLight 单独刷新，不扩大地面烘焙范围。
	if not removed or old_height<=0: return tile.grow(1).intersection(GameData.MAP_RECT)
	return tile.grow_individual(3,4,3,1).intersection(GameData.MAP_RECT)

static func _slope(blocks:TerrainLayers,cell:Vector2i,height:int) -> Color:
	var rock:=blocks.color_at(cell,0)
	var stone:=Color("73816b").lerp(Color("83928a"),smoothstep(1.0,4.5,height))
	if GameData.WEST_RECT.has_point(cell):
		stone=Color("b78655")
	elif GameData.NORTH_RECT.has_point(cell) and blocks.world.north_terrain.at(cell.x,cell.y)==NorthTerrain.ICE or GameData.CENTRAL_RECT.has_point(cell) and blocks.world.regions.code_at(cell.x,cell.y)==RegionalTerrain.FROST:
		stone=Color("cfdee3")
	return stone.lerp(rock,0.24)

static func paint(canvas:Node2D,blocks:TerrainLayers,area:Rect2i) -> void:
	var span:=contributors(area)
	var rim:=area.grow(1)
	var clip:=Rect2(Vector2(area.position)*32,Vector2(area.size)*32).grow(1.0)
	var ledges:Array[Vector3i]=[]
	var detail:Array[Vector2i]=[]
	var raw:=blocks.heights
	var worn:=blocks.surface_wear(span)
	var changed:Dictionary={}
	for cell:Vector2i in worn: changed[cell]=true
	for y in range(span.position.y,span.end.y):
		var origin:=GameData.surface_index(span.position.x,y)-span.position.x
		for x in range(span.position.x,span.end.x):
			var cell:=Vector2i(x,y)
			var wear:=changed.has(cell)
			var height:=blocks.height_at(cell) if wear else raw[origin+x]
			var inside:=area.has_point(cell)
			if height<=0:
				if inside and wear and (height<0 or blocks.floor_hp(cell,0)<48):
					detail.append(cell)
				continue
			if wear and blocks.tunnel_at(cell):
				if inside: detail.append(cell)
				continue
			# 所有可能伸入本块的岩脚都由同一批邻格生成，避免块边断纹。
			if rim.has_point(cell): _ground(canvas,blocks,cell,height)
			if inside and wear and (blocks.damage.has(blocks.key(cell,0,height)) or blocks.damage.has(blocks.key(cell,0,1))):
				detail.append(cell)
			var key:=LandscapeArt.variety(cell)
			if key%13<3 or (height>=2 and key%7==0):
				ledges.append(Vector3i(x,y,height))
	for anchor in ledges:
		_outcrop(canvas,blocks,clip,Vector2i(anchor.x,anchor.y),anchor.z)
	for cell in detail:
		var h:=blocks.height_at(cell)
		if h>0 and blocks.tunnel_at(cell): blocks._draw_tunnel(canvas,cell)
		elif h>0: blocks._draw_fracture(canvas,cell,0,h,1,blocks.color_at(cell,0))
		if h<=0 or blocks.tunnel_at(cell):
			var remaining:=blocks.floor_hp(cell,0)
			if remaining<48: GroundDamage.draw(canvas,blocks,cell,0,remaining)

static func _ground(canvas:Node2D,blocks:TerrainLayers,cell:Vector2i,h:int) -> void:
	var p:=TerrainLayers.center(cell)
	var v:=LandscapeArt.variety(cell)
	var edge:=blocks.height_at(cell+Vector2i.DOWN)<h
	var ochre:=_slope(blocks,cell,h)
	var shade:=ochre.darkened(0.18 if edge else 0.05)
	# Overlap only the soft foot of each rock. No straight contour along cell edges.
	var turf:=LandscapeArt.frame(LandscapeArt.CRAGS,3 if h<3 else 5)
	var box:=Rect2(p-Vector2(25,24),Vector2(50,48))
	canvas.draw_texture_rect(turf,box,false,Color(shade.lightened(0.28),0.57 if h==1 else 0.9))
	if edge:
		var wall:=LandscapeArt.frame(LandscapeArt.CRAGS,4 if v%3==0 else 5)
		var width:=43.0+v%13
		var tall:=23.0+minf(h,3)*5.0+v%9
		canvas.draw_texture_rect(wall,Rect2(p+Vector2(-width*0.5,16-tall),Vector2(width,tall)),false,shade.lightened(0.41))

static func recess(canvas:Node2D,p:Vector2,dug:bool) -> void:
	var rim:=PackedVector2Array([p+Vector2(-13,10),p+Vector2(-12,0),p+Vector2(-9,-8),p+Vector2(-4,-12),p+Vector2(3,-13),p+Vector2(9,-8),p+Vector2(12,-1),p+Vector2(13,10)])
	canvas.draw_polyline(rim,Color("212d2e"),5.0,true)
	canvas.draw_colored_polygon(rim,Color("10181d"))
	for i in range(rim.size()-1):
		var a:=rim[i]
		var b:=rim[i+1]
		var edge:=a.lerp(b,0.62)
		var face:=(edge-p).normalized()*3.0
		canvas.draw_colored_polygon(PackedVector2Array([a,a+face,b+face,b,edge-face]),Color("90907d").darkened(0.11*(i%4)))
		canvas.draw_line(a+face,b+face,Color("c7b78e"),1.2,true)
		canvas.draw_line(a,edge-face,Color("655a45"),1.1,true)
	if not dug:
		for i in 4:
			var edge:=p+Vector2(-6-i*2,2+i*3)
			var rock:=Color("bfa373").darkened(0.65-i*0.153)
			canvas.draw_rect(Rect2(edge,Vector2(12+i*4,3)),rock.darkened(0.45))
			canvas.draw_line(edge,edge+Vector2(12+i*4,0),rock,1.65,true)
	for sign_x:int in [-1,1]:
		canvas.draw_texture_rect(LandscapeArt.frame(LandscapeArt.CRAGS,4),Rect2(p+Vector2(sign_x*10-6,6),Vector2(12,9)),false,Color("c2b58c"))

# 同高度山脊由稳定的坐标散列选出局部主峰，开洞处不再投出山头。
static func ridge_heights(blocks:TerrainLayers,area:Rect2i,changes:Array[Vector2i]) -> PackedByteArray:
	# 先复制半径内原始高度，只为受损格求可走高度。越过地图边界的邻格保留为 0。
	var values:=PackedByteArray()
	values.resize(area.get_area())
	var bounds:=area.intersection(GameData.MAP_RECT)
	var raw:=blocks.heights
	var offset:=bounds.position-area.position
	var cursor:=offset.y*area.size.x+offset.x
	for y in range(bounds.position.y,bounds.end.y):
		var base:=GameData.surface_index(bounds.position.x,y)
		for i in bounds.size.x: values[cursor+i]=raw[base+i]
		cursor+=area.size.x
	for cell in changes:
		if area.has_point(cell):
			values[(cell.y-area.position.y)*area.size.x+cell.x-area.position.x]=maxi(0,blocks.walk_height(cell))
	return values

static func crest(heights:PackedByteArray,cols:int,center:int,cell:Vector2i) -> bool:
	var height:=heights[center]
	var key:=LandscapeArt.variety(cell)
	for dy in range(-CREST_SPACING,CREST_SPACING+1):
		var row:=center+dy*cols
		for dx in range(-CREST_SPACING,CREST_SPACING+1):
			var high:=heights[row+dx]
			if high<height or (dx==0 and dy==0): continue
			if high>height: return false
			var other:=cell+Vector2i(dx,dy)
			var score:=LandscapeArt.variety(other)
			if score>key or (score==key and other<cell): return false
	return true

static func peak(cell:Vector2i,h:int) -> Dictionary:
	var v:=LandscapeArt.variety(cell)
	return {"foot":TerrainLayers.center(cell)+Vector2(v%17-8,9+(v>>3)%11),
		"index":(v>>4)%3,"width":minf(198,74+h*18+(v>>6)%34),
		"height":minf(244,43+h*32+(v>>3)%35),"flip":v%5 in [0,2]}

static func _outcrop(canvas:Node2D,blocks:TerrainLayers,clip:Rect2,cell:Vector2i,h:int) -> void:
	var v:=LandscapeArt.variety(cell)
	var width:=float(59+h*11+(v>>3)%29)
	var high:=float(30+h*11+(v>>6)%24)
	var idx:=3+(v>>7)%3
	var foot:=TerrainLayers.center(cell)+Vector2(v%17-8,9+(v>>3)%11)
	if idx==4:
		high*=0.76
	var box:=Rect2(foot-Vector2(width*0.5,high),Vector2(width,high))
	if not box.grow(20).intersects(clip): return
	var tint:=Color.WHITE.lerp(_slope(blocks,cell,h),0.24)
	tint*=Color("c3d2cb") if v%2 else Color("e8ead7")
	if GameData.WEST_RECT.has_point(cell): tint=Color("ffca8d")
	var tex:=LandscapeArt.frame(LandscapeArt.CRAGS,idx)
	var shadow:=Rect2(foot-Vector2(width*0.42,high*0.155),Vector2(width*0.9,high*0.18))
	if v%5 in [0,2]:
		box.size.x=-width
		shadow.size.x=-shadow.size.x
	canvas.draw_texture_rect(tex,shadow,false,Color("142d355c"))
	canvas.draw_texture_rect(tex,box,false,tint)
