class_name SouthTerrain
extends RefCounted

## 南疆地表。山口与观景点在岸上，江心的位置由 SouthernBorderData.RIVERS 给出。
const OLD_SIZE := 480
const SouthArt := preload("res://scripts/art/SouthWildsArt.gd")
const W := GameData.MAP_W
const LAND := "southern_ranges"
const STOPS := {
	"wanshe":"山岭向东延伸到大鹏山，向东南转入九幽山脉。",
	"dapeng":"西望万蛇，向南走山谷可到鬼手山。",
	"jiuyou":"南北两道山脊在这里交错，北行回万蛇山。",
	"guishou":"岩壁如爪，西南方水声传自黄龙江源区。",
	"huangguo":"泉流自山石间汇出。沿黄龙江下行，先过玄冥山。",
	"wuyi":"南疆西南一端。北面群山之间是黄龙江源区。",
	"xuanming":"江水绕过山脚，向东北折入龟背山下的峡谷。",
	"guibei":"龟背状的岩脊向江边倾斜，下游是青茅山一带。",
	"renyan":"赤碧交汇在山南。往北穿瘴气、圣贤两壁，沿中洲驿路再过圣贤、甘草两壁可到北原风柳滩。",
	"red_blue":"赤碧两江交汇。北为人烟山，南为大宅山，东为延寿山。",
	"dazhai":"向北隔江可望人烟山，向东沿谷可到延寿山。",
	"yanshou":"两江交汇在西，沿碧龙江向东是起伏的群山。",
	"blue_river":"碧龙江横过南疆北部，与赤龙江相交。往北经中洲驿路可到玉田草场。",
	"red_yellow":"两江水色交汇。向东北上岸可见尸皇芋顶天。",
	"shihuang":"从东北岸回望，赤黄两股江水在山脚相接。",
	"yitian":"南疆中心偏西的山地。西边可下到黄龙江谷地。",
	"red_river":"赤龙江从西北蜿蜒而来，向东南流去。",
	"leici":"山脚临黄龙江下游，沿江向东可到入海口。",
	"lengzhan":"山谷向东通往三叉山。",
	"feilai":"西行经三叉山可到冷颤山。",
	"feihou":"山径绕过林间断崖，向东北通往黄金山。",
	"huangjin":"西南往匪猴山，东北山道通墓碑山，向西沿商道到魂木山。",
	"mubei":"山石如碑，北面的山路通往商量山。",
	"shangliang":"商量山的山道通往商家城。按 E 前往商区。",
	"wancheng":"铁家万程山。西望黄金山，向南可到赤龙江下游。",
}

static func destination(id:String) -> Vector2i:
	var entry:=SouthernBorderData.site(id)
	return GameData.SOUTH_RECT.position+Vector2i(entry.pos) if not entry.is_empty() else Vector2i.MAX

static func sites() -> Array:
	var result:=[]
	for id:String in STOPS:
		var entry:=SouthernBorderData.site(id)
		result.append({"id":id,"pos":destination(id),"name":entry.name,"kind":"city" if id=="shangliang" else "lookout","text":STOPS[id]})
	return result

static func outside(x:int,y:int) -> bool:
	return x<=0 or y<=0 or x>=OLD_SIZE-1 or y>=OLD_SIZE-1

# 新山道经由垭口接入老路。东南三山的东西朝向、沿江山距均为缩尺设计。
const TRAILS := [
	["wuyi",Vector2i(-298,472),"huangguo","guishou","jiuyou","wanshe"],
	["huangguo",Vector2i(-244,382),"xuanming",Vector2i(-173,293),"guibei","dapeng","wanshe"],
	["wuyi",Vector2i(-163,466),"xuanming",Vector2i(-58,392),Vector2i(34,385)],
	["jiuyou","guibei",Vector2i(-53,182),Vector2i(18,172)],
	["wanshe",Vector2i(-275,-39),"dazhai","red_blue",Vector2i(-95,-169),Vector2i(-98,-232),"renyan"],
	["dapeng",Vector2i(-188,26),"dazhai","yanshou","red_blue"],
	["renyan",Vector2i(14,-298),Vector2i(178,-258),"blue_river",Vector2i(488,-232),"shangliang"],
	["yanshou",Vector2i(56,-118),"shihuang","red_yellow",Vector2i(89,-60),Vector2i(90,-20),Vector2i(120,12)],
	["dazhai",Vector2i(-61,-67),Vector2i(-15,-83),"red_yellow"],
	["shihuang",Vector2i(255,-145),"blue_river"],
	["shihuang",Vector2i(232,-52),Vector2i(310,18)],
	[Vector2i(430,20),Vector2i(521,-41),"shangliang","mubei","huangjin","feihou",Vector2i(430,330)],
	[Vector2i(444,142),"huangjin",Vector2i(627,150),"wancheng","red_river","feihou"],
	[Vector2i(117,104),"yitian",Vector2i(152,146)],
	[Vector2i(291,447),"lengzhan",Vector2i(354,390)],
	[Vector2i(466,420),"feilai",Vector2i(532,380),"red_river"],
	["feilai",Vector2i(454,470),"leici",Vector2i(291,447)],
	["leici",Vector2i(398,461)],
]

