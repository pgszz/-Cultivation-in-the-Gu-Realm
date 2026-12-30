class_name StreetGesture
extends RefCounted

## 工位上用服装的领口、腰线定位双臂。只在真正停步后绘制，不触发攻击格、特效或结算。
const BASKET:=preload("res://assets/character_library/trinkets.png")
const HAMPER:=Rect2(770,803,237,241)
const EDGE:=Color("34291f")
const LIGHT:=Color("ecd698")

# 只调整角色的视觉比例。脚底、碰撞和招式距离仍取原有世界坐标。
static func build(p:WorldPerson) -> Vector2:
	match String(p.neighbor.job):
		"篾匠","制伞匠","扎灯师","补网师": return Vector2(1.01,0.94)
		"学徒","鞣皮学徒","磨石人","描伞人","剪绒人": return Vector2(0.94,0.92)
		"凿石师","皮匠","鞍匠","砺刀师","护货人","船匠": return Vector2(1.12,1.05)
		"采药女","卖灯人","采珠人","绘样师": return Vector2(0.95,0.97)
	if p.neighbor.slot==3: return Vector2(1.04,1.05)
	return Vector2.ONE

# 作坊封口后背着篓子去茶楼，交付后改由采药人使用。旧档没有订单时不会显示。
static func pack(p:WorldPerson) -> String:
	if p.dead or p.flee_left>0 or p.target!=null or p.impact.active or p.animation.action!="idle" or LimbArt.missing(p.limbs): return ""
	if p.resident_id not in [StreetLife.PUPIL,BasketOrders.CLIENT]: return ""
	var order:BasketOrders=p.game.population.streets.orders
	if p.resident_id==StreetLife.PUPIL: return order.style if order.progress>=BasketOrders.WORK_SECONDS else ""
	return order.receipt

static func draw_pack(p:WorldPerson,design:String,row:int,frame:int,front:bool) -> void:
	if design=="": return
	var suit:int=CharacterLibrary.parts(p.get_appearance()).costume
	var anchor:=LayeredActor.pose(suit,row,frame)
	var neck:=Vector2(anchor.neck)*64.0/LayeredActor.RAW-Vector2(32,52)
	var waist:=Vector2(anchor.waist)*64.0/LayeredActor.RAW-Vector2(32,52)
	var center:=neck.lerp(waist,0.62)
	var side:float=[0.0,1.0,0.0,-1.0][row]
	var at:=center+Vector2(side*9.3,-1.8)
	# 背带贴着两肩，面朝镜头时在前，背朝镜头时由篓身盖住。
	if (row==0 and front) or (row==2 and not front):
		for sign_x in [-1,1]:
			var a:=neck+Vector2(sign_x*4.2,1.3)
			var b:=waist+Vector2(sign_x*5.8,-0.5)
			_stroke(p,a,b,1.2,Color("c49757"))
	if (row==2)!=front: return
	var size:=Vector2(15 if side!=0 else 19,18)
	p.draw_texture_rect_region(BASKET,Rect2(at-size/2,size),HAMPER,Color("ebc893"))
	if design=="lining":
		_stroke(p,at-Vector2(5.5,3),at+Vector2(5.5,-3),1.6,Color("b3d1c8"))
	else:
		_stroke(p,at-Vector2(5.8,0),at+Vector2(5.8,0),0.9,Color("f3d18b"))
	if p.resident_id==BasketOrders.CLIENT:
		for j in 4:
			var sprig:=at+Vector2(j*2.8-4,-9.5-absf(j-1.5)*1.7)
			p.draw_line(at+Vector2(0,-5),sprig,Color("abbd70"),0.9,true)
			p.draw_circle(sprig,1.6,Color("6c9b46") if j%2==0 else Color("a1b958"),true,-1,true)

const POUCH:=preload("res://assets/character_library/ornaments.png")
const SACHET:=Rect2(469,767,300,392)

