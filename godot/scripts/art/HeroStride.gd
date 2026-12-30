class_name HeroStride
extends RefCounted

## 竹影常服的行走骨架。坐标是 character.png 内 256 像素原画格的关节。
## 足底在支撑期反向平移同样的路程，摆动期由脚踝轨迹反求膝盖。
## 同一组关节供人物与斜向日影使用。没有碰撞体或独立动作时钟。
const SIZE:=Vector2(1536,1024)
const STEP:=64.0
const DARK:=Color("b9b6be")
const FAR:=Color("d6d4d5")
static var _cut:Dictionary={}
var _order:Array[String]=[]
var _bones:Array[Transform2D]=[]
var _tones:Array[Color]=[]
var _stance:=Transform2D.IDENTITY

static func _part(id:String,cell:Vector2,outline:Array) -> void:
	var points:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for i in range(0,outline.size(),2):
		var point:=Vector2(outline[i],outline[i+1])
		points.append(point)
		uv.append((cell*256+point)/SIZE)
	_cut[id]=[points,uv]

static func _prepare() -> void:
	if not _cut.is_empty(): return
	var side:=Vector2(1,3)
	_part("tunic",side,[110,64,123,51,132,43,144,48,152,63,148,88,149,115,116,115,112,96])
	_part("collar",side,[87,50,91,4,175,4,166,55,149,53,137,47,128,44,121,51])
	_part("skirt",side,[116,103,147,105,151,117,170,162,160,155,150,146,145,132,134,151,120,171,110,162,101,166,93,162,87,168,82,157,100,146])
	_part("tie",side,[144,106,149,109,154,155,148,165,145,158,138,160,144,141])
	_part("sleeve",side,[133,65,141,58,151,61,171,93,155,111,146,106,132,82])
	_part("arm",side,[154,106,165,95,202,113,196,130,181,126])
	_part("thigh",side,[144,141,160,151,177,184,170,202,153,209,144,205,127,178,130,158])
	_part("calf",side,[151,205,168,193,180,219,173,229,165,225])
	_part("boot",side,[165,223,174,221,178,215,202,209,203,219,175,240,165,237])
	for row in [0,2]:
		var source:=Vector2(0,row)
		var key:="f" if row==0 else "b"
		_part(key+"torso",source,[110,59,139,43,168,58,160,103,158,114,121,114,117,85])
		_part(key+"head",source,[109,42,112,1,168,1,168,44,149,52,151,62,133,64,127,51])
		_part(key+"coat",source,[121,102,159,102,174,173,165,168,143,183,134,177,117,178,102,175])
		_part(key+"sleeve",source,[112,57,121,62,117,104,110,114,93,108,91,91])
		_part(key+"fore",source,[99,104,111,108,107,129,105,135,96,135,97,123])
		_part(key+"hand",source,[96,128,107,129,111,149,103,154,93,147])
		_part(key+"trousers",source,[111,160,133,154,136,193,131,207,120,211,110,206,102,197])
		_part(key+"shin",source,[110,200,131,202,123,231,108,232])
		_part(key+"shoe",source,[109,225,123,226,125,245,94,245,97,232])

func _pose(part:String,origin:Vector2,target:Vector2,angle:float=0.0,scale:Vector2=Vector2.ONE,tone:Color=Color.WHITE) -> void:
	var transform:=Transform2D(angle,scale,0,target)
	transform.origin-=transform.basis_xform(origin)
	_order.append(part)
	_bones.append(transform)
	_tones.append(tone)

# 前半步压实地面。腾空段在两端匹配脚底速度，脚尖在离地后向下，再回勾。
static func foot(phase:float,pace:float) -> Vector2:
	var duty:=lerpf(0.395,0.335,pace)
	var swing:=clampf((phase-duty)/(1.-duty),0,1)
	var x:=STEP*(duty*0.5-phase+smoothstep(0,1,swing))
	var lift:=sin(swing*PI)*(3.4+pace*4.7)*(1.+0.26*sin(swing*TAU))
	return Vector2(x,-lift)

static func knee(hip:Vector2,ankle:Vector2) -> Vector2:
	const UPPER:=54.0
	const LOWER:=43.0
	var axis:=ankle-hip
	var distance:=clampf(axis.length(),UPPER-LOWER+0.01,UPPER+LOWER)
	var reach:=(distance*distance+UPPER*UPPER-LOWER*LOWER)/(2.*distance)
	var bend:=sqrt(maxf(0,UPPER*UPPER-reach*reach))
	var dir:=axis.normalized()
	return hip+dir*reach+dir.orthogonal()*bend

