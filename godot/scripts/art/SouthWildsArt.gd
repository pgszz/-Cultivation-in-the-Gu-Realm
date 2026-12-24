extends RefCounted

## 南境地表的景物。与地形共用世界坐标，只在 World 绘制时读取当前可见格。
const SOUTH := preload("res://scripts/world/SouthWilds.gd")
const TILE := GameData.TILE
const WIDTH := GameData.MAP_W
const WATER := GameData.T_WATER
const BONE := Color("e0d6b7")
const INK := Color("302f28")
# 各岔道中心与两个候选路肩。牌面朝向取自实际驿路的相邻节点。
const FORKS := [
	[Vector2i(40,417),Vector2i(46,415),Vector2i(47,415)],
	[Vector2i(132,417),Vector2i(134,415),Vector2i(133,415)],
	[Vector2i(226,440),Vector2i(223,438),Vector2i(224,438)],
	[Vector2i(308,404),Vector2i(308,401),Vector2i(309,401)],
	[Vector2i(332,438),Vector2i(330,436),Vector2i(329,436)],
	[Vector2i(397,425),Vector2i(392,426),Vector2i(391,426)],
	[Vector2i(24,436),Vector2i(24,434),Vector2i(24,433)],
	[Vector2i(78,452),Vector2i(73,450),Vector2i(72,450)],
	[Vector2i(158,427),Vector2i(158,425),Vector2i(157,425)],
]
const BOATS := [Vector2i(89,366),Vector2i(85,379),Vector2i(68,397),Vector2i(66,414),Vector2i(86,413),Vector2i(98,432),Vector2i(77,459)]

# 原创路牌按岔口的相邻路点题字。写出沿这条路可达的地名，不读取地点资源或探索记录。
const LETTERING := {
	Vector2i(40,417):{Vector2i(24,401):"西岸柳林",Vector2i(24,436):"下游木桥",Vector2i(82,417):"江心洲"},
	Vector2i(132,417):{Vector2i(82,417):"江心洲",Vector2i(114,403):"渡口营",Vector2i(137,435):"黄龙江下滩",Vector2i(158,427):"白骨山"},
	Vector2i(226,440):{Vector2i(244,419):"崖下营",Vector2i(182,448):"枯松坳",Vector2i(241,461):"东石门"},
	Vector2i(308,404):{Vector2i(278,383):"石峡口",Vector2i(354,390):"西麓杉林",Vector2i(271,413):"崖下营",Vector2i(315,426):"东石门"},
	Vector2i(332,438):{Vector2i(291,447):"东石门",Vector2i(354,390):"西麓杉林",Vector2i(355,458):"望谷台"},
	Vector2i(397,425):{Vector2i(374,402):"西麓杉林",Vector2i(422,417):"东崖",Vector2i(389,443):"望谷台"},
	Vector2i(24,436):{Vector2i(40,417):"江心洲",Vector2i(37,433):"沙洲弯",Vector2i(36,452):"下游木桥"},
	Vector2i(78,452):{Vector2i(36,452):"西岸旧路",Vector2i(78,449):"沙洲弯",Vector2i(130,452):"黄龙江下滩"},
	Vector2i(158,427):{Vector2i(132,417):"黄龙江东岸",Vector2i(185,397):"石峡口",Vector2i(156,431):"枯松径"},
}
const COMPASS := ["东","东南","南","西南","西","西北","北","东北"]
const NO_FOOT := Vector2i(-1,-1)
const READ_RANGE := TILE*3
const POINT_RANGE := TILE*7
# 仅缓存固定路网的牌面，不持有世界、地形或角色状态。
static var _fork_arms:Dictionary={}