static func draw_ground(world:Node2D,view:Rect2) -> void:
	# 水色和回流的细浪在地面块中绘制，避免线条盖住游泳者、桥面和岸线。
	var tiles:PackedByteArray=world.map
	var rivers_here:PackedByteArray=world.south_terrain.rivers
	var x0:=maxi(GameData.SOUTH_RECT.position.x+1,floori(view.position.x/32))
	var x1:=mini(GameData.SOUTH_RECT.end.x-1,ceili(view.end.x/32))
	for y in range(maxi(GameData.SOUTH_RECT.position.y,floori(view.position.y/32)),mini(GameData.SOUTH_RECT.end.y-1,ceili(view.end.y/32))):
		for x in range(x0,x1):
			var index:=GameData.surface_index(x,y)
			if not outside(x,y) and rivers_here[index]==0: continue
			var tile:=tiles[index]
			if world.road_tiles.has(index) or tile in [GameData.T_ROCK,GameData.T_TREE]: continue
			var g:=posmod(x*2399 ^ y*2179 ^ x*y*17,997)
			var p:=Vector2(x*32+16,y*32+16)
			if tile==GameData.T_WATER:
				if not outside(x,y) and y>=359: continue
				if g%9==0:
					var flow:=Vector2.RIGHT.rotated(0.14*sin(g))
					var mask:int=world.south_terrain.rivers[index]&(RED|BLUE|YELLOW)
					if mask==(RED|BLUE) or mask==(RED|YELLOW):
						var hub:Vector2i=JUNCTIONS[0 if mask==(RED|BLUE) else 1].cell
						flow=Vector2(Vector2i(x,y)-hub).normalized().orthogonal()
					var crest:=p+Vector2(g%17-8,g%21-10)
					world.draw_line(crest-flow*6,crest+flow*(4+g%7),Color("f4faf163"),1.3,true)
					if g%5<2: world.draw_line(crest+flow.orthogonal()*4,crest+flow*5+flow.orthogonal()*4,Color("f4faf183"),1.1,true)
				continue
			if g%4!=0 or world.blocks.walk_height(Vector2i(x,y))!=0: continue
			p+=Vector2(g%17-8,g%19-9)
			if g%3==0: continue
			for j in range(-2,3):
				var tip:=p+Vector2(j*4+3,-6-(g+j*j)%7)
				world.draw_line(p+Vector2(j,0),tip,Color("385b3991"),1.7,true)
				world.draw_line(tip,tip+Vector2(2,-3),Color("d1df958c"),1.5,true)

# 水系用位标志保留交汇信息。桥板仍可步行，桥下的河道连续。
const RED := 1
const BLUE := 2
const YELLOW := 4
const BRANCH := 8
const BAI_STREAM := 16
# 第一卷第 14 节只确定了潭、支流和巨石的联系。溪线沿北岭接入现有水网，弯道为游戏安排。
const BAI_POOL := Vector2i(349,36)
const BACK_STREAM := [
	Vector2(BAI_POOL),Vector2(340,30),Vector2(311,28),Vector2(285,11),Vector2(245,7),
	Vector2(217,6),Vector2(184,15),Vector2(152,9),Vector2(117,4),Vector2(92,6),
	Vector2(68,4),Vector2(47,7),Vector2(34,6),Vector2(33,12),
]
const RIVER_INK := [Color("3e716d"),Color("c27d60"),Color("4bad9f"),Color("889681"),Color("debb63"),Color("d39a57")]
const SLOPES := [Color("4e775b"),Color("4e795d"),Color("618767"),Color("84976c"),Color("aab07e"),Color("e1d6a9")]
const JUNCTIONS := [
	{"cell":Vector2i(-132,-185),"radius":16,"mask":RED|BLUE},
	{"cell":Vector2i(112,-49),"radius":9,"mask":RED|YELLOW},
]
# 低地到高坡的植被色阶共用山脊采样，以便三寨旧区与新增山地连续过渡。
const FOREST := [Color("325b4f"),Color("3c6854"),Color("46735a"),Color("537f5c"),Color("66875c"),Color("7d935f"),Color("8e9e6a")]
var vegetation:=PackedByteArray()
var relief:=PackedByteArray()
var rivers:=PackedByteArray()

