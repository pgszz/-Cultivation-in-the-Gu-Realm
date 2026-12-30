class_name StreetWorkshop
extends RefCounted

## 只在真实工位绘制。道具来自随身饰物、物品原画和角色自己的衣料。
## 所有手势都返回两个手掌位置，不改库存、订单和计时。
const TRAVEL:=preload("res://assets/character_library/travel.png")
const BITS:=preload("res://assets/character_library/trinkets.png")
const FLAX:=preload("res://assets/character_library/ornaments.png")
const DARK:=Color("42271b")
const INK:=Color("352927")
const RIM:=Color("d59f55")
const PALE:=Color("ffdea2")
const IRON:=Color("354454")
const SILVER:=Color("cddcda")
const POT:=Rect2(819,419,187,221)
const WICKER:=Rect2(770,803,237,241)
const HERB:=Rect2(485,327,242,165)
const FEATHER:=Rect2(116,312,259,216)
const PEARL:=Rect2(517,730,39,34)
const GRIP:=Rect2(471,788,98,58)
const HIDE:=Rect2(455,809,175,152)
const CLOTH:=Rect2(474,107,92,85)
const CEDAR:=Rect2(852,940,58,52)
const CRAFTS:={
	"编篓":["篾匠","学徒","鱼篓匠"],
	"扎灯":["扎灯师","卖灯人"],
	"笔墨":["绘样师","校书人","抄书人","拓印人","画帆人","彩绘师","髹漆匠","嵌螺人","雕版师","刻花匠"],
	"制伞":["制伞匠","描伞人"],
	"草木":["采药女","药圃看守","采雪药人","配香人","走方郎中","卖花人","煨药人"],
	"锤錾":["凿石师","银匠","铜器匠"],
	"磨制":["砺刀师","磨石人","磨珠人","琉璃师"],
	"针线":["漂布人","染绸人","毡匠","剪绒人","纺棉人","裁衣人","皮匠","鞍匠","鞣皮学徒","驯马人"],
	"网绳":["织网人","补网师","修井匠"],
	"陶器":["烧陶人","酿酒人","汲水人","挤奶人"],
	"木工":["船匠","扁担匠"],
	"挑拣":["拾贝人","拾羽人","赶海人","晒鱼人","采珠人","挑砂人","山货客"]
}
static var _kind:Dictionary={}

static func kind(job:String) -> String:
	if _kind.is_empty():
		for name:String in CRAFTS:
			for craft:String in CRAFTS[name]: _kind[craft]=name
	return _kind.get(job,"")

static func pace(job:String) -> float:
	match kind(job):
		"笔墨": return 2.56
		"陶器": return 2.06
		"扎灯","制伞": return 2.87
		"锤錾": return 4.21 if job=="凿石师" else 3.17
		"针线": return 3.81 if job=="裁衣人" else 2.38
		"磨制": return 4.57 if job=="砺刀师" else 2.76
		"网绳": return 2.67
		"草木","挑拣": return 2.28
		"木工": return 3.36
	return 3.6

static func _art(p:WorldPerson,at:Vector2,size:Vector2,sheet:Texture2D,src:Rect2,tone:Color=Color.WHITE) -> void:
	p.draw_texture_rect_region(sheet,Rect2(at-size*0.5,size),src,tone)

static func _item(p:WorldPerson,key:String,at:Vector2,size:float) -> void:
	var extent:=Vector2.ONE*size
	p.draw_texture_rect(ItemArt.texture(key),Rect2(at-extent/2,extent),false)

static func _wood(p:WorldPerson,a:Vector2,b:Vector2,width:float) -> void:
	var edge:=(b-a).orthogonal().normalized()*width*0.5
	var shape:=PackedVector2Array([a+edge,b+edge,b-edge,a-edge])
	var start:=CEDAR.position
	var stop:=CEDAR.end
	var coords:=PackedVector2Array([start,Vector2(start.x,stop.y),stop,Vector2(stop.x,start.y)])
	var uv:=Transform2D(0,Vector2.ONE/TRAVEL.get_size(),0,Vector2.ZERO)
	p.draw_colored_polygon(shape,Color.WHITE,uv*coords,TRAVEL)
	StreetGesture.thread(p,a+edge,b+edge,PALE,0.43)
	StreetGesture.thread(p,a-edge,b-edge,DARK,0.68)