# 腰带上用另一侧系包袱，手提灯随步伐摆动。
static func draw_keepsake(p:WorldPerson,gift:String,row:int,frame:int,has_basket:bool,handing:float=-1.) -> void:
	if gift.ends_with("灯"):
		StreetLantern.carry(p,gift,row,frame,handing)
		return
	var outfit:=CharacterLibrary.parts(p.get_appearance())
	if outfit.is_empty(): return
	var pose:=LayeredActor.pose(outfit.costume,row,frame)
	var waist:=Vector2(pose.waist)*64.0/LayeredActor.RAW-Vector2(32,52)
	var side:float=[-1.0,-1.0,1.0,1.0][row]
	var swing:=sin(p.animation.clock*(6.2 if p.animation.moving else 1.7))
	var anchor:=waist+Vector2(side*(8 if has_basket else 5),0)
	var at:=anchor+Vector2(side*2.3+swing*0.5,4.6)
	if handing>=0.: at=StreetOffering.object_position(p,handing,at-Vector2(0,2.6))+Vector2(0,2.6)
	var tone:=Color("d6f2f5") if p.neighbor.slot%2==0 else Color("fff1da")
	p.draw_texture_rect_region(POUCH,Rect2(at-Vector2(5,5.5),Vector2(10,13)),SACHET,tone)

static func active(p:WorldPerson) -> bool:
	return not p.neighbor.is_empty() and p.neighbor.slot!=3 and p.route_index==3 and p.position.distance_squared_to(p.route[3])<=36 and p.animation.action=="idle" and not p.animation.moving and p.animation.facing_row()==0 and not p.dead and not p.impact.active and not p.hostile and p.target==null and p.flee_left<=0 and p.hurt_timer<=0 and p.arm_speed()==1.0 and not LimbArt.missing(p.limbs) and not p.ice_trapped() and (p.activity==p.neighbor.work or p.game.population.streets.keepsakes.working(p) or p.activity in [BasketOrders.JOBS[0],BasketOrders.JOBS[1]] or p.activity in ["替新篓缠上软肩带","试背第一只成篓","检查篓口的毛刺","跟师父学收口"])

static func phase(p:WorldPerson) -> float:
	var pace:=StreetWorkshop.pace(p.neighbor.job)
	if p.resident_id==StreetLife.MASTER: pace=2.25
	elif p.resident_id==StreetLife.PUPIL: pace=5.4 if p.activity=="拆开篓底重编" else 3.0
	return p.animation.clock*pace+float(posmod(p.resident_id.hash(),73))*0.13

# Godot 的线条抗锯齿以本地像素计。近看时只给轮廓边缘留一个屏幕像素，
# 避免篾条、笔尖和灯骨随放大变成一整团重叠的色块。
static func thread(p:WorldPerson,a:Vector2,b:Vector2,c:Color,width:float) -> void:
	if p.scale.x<2.0:
		p.draw_line(a,b,c,width,true)
		return
	if a.is_equal_approx(b): return
	var axis:=(b-a).normalized()
	var start:=a-axis*width*0.22
	var stop:=b+axis*width*0.22
	var feather:=minf(0.70/p.scale.x,width*0.45)
	var core:=axis.orthogonal()*(width*0.5-feather*0.45)
	var side:=axis.orthogonal()*(width*0.5+feather)
	var fade:=Color(c,0.)
	p.draw_colored_polygon(PackedVector2Array([start-core,start+core,stop+core,stop-core]),c)
	var shade:=PackedColorArray([c,fade,fade,c])
	for dir in [-1,1]:
		p.draw_polygon(PackedVector2Array([start+core*dir,start+side*dir,stop+side*dir,stop+core*dir]),shade)

static func threads(p:WorldPerson,points:PackedVector2Array,c:Color,width:float) -> void:
	if p.scale.x<2.0:
		p.draw_polyline(points,c,width,true)
		return
	for i in range(1,points.size()):
		thread(p,points[i-1],points[i],c,width)

