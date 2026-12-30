class_name ActorInjuries
extends BloodTrail

## 玩家外观的短时表现。脚下血迹使用世界坐标，不写入存档或追加场景节点。
var source := ""
var impact := Vector2.ZERO
var last_hit := ""
var _body: BodyComponent
var _layer := 0

func _init(body: BodyComponent) -> void:
	_body=body
	InjuryArt.prepare()

func clear() -> void:
	super.clear()
	source=""
	last_hit=""
	impact=Vector2.ZERO

func advance(delta: float, at: Vector2, relocated: bool, layer: int, swimming: bool) -> void:
	if relocated or layer!=_layer:
		clear()
		_layer=layer
	var rate:=0.0
	var worst:=""
	for id in _body.parts:
		var part:Dictionary=_body.parts[id]
		if part.hp>=part.max_hp: continue
		var loss:=_body.part_bleed_rate(id)
		if loss>rate:
			worst=id
			rate=loss
	if worst!=source:
		source=worst
		phase=0.0
	advance_trail(delta,at,clampf(0.9+rate*0.45,0.9,3.5) if source!="" else 0.0,swimming)

# 256 像素原画格内的胸、脸、双袖和双膝。四行朝向依次为正、左、背、右。
# 每行前五格来自常规图集，后六格为跑动、下蹲、腾跃、落地和结印图集。
const POSES := [
	[
		[Vector2(139,81),Vector2(139,37),Vector4(110,85,169,85),Vector4(120,184,158,184)],
		[Vector2(132,80),Vector2(131,38),Vector4(102,84,162,84),Vector4(118,163,136,180)],
		[Vector2(130,84),Vector2(130,38),Vector4(100,88,160,88),Vector4(116,171,136,176)],
		[Vector2(125,97),Vector2(128,49),Vector4(98,94,143,110),Vector4(91,182,162,166)],
		[Vector2(131,88),Vector2(130,42),Vector4(97,83,158,92),Vector4(107,181,151,179)],
		[Vector2(138,85),Vector2(138,44),Vector4(108,89,168,89),Vector4(123,185,149,157)],
		[Vector2(131,83),Vector2(130,43),Vector4(101,87,161,87),Vector4(113,175,136,177)],
		[Vector2(132,129),Vector2(132,91),Vector4(102,133,162,133),Vector4(86,189,180,194)],
		[Vector2(125,91),Vector2(130,49),Vector4(104,92,147,94),Vector4(108,184,143,151)],
		[Vector2(136,146),Vector2(129,125),Vector4(108,150,160,162),Vector4(73,202,192,195)],
		[Vector2(130,86),Vector2(131,40),Vector4(100,90,160,90),Vector4(106,182,153,181)],
	],
	[
		[Vector2(135,80),Vector2(127,39),Vector4(124,84,147,84),Vector4(128,173,144,180)],
		[Vector2(128,83),Vector2(111,40),Vector4(115,87,141,87),Vector4(109,181,154,179)],
		[Vector2(125,84),Vector2(111,39),Vector4(112,88,138,88),Vector4(108,182,154,177)],
		[Vector2(129,93),Vector2(105,52),Vector4(116,97,142,97),Vector4(82,182,174,182)],
		[Vector2(134,82),Vector2(116,39),Vector4(121,86,147,86),Vector4(101,182,151,181)],
		[Vector2(128,81),Vector2(103,40),Vector4(115,85,141,85),Vector4(103,150,162,180)],
		[Vector2(119,81),Vector2(100,39),Vector4(106,85,132,84),Vector4(95,182,154,167)],
		[Vector2(119,122),Vector2(95,86),Vector4(106,126,132,126),Vector4(79,184,189,186)],
		[Vector2(125,83),Vector2(113,43),Vector4(112,87,138,87),Vector4(84,139,146,184)],
		[Vector2(122,146),Vector2(83,121),Vector4(109,150,135,150),Vector4(94,198,192,192)],
		[Vector2(128,84),Vector2(122,39),Vector4(115,88,141,88),Vector4(124,180,141,187)],
	],
	[
		[Vector2(139,81),Vector2(139,39),Vector4(109,85,168,85),Vector4(118,184,161,184)],
		[Vector2(132,80),Vector2(131,38),Vector4(102,84,162,84),Vector4(118,179,139,187)],
		[Vector2(129,83),Vector2(126,39),Vector4(99,87,159,87),Vector4(119,178,135,188)],
		[Vector2(120,95),Vector2(129,46),Vector4(93,100,141,94),Vector4(75,186,164,174)],
		[Vector2(127,86),Vector2(129,41),Vector4(97,91,149,82),Vector4(105,182,151,182)],
		[Vector2(134,80),Vector2(131,34),Vector4(104,84,164,84),Vector4(117,163,147,179)],
		[Vector2(130,78),Vector2(130,31),Vector4(100,82,161,80),Vector4(114,165,143,172)],
		[Vector2(137,116),Vector2(131,79),Vector4(107,120,167,120),Vector4(86,184,182,185)],
		[Vector2(123,78),Vector2(122,33),Vector4(93,82,145,79),Vector4(117,180,159,144)],
		[Vector2(115,133),Vector2(125,104),Vector4(91,133,145,137),Vector4(60,191,167,198)],
		[Vector2(130,83),Vector2(131,35),Vector4(100,87,160,87),Vector4(106,182,155,185)],
	],
	[
		[Vector2(136,80),Vector2(149,36),Vector4(126,86,149,84),Vector4(127,177,142,180)],
		[Vector2(129,81),Vector2(149,39),Vector4(116,85,142,85),Vector4(103,177,154,182)],
		[Vector2(125,87),Vector2(140,40),Vector4(112,91,138,91),Vector4(98,175,152,182)],
		[Vector2(126,92),Vector2(137,47),Vector4(115,96,139,96),Vector4(75,182,162,178)],
		[Vector2(125,84),Vector2(132,36),Vector4(112,88,140,86),Vector4(102,181,150,182)],
		[Vector2(137,80),Vector2(155,34),Vector4(124,83,150,84),Vector4(101,179,161,146)],
		[Vector2(136,83),Vector2(151,38),Vector4(125,89,149,87),Vector4(101,164,163,181)],
		[Vector2(127,121),Vector2(160,84),Vector4(114,125,140,125),Vector4(76,192,178,180)],
		[Vector2(108,80),Vector2(121,37),Vector4(95,84,121,84),Vector4(94,177,146,134)],
		[Vector2(109,137),Vector2(155,116),Vector4(107,141,133,141),Vector4(64,185,154,192)],
		[Vector2(129,82),Vector2(134,38),Vector4(116,85,142,86),Vector4(108,182,130,184)],
	],
]