static func draw(world:Node2D,view:Rect2) -> void:
	if view.end.y<=SOUTH.START_Y*TILE or world.layer!=0: return
	var x0:=maxi(1,floori(view.position.x/TILE))
	var x1:=mini(WIDTH-1,ceili(view.end.x/TILE))
	var y0:=maxi(SOUTH.START_Y,floori(view.position.y/TILE))
	var y1:=mini(GameData.MAP_H-1,ceili(view.end.y/TILE))
	if x0>=x1 or y0>=y1: return
	var tiles:PackedByteArray=world.map
	var roads:Dictionary=world.road_tiles
	var heights:PackedByteArray=world.blocks.heights if world.blocks!=null else PackedByteArray()
	for y in range(y0,y1):
		for x in range(x0,x1):
			var idx:=y*WIDTH+x
			if roads.has(idx): continue
			var grain:=((idx*7919)^(x*x*23+y*911))%997
			var p:=Vector2(x*TILE+16,y*TILE+16)
			if x<160:
				if tiles[idx]==WATER:
					_river(world,tiles,idx,p,grain)
				elif tiles[idx]==GameData.T_DIRT and grain%8==0:
					_sand(world,p,grain)
				continue
			var raised:=not heights.is_empty() and heights[idx]>0
			if raised and not world.blocks.damage.is_empty():
				raised=world.blocks.walk_height(Vector2i(x,y))>0
			if x<320:
				if raised or tiles[idx]==GameData.T_ROCK:
					world.draw_rect(Rect2(p-Vector2(16,16),Vector2(32,32)),Color("eee8db42"))
					if grain%19==0: _bone(world,p,grain)
				elif grain%97==0 and tiles[idx]==GameData.T_GRASS:
					_bone(world,p,grain)
			elif raised and grain%13==0:
				# 山脊底纹随实际山体消失，北脊和东西两翼用不同的岩层走向。
				var angle:=0.27 if y<410 else (1.03 if x<397 else -1.03)
				var axis:=Vector2.from_angle(angle+(grain%17-8)*0.047)*(5+grain%7)
				var q:=p+Vector2(grain%9-4,grain%7-3)
				var bend:=q+Vector2(0,1+grain%3)
				world.draw_polyline(PackedVector2Array([q-axis,bend,q+axis]),Color("43392452"),2.0,true)
				world.draw_line(q-axis+Vector2.UP,bend+Vector2.UP,Color("ddcd8c5c"),1.0,true)
	_landmarks(world,view,tiles)
	_wayposts(world,view)
	_backroad_scenery(world,view)

# 支路实景随脚下地块消失，只在主地表的视野内绘制。
static func _backroad_scenery(w:Node2D,view:Rect2) -> void:
	if not w.on_surface() or w.blocks==null: return
	var near:=view.grow(72)
	var bank:=Vector2i(96,440)
	var pass_edge:=Vector2i(270,431)
	if near.has_point(TerrainLayers.center(bank)) and _intact_shoulder(w,bank):
		if w.tile_at(bank.x+1,bank.y)==WATER and w.blocks.height_at(bank)==0:
			_mooring(w,TerrainLayers.center(bank))
	if near.has_point(TerrainLayers.center(pass_edge)) and _intact_shoulder(w,pass_edge):
		if w.blocks.walk_height(pass_edge)>0:
			_boundary_stone(w,TerrainLayers.center(pass_edge))
	for x in range(437,442):
		var bed:=Vector2i(x,397)
		if not near.has_point(TerrainLayers.center(bed)) or not _intact_shoulder(w,bed): continue
		if w.tile_at(x,397)==GameData.T_FLOWER and w.blocks.height_at(bed)==0:
			_blossoms(w,TerrainLayers.center(bed),x-437)

static func _intact_shoulder(w:Node2D,cell:Vector2i) -> bool:
	if w.road_tiles.has(cell.y*WIDTH+cell.x) or w.blocks.floor_hp(cell,0)<=0: return false
	return w.tile_at(cell.x,cell.y) in [GameData.T_DIRT,GameData.T_GRASS,GameData.T_FLOWER]