func _leg(time:float,hip:Vector2,pace:float,weight:float,far:bool) -> void:
	var p:=foot(time,pace)*4
	var ankle:=Vector2(134+(-6 if far else 4),222)+p*weight
	var joint:=knee(hip,ankle)
	var tone:=DARK if far else Color.WHITE
	var a:=Vector2(144,151)
	var b:=Vector2(158,197)
	var c:=Vector2(171,222)
	var shin:=(c-b).angle_to(ankle-joint)
	var lean:=(b-a).angle_to(joint-hip)
	var lift_off:=lerpf(0.395,0.335,pace)
	var swing:=smoothstep(lift_off,lift_off+0.11,time)*(1.-smoothstep(0.57,0.9,time))
	var toe:=weight*(swing*(0.51+0.54*pace)-0.12*smoothstep(0.84,0.94,time)*(1.-smoothstep(0.94,1.0,time)))
	_pose("boot",c,ankle,0.36+toe,Vector2.ONE,tone)
	_pose("calf",b,joint,shin,Vector2(1.05,(joint.distance_to(ankle)+3.)/(c-b).length()),tone)
	_pose("thigh",a,hip,lean,Vector2(1.03,(hip.distance_to(joint)+2.)/(b-a).length()),tone)

func _arm(time:float,shoulder:Vector2,pace:float,weight:float,far:bool) -> void:
	var pump:=cos((time-0.03)*TAU)
	var tone:=FAR if far else Color.WHITE
	var bend:=lerpf(0.1,0.83+pace*0.52,weight)
	var angle:=1.47+pump*weight*(0.57+0.21*pace)+bend*0.38
	var fore:=angle-bend+weight*0.16*sin(time*TAU)
	var a:=Vector2(143,69)
	var b:=Vector2(158,99)
	var elbow:=shoulder+Vector2.from_angle(angle)*35.0
	_pose("arm",b,elbow,fore-Vector2(29,17).angle(),Vector2.ONE,tone)
	_pose("sleeve",a,shoulder,angle-(b-a).angle(),Vector2(1,1.06),tone)

func _side(time:float,row:int,pace:float,weight:float) -> void:
	var phase:=time*TAU
	var other:=fposmod(time+0.5,1.)
	var shift:=Vector2(sin(phase*2.)*1.4,cos(phase*2.)*3.3-pace*3.5)*weight
	var hip:=Vector2(134,143)+shift
	var belt:=hip-Vector2(3,35)
	var lean:=weight*(pace*0.13+sin(phase*2.)*0.024)
	var neck:=belt+Vector2(7,-61).rotated(lean)
	var shoulder:=belt+Vector2(3,-40).rotated(lean)
	_arm(other,shoulder-Vector2(5,0),pace,weight,true)
	_leg(other,hip-Vector2(4,2),pace,weight,true)
	_leg(time,hip+Vector2(2,0),pace,weight,false)
	_pose("tunic",Vector2(131,108),belt,lean)
	_pose("skirt",Vector2(131,108),belt,0.045+weight*(sin(phase-0.53)*0.1+pace*0.158))
	_pose("tie",Vector2(146,108),belt+Vector2(15,0),0.03+weight*(sin(phase*2.-1.4)*0.16+pace*0.12))
	_pose("collar",Vector2(138,47),neck,lean*0.37)
	_arm(time,shoulder+Vector2(7,0),pace,weight,false)
	var size:=Vector2(-0.25 if row==1 else 0.25,0.25)
	_stance=Transform2D(0,size,0,Vector2(0,8)-Vector2(134,239)*size)