static func anchor(id: String, row: int, frame: int, extra: bool) -> Vector2:
	var right:=id.ends_with("_l") != (row in [2,3])
	var sign_x:=1.0 if right else -1.0
	var pose:Array=POSES[row][frame+(5 if extra else 0)]
	var point:Vector2=pose[0]
	match id:
		"torso": pass
		"pelvis": point.y+=28
		"groin": point.y+=48
		"hand_l","hand_r","leg_l","leg_r":
			var pair:Vector4=pose[2] if id.begins_with("hand") else pose[3]
			point=Vector2(pair.z,pair.w) if right else Vector2(pair.x,pair.y)
		"neck": point=point.lerp(pose[1],0.55)
		_:
			point=pose[1]
			if id.ends_with("_l") or id.ends_with("_r"): point.x+=sign_x*7
	return point*0.25-Vector2(32,52)

static func dressed_anchor(look:String,id:String,row:int,frame:int) -> Vector2:
	var joints:=LimbArt.layout(look,row,frame)
	if joints.joints.has(id): return Vector2(joints.joints[id])*64-Vector2(32,52)
	var part:=CharacterLibrary.parts(look)
	var pose:=LayeredActor.pose(part.costume,row,frame)
	var point:=Vector2(pose.collar)
	match id:
		"torso": point=point.lerp(pose.waist,0.52)
		"pelvis","groin": point=Vector2(pose.waist)+Vector2(0,18 if id=="pelvis" else 35)
		"neck": point.y-=3.0
		_:
			point.y-=21.0
			if id.ends_with("_l") or id.ends_with("_r"):
				point.x+=6.0 if id.ends_with("_l") != (row in [2,3]) else -6.0
	return point*(64.0/LayeredActor.RAW)-Vector2(32,52)

func draw_actor(canvas: CanvasItem, transform: Transform2D, row: int, frame: int, extra: bool, clock: float, cut: Dictionary = {}) -> void:
	var origin:=Vector2.ZERO
	for id in _body.parts:
		var part:Dictionary=_body.parts[id]
		if part.hp>=part.max_hp: continue
		var point:=dressed_anchor(canvas.attire,id,row,frame) if canvas is Player and not canvas.attire.is_empty() else anchor(id,row,frame,extra)
		if part.severed and not cut.is_empty(): point=Vector2(cut.joints[id])*64-Vector2(32,52)
		var cloth:bool=id in ["torso","pelvis","groin","hand_l","hand_r","leg_l","leg_r"]
		var extent:=Vector2(9,9) if cloth else Vector2(7,6)
		if id=="torso": extent=Vector2(15,12)
		var flip:float=-1 if id in ["leg_l","hand_r"] else 1
		canvas.draw_set_transform_matrix(transform*Transform2D(0,Vector2(flip,1),0,point))
		InjuryArt.draw_wound(canvas,_body,id,extent,cloth,clock,false)
		if id==last_hit: impact=transform*point
		if id==source:
			origin=transform*point
	canvas.draw_set_transform(Vector2.ZERO)
	if source=="" or _body.part_bleed_rate(source)<=0: return
	draw_falling_drop(canvas,origin)