static func _mooring(w:Node2D,p:Vector2) -> void:
	# 沙嘴东面的芦花随江风压低，桩上缠一截松开的旧缆。
	for i in 9:
		var root:=p+Vector2(5+i%5*2,5-i*3)
		var ear:=root+Vector2(3+i%4*3,-20-(i*17)%21)
		var joint:=root.lerp(ear,0.58)-Vector2(3,0)
		w.draw_polyline(PackedVector2Array([root,joint,ear]),Color("596033"),1.9,true)
		var leaf:=joint+Vector2(10-i%3*8,-5-i%4)
		w.draw_colored_polygon(PackedVector2Array([root,joint,leaf]),Color("a8a859") if i%2 else Color("788345"))
		if i%3!=1:
			w.draw_line(ear,ear+Vector2(4,-7),Color("ae8553"),3.8,true)
			w.draw_line(ear+Vector2(0,-2),ear+Vector2(4,-8),Color("f5daa0"),2.0,true)
	var foot:=p+Vector2(-4,9)
	var cap:=foot+Vector2(-2,-37)
	w.draw_line(foot-Vector2(6,0),foot+Vector2(16,2),Color("3c291f77"),6,true)
	w.draw_line(foot,cap,Color("472e20"),15,true)
	w.draw_line(foot-Vector2(2,0),cap-Vector2(2,0),Color("91613c"),9,true)
	w.draw_line(foot-Vector2(4,1),cap-Vector2(4,0),Color("b88353"),2,true)
	w.draw_line(cap-Vector2(7,0),cap+Vector2(7,1),Color("d8ac74"),5,true)
	for i in 3:
		var knot:=cap+Vector2(0,9+i*4)
		w.draw_line(knot-Vector2(8,1),knot+Vector2(9,1),Color("d7b77d"),2.5,true)
	w.draw_arc(cap+Vector2(12,20),7,-2.1,3.7,14,Color("dfc48d"),2.2,true)
	w.draw_polyline(PackedVector2Array([cap+Vector2(7,14),foot+Vector2(8,0),foot+Vector2(20,4),foot+Vector2(26,11)]),Color("bd9c64"),2.3,true)

static func _boundary_stone(w:Node2D,p:Vector2) -> void:
	var base:=p+Vector2(0,7)
	var rim:=PackedVector2Array([base+Vector2(-17,0),base+Vector2(-13,-42),base+Vector2(-7,-53),base+Vector2(9,-55),base+Vector2(16,-43),base+Vector2(19,-3),base+Vector2(6,2)])
	w.draw_line(base+Vector2(-19,1),base+Vector2(25,3),Color("352f237a"),7,true)
	w.draw_colored_polygon(rim,Color("777264"))
	w.draw_colored_polygon(PackedVector2Array([rim[0],rim[1],rim[2],base+Vector2(6,-48),rim[6]]),Color("c8bfaa"))
	w.draw_colored_polygon(PackedVector2Array([rim[2],rim[3],rim[4],base+Vector2(6,-48)]),Color("ede3c3"))
	w.draw_polyline(rim,Color("484335"),1.7,true)
	w.draw_line(rim[1]+Vector2(1,1),rim[0]+Vector2(2,-3),Color("f6edcc"),2,true)
	# 刻槽的暗部和下沿高光在近处可见。
	for i in 3:
		var notch:=base+Vector2(-9,-35+i*7)
		var far:=notch+Vector2(11-i*2,-4)
		w.draw_line(notch+Vector2.DOWN*2,far+Vector2.DOWN*2,BONE,2,true)
		w.draw_line(notch,far,Color("714934"),2.5,true)
	for i in 5:
		var stone:=base+Vector2(i*7-14,3+(i*5)%4)
		w.draw_circle(stone,2+i%3,Color("88836a"))
		w.draw_line(stone-Vector2(2,1),stone+Vector2(1,-2),BONE,1.4,true)