# 放大时用屏幕像素宽度的过渡带画圆弧，避免把整颗珠子或灯眼都当成抗锯齿边缘。
static func curve(p:WorldPerson,at:Vector2,r:float,start:float,stop:float,c:Color,w:float) -> void:
	var steps:=clampi(ceili((stop-start)*r*sqrt(p.scale.x)*0.89),8,42)
	if p.scale.x<2.0:
		p.draw_arc(at,r,start,stop,steps,c,w,true)
		return
	var edge:=minf(0.68/p.scale.x,w*0.36)
	for pass_id in [0,1,2]:
		var a:=r-w*0.5
		var b:=r+w*0.5
		var colors:=PackedColorArray()
		var points:=PackedVector2Array()
		var inner:=Color(c,0.0) if pass_id==1 else c
		var outer:=Color(c,0.0) if pass_id==2 else c
		if pass_id==1:
			b=a
			a-=edge
		elif pass_id==2:
			a=b
			b+=edge
		# 整圆分两段，重复的首尾点会令多边形无法三角化。
		var halves:=2 if stop-start>PI*1.5 else 1
		for k in halves:
			colors.clear()
			points.clear()
			var lo:=lerpf(start,stop,float(k)/halves)
			var hi:=lerpf(start,stop,float(k+1)/halves)
			var count:=maxi(4,steps/halves)
			for j in count+1:
				points.append(at+Vector2.from_angle(lerpf(lo,hi,float(j)/count))*b)
				colors.append(outer)
			for j in count+1:
				points.append(at+Vector2.from_angle(lerpf(hi,lo,float(j)/count))*a)
				colors.append(inner)
			p.draw_polygon(points,colors)

static func bead(p:WorldPerson,at:Vector2,r:float,c:Color) -> void:
	if p.scale.x<2.0:
		p.draw_circle(at,r,c,true,-1,true)
		return
	var edge:=minf(0.5/p.scale.x,r*0.23)
	p.draw_circle(at,r-edge*0.6,c)
	curve(p,at,r-edge*0.53,0.,TAU,c,edge*0.68)

static func _stroke(p:WorldPerson,a:Vector2,b:Vector2,width:float,c:Color) -> void:
	thread(p,a,b,EDGE,width+0.58)
	thread(p,a,b,c,width)

# 立正格的前臂先从袖口下裁去，保留衣摆。再按肘、腕及指尖把原衣料和手掌贴到工作动作上。
# 短袖坐标依次是左右肘、肘高、左右手、掌高和袖口的半宽。铜甲原本站姿抱臂，借迈步格的上身。
const SEAMS:={
	0:[105,175,97,102,183,143,10],1:[106,182,108,103,186,141,10],
	2:[82,178,101,84,180,135,10],4:[103,181,111,103,185,142,9],
	5:[102,179,103,99,184,142,10],7:[99,180,111,94,185,140,10],9:[98,181,115,97,185,145,10]
}
# 长袖原画双手在腹前相握。保留肩线、披帛和两侧垂下的袖摆，袖口和手随所持物件活动。
const WIDE:={3:[128,91,115,123],6:[127,99,116,125],8:[128,89,114,124]}
const FOOT:=Vector2(32,52)
const FACTOR:=64.0/LayeredActor.RAW

# 从袖缘向下沿衣摆和原手臂之间的留白裁切。宽下摆会向外展开，不能在腰间直切。
# 左右均自外向内，从卷袖边沿起笔，到手掌下方重新汇入衣摆。
const TAILOR:={
	0:[[0,96,100,96,107,95,119,99,115,118,112,136,111,155,0,155],
	   [256,97,179,97,170,96,162,101,168,121,174,143,175,155,256,155]],
	1:[[0,105,93,105,98,106,109,110,118,115,122,115,115,132,111,146,105,153,0,153],
	   [256,103,193,103,187,106,175,111,171,113,170,116,175,131,177,144,181,153,256,153]],
	2:[[0,100,66,100,73,101,90,105,100,109,99,117,94,132,92,144,0,144],
	   [256,103,186,103,174,105,164,108,161,112,166,126,169,142,174,146,256,146]],
	4:[[0,110,91,110,98,110,108,112,119,116,114,132,110,145,101,155,0,155],
	   [256,111,189,111,180,114,169,118,170,125,175,141,179,154,256,154]],
	5:[[0,98,89,98,96,99,107,103,115,108,114,122,108,135,108,146,105,154,0,154],
	   [256,96,190,96,183,98,171,103,165,106,169,121,175,137,175,153,256,153]],
	7:[[0,106,85,106,93,106,105,110,113,114,109,130,105,143,102,151,0,151],
	   [256,104,192,104,183,108,169,113,166,115,172,129,176,141,180,153,256,153]],
	9:[[0,112,87,112,96,112,104,114,114,119,109,136,108,145,98,157,0,157],
	   [256,108,192,108,180,113,169,116,168,120,175,140,179,155,256,155]]
}