# 水纹沿用地表底图。主河和两处回流的水色分别烘焙，跨 32 格地块按同一江心取样。
const WATER_COLORS:={RED:Color("ce4929"),BLUE:Color("008e9f"),YELLOW:Color("ecaa32"),
	RED|BLUE:Color("92876b"),RED|YELLOW:Color("dc7931")}
const WATER_TILE:=GameData.TILE
const POOL_MARGIN:=6
var _washes:Dictionary={}
var _pools:Dictionary={}

func paint_water(image:Image,p:Vector2i,cell:Vector2i) -> void:
	var mask:=rivers[GameData.surface_index(cell.x,cell.y)] & (RED|BLUE|YELLOW)
	if not WATER_COLORS.has(mask): return
	for junction in JUNCTIONS:
		var radius:int=junction.radius+POOL_MARGIN
		var relative:Vector2i=cell-junction.cell
		if maxi(absi(relative.x),absi(relative.y))>radius: continue
		if not _pools.has(junction.mask): _pools[junction.mask]=_whirlpool(junction,radius)
		var offset:=(relative+Vector2i.ONE*radius)*WATER_TILE
		image.blend_rect(_pools[junction.mask],Rect2i(offset,Vector2i.ONE*WATER_TILE),p)
		return
	# 有些曲流在回旋区外仍是两江共有的水格。
	if not _washes.has(mask):
		var dye:=Image.create(WATER_TILE,WATER_TILE,false,Image.FORMAT_RGBA8)
		dye.fill(Color(WATER_COLORS[mask],0.60))
		_washes[mask]=dye
	image.blend_rect(_washes[mask],Rect2i(0,0,WATER_TILE,WATER_TILE),p)

# 行图每格取一次样，近景每格取 4×4 样本。两层采用相同的江心、流向与泡沫。
static func river_ink(x:int,y:int,mask:int) -> Color:
	if mask>=RIVER_INK.size(): return Color("67a398")
	if mask!=(RED|BLUE) and mask!=(RED|YELLOW): return RIVER_INK[mask]
	var junction:Dictionary=JUNCTIONS[0 if mask==(RED|BLUE) else 1]
	var delta:=Vector2(Vector2i(x,y)-Vector2i(junction.cell))/float(junction.radius)
	var swirl:=_mix_ink(delta,mask,RIVER_INK[RED],RIVER_INK[mask^RED])
	return swirl.lerp(RIVER_INK[mask],smoothstep(0.76,1.23,delta.length()))

static func _mix_ink(delta:Vector2,mask:int,red:Color,other:Color) -> Color:
	var a:=Vector2(0.84,0.54)
	var b:=Vector2(0.98,-0.20) if mask==(RED|BLUE) else Vector2(-0.16,0.99)
	var r:=delta.length()
	var ripple:=sin(delta.x*21+sin(delta.y*32))*0.018+cos(delta.y*26-delta.x*13)*0.014
	var sample:=delta.rotated(4.3*(1.0-minf(1.0,r))+ripple)
	var side:=absf(sample.cross(a))-absf(sample.cross(b))+ripple
	var factor:=smoothstep(-0.13,0.13,side)
	var tone:=red.lerp(other,factor)
	var foam:=(1.0-absf(2.0*factor-1.0))*(0.45+5.0*ripple)+(1.0-smoothstep(0.0,0.095,r))*0.48
	return tone.lerp(Color("fff3cf"),foam)

func _whirlpool(junction:Dictionary,radius:int) -> Image:
	# 按实际河道着色并放大过渡，让泡沫顺着水流回旋，外沿与直流水纹同色。
	var span:=2*radius+1
	var n:=span*4
	var mask:int=junction.mask
	var dye:=Image.create(span,span,false,Image.FORMAT_RGBA8)
	var other:Color=WATER_COLORS[mask^RED]
	for y in span:
		for x in span:
			var q:Vector2i=junction.cell+Vector2i(x-radius,y-radius)
			var current:=rivers[GameData.surface_index(q.x,q.y)]&mask
			dye.set_pixel(x,y,Color(WATER_COLORS.get(current,WATER_COLORS[mask]),0.60))
	dye.resize(n,n,Image.INTERPOLATE_BILINEAR)
	for y in n:
		for x in n:
			var delta:=(Vector2(x,y)+Vector2(0.5,0.5)-Vector2.ONE*(n*0.5))/(float(junction.radius)*4.0)
			var r:=delta.length()
			if r>1.27: continue
			var swirl:=_mix_ink(delta,mask,WATER_COLORS[RED],other)
			dye.set_pixel(x,y,Color(swirl.lerp(dye.get_pixel(x,y),smoothstep(0.76,1.23,r)),0.60))
	dye.resize(span*WATER_TILE,span*WATER_TILE,Image.INTERPOLATE_BILINEAR)
	return dye