static func _blossoms(w:Node2D,p:Vector2,group:int) -> void:
	# 远山的世界坐标超过一万像素，细小叶片直接用世界坐标三角化会丢失面积。
	w.draw_set_transform(p)
	var colors:=[Color("da827b"),Color("efc66d"),Color("b399d1"),Color("e2cdb9")]
	for i in range(2+group%2):
		var n:=group*7+i*3
		var root:=Vector2(-10+i*9+n%5,6+n%7)
		var bud:=root+Vector2(n%9-4,-12-(n*11)%19)
		w.draw_line(root,bud,Color("617740"),1.8,true)
		for sign_x:int in [-1,1]:
			var tip:=root+Vector2(sign_x*(6+n%6),-7-(n+sign_x)%5)
			w.draw_colored_polygon(PackedVector2Array([root,tip,root+Vector2(sign_x*6,-3)]),Color("8ca94f") if sign_x>0 else Color("526d3b"))
		var tint:Color=colors[n%4]
		var r:=2.3+0.5*(n%3)
		w.draw_circle(bud+Vector2(0,1),r+2,Color("3f322787"))
		for k in 5:
			var offset:=Vector2.from_angle(n+k*TAU/5.0)*r
			w.draw_circle(bud+offset,1.9+0.22*(n%3),tint.lightened(0.18) if offset.y<0 else tint)
		w.draw_circle(bud,1.6,Color("ffdc7d"))
	w.draw_set_transform(Vector2.ZERO)

static func branches(junction:Vector2i) -> Array[Dictionary]:
	if _fork_arms.has(junction): return _fork_arms[junction]
	var arms:Array[Dictionary]=[]
	var neighbors:Array[Vector2i]=[]
	for route:Array in SOUTH.ROUTES:
		for i in range(1,route.size()):
			var a:Vector2i=route[i-1]
			var b:Vector2i=route[i]
			if junction==a: neighbors.append(b)
			elif junction==b: neighbors.append(a)
			# 沙洲南端接在横贯下游木桥的长路中间，只在读方向时取两端。
			elif Geometry2D.get_closest_point_to_segment(Vector2(junction),Vector2(a),Vector2(b)).is_equal_approx(Vector2(junction)):
				neighbors.append(a)
				neighbors.append(b)
	for next:Vector2i in neighbors:
		var axis:=Vector2(next-junction).normalized()
		var bearing:int=posmod(roundi(axis.angle()*8.0/TAU),8)
		arms.append({"next":next,"axis":axis,"direction":COMPASS[bearing],"place":LETTERING[junction][next]})
	_fork_arms[junction]=arms
	return arms

# 绘制和近读各自按当前地面查询。首选路肩塌陷后依次尝试备用脚位。
static func post_foot(w:Node2D,fork:Array) -> Vector2i:
	var junction:Vector2i=fork[0]
	if not w.on_surface() or not w.road_tiles.has(junction.y*WIDTH+junction.x): return NO_FOOT
	for i in range(1,fork.size()):
		var foot:Vector2i=fork[i]
		var idx:=foot.y*WIDTH+foot.x
		if w.road_tiles.has(idx) or w.map[idx] not in [GameData.T_GRASS,GameData.T_FLOWER,GameData.T_DIRT]: continue
		if w.blocks!=null and (w.blocks.height_at(foot)>0 or w.blocks.floor_hp(foot,0)<=0): continue
		if branches(junction).size()>=3: return foot
	return NO_FOOT

static func _wayposts(w:Node2D,view:Rect2) -> void:
	var near:=view.grow(100+TILE)
	for fork:Array in FORKS:
		if not near.has_point(TerrainLayers.center(fork[1])): continue
		var foot:=post_foot(w,fork)
		if foot!=NO_FOOT: _post(w,TerrainLayers.center(foot),branches(fork[0]),fork[0].x)

static func _points_at(local:Vector2,arms:Array[Dictionary]) -> bool:
	if Rect2(-8,-61,16,66).has_point(local): return true
	for arm in arms:
		var u:Vector2=arm.axis
		var pivot:=Vector2(-1,-44+u.y*9)
		if Geometry2D.get_closest_point_to_segment(local,pivot,pivot+u*34).distance_squared_to(local)<=81: return true
	return false