static func _sprig(p:WorldPerson,tip:Vector2,root:Vector2,tone:Color) -> void:
	StreetGesture.thread(p,root,tip,Color("bac671"),0.62)
	var normal:=(tip-root).normalized().orthogonal()
	for i in 4:
		var sign_x:=1. if i%2==0 else -1.
		var at:=root.lerp(tip,0.42+i*0.14)
		var end:=at+normal*sign_x*(2.8-0.23*i)+Vector2(0,-1.9)
		var mid:=at.lerp(end,0.56)
		p.draw_colored_polygon(PackedVector2Array([at,mid+Vector2(1,0),end,mid-Vector2(1,0)]),tone.lightened(0.06*i))
		StreetGesture.thread(p,at,end,Color("d5db78"),0.32)

static func _herbs(p:WorldPerson,base:Vector2,job:String,phase:float) -> Array[Vector2]:
	var left:=base+Vector2(-4.7,-1.3)
	var right:=base+Vector2(2.4+2.1*sin(phase),-1.3-3.3*maxf(cos(phase),0))
	if job in ["走方郎中","煨药人"]:
		_art(p,left+Vector2(2,2),Vector2(10.8,11.5),BITS,POT)
		if job=="煨药人":
			right=base+Vector2(2.0+sin(phase)*2.0,-5.4+cos(phase))
			_wood(p,left+Vector2(1,-1),right+Vector2(1.4,-1.4),0.8)
			return [left,right]
	elif job=="配香人":
		_art(p,left+Vector2(2,3),Vector2(10.6,12.0),TRAVEL,Rect2(1154,691,251,385))
	elif job=="卖花人":
		var stem:=base+Vector2(-1.3,2.0)
		for k in [-1,0,1]:
			var petal:=stem+Vector2(k*4.1,-7.6+1.5*absi(k)+0.4*cos(phase+k))
			_sprig(p,petal,stem,Color("647f36"))
			if k==0: _art(p,petal,Vector2(9,7),TRAVEL,Rect2(19,402,343,237))
			else: _art(p,petal,Vector2(6.5,5.3),BITS,Rect2(379,18,283,228))
		right=stem+Vector2(2.1+1.1*sin(phase),-1.35)
		return [stem-Vector2(1.7,0),right]
	else:
		_art(p,left+Vector2(1.3,2.3),Vector2(11.7,11.7),BITS,WICKER)
		_art(p,left+Vector2(0.5,-2.8),Vector2(8.2,5.6),BITS,HERB)
	if job in ["配香人","采雪药人"]:
		_item(p,"moon_petals",right+Vector2(1,-2.8),10.8)
	else:
		for k in [-1,1]: _sprig(p,right+Vector2(k*2.3,-6.3+0.2*k),right+Vector2(0,1.6),Color("628946"))
	return [left,right]

static func _ink(p:WorldPerson,base:Vector2,job:String,phase:float) -> Array[Vector2]:
	var left:=base+Vector2(-5.6,-1.2)
	var right:=base+Vector2(1.6+2.34*sin(phase),-3.45+cos(phase*2)*0.63)
	var carved:bool=job in ["雕版师","刻花匠","嵌螺人","髹漆匠"]
	_wood(p,base+Vector2(-8.1,1),base+Vector2(8.1,1),8.5)
	if carved:
		if job in ["髹漆匠","嵌螺人"]:
			p.draw_rect(Rect2(base-Vector2(7.6,3.7),Vector2(15.2,8.0)),Color("602c24"))
			p.draw_arc(base,2.95,-1.82,1.64,14,Color("eadfbe"),0.85,p.scale.x<2.0)
		else:
			_art(p,base,Vector2(7.8,6.5),BITS,Rect2(388,26,272,214),Color("efd5b9"))
	else:
		# 宣纸包着两根轴，纸面由腰囊的无绣纹部分取细纹。
		_art(p,base+Vector2(0,0.18),Vector2(15.9,7.95),FLAX,GRIP,Color(1.46,1.57,1.55))
		p.draw_rect(Rect2(base+Vector2(-7.8,-3.65),Vector2(15.6,7.71)),Color("fbe9c7af"))
		for k in [-1,1]:
			_wood(p,base+Vector2(7.6*k,-4.5),base+Vector2(7.6*k,4.9),0.81)
		if job=="彩绘师":
			p.draw_arc(base+Vector2(-0.9,0.1),2.16,0,TAU,16,Color("a64324"),0.66,p.scale.x<2.0)
			StreetGesture.threads(p,PackedVector2Array([base+Vector2(1,0.1),base+Vector2(4,-1.9),base+Vector2(4,1.9),base+Vector2(1,0.1)]),Color("ad542f"),0.59)
			p.draw_circle(base+Vector2(-1.74,-0.44),0.51,INK,true,-1,true)
			right=base+Vector2(0.78+1.78*pow(absf(sin(phase)),3),-4.3+0.56*cos(phase))
		elif job in ["画帆人","绘样师"]:
			for k in 2:
				var a:=base+Vector2(-3+k*3,1-k)
				StreetGesture.threads(p,PackedVector2Array([a-Vector2(2.3,1.2),a,a+Vector2(1.8,-1.7)]),Color("344958"),0.57)
		else:
			for x in 5:
				for y in 3:
					var mark:=base+Vector2(-4.9+2.0*x,-2.18+y*1.67)
					StreetGesture.thread(p,mark,mark+Vector2(1.1,0.3 if (x+y)%2==0 else -0.22),Color("68503e"),0.42)
			p.draw_rect(Rect2(base+Vector2(4.4,1.3),Vector2(1.14,1.32)),Color("9c3120"))
	var nib:=right+Vector2(-2.15,3.94)
	var cap:=right+Vector2(3.6,-5.95)
	_wood(p,nib.lerp(cap,0.21),cap,0.81)
	StreetGesture.thread(p,nib,nib.lerp(cap,0.24),SILVER if carved else INK,0.98)
	return [left,right]