func hill_color(index:int,height:int) -> Color:
	var green:Color=FOREST[vegetation[index]]
	return green.lerp(SLOPES[clampi(height,0,5)],0.48+vegetation[index]*0.072)

func generate(world:Node) -> void:
	_pools.clear()
	var noise:=FastNoiseLite.new()
	noise.seed=901271
	noise.frequency=0.012
	noise.fractal_octaves=4
	noise.domain_warp_enabled=true
	noise.domain_warp_frequency=0.008
	noise.domain_warp_amplitude=22
	var rng:=RandomNumberGenerator.new()
	rng.seed=145712
	vegetation.resize(world.map.size())
	relief.resize(world.map.size())
	rivers.resize(world.map.size())
	relief.fill(0)
	rivers.fill(0)
	var inner:=Rect2i(GameData.SOUTH_RECT.position+Vector2i.RIGHT,GameData.SOUTH_RECT.size-Vector2i(2,1))
	for y in range(GameData.SOUTH_RECT.position.y,GameData.SOUTH_RECT.end.y):
		for x in range(GameData.SOUTH_RECT.position.x,GameData.SOUTH_RECT.end.x):
			var idx:=GameData.surface_index(x,y)
			if not inner.has_point(Vector2i(x,y)):
				world.map[idx]=GameData.T_ROCK if y==GameData.SOUTH_RECT.end.y-1 else (GameData.T_WATER if x==GameData.SOUTH_RECT.end.x-1 and y>360 else GameData.T_GRASS)
				continue
			# 西南山脉走向偏纵，东北多横岭。两种尺度叠出次峰、垭口和山间盆地。
			var ridge:=absf(noise.get_noise_2d(x*1.32+y*0.44,y*0.76))
			var slope:=noise.get_noise_2d(x*0.67-320,y*0.92+272)
			var height:=clampi(floori((0.29-ridge)*12.0+slope*4.0),0,5)
			vegetation[idx]=clampi(roundi(3.0+4.4*slope-3.5*ridge),0,6)
			if not outside(x,y):
				# 保留三寨、洞口、兽巢和江心洲。让原地图边缘的空地与外围山脊自然衔接。
				if world.map[idx]==GameData.T_GRASS and y<359 and not world.road_tiles.has(idx):
					var edge:=mini(mini(x,479-x),y)
					if edge<48 and (x>80 or y>60): relief[idx]=maxi(0,height-edge/12)
				continue
			var v:=rng.randf()
			world.tile_var[idx]=v
			var tile:=GameData.T_GRASS
			if x>714+25*slope+13*sin(y*0.04) and y>359+24*slope:
				tile=GameData.T_WATER
			elif height>0:
				relief[idx]=height
			elif v<0.018+maxf(-slope,0)*0.19:
				tile=GameData.T_TREE if v>0.004 else GameData.T_ROCK
			elif v>0.972: tile=GameData.T_FLOWER
			world.map[idx]=tile
	for id:String in STOPS:
		if id in ["red_blue","red_yellow","red_river","blue_river","shihuang"]: continue
		_peak(world,destination(id),noise,id)
	for i in SouthernBorderData.RIVERS.size():
		_stream(world,SouthernBorderData.RIVERS[i].points,1<<i,[5,5,6][i])
	_stream(world,SouthernBorderData.QINGMAO_BRANCH,BRANCH,2)
	_stream(world,BACK_STREAM,BAI_STREAM,1,Vector2.ZERO)
	for junction in JUNCTIONS:
		var radius:int=junction.radius
		for dy in range(-radius,radius+1):
			for dx in range(-radius,radius+1):
				if dx*dx+dy*dy>radius*radius: continue
				var q:Vector2i=junction.cell+Vector2i(dx,dy)
				var idx:=GameData.surface_index(q.x,q.y)
				world.map[idx]=GameData.T_WATER
				rivers[idx]=junction.mask
				relief[idx]=0
	for route in TRAILS:
		var previous:=Vector2i.MAX
		for step in route:
			var cell:Vector2i=step if step is Vector2i else destination(step)
			if previous!=Vector2i.MAX:
				_path(world,previous,cell)
			previous=cell
	for id:String in STOPS:
		var cell:=destination(id)
		for dy in range(-3,4):
			for dx in range(-3,4):
				if dx*dx+dy*dy>10: continue
				var idx:=GameData.surface_index(cell.x+dx,cell.y+dy)
				if rivers[idx]!=0: continue
				world.map[idx]=GameData.T_DIRT
				world.road_tiles[idx]=true
	for idx:int in world.road_tiles: relief[idx]=0
	# 冷颤山的山脊延伸到旧驿道。新山体为路肩留出立柱和读牌的平地，不把它们铺成道路。
	for fork:Array in SouthArt.FORKS:
		for foot:Vector2i in fork.slice(1):
			for cell:Vector2i in [foot,foot+Vector2i.DOWN]:
				var index:=GameData.surface_index(cell.x,cell.y)
				if world.map[index] in [GameData.T_GRASS,GameData.T_FLOWER,GameData.T_DIRT]: relief[index]=0