# 西桥头三格内没有可立牌的干路肩。只在下桥到牌旁的这段路心接续近读。
static func _at_bridge_exit(w:Node2D,eye:Vector2,junction:Vector2i,foot:Vector2i) -> bool:
	if junction!=SOUTH.BANK_ROUTE.back(): return false
	var cell:=TerrainLayers.cell_at(eye)
	if cell.y!=junction.y or cell.x<=foot.x or cell.x>junction.x+1: return false
	var index:=cell.y*WIDTH+cell.x
	return w.road_tiles.has(index) and not w.bridge_tiles.has(index) and w.blocks.floor_hp(cell,0)>0

static func readable_post(game:Node,cursor:Vector2) -> Dictionary:
	var w:Node2D=game.world
	var eye:Vector2=game.player.position
	if eye.y<SOUTH.START_Y*TILE or not w.on_surface() or not w.is_visible_in_tree() or game.fog.layer!=0: return {}
	for fork:Array in FORKS:
		if eye.distance_to(TerrainLayers.center(fork[1]))>POINT_RANGE+TILE: continue
		var foot:=post_foot(w,fork)
		if foot==NO_FOOT: continue
		var p:=TerrainLayers.center(foot)
		var face:=p+Vector2.UP*44
		var distance:=eye.distance_to(p)
		if distance>POINT_RANGE or not game.fog.can_see(p) or not game.fog.can_see(face): continue
		if not game.fog.discovered(p) or not game.fog.discovered(face): continue
		var screen:=w.get_viewport_rect()
		var transform:=w.get_global_transform_with_canvas()
		if not screen.has_point(transform*face) or not screen.has_point(transform*p): continue
		var arms:=branches(fork[0])
		var pointed:=cursor.is_finite() and _points_at(cursor-p,arms)
		if distance>READ_RANGE and not pointed and not _at_bridge_exit(w,eye,fork[0],foot): continue
		if not w.attack_clear(eye,p): continue
		return {"junction":fork[0],"foot":foot,"arms":arms,"pointed":pointed}
	return {}

static func _post(w:Node2D,p:Vector2,arms:Array[Dictionary],x:int) -> void:
	var river:=x<160
	var gorge:=x>=160 and x<320
	var dye:=Color("397d74") if river else (Color("a05c39") if gorge else Color("ad4430"))
	var top:=p+Vector2(-2,-58)
	w.draw_line(p+Vector2(-13,0),p+Vector2(21,2),Color("24201773"),8,true)
	w.draw_line(p,top,Color("312721"),9,true)
	w.draw_line(p+Vector2.LEFT,top+Vector2.LEFT,Color("886043"),5,true)
	w.draw_line(p+Vector2.LEFT*2,top+Vector2.LEFT*2,Color("d8ab6d"),1.4,true)
	if gorge:
		for i in 3:
			var q:=p+Vector2(2 if i==1 else -1,-i*6)
			var r:=17.0-i*4
			var edge:=PackedVector2Array([q-Vector2(r,0),q-Vector2(r*0.6,6),q+Vector2(r*0.53,-7),q+Vector2(r,-2),q+Vector2(r*0.7,2),q+Vector2(-r*0.65,3)])
			w.draw_colored_polygon(edge,Color("847a65"))
			w.draw_colored_polygon(PackedVector2Array([edge[0],edge[1],edge[2],edge[3],q]),BONE)
			w.draw_polyline(PackedVector2Array([edge[0],edge[5],edge[4],edge[3]]),INK,1.5,true)
	elif river:
		for i in 4:
			var knot:=p+Vector2(-1,-8-i*3)
			w.draw_line(knot-Vector2(6,-1),knot+Vector2(6,-1),Color("dfb879"),2,true)
		w.draw_arc(p+Vector2(8,-10),7,-1.8,3.2,12,Color("d6ae72"),2,true)
	else:
		var tie:=p+Vector2(-1,-22)
		w.draw_colored_polygon(PackedVector2Array([tie,tie+Vector2(12,-1),tie+Vector2(25,6),tie+Vector2(18,7),tie+Vector2(21,11),tie+Vector2(10,5),tie+Vector2(0,6)]),dye)
		w.draw_line(tie-Vector2(5,0),tie+Vector2(8,-1),Color("e19a5d"),2,true)
	for arm in arms:
		var u:Vector2=arm.axis
		var pivot:=p+Vector2(-1,-44+u.y*9)
		var across:=u.orthogonal()*5.8
		var heel:=pivot-u*5
		var end:=pivot+u*25
		var tip:=pivot+u*35
		var plank:=PackedVector2Array([heel-across,end-across,tip,end+across,heel+across,heel-across])
		w.draw_colored_polygon(plank.slice(0,5),Color("d8c7a1") if gorge else Color("c59353"))
		w.draw_colored_polygon(PackedVector2Array([end-across,tip,end+across,end-u*3]),dye)
		w.draw_polyline(plank,Color("352b21"),1.8,true)
		var upper:=across if across.y<0 else -across
		w.draw_line(heel+upper*0.72,end+upper*0.72,Color("ffdfa5"),1,true)
		w.draw_line(pivot+u*7,pivot+u*18+upper*0.2,Color("855632ac"),1.5,true)
		w.draw_circle(pivot,1.9,INK)
		w.draw_circle(pivot-Vector2(0.4,0.5),0.85,Color("e5bc7e"))