static func _cut(suit:int) -> PackedVector2Array:
	var contour:Array=TAILOR[suit]
	var right:Array=contour[1]
	var left:Array=contour[0]
	var edge:=PackedVector2Array([Vector2.ZERO,Vector2.RIGHT])
	var offset:=2 if suit==2 else 0
	for i in range(0,right.size()-offset,2):
		edge.append((Vector2(right[i],right[i+1])+Vector2(LayeredActor.MARGIN))/LayeredActor.RAW)
	if suit!=2: edge.append_array(PackedVector2Array([Vector2.ONE,Vector2.DOWN]))
	for i in range(left.size()-2-offset,-1,-2):
		edge.append((Vector2(left[i],left[i+1])+Vector2(LayeredActor.MARGIN))/LayeredActor.RAW)
	return edge

static var _outlines:Dictionary={}
static var _swatches:Dictionary={}

# 袖口和腰间留白取自未佩挂件的同一套衣服。缓存只按三种宽袖和左右手区分。
# 内侧靠躯干的边缘渐隐，手指与袖滚边保留清楚的轮廓。
static func _swatch(suit:int,part:int) -> Texture2D:
	var key:=Vector2i(suit,part)
	if _swatches.has(key): return _swatches[key]
	var data:Array=WIDE[suit]
	var pivot:=Vector2i(data[0],data[3])
	var cloth:=LayeredActor.source(LayeredActor.OUTFITS[suit])
	var cut:=Rect2i(232,-22,48,41) if part==2 else Rect2i(-48 if part==0 else 0,-38,48,49)
	var swatch:=cloth.get_region(Rect2i(pivot+cut.position,cut.size))
	if part==1: swatch.flip_x()
	for y in cut.size.y:
		for x in cut.size.x:
			var px:=swatch.get_pixel(x,y)
			var strength:=1.0
			if part==2:
				var across:=absf(x-23.5)
				var down:=absf(y-20.)
				strength=(1.-smoothstep(15.,23.5,across))*(1.-smoothstep(12.,20.,down))
			else:
				# 从手掌中心反推袖子方向。在指缝处收紧，外臂与原披帛柔和交叠。
				var u:=float(48-x)
				var v:=float(y-38)
				var wrist:=clampf((u-11.)/18.,0.,1.)
				var fold:=v+0.70*u-2.0
				var hi:=-7.2-6.6*wrist
				var lo:=6.6+9.7*wrist
				var softness:=1.3+8.*wrist
				strength=smoothstep(hi-softness,hi,fold)*(1.0-smoothstep(lo,lo+softness,fold))
				strength*=1.-smoothstep(28.,47.,u)
				strength*=smoothstep(0.,2.,u)*smoothstep(0.,6.,float(y))*(1.-smoothstep(45.,48.,float(y)))
			px.a*=strength
			swatch.set_pixel(x,y,px)
	if part==1: swatch.flip_x()
	swatch.fix_alpha_edges()
	swatch.generate_mipmaps()
	_swatches[key]=ImageTexture.create_from_image(swatch)
	return _swatches[key]

static func torso(p:WorldPerson,tex:Texture2D,rect:Rect2,region:Rect2,alternate:Texture2D=null) -> void:
	var recipe:=CharacterLibrary.parts(p.get_appearance())
	var suit:int=recipe.costume
	if suit==2 and alternate==null:
		alternate=ResidentFrames.frame_texture(recipe,0,1)
	if WIDE.has(suit):
		p.draw_texture_rect_region(tex,rect,region)
		var center:Array=WIDE[suit]
		var start:=Vector2(center[0]-24,center[3]-22)+Vector2(LayeredActor.MARGIN)
		var patch:=_swatch(suit,2)
		p.draw_texture_rect(patch,Rect2(start*FACTOR-FOOT,patch.get_size()*FACTOR),false)
		return
	if not SEAMS.has(suit):
		p.draw_texture_rect_region(tex,rect,region)
		return
	var source:=alternate if suit==2 else tex
	if not _outlines.has(suit): _outlines[suit]=_cut(suit)
	var edge:PackedVector2Array=_outlines[suit]
	if suit==2:
		# 下摆和站定的腿仍来自静止格。
		var hem:float=(144.+LayeredActor.MARGIN.y)/LayeredActor.RAW
		p.draw_texture_rect_region(tex,Rect2(rect.position+Vector2(0,64*hem),Vector2(64,64*(1.-hem))),Rect2(0,hem*region.size.y,region.size.x,(1.-hem)*region.size.y))
	p.draw_colored_polygon(Transform2D(0,rect.size,0,rect.position)*edge,Color.WHITE,edge,source)