static func _umbrella(p:WorldPerson,base:Vector2,job:String,phase:float) -> Array[Vector2]:
	var top:=base-Vector2(0,5.55)
	var painted:=job=="描伞人"
	_wood(p,base+Vector2(0,7),top-Vector2(0,1.6),0.93)
	var last:=base+Vector2(-11.5,0.4)
	for i in range(1,9):
		var a:=PI*i/8.
		var next:=base+Vector2(-11.5*cos(a),0.4+sin(a)*2.65)
		var tone:=Color("628c99") if painted else Color("edc78b")
		var panel:=PackedVector2Array([last,top,next])
		p.draw_polygon(panel,PackedColorArray([tone.darkened(0.18),tone.lightened(0.34),tone.lightened((i%2)*0.12)]))
		if p.scale.x>=2.:
			var coords:=PackedVector2Array([Vector2(484,788),Vector2(529,838),Vector2(558,788)])
			p.draw_colored_polygon(panel,Color(1.,1.,1.,0.26),Transform2D(0,Vector2.ONE/FLAX.get_size(),0,Vector2.ZERO)*coords,FLAX)
		StreetGesture.thread(p,last,next,DARK,0.54)
		StreetGesture.thread(p,last,top,PALE,0.54)
		last=next
	StreetGesture.thread(p,last,top,PALE,0.54)
	if painted: _art(p,base+Vector2(-3.1,0),Vector2(6.9,4.5),TRAVEL,Rect2(19,402,343,237))
	var right:=base+Vector2(3.0+sin(phase)*2.6,-1.6+cos(phase)*0.84)
	if painted: _wood(p,right+Vector2(-2,2.3),right+Vector2(4,-4),0.76)
	return [base+Vector2(-4.3,1.4),right]

static func _hammer(p:WorldPerson,base:Vector2,job:String,phase:float) -> Array[Vector2]:
	var lift:=pow(0.5+cos(phase)*0.5,0.73)
	var left:=base+Vector2(-4.7,-0.75)
	var right:=base+Vector2(4.8+lift*1.65,-1.6-lift*5.4)
	_wood(p,base+Vector2(-8.4,2.55),base+Vector2(8.4,2.55),4.5)
	if job=="凿石师":
		_item(p,"rubble",base+Vector2(-1.5,-0.83),12.3)
		StreetGesture.thread(p,base+Vector2(-1,-1),left+Vector2(-1,-2.2),SILVER,1.22)
	elif job=="铜器匠":
		_art(p,base+Vector2(-2.4,-1.2),Vector2(5.0,6.2),BITS,Rect2(1180,385,151,194))
	else:
		p.draw_arc(base+Vector2(-1.9,-1.25),2.4,0,TAU,16,SILVER,0.97,p.scale.x<2.0)
	var head:=right-Vector2(4.85,4.5*lift+0.35)
	var edge:=(head-right).normalized().orthogonal()
	_wood(p,right.lerp(head,-0.61),head,1.25)
	var width:=1.94 if job=="凿石师" else 1.35
	var across:=edge.orthogonal()*width
	var block:=PackedVector2Array([head+edge*2.8+across,head-edge*2.7+across,head-edge*2.7-across,head+edge*2.8-across])
	p.draw_polygon(block,PackedColorArray([IRON,Color("738284"),Color("49585c"),Color("232d35")]))
	if p.scale.x>=2.:
		var grain:=PackedVector2Array([Vector2(872,937),Vector2(872,991),Vector2(911,991),Vector2(911,937)])
		p.draw_colored_polygon(block,Color(0.53,0.77,0.93,0.32),Transform2D(0,Vector2.ONE/TRAVEL.get_size(),0,Vector2.ZERO)*grain,TRAVEL)
	StreetGesture.thread(p,head+edge*2.7,head-edge*2.7,Color("799396"),width)
	StreetGesture.thread(p,head+edge*2.4-across,head+edge*2.4+across,SILVER,0.68)
	return [left,right]