func _facing_leg(key:String,body:Vector2,side:int,t:float,facing:float,pace:float,weight:float) -> void:
	var step:=foot(t,pace)*weight
	var depth:=step.x*facing
	var tone:=Color.WHITE.lerp(FAR,smoothstep(-1.,10.,-depth))
	var leg:=body+Vector2(side*(14.0+sin(t*TAU)*1.9*weight),52.)
	var knee_at:=Vector2(139+side*(18.0-0.18*depth),204+0.38*(body.y-110.)+step.y*1.05+0.36*depth)
	var ankle:=Vector2(139+side*(22.+0.16*depth),228.+step.y*2.1+depth*0.86)
	var scale_x:=float(-side)
	var lift:=-step.y*0.033
	_pose(key+"shoe",Vector2(116,228),ankle,-side*lift,Vector2(scale_x,1.0-lift*0.4),tone)
	var below:=Vector2(side*4,24)
	var above:=Vector2(side*4,42)
	_pose(key+"shin",Vector2(120,204),knee_at,below.angle_to(ankle-knee_at),Vector2(scale_x,knee_at.distance_to(ankle)/below.length()),tone)
	_pose(key+"trousers",Vector2(125,162),leg,above.angle_to(knee_at-leg),Vector2(scale_x,leg.distance_to(knee_at)/above.length()),tone)

func _facing_arm(key:String,body:Vector2,side:int,phase:float,facing:float,pace:float,weight:float) -> void:
	# 手与对侧脚一起向前，腕部独立旋转。肘部向内收时拳头仍保持体积。
	var swing:=side*cos(phase-0.17)*facing*weight
	var forward:=weight*0.5+swing*0.5
	var reach:=weight*0.5+facing*swing*0.5
	var bend:=reach*(0.57+0.35*pace)
	var tone:=Color.WHITE.lerp(FAR,smoothstep(0.1,1.0,-swing))
	var scale_x:=float(-side)
	var shoulder:=body+Vector2(side*(24.-1.3*forward),-43.-2.4*reach)
	var angle:=-side*0.11*(0.19+forward)
	var length:=1.0-0.12*absf(swing)-0.05*pace*reach
	var elbow:=shoulder+Vector2(side*10.,41.*length).rotated(angle)
	var angle_fore:=side*(bend-0.08*weight+0.065*sin(phase-0.7)*weight)
	var fore_scale:=1.0-0.28*reach
	var wrist:=elbow+Vector2(side*2.,23.*fore_scale).rotated(angle_fore)
	_pose(key+"hand",Vector2(102,131),wrist,angle_fore*0.83,Vector2(scale_x*(1.+0.045*swing),1.0-0.11*reach),tone)
	_pose(key+"fore",Vector2(104,108),elbow,angle_fore,Vector2(scale_x,fore_scale),tone)
	_pose(key+"sleeve",Vector2(114,67),shoulder,angle,Vector2(scale_x,length),tone)

func _vertical(time:float,row:int,pace:float,weight:float) -> void:
	var phase:=time*TAU
	var key:="f" if row==0 else "b"
	var center:=Vector2(139,110)
	var body:=center+Vector2(2.8*sin(phase),3.8*cos(phase*2.)-pace*4.)*weight
	var facing:=1.0 if row==0 else -1.0
	for side:int in [-1,1]:
		var t:=fposmod(time+(0.5 if side==1 else 0.),1.)
		_facing_leg(key,body,side,t,facing,pace,weight)
	if row==2:
		for side:int in [-1,1]: _facing_arm(key,body,side,phase,facing,pace,weight)
	_pose(key+"torso",center,body,0.023*sin(phase)*weight)
	_pose(key+"coat",center,body,0.065*sin(phase-0.83)*weight)
	_pose(key+"head",Vector2(139,49),body-Vector2(0,61),0.021*sin(phase+0.2)*weight)
	if row==0:
		for side:int in [-1,1]: _facing_arm(key,body,side,phase,facing,pace,weight)
	_stance=Transform2D(0,Vector2.ONE*0.25,0,Vector2(0,8)-Vector2(139,242)*0.25)

func prepare(distance:float,row:int,pace:float,weight:float) -> void:
	_prepare()
	_order.clear()
	_bones.clear()
	_tones.clear()
	var phase:=fposmod(distance,STEP)/STEP
	if row in [1,3]: _side(phase,row,pace,weight)
	else: _vertical(phase,row,pace,weight)

func draw(c:CanvasItem,projection:Transform2D=Transform2D.IDENTITY,ink:Color=Color.WHITE) -> void:
	var root:=projection*_stance
	for i in _order.size():
		var part:Array=_cut[_order[i]]
		c.draw_set_transform_matrix(root*_bones[i])
		c.draw_polygon(part[0],PackedColorArray([_tones[i]*ink]),part[1],PaintedArt.HERO)
	c.draw_set_transform(Vector2.ZERO)