static func _silt(p:Vector2) -> Color:
	# 同一角点使用同一泥沙浓度，深水与金色浑流在格间连续过渡。
	var swirl:=sin(p.x*0.032+sin(p.y*0.016)*2.3)+0.52*cos(p.x*0.053+p.y*0.022)
	return Color("77531b82").lerp(Color("b87b30b2"),0.5+swirl*0.30)

static func _river(w:Node2D,tiles:PackedByteArray,idx:int,p:Vector2,g:int) -> void:
	var a:=p-Vector2(16,16)
	var b:=p+Vector2(16,-16)
	var c:=p+Vector2(16,16)
	var d:=p+Vector2(-16,16)
	w.draw_polygon(PackedVector2Array([a,b,c,d]),PackedColorArray([_silt(a),_silt(b),_silt(c),_silt(d)]))
	if g%5==0:
		var q:=p+Vector2(g%13-6,g%17-8)
		var along:=Vector2.from_angle(0.42*sin(p.y*0.011)+(g%7-3)*0.09)
		var span:=along*(3+g%7)
		var dip:=along.orthogonal()*(0.6+0.33*(g%4))
		w.draw_polyline(PackedVector2Array([q-span,q-span*0.4+dip,q+span*0.33+dip,q+span]),Color(BONE,0.19+0.04*(g%6)),1.15,true)
		if g%3==1:
			w.draw_line(q+dip*3,q+dip*3+span*0.7,Color("faeab16c"),1.2,true)
			w.draw_circle(q+span*0.8-dip,0.8,Color("f7e8b783"))
	if tiles[idx-1]!=WATER: _bank(w,p+Vector2(-15,0),Vector2.RIGHT,g)
	if tiles[idx+1]!=WATER: _bank(w,p+Vector2(15,0),Vector2.LEFT,g+19)
	if tiles[idx-WIDTH]!=WATER: _bank(w,p+Vector2(0,-15),Vector2.DOWN,g+53)
	if tiles[idx+WIDTH]!=WATER: _bank(w,p+Vector2(0,15),Vector2.UP,g+71)

static func _bank(w:Node2D,p:Vector2,inward:Vector2,g:int) -> void:
	var t:=inward.orthogonal()
	var edge:=p+inward*(1.5+0.4*(g%7))
	w.draw_line(p-t*16+inward*2,p+t*16+inward*2,Color("52351550"),6)
	if g%5==0: return
	var start:=edge-t*(5+g%11)
	var crest:=edge+t*(g%7-3)+inward*(g%3+0.6)
	var end:=edge+t*(3+g%13)
	w.draw_polyline(PackedVector2Array([start,start.lerp(crest,0.45)+inward,crest,end]),Color("f2dea76b"),1.3,true)
	if g%3==0: w.draw_circle(crest+inward*3.5,1.0,Color("f7e9bc82"))

