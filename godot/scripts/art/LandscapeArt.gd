class_name LandscapeArt
extends RefCounted

## 物种、树高、色差均由地格决定。切换视野及读档不会重新掷随机数。
const CANOPIES:=preload("res://assets/landscape/canopies.png")
const GROVE:=preload("res://assets/landscape/grove.png")
const ROOTS:=[Vector2(0.572,0.944),Vector2(0.48,0.947),Vector2(0.237,0.935),
	Vector2(0.473,0.938),Vector2(0.451,0.942),Vector2(0.483,0.931)]
const CRAGS:=preload("res://assets/landscape/crags.png")
const COURT:=preload("res://assets/landscape/courtyard.png")
const FORT:=preload("res://assets/landscape/fort.png")
const CROSSING:=preload("res://assets/landscape/crossing.png")
const CROSSING_BOUNDS:=[Rect2(112,8,101,283),Rect2(27,30,256,250),Rect2(7,101,305,154),
	Rect2(119,4,142,305),Rect2(9,6,301,293),Rect2(5,96,306,143)]
const FORT_BOUNDS:=[Rect2(55,7,208,306),Rect2(14,76,288,198),Rect2(9,85,296,180),
	Rect2(20,76,283,178),Rect2(14,21,280,267),Rect2(9,23,299,267)]
const LANDMARKS:=preload("res://assets/landscape/landmarks.png")
const MARK_BOUNDS:=[Rect2(8,10,302,273),Rect2(330,16,294,288),Rect2(648,41,302,230),
	Rect2(10,367,304,196),Rect2(333,324,287,252),Rect2(684,326,227,256)]
const CELL:=320
const CRAG_BOUNDS:=[Rect2(5,6,283,306),Rect2(15,7,286,305),Rect2(7,10,303,297),
	Rect2(4,75,311,213),Rect2(11,86,307,193),Rect2(3,39,313,265)]
const COURT_BOUNDS:=[Rect2(87,3,155,309),Rect2(47,63,226,211),Rect2(25,67,273,208),
	Rect2(11,9,285,290),Rect2(12,27,285,266),Rect2(7,27,307,277)]
const TREE_TONES:=[Color("c1e2b7"),Color("dfebc0"),Color("a0d2be"),Color("ebe8c5"),Color("cce5be")]
static var sprites:Dictionary={}

static func frame(sheet:Texture2D,index:int) -> AtlasTexture:
	var offset:=0
	if sheet==CRAGS: offset=6
	elif sheet==COURT: offset=12
	elif sheet==LANDMARKS: offset=18
	elif sheet==GROVE: offset=24
	elif sheet==FORT: offset=30
	elif sheet==CROSSING: offset=36
	var key:=offset+index
	if not sprites.has(key):
		var tex:=AtlasTexture.new()
		tex.atlas=sheet
		tex.filter_clip=true
		var box:Rect2=CRAG_BOUNDS[index] if sheet==CRAGS else (COURT_BOUNDS[index] if sheet==COURT else Rect2(3,3,314,314))
		if sheet==FORT: box=FORT_BOUNDS[index]
		if sheet==CROSSING: box=CROSSING_BOUNDS[index]
		box.position+=Vector2(index%3,index/3)*CELL
		tex.region=MARK_BOUNDS[index] if sheet==LANDMARKS else box
		sprites[key]=tex
	return sprites[key]

static func variety(cell:Vector2i) -> int:
	return posmod((cell.x*73856093)^(cell.y*19349663)^(cell.x*cell.y*97),104729)