func _peak(world:Node,foot:Vector2i,noise:FastNoiseLite,id:String) -> void:
	var span:=Vector2(46,28) if id in ["jiuyou","wuyi","wanshe","wancheng","shangliang"] else Vector2(28,19)
	var summit:=foot+Vector2i(4,-14)
	for dy in range(-36,37):
		for dx in range(-55,56):
			var p:=summit+Vector2i(dx,dy)
			if not GameData.SOUTH_RECT.grow(-1).has_point(p): continue
			var idx:=GameData.surface_index(p.x,p.y)
			if world.map[idx]==GameData.T_WATER or world.road_tiles.has(idx): continue
			if not outside(p.x,p.y) and id not in ["yitian","lengzhan"]: continue
			var d:=(Vector2(dx,dy+dx*0.23)/span).length()
			var h:=clampi(ceili((1.0-d+noise.get_noise_2d(p.x*2.5,p.y*2.5)*0.48)*5),0,5)
			if h<=relief[idx]: continue
			relief[idx]=h
			world.map[idx]=GameData.T_GRASS

func _stream(world:Node,path:Array,kind:int,radius:int,origin:=Vector2(GameData.SOUTH_RECT.position)) -> void:
	for i in range(1,path.size()):
		var a:Vector2=path[i-1]+origin
		var b:Vector2=path[i]+origin
		var steps:=ceili(a.distance_to(b))
		var normal:=a.direction_to(b).orthogonal()
		for j in range(steps+1):
			var t:=float(j)/steps
			var bend:=sin(PI*t)*sin(j*0.095+i)*minf(6,steps*0.10)
			var p:=Vector2i((a.lerp(b,t)+normal*bend).round())
			var width:=radius if kind==BAI_STREAM else radius+roundi(sin((p.x+p.y)*0.08))
			if kind==YELLOW and p.x>0 and p.y>=359 and p.y<=478:
				# 此段按已成形的双汊江心洲、沙嘴与三处渡路着色。
				for x in range(52,113):
					var idx:=GameData.surface_index(x,p.y)
					if world.map[idx]==GameData.T_WATER or world.bridge_tiles.has(idx): rivers[idx]|=kind
				continue
			for dy in range(-width,width+1):
				for dx in range(-width,width+1):
					if dx*dx+dy*dy>width*width: continue
					var q:=p+Vector2i(dx,dy)
					if not GameData.SOUTH_RECT.grow(-1).has_point(q): continue
					if kind==YELLOW and q.x>0 and q.y>=359 and q.y<=478: continue
					var idx:=GameData.surface_index(q.x,q.y)
					rivers[idx]|=kind
					relief[idx]=0
					if world.road_tiles.has(idx):
						world.bridge_tiles[idx]=true
					else:
						world.map[idx]=GameData.T_WATER

func _path(world:Node,a:Vector2i,b:Vector2i) -> void:
	var normal:=Vector2(a).direction_to(Vector2(b)).orthogonal()
	var count:=maxi(1,ceili(Vector2(a).distance_to(Vector2(b))/14.0))
	var prev:=a
	for i in range(1,count+1):
		var t:=float(i)/count
		var bend:=sin(t*PI)*sin(t*7.0+a.y)*minf(count,9)
		var p:=Vector2i((Vector2(a).lerp(Vector2(b),t)+normal*bend).round())
		world._carve_road(prev,p)
		if absi(p.y-prev.y)>absi(p.x-prev.x): world._carve_road(prev+Vector2i.RIGHT,p+Vector2i.RIGHT)
		prev=p