static func _sand(w:Node2D,p:Vector2,g:int) -> void:
	for i in range(2+g%3):
		var at:=p+Vector2((g+i*7)%19-9,(g*11+i*i*5)%17-8)
		var radius:=1.5+0.65*((g+i)%4)
		w.draw_circle(at+Vector2(0,1),radius,Color("654b3799"))
		w.draw_circle(at,radius,Color("a99770ce"))
		w.draw_line(at+Vector2(-radius*0.6,-1),at+Vector2(0,-radius*0.6),Color("f1d398a0"),1,true)

static func _boat(w:Node2D,p:Vector2,beached:bool=false) -> void:
	var bow:=p+Vector2(-11,-37)
	var stern:=p+Vector2(10,32)
	var left:=p+Vector2(-13,4)
	var right:=p+Vector2(12,-5)
	if beached:
		for i:int in [-1,1]:
			var cross:Vector2=p+Vector2(4,14)*i
			w.draw_line(cross-Vector2(17,-5),cross+Vector2(17,-5),Color("583f29"),6,true)
	w.draw_line(bow+Vector2(4,8),stern+Vector2(3,3),Color("45351682"),13,true)
	w.draw_colored_polygon(PackedVector2Array([bow,left,stern,right]),Color("64422a"))
	w.draw_polyline(PackedVector2Array([bow,left,stern,right,bow]),Color("dec18a"),2,true)
	for i in 5:
		var q:=p+Vector2(2,7)*(i-2)
		var edge:=Vector2(10-2*absi(i-2),-3)
		w.draw_line(q-edge,q+edge,Color("ad7f47"),4)
	w.draw_line(p+Vector2(-19,21),p+Vector2(19,-20),INK,3,true)
	w.draw_line(p+Vector2(14,-14),p+Vector2(21,-22),Color("dfb676"),5,true)
	if not beached:
		w.draw_polyline(PackedVector2Array([stern+Vector2(-10,1),stern+Vector2(1,9),stern+Vector2(9,-3)]),Color("eedeb6ae"),2,true)

static func _bone(w:Node2D,p:Vector2,g:int) -> void:
	# 零散露出石面的弯曲骨片，配少量断面和碎屑。
	var q:=p+Vector2(g%7-3,g%9-4)
	var axis:=Vector2.from_angle(g*2.39996)
	var side:=axis.orthogonal()
	var extent:=5.0+g%6
	var root:=q-axis*extent
	var tip:=q+axis*extent
	var bend:=q+side*(2.0+g%4)
	var hue:=Color(BONE,0.4+0.05*(g%7))
	var width:=1.5+0.5*(g%4)
	w.draw_polyline(PackedVector2Array([root,bend,tip]),Color("524a3c70"),width+1.7,true)
	w.draw_colored_polygon(PackedVector2Array([root-side*width,root+side*width,bend+side*1.2,tip,bend-side]),hue)
	w.draw_line(root+side*width,bend+side*1.2,Color("fff2cb96"),1.1,true)
	if g%3==0:
		w.draw_circle(root,width+0.5,hue)
		w.draw_circle(root,width*0.55,Color("897957bb"))
	elif g%3==1:
		w.draw_line(q-side*4,tip-side*5,Color("ddcdab89"),1.6,true)
		w.draw_circle(root-side*5,1.4,hue)

static func _spire(w:Node2D,p:Vector2,h:float,lean:float) -> void:
	var top:=p+Vector2(lean,-h)
	var a:=p+Vector2(-h*0.23,0)
	var b:=p+Vector2(h*0.24,-3)
	var shoulder:=a.lerp(top,0.65)-Vector2(h*0.06,0)
	var ridge:=p+Vector2(lean*0.55,-h*0.29)
	w.draw_line(a,b,Color("272f2877"),9,true)
	w.draw_colored_polygon(PackedVector2Array([a,shoulder,top,ridge,p]),Color("c7bfa8"))
	w.draw_colored_polygon(PackedVector2Array([p,ridge,top,b]),Color("777461"))
	w.draw_polyline(PackedVector2Array([a,shoulder,top,ridge]),BONE,2.5,true)
	w.draw_polyline(PackedVector2Array([shoulder,shoulder.lerp(ridge,0.72),ridge]),Color("978d77"),1.6,true)
	for i in 3:
		var at:=a.lerp(p,0.28*i+0.1)
		w.draw_line(at,at.lerp(top,0.21+0.08*i),Color("eee3c890"),2,true)