static func select(prop:WorldProp,cell:Vector2i) -> void:
	# 保留各域独有的石林、雪松、胡杨、海岛椰林等。
	if prop.art_id!="" or prop.stone_pillar: return
	if prop.field_frame>=0 and prop.field_frame not in [RegionArt.BLOSSOM,RegionArt.PINE,RegionArt.SLATE]: return
	var v:=variety(cell)
	if prop.kind=="rock":
		prop.scenery=frame(CRAGS,[4,4,3,5,4][(v>>5)%5])
		prop.draw_size=Vector2(34+v%28,24+(v>>4)%24)
		prop.tint*=Color("acbba7") if v%3==0 else Color("dddbcc")
		return
	var tree:=0
	var variant:=-1
	if prop.kind=="bamboo":
		tree=4
		prop.draw_size=Vector2(82+v%33,128+v%34)
		var pick:=(v>>4)%12
		if pick<=2:
			variant=0
			prop.draw_size=Vector2(88+v%17,95+v%29)
		elif pick<=6:
			variant=1
			prop.draw_size=Vector2(107+v%33,134+v%38)
		elif pick<=8:
			variant=2
			prop.draw_size=Vector2(110+v%21,120+v%29)
	else:
		var wet:=false
		for side in [Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]:
			var q:Vector2i=cell+side
			if prop.world.tile_at(q.x,q.y)==GameData.T_WATER:
				wet=true
				break
		var grove:=variety(Vector2i(floori(cell.x/8.0),floori(cell.y/8.0)))
		if prop.field_frame==RegionArt.BLOSSOM: tree=2
		elif prop.field_frame==RegionArt.PINE: tree=1
		elif wet: tree=3
		elif prop.world.blocks.walk_height(cell)>0 or GameData.NORTH_RECT.has_point(cell): tree=1
		elif grove%11==0 and v%4!=0: tree=2
		elif grove%13==0 and v%3!=0: tree=5
		elif v%6==0: tree=1
		elif grove%9==0 and v%3!=0: variant=4
		elif grove%5==1 and v%4!=0: variant=5
		elif (v>>5)%4==1: variant=3
		var height:=100+v%53
		if variant==3: height+=23
		prop.draw_size=Vector2(height*(0.85+(v%17)*0.012),height)
	if variant>=0:
		prop.scenery=frame(GROVE,variant)
		prop.root_uv=ROOTS[variant]
	else:
		prop.scenery=frame(CANOPIES,tree)
	prop.tint*=TREE_TONES[v%TREE_TONES.size()] if tree not in [2,5] else Color("ffe4dc")
	prop.canopy=true

static func stamp(canvas:CanvasItem,idx:int,foot:Vector2,width:float,opacity:float=1.0) -> void:
	var tex:=frame(COURT,idx)
	var dim:=Vector2(width,width*tex.get_height()/tex.get_width())
	canvas.draw_set_transform(foot,0,Vector2(1,0.25))
	canvas.draw_circle(Vector2.ZERO,width*0.42,Color(0.04,0.08,0.08,opacity*0.31),true,-1.0,true)
	canvas.draw_set_transform(Vector2.ZERO)
	canvas.draw_texture_rect(tex,Rect2(foot-Vector2(dim.x*0.5,dim.y),dim),false,Color(1,1,1,opacity))

static func bay_stands(house:WorldProp,x:float) -> bool:
	return not house.broken and (house.structure==null or house.structure.hp[2 if x>0 else 0]>0)

static func porch(house:WorldProp) -> void:
	var side:=1 if int(house.position.x/32)%3==0 else -1
	var key:=house.object_id
	var lamp:=lamp_foot(house)
	if bay_stands(house,lamp.x): stamp(house,0,lamp,lamp_width(house),house.opacity)
	var goods_side:=1 if key.contains("shop") or key.contains("trade") or key.contains("market") or key.contains("inn") or key.contains("caravan") or key.contains("archive") else side
	if not bay_stands(house,goods_side): return
	if key.contains("shop") or key.contains("trade") or key.contains("market"):
		stamp(house,4,Vector2(76,11),51,house.opacity)
	elif key.contains("inn") or key.contains("caravan") or key.contains("archive"):
		stamp(house,5,Vector2(88,7),64,house.opacity)
	elif key.contains("workshop") or key.contains("atelier"):
		stamp(house,2,Vector2(77*side,9),48,house.opacity)
	elif key.contains("tea"):
		landmark(house,5,Vector2(81*side,8),40,house.opacity)
	elif not key.contains("north") and not key.contains("hall"):
		stamp(house,3,Vector2(73*side,10),39,house.opacity)

static func landmark(c:Node2D,index:int,foot:Vector2,width:float,alpha:float=1.0) -> void:
	var tex:=frame(LANDMARKS,index)
	var h:=width*tex.get_height()/tex.get_width()
	c.draw_set_transform(foot,0,Vector2(1,0.22))
	c.draw_circle(Vector2.ZERO,width*0.37,Color(0.05,0.10,0.09,0.29*alpha),true,-1,true)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_texture_rect(tex,Rect2(foot-Vector2(width*0.5,h),Vector2(width,h)),false,Color(1,1,1,alpha))