static func _drape(p:WorldPerson,recipe:Dictionary,side:int,end:Vector2) -> void:
	var data:Array=WIDE[recipe.costume]
	var sign_x:=1. if side==0 else -1.
	var mid:=Vector2(data[0],data[3])+Vector2(LayeredActor.MARGIN)
	var elbow:=Vector2(-32.0*sign_x,float(data[1])-float(data[3]))
	var joint:=(mid+elbow)*FACTOR-FOOT
	var tip:=Vector2(-5*sign_x,0)
	var base:=(tip-elbow)*FACTOR
	var arm:=end-joint
	var turn:=clampf(base.angle_to(arm),-0.78,0.78)
	var reach:=clampf(arm.length()/base.length(),0.66,1.32)
	var axis:=base.normalized()
	var shape:=PackedVector2Array()
	var uv:=PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
	var cloth:=_swatch(recipe.costume,side)
	for coord:Vector2 in uv:
		var pin:=Vector2(-48 if side==0 else 0,-38)+coord*cloth.get_size()
		var delta:=(pin-elbow)*FACTOR
		var shift:=axis*axis.dot(delta)*(reach-1.)
		shape.append(joint+(delta+shift).rotated(turn))
	p.draw_colored_polygon(shape,Color.WHITE,uv,cloth)

static func _sleeve(p:WorldPerson,recipe:Dictionary,side:int,end:Vector2,tex:Texture2D) -> void:
	var suit:int=recipe.costume
	if WIDE.has(suit):
		_drape(p,recipe,side,end)
		return
	if not SEAMS.has(suit): return
	var seam:Array=SEAMS[suit]
	var elbow:=Vector2(seam[side],seam[2])+Vector2(LayeredActor.MARGIN)
	var hand:=Vector2(seam[3+side],seam[5])+Vector2(LayeredActor.MARGIN)
	var root:=elbow*FACTOR-FOOT
	# 肘下保留圆弧，腕和手掌用原有长度，弯手时只缩短前臂的纵深。
	if root.distance_squared_to(end)<2.25: end=root+Vector2(0,1.5)
	var arm:=(end-root).normalized()
	var normal:=Vector2(arm.y,-arm.x)
	var cuff:=normal*float(seam[6])*FACTOR
	var wrist:=end-arm*minf(1.87,root.distance_to(end)*0.37)
	var far:=end+arm*2.16
	var w:=float(seam[6])
	var nudge:=Vector2(-1 if side==0 else 1,0)
	var sample:=elbow+Vector2(0,5)+nudge
	var narrow:=Vector2(lerpf(elbow.x,hand.x,0.81),hand.y-9)
	var bounds:=PackedVector2Array([sample+Vector2(-w,3),sample+Vector2(-w*0.56,-1.5),sample+Vector2(w*0.56,-1.5),sample+Vector2(w,3),
		narrow+Vector2(w-2,0),hand+Vector2(w,10),hand+Vector2(-w,10),narrow-Vector2(w-2,0)])
	var points:=PackedVector2Array([root-cuff+arm*0.47,root-cuff*0.58-arm*1.16,root+cuff*0.58-arm*1.16,root+cuff+arm*0.47,
		wrist+cuff*0.82,far+cuff,far-cuff,wrist-cuff*0.82])
	var uv:=Transform2D(0,Vector2.ONE/LayeredActor.RAW,0,Vector2.ZERO)
	# 转动前臂时，卷起的袖口和肘弯之间仍有一小段顺着上臂的衣料或皮肤。
	var bridge:=PackedVector2Array([elbow+Vector2(-w,-3.5),elbow+Vector2(w,-3.5),sample+Vector2(w,6.5),sample+Vector2(-w,6.5)])
	var bottom:=root+Vector2(0,1.68)+arm*0.53
	var span:=Vector2.RIGHT*w*FACTOR
	p.draw_polygon(PackedVector2Array([root-span+Vector2.UP*0.86,root+span+Vector2.UP*0.86,bottom+span*0.84,bottom-span*0.84]),
		PackedColorArray([Color.WHITE,Color.WHITE,Color(1,1,1,0.23),Color(1,1,1,0.23)]),uv*bridge,tex)
	p.draw_colored_polygon(points,Color.WHITE,uv*bounds,tex)
	# 末层顺着原袖口斜率搭住前臂。上方回到原画，靠手腕的一侧渐隐，避免转动时露出切线。
	var slope:=(-1.0 if side==1 else 1.0)*(0.13 if suit==0 else 0.38)
	var rim:=Vector2(1,slope).normalized()*span.x*1.16
	var center:=root+Vector2(0,0.3)
	var patch:=PackedVector2Array([center-rim+Vector2.UP*1.06,center+rim+Vector2.UP*1.06,
		center+rim*0.96+Vector2.DOWN*0.18,center-rim*0.96+Vector2.DOWN*0.18])
	var coords:=Transform2D(0,Vector2.ONE/64.,0,FOOT/64.)*patch
	p.draw_colored_polygon(patch,Color.WHITE,coords,tex)
	p.draw_polygon(PackedVector2Array([patch[3],patch[2],patch[2]+arm*0.82+Vector2.DOWN*0.45,patch[3]+arm*0.82+Vector2.DOWN*0.45]),
		PackedColorArray([Color.WHITE,Color.WHITE,Color(1,1,1,0),Color(1,1,1,0)]),
		PackedVector2Array([coords[3],coords[2],coords[2]+Vector2.DOWN*0.016,coords[3]+Vector2.DOWN*0.016]),tex)