static func _banner(w:Node2D,p:Vector2,h:float,dye:Color) -> void:
	var top:=p+Vector2(-3,-h)
	w.draw_line(p-Vector2(9,0),p+Vector2(14,0),Color("28282079"),6,true)
	w.draw_line(p,top,INK,5,true)
	w.draw_line(p-Vector2(1,0),top-Vector2(1,0),Color("c19960"),1.5,true)
	w.draw_circle(top,3,Color("e5c57e"))
	var q:=top+Vector2(2,6)
	var tip:=q+Vector2(35,3)
	w.draw_colored_polygon(PackedVector2Array([q,q+Vector2(16,-2),tip,q+Vector2(26,11),q+Vector2(34,19),q+Vector2(15,16),q+Vector2(1,20)]),dye)
	w.draw_polyline(PackedVector2Array([q+Vector2(0,20),q,q+Vector2(16,-2),tip]),Color("edc780"),1.6,true)
	for i in 3:
		var a:=q+Vector2(7+i*5,12)
		w.draw_line(a,a+Vector2(2,-5 if i!=1 else -9),Color("f1dba9"),2,true)

static func _landmarks(w:Node2D,view:Rect2,tiles:PackedByteArray) -> void:
	var near:=view.grow(52)
	for cell:Vector2i in BOATS:
		var at:=Vector2(cell)*TILE+Vector2(16,16)
		if not near.has_point(at): continue
		var idx:=cell.y*WIDTH+cell.x
		var clear:=true
		for offset in [-WIDTH,0,WIDTH]:
			if tiles[idx+offset-1]!=WATER or tiles[idx+offset]!=WATER or tiles[idx+offset+1]!=WATER:
				clear=false
				break
		if clear: _boat(w,at)
	# 留空现有站牌、帐篷、站名及通行的岔道，装饰锚在各站点边缘。
	var area:=view.grow(260)
	for site:Dictionary in SOUTH.SITES:
		var p:=Vector2(site.pos)*TILE+Vector2(16,16)
		if not area.has_point(p): continue
		match site.id:
			"southland_willow": _sand(w,p+Vector2(-130,4),25)
			"southland_shoal": _sand(w,p+Vector2(-86,-103),16)
			"southland_ferry":
				_banner(w,p+Vector2(-120,-78),68,Color("325e58"))
				_boat(w,p+Vector2(-158,-102),true)
			"southland_isle":
				_banner(w,p+Vector2(-122,-74),77,Color("ae5932"))
			"southland_drift": _bone(w,p+Vector2(-105,-81),73)
			"southland_scree": _spire(w,p+Vector2(-109,-69),59,-6)
			"southland_ledge":
				_spire(w,p+Vector2(89,-102),84,-9)
				_spire(w,p+Vector2(118,-96),58,6)
			"southland_gate":
				_spire(w,p+Vector2(-129,-65),108,14)
				_spire(w,p+Vector2(-84,-90),82,-11)
			"southland_fir": _banner(w,p+Vector2(-106,-92),55,Color("865139"))
			"southland_talus": _banner(w,p+Vector2(128,-73),67,Color("824130"))
			"southland_hollow":
				_banner(w,p+Vector2(15,-121),78,Color("973d2a"))
				_banner(w,p+Vector2(74,-119),59,Color("775435"))
			"southland_overlook":
				for i in 3:
					_banner(w,p+Vector2(36+i*43,-121),87 if i==1 else 62,Color("9c432d") if i==1 else Color("5c5741"))