static func stairs(c:Node2D,point:Vector2,descending:bool,title:String) -> void:
	# 石纹渐暗的一端指向地下。两侧的苔石收在踏步外，通行锚点仍在中心。
	c.draw_set_transform(point,0,Vector2(1,0.57))
	c.draw_circle(Vector2.ZERO,36,Color("0b1c22a8"),true,-1,true)
	c.draw_circle(Vector2.ZERO,30,Color("101c20"),true,-1,true)
	c.draw_set_transform(Vector2.ZERO)
	var arch:=frame(LANDMARKS,1)
	c.draw_texture_rect(arch,Rect2(point-Vector2(42,76),Vector2(84,82)),false,Color("b5c5b5"))
	c.draw_set_transform(point-Vector2(0,4),0,Vector2(0.76,1))
	c.draw_circle(Vector2.ZERO,21,Color("101c21"),true,-1,true)
	c.draw_set_transform(Vector2.ZERO)
	for i in 6:
		var y:=point.y+16-i*5
		var half:=21-i*2
		var shade:=i if descending else 5-i
		var edge:=Vector2(point.x-half,y)
		var slab:=Color("b7aa8b").darkened(shade*0.145)
		c.draw_rect(Rect2(edge,Vector2(half*2,5)),slab.darkened(0.44))
		c.draw_colored_polygon(PackedVector2Array([edge,edge+Vector2(half*2,0),edge+Vector2(half*2-1,-3),edge+Vector2(2,-3)]),slab)
		c.draw_line(edge+Vector2(half+i%3,0),edge+Vector2(half+i%3+1,3),slab.darkened(0.61))
	for side in [-1,1]:
		var foot:=point+Vector2(29*side,21)
		c.draw_texture_rect(frame(CRAGS,4),Rect2(foot-Vector2(16,23),Vector2(32,23)),false,Color("b8c59e"))
	var anchor:=point-Vector2(110,80)
	c.draw_string_outline(ThemeDB.fallback_font,anchor,title,HORIZONTAL_ALIGNMENT_CENTER,220,13,4,Color("102024"))
	c.draw_string(ThemeDB.fallback_font,anchor,title,HORIZONTAL_ALIGNMENT_CENTER,220,13,UIStyle.GOLD)

static func lamp_width(house:WorldProp) -> float:
	return 26.0+float(posmod(house.object_id.hash(),10))

static func lamp_foot(house:WorldProp) -> Vector2:
	var right:=int(house.position.x/32)%3!=0 and not (house.object_id.contains("shop") or house.object_id.contains("archive") or house.object_id.contains("inn") or house.object_id.contains("market") or house.object_id.contains("trade"))
	var offset:=minf(104,house.draw_size.x*0.45)+posmod(house.object_id.hash(),8)
	return Vector2(offset if right else -offset,5+posmod(house.object_id.hash(),11))

static func station(canvas:Node2D,point:Vector2,metal:bool,lit:bool,seconds:float) -> void:
	stamp(canvas,1 if metal else 2,point+Vector2(0,12),42 if metal else 40)
	if not lit: return
	var heat:=point-Vector2(0,19 if metal else 1)
	var flame:=0.5+sin(seconds*7.5)*0.24+cos(seconds*11.1)*0.21
	for j in 4:
		canvas.draw_circle(heat-Vector2(0,7),16+6*j+3*flame,Color(1.0,0.44,0.04,0.067),true,-1.0,true)
	for j in 7:
		var a:=seconds*(5.5+j%3)+j*1.83
		var foot:=heat+Vector2((j%3-1)*5+sin(a)*2,cos(a)*2)
		var top:=foot+Vector2(sin(a*0.65)*5,-10-5*flame-7*sin(a)-j%3*4)
		var radius:=4.3-j*0.4
		var mid:=foot.lerp(top,0.44)+Vector2(cos(a)*2,0)
		canvas.draw_colored_polygon(PackedVector2Array([foot+Vector2.LEFT*radius,mid-Vector2(radius*0.7,1),top,mid+Vector2(radius,0),foot+Vector2.RIGHT*radius]),Color("f87822c8") if j<4 else Color("ffdd5bc9"))
	canvas.draw_circle(heat,4.0,Color("fff3ad"),true,-1.0,true)
	for j in 7:
		var f:=fposmod(seconds*0.61+j*0.358,1.0)
		var spark:=heat+Vector2(sin(j+f*7.1)*8+7*f,-34*f-6)
		canvas.draw_circle(spark,1.6-f,Color(1,0.83,0.32,1.0-f),true,-1.0,true)