static func draw(p:WorldPerson,cloth:Texture2D=null) -> void:
	var angle:=phase(p)
	var stroke:=sin(angle)
	var cycle:=cos(angle)
	var recipe:=CharacterLibrary.parts(p.get_appearance())
	var waist:Vector2=Vector2(LayeredActor.pose(recipe.costume,0,0).waist)/LayeredActor.RAW*64-Vector2(32,52)
	if WIDE.has(recipe.costume):
		waist.y=(WIDE[recipe.costume][3]+LayeredActor.MARGIN.y)*FACTOR-FOOT.y-1.4
	var tag:String=p.neighbor.job
	var left:=waist+Vector2(-5,1)
	var right:=waist+Vector2(3.4+stroke*2,cycle*1.5)
	var base:=waist+Vector2(0,3)
	if StreetWorkshop.kind(tag)=="编篓":
		# 篓沿位置不随抬手晃动。徒弟手快，师傅沿着篓沿把篾梢压平。
		p.draw_texture_rect_region(BASKET,Rect2(base-Vector2(8,6),Vector2(16,16)),HAMPER)
		if p.activity==BasketOrders.JOBS[1]:
			p.draw_colored_polygon(PackedVector2Array([base+Vector2(-6,-2),base+Vector2(5,-2),base+Vector2(3,5),base+Vector2(-3,4)]),Color("b0c6b9"))
		elif p.activity==BasketOrders.JOBS[0]:
			_stroke(p,base+Vector2(-6,1),base+Vector2(6,1),1,LIGHT)
		for x in [-5,0,5]:
			_stroke(p,base+Vector2(x,-1),base+Vector2(x*1.24,-7+absf(x)*0.54),0.56,LIGHT)
		right=base+Vector2(1.4+stroke*3.2,-3.5-1.7*cycle)
		left=base+Vector2(-4.9+0.75*cycle,-3.0+stroke*0.85)
		var tip:=right+Vector2(6,-3.2*cycle)
		var join:=base+Vector2(0,-2.6)
		var reed:=PackedVector2Array([left-Vector2(3,1),left,join,right,tip])
		threads(p,reed,Color("885a30"),1.18)
		threads(p,reed,LIGHT,0.58)
	else:
		var hands:=StreetWorkshop.pose(p,base,angle)
		left=hands[0]
		right=hands[1]
	if cloth==null: cloth=ResidentFrames.frame_texture(recipe,0,1 if recipe.costume==2 else 0)
	_sleeve(p,recipe,0,left,cloth)
	_sleeve(p,recipe,1,right,cloth)