static func _polish(p:WorldPerson,base:Vector2,job:String,phase:float) -> Array[Vector2]:
	var left:=base+Vector2(-5,-1)
	var right:=base+Vector2(2.9+sin(phase)*2.05,-1.8+cos(phase)*1.31)
	match job:
		"磨珠人","琉璃师":
			var center:=base+Vector2(sin(phase)*0.43,-1.1)
			var glass:=job=="琉璃师"
			if glass:
				_art(p,center,Vector2(10.5,10.5),TRAVEL,Rect2(860,467,84,93))
			else:
				_art(p,center,Vector2(8,8),BITS,PEARL)
			StreetGesture.curve(p,center,4.25 if glass else 3.36,phase,phase+1.55,Color("ffffe2"),0.44)
			left=center+Vector2(-3.7,1.5)
			right=center+Vector2(3.65,1.3-2.54*sin(phase))
		"砺刀师":
			_item(p,"rubble",base+Vector2(0,2.6),13.5)
			right.x+=1.72
			_wood(p,right,right+Vector2(2.7,-1.1),1.38)
			var tip:=right+Vector2(-10,2.3)
			p.draw_colored_polygon(PackedVector2Array([right,tip,tip+Vector2(2,1.7),right+Vector2(0,2.2)]),Color("75858d"))
			StreetGesture.thread(p,right+Vector2(0,2.2),tip+Vector2(1.1,1.35),SILVER,0.71)
		_:
			_item(p,"jade",base,17.4)
			_art(p,right+Vector2(-1,0.74),Vector2(5,4),FLAX,GRIP)
	return [left,right]

static func _sew(p:WorldPerson,base:Vector2,job:String,phase:float) -> Array[Vector2]:
	var leather:bool=job in ["皮匠","鞍匠","鞣皮学徒"]
	var fur:bool=job in ["剪绒人","毡匠","纺棉人"]
	var sewing:bool=job in ["裁衣人","鞣皮学徒","鞍匠","纺棉人"]
	var left:=base+Vector2(-5.4,-1.9+0.46*cos(phase))
	var right:=base+Vector2(5.4+sin(phase)*1.37,-1.3+sin(phase)*1.4)
	if job=="驯马人":
		_art(p,base+Vector2(-1,1.5),Vector2(14.2,11.8),TRAVEL,Rect2(1128,166,258,104))
		right.x-=3.6+sin(phase)*2.72
		_wood(p,right+Vector2(-3.3,0),right+Vector2(3.3,0),1.75)
		for i in 6:
			var a:=right+Vector2(i-2.5,0)
			StreetGesture.thread(p,a,a+Vector2(0.27,2),PALE,0.42)
		return [left,right]
	var source:Rect2=HIDE if leather else (Rect2(1138,157,253,103) if fur else CLOTH)
	var tone:=Color.WHITE
	match job:
		"漂布人": tone=Color(2.0,2.3,2.0)
		"染绸人": tone=Color(2.5,1.4,1.9)
		"剪绒人","纺棉人": tone=Color(1.35,1.73,2.02)
		"鞍匠": tone=Color("c68c6c")
	var hem:=5.8+0.67*cos(phase)
	var shape:=PackedVector2Array([left-Vector2(0.82,0),base+Vector2(0,-0.87),right+Vector2(1.3,-0.76),
		base+Vector2(7.44,hem),base+Vector2(3.64,hem-0.55),base+Vector2(-1.4,hem+0.66),base+Vector2(-7.1,hem-1.02)])
	var coords:=PackedVector2Array([Vector2.ZERO,Vector2(0.5,0.03),Vector2.RIGHT,Vector2.ONE,Vector2(0.74,0.92),Vector2(0.45,1),Vector2.DOWN])
	var uv:=Transform2D(0,source.size/TRAVEL.get_size(),0,source.position/TRAVEL.get_size())
	p.draw_colored_polygon(shape,tone,uv*coords,TRAVEL)
	StreetGesture.threads(p,shape,Color("f6d198"),0.52)
	if job in ["漂布人","染绸人","裁衣人"]:
		StreetGesture.thread(p,shape[3]-Vector2(0,1.2),shape[6]-Vector2(0,1.2),Color("f5d99f"),0.63)
		if job=="染绸人": _art(p,base+Vector2(1.9,2.16),Vector2(5.9,4.9),TRAVEL,Rect2(20,406,343,231))
	if sewing:
		right=base+Vector2(2.75+sin(phase)*2.1,-2.3-2.9*maxf(0,cos(phase)))
		StreetGesture.threads(p,PackedVector2Array([base+Vector2(-1,1),right,right+Vector2(2.88,-1.2),right+Vector2(4.4,1.24)]),PALE,0.36)
		StreetGesture.thread(p,right-Vector2(1,0),right+Vector2(1,-2.8),SILVER,0.58)
	if job=="剪绒人":
		right=base+Vector2(4.65+sin(phase),-2)
		for d in [-1,1]:
			var ray:=Vector2(1,d*(0.21+cos(phase)*0.13))
			StreetGesture.thread(p,right-ray*5.45,right+ray*1.65,SILVER,0.75)
			p.draw_arc(right+ray*2.43,1.08,0,TAU,12,RIM,0.58,p.scale.x<2.0)
	return [left,right]

