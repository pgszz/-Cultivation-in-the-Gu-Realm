class_name CostumeStride
extends HeroStride

## 分层外观以已经穿好的 160px 单格为材质。手套、鞋、衣摆、发饰及挂件均来自本人。
## 侧向从跨步格取分离的前后肢。正背从双脚分开的站姿取样，避免原跨步格两腿重叠。
const LONG:=[3,6,8]
const SHORT:=[1,2,4,7,9]
const UNIT:=0.4
const MID:=Vector2(84,80)
const SHIN:=Vector2(104,130)
const ANKLE:=Vector2(112,142)
const THIGH:=Vector2(91,109)
const PALM:=Vector2(100,73)
const SKIRTS:={
	1:[16,127,48,124,63,119,73,125,86,108,99,113,104,122,121,124],
	2:[16,136,42,119,55,112,74,109,74,130,90,108,109,116,115,118],
	4:[31,125,46,111,66,105,96,105,103,113,113,113,120,118],
	7:[31,118,45,113,53,117,70,113,81,124,90,109,96,125,111,115,122,113],
	9:[21,129,45,113,54,112,74,124,93,107,95,119,111,115,124,117]
}
var sheet:Texture2D
var suit:=-1
var _panels:Dictionary={}

static func supports(id:int) -> bool:
	return id in LONG or id in SHORT

func dress(id:int,texture:Texture2D) -> void:
	sheet=texture
	if id==suit: return
	suit=id
	_panels.clear()
	if suit in LONG:
		var rim:=140 if suit==3 else 145
		var wrist:=Vector2(90,76) if suit==3 else Vector2(92,77)
		_panel("slipper",[94,137,104,131,112,138,124,137,124,143,105,153,101,146])
		_panel("lace",[80,86,88,77,90,81,100,103,126,123,109,130,99,rim-5,83,rim+1,60,rim+1,44,rim-6,29,126,4,128,1,87,34,78])
		_panel("shawl",[1,0,149,0,149,64,100,64,88,72,91,84,82,93,70,95,51,91,22,100,1,90])
		_panel("wrist",[wrist.x-4,wrist.y+2,wrist.x,wrist.y-5,115,79,114,95,95,85])
	else:
		# 袖口取在前臂交界处，运动时压入上臂数像素，保留盔甲与披肩。
		_panel("chest",[20,0,144,0,143,65,105,67,98,78,94,82,93,87,67,86,70,79,53,74,20,70])
		# 原格后手收在左腰外侧。衣摆沿披风上缘裁切，不让手套随衣摆再画一次。
		var hem:Array=[16,110,45,98,60,95,67,88,69,76,94,76,98,92,121,109]
		var rim:Array=SKIRTS[suit]
		for i in range(rim.size()-2,-1,-2): hem.append_array([rim[i],rim[i+1]])
		_panel("coat",hem)
		_panel("arm",[96,76,104,68,114,73,127,81,125,95,111,88,102,81])
		_panel("behind",[46,82,54,71,65,77,58,96,41,97])
		_panel("leg",[83,114,90,102,101,106,112,118,114,125,107,136,99,134,91,129,80,123])
		_panel("wrap",[99,132,108,125,119,143,110,147])
		_panel("sole",[105,142,122,137,131,133,132,142,113,154,106,152])
	# 正背的头部与帽饰一直连在肩线上。前后两片压边，转身时不露出接缝。
	var split:=94 if suit in LONG else 90
	var rim_y:=(146 if suit==3 else 147) if suit in LONG else 120
	_panel("upper",[0,0,160,0,160,split,0,split])
	_panel("lower",[0,split-2,160,split-2,160,rim_y,0,rim_y])
	var mid:=80 if suit in LONG else 83
	if suit==1 or suit==4 or suit==9 or suit==7: mid=86
	for side:int in [-1,1]:
		var edge:=mid+side*39
		# 长裙的鞋收在裙摆下方，不能把两片裙边分别裁给左右脚。
		if suit in LONG:
			_panel("front"+str(side),[80,145,80+side*8,145,80+side*10,153,80,153])
			_panel("back"+str(side),[80,146,80+side*12,146,80+side*12,156,80,156])
		else:
			_panel("front"+str(side),[mid,rim_y-4,edge,rim_y-4,edge,160,mid,160])
			_panel("back"+str(side),[81,rim_y-4,81+side*39,rim_y-4,81+side*39,160,81,160])

func _panel(id:String,coords:Array) -> void:
	var points:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for i in range(0,coords.size(),2):
		var p:=Vector2(coords[i],coords[i+1])
		points.append(p)
		uv.append(p/LayeredActor.CELL)
	_panels[id]=[points,uv]