static func _net(p:WorldPerson,base:Vector2,job:String,phase:float) -> Array[Vector2]:
	var left:=base+Vector2(-6,-2.42)
	var right:=base+Vector2(5+sin(phase)*1.92,-3.16+1.65*cos(phase))
	if job=="修井匠":
		for i in 4:
			p.draw_arc(base+Vector2(0,0.92*i),4.41,0,TAU,23,Color("865533"),1.18,p.scale.x<2.0)
			p.draw_arc(base+Vector2(0,0.92*i-0.25),4.41,0,TAU,23,Color("e5bc76"),0.48,p.scale.x<2.0)
		StreetGesture.thread(p,base+Vector2(1,0),right+Vector2(2.1,0.68),RIM,0.96)
	else:
		var end:=base+Vector2(5.8,-2.2+0.52*cos(phase))
		_wood(p,left-Vector2(1.3,0),end+Vector2(1.5,0),1.2)
		for i in 6:
			var node:=left.lerp(end,i/5.)
			var direction:=1 if i%2 else -1
			var points:=PackedVector2Array([node])
			for k in 4:
				var sag:=0.46*sin(phase+0.34*i)
				points.append(node+Vector2(direction*(1.22 if k%2==0 else -1.16)+sag,1.9*(k+1)))
			StreetGesture.threads(p,points,Color("e8d3a2") if job=="补网师" else Color("a3d4ca"),0.45)
		var shuttle:=right+Vector2(-2.5,1.62)
		_wood(p,shuttle,right+Vector2(2.65,-1.52),1.05)
		StreetGesture.thread(p,shuttle,base+Vector2(-1.5,1.5),PALE,0.47)
	return [left,right]

static func _clay(p:WorldPerson,base:Vector2,job:String,phase:float) -> Array[Vector2]:
	var left:=base+Vector2(-4.7,1)
	var right:=base+Vector2(4.1,-1.75+sin(phase)*1.31)
	match job:
		"酿酒人":
			_art(p,base+Vector2(0.4,0.7),Vector2(11,15.2),TRAVEL,Rect2(55,700,233,379))
			right=base+Vector2(3.2+1.2*cos(phase),-4.35-1.6*sin(phase))
		"挤奶人","汲水人":
			_art(p,base+Vector2(0,1.4),Vector2(11.72,12.8),TRAVEL,Rect2(835,782,99,235))
			p.draw_arc(base+Vector2(0,-1),4.56,PI,TAU,15,DARK,0.8,p.scale.x<2.0)
			StreetGesture.thread(p,base+Vector2(-4.7,-3.84),base+Vector2(4.35,-3.84),Color("fff2ce") if job=="挤奶人" else Color("99dadd"),1.21)
			right=base+Vector2(2.8*cos(phase)+1.06,-3.65)
			if job=="挤奶人": _wood(p,right-Vector2(1.85,0.4),right+Vector2(3.7,-2.7),0.68)
		_:
			_art(p,base+Vector2(0,1),Vector2(12.5,12.8),BITS,POT,Color(1.52,0.88,0.63))
			p.draw_arc(base+Vector2(0.1,-3.72),2.7,0.2,PI-0.2,12,PALE,0.56,p.scale.x<2.0)
			left.y+=cos(phase)
			right.y+=1.77
	return [left,right]

static func _sort(p:WorldPerson,base:Vector2,job:String,phase:float) -> Array[Vector2]:
	var left:=base+Vector2(-5.05,-0.85)
	var right:=base+Vector2(2.55+2.52*sin(phase),-1.16-4.22*pow(0.5+0.5*cos(phase),1.28))
	var tray:=base+Vector2(-1.1,1.4)
	_art(p,tray,Vector2(15.1,8.75),BITS,WICKER)
	match job:
		"晒鱼人":
			for i in 3:
				_art(p,tray+Vector2(-3.9+i*4.0,0.11),Vector2(4.0,6.8),BITS,Rect2(461,757,120,175),Color("83acba"))
			_wood(p,tray-Vector2(6.8,3.0),tray+Vector2(6.8,-3.0),0.87)
		"拾羽人":
			_art(p,right+Vector2(1.7,-1.76),Vector2(9.8,8.7),BITS,FEATHER,Color(1.52,1.13,1.07))
		"采珠人":
			for k in 4: _art(p,tray+Vector2(-3.3+2*k,-1.94+0.35*absi(k-2)),Vector2(2.6,2.44),BITS,PEARL)
			_art(p,right+Vector2(-0.36,-0.8),Vector2(4.2,4.0),BITS,PEARL)
		"拾贝人","赶海人":
			_art(p,right+Vector2(-0.45,-1.75),Vector2(8.55,6.08),BITS,Rect2(785,42,235,148),Color("f7cfab") if job=="拾贝人" else Color("8cc4c8"))
		"挑砂人":
			_item(p,"rubble",tray-Vector2(0,2),12.58)
			_wood(p,right-Vector2(2.4,-0.9),right+Vector2(3.85,-1.77),0.78)
		_:
			_art(p,tray-Vector2(1.42,2.24),Vector2(8.45,6.26),BITS,HERB)
			_art(p,right-Vector2(0,2),Vector2(6.22,7.82),TRAVEL,Rect2(55,700,233,379))
	return [left,right]

static func _carpentry(p:WorldPerson,base:Vector2,job:String,phase:float) -> Array[Vector2]:
	var left:=base+Vector2(-5,-1.4)
	var right:=base+Vector2(1.75+3.0*sin(phase),-2.04+0.58*cos(phase))
	if job=="船匠":
		for dy in [-1,1,3]:
			_wood(p,base+Vector2(-8.32,dy),base+Vector2(8.32,dy),1.9)
		_wood(p,right+Vector2(0,-4.2),right+Vector2(-0.7,2.25),0.8)
		StreetGesture.thread(p,right+Vector2(-0.7,1.65),right+Vector2(-1.1,3),DARK,1.6)
	else:
		_wood(p,base-Vector2(14.65,-2.33),base+Vector2(-4,-0.64),1.77)
		_wood(p,base+Vector2(-4,-0.64),base+Vector2(4,-0.64),1.77)
		_wood(p,base+Vector2(4,-0.64),base+Vector2(14.65,2.33),1.77)
		_art(p,right+Vector2(0,0.77),Vector2(5.4,2.1),FLAX,GRIP)
	return [left,right]

static func pose(p:WorldPerson,base:Vector2,phase:float) -> Array[Vector2]:
	var job:String=p.neighbor.job
	match kind(job):
		"扎灯": return StreetLantern.craft(p,base,phase)
		"笔墨": return _ink(p,base,job,phase)
		"制伞": return _umbrella(p,base,job,phase)
		"草木": return _herbs(p,base,job,phase)
		"锤錾": return _hammer(p,base,job,phase)
		"磨制": return _polish(p,base,job,phase)
		"针线": return _sew(p,base,job,phase)
		"网绳": return _net(p,base,job,phase)
		"陶器": return _clay(p,base,job,phase)
		"木工": return _carpentry(p,base,job,phase)
		"挑拣": return _sort(p,base,job,phase)
	return [base-Vector2(3,0),base+Vector2(3,0)]