func _trouser(time:float,hip:Vector2,pace:float,weight:float,far:bool) -> void:
	var motion:=foot(time,pace)*weight/UNIT
	var ankle:=Vector2(84+(-4 if far else 3),143)+motion
	var bend:=knee(hip*1.87,ankle*1.87)/1.87
	var tone:=DARK if far else Color.WHITE
	var knee_rot:=(SHIN-THIGH).angle_to(bend-hip)
	var shin_rot:=(ANKLE-SHIN).angle_to(ankle-bend)
	var toe:=smoothstep(0.32,0.48,time)*(1.-smoothstep(0.54,0.91,time))*(0.48+0.42*pace)*weight
	_pose("sole",ANKLE,ankle,0.51+toe,Vector2.ONE,tone)
	_pose("wrap",SHIN,bend,shin_rot,Vector2(1.06,(ankle.distance_to(bend)+2.)/(ANKLE-SHIN).length()),tone)
	_pose("leg",THIGH,hip,knee_rot,Vector2(1.09,(hip.distance_to(bend)+3.)/(SHIN-THIGH).length()),tone)

func _slipper(time:float,pace:float,weight:float,far:bool) -> void:
	var motion:=foot(time,pace)*weight/UNIT
	var ankle:=Vector2(80+(-3. if far else 2.),142)+Vector2(motion.x*0.90,motion.y*0.58)
	_pose("slipper",Vector2(106,143),ankle,0.43+sin(time*TAU-1.)*0.17*weight,Vector2.ONE,DARK if far else Color.WHITE)

func _side(time:float,row:int,pace:float,weight:float) -> void:
	var phase:=time*TAU
	var other:=fposmod(time+0.5,1.)
	var shift:=Vector2(0.71*sin(phase*2.),cos(phase*2.)*2.0-pace*1.75)*weight
	var lean:=weight*(pace*0.088+sin(phase*2.)*0.019)
	if suit in LONG:
		_slipper(other,pace,weight,true)
		_slipper(time,pace,weight,false)
		var waist:=Vector2(79,80)
		var swing:=cos(phase*2.-0.69)*weight
		var drape:=0.92+weight*(0.05+0.07*swing)
		_pose("lace",waist,waist+shift*0.45,0.046*sin(phase*2.-1.54)*weight,Vector2(drape,1.+0.015*swing))
		_pose("shawl",waist,waist+shift*0.53,lean*0.53)
		_pose("wrist",Vector2(91,77),Vector2(91,77)+shift*0.53,weight*(0.21+0.40*cos(phase)))
	else:
		var hip:=Vector2(84,97)+shift
		var swing:=cos(phase-0.18)*weight
		_pose("behind",Vector2(58,75),Vector2(58,75)+shift,-0.1+0.68*swing,Vector2.ONE,FAR)
		_trouser(other,hip-Vector2(3,1),pace,weight,true)
		_trouser(time,hip+Vector2(3,0),pace,weight,false)
		_pose("coat",MID,MID+shift,weight*(0.036*pace+0.071*sin(phase-0.42)))
		_pose("chest",MID,MID+shift,lean)
		_pose("arm",PALM,MID+shift+(PALM-MID).rotated(lean),lean+0.68-0.44*weight-0.82*swing)
	var size:=Vector2(-UNIT if row==1 else UNIT,UNIT)
	_stance=Transform2D(0,size,0,Vector2(0,8)-Vector2(80 if suit in LONG else 84,151)*size)

func _vertical(time:float,row:int,pace:float,weight:float) -> void:
	var phase:=time*TAU
	var shift:=Vector2(2.1*sin(phase),cos(phase*2.)*1.87-pace*1.66)*weight
	var long_robe:=suit in LONG
	var seam:=94. if long_robe else 90.
	var waist:=Vector2(80,seam)
	var turn:=sin(phase-0.12)*0.024*weight
	for side:int in [-1,1]:
		var t:=fposmod(time+(0.5 if side==1 else 0.),1.)
		var travel:=foot(t,pace)*weight
		var depth:=travel.x*(1. if row==0 else -1.)
		var knee_pos:=Vector2(80+side*(7 if long_robe else 13),144 if long_robe else 120)
		var knee_to:=knee_pos+shift*0.54+Vector2(sin(t*TAU)*1.5,travel.y*0.35+depth*(0.12 if long_robe else 0.21))*weight
		var stride:=clampf(1.+(travel.y*1.1+depth*0.62)/(14 if long_robe else 31),0.64,1.19)
		var tone:=Color.WHITE.lerp(FAR,smoothstep(1.,12.,-depth))
		_pose(("front" if row==0 else "back")+str(side),knee_pos,knee_to,-side*0.019*travel.y,Vector2(1.+depth*0.003,stride),tone)
	_pose("lower",waist,waist+shift*0.72,turn*1.4,Vector2(1.+0.014*weight*sin(phase*2.),1.))
	_pose("upper",waist,waist+shift,turn)
	_stance=Transform2D(0,Vector2.ONE*UNIT,0,Vector2(0,8)-Vector2(83 if row==2 or long_robe else 87,154)*UNIT)

func draw(c:CanvasItem,projection:Transform2D=Transform2D.IDENTITY,ink:Color=Color.WHITE) -> void:
	var origin:=projection*_stance
	for i in _order.size():
		var part:Array=_panels[_order[i]]
		c.draw_set_transform_matrix(origin*_bones[i])
		c.draw_polygon(part[0],PackedColorArray([_tones[i]*ink]),part[1],sheet)
	c.draw_set_transform(Vector2.ZERO)
