class_name LayeredActor
extends RefCounted

## Original paint layers. Coordinates are local to a 256×256 pose cell, before mirroring.
const ROOT := "res://assets/character_library/"
const LABELS := {
	"person":["剑眉束发","浓眉短髯","弯眉盘发","霜鬓挽髻","白须老者","高束马尾",
		"乱发山客","细髯文士","齐眉双髻","光头壮汉","银发老妪","乌发低髻"],
	"costume":["素麻短衣","竹青行装","绛红铜甲","月白兰裙","靛蓝披风","赭麻短褂","绛梅绒披裙",
		"金蓑短衣","紫蝶绣裙","玄铁云纹甲"],
	"headdress":["不戴头饰","竹编斗笠","垂珠银冠","玉兰花簪","绛红发带","蝶恋花梳","青玉发冠","青玉方巾","靛蓝缠头","驼色毡帽","棕绒暖帽","牡丹绢花","金凤梳","银月冠","木簪垂玉",
		"紫蝶珠梳","金桂花簪","白莲玉冠","嵌宝角扣","翠羽簪","朱果簪"],
	"pendant":["不挂腰饰","青玉坠","草药囊","赤绦铜铃","酒葫芦","皮钱袋","竹筒","绣花香囊",
		"青瓷药瓶","云纹铜牌","双穗如意结","白玉鱼佩","竹编小篓","三钱串"]
}
const OUTFITS := ["body","jade","bronze","orchid","indigo","cotton","plum","straw","iris","watch"]
const WIDE_SLEEVES := ["orchid","plum","iris"]
# Move the cuts between poses into transparent gaps. Keep the original socket coordinates.
const COLUMN_EDGES := {
	"straw":[0,256,512,768,1024,1264,1536],
	"iris":[0,256,512,748,1024,1264,1536],
	"watch":[0,256,512,768,1024,1264,1536]
}
const HeadRig := preload("res://scripts/art/NpcHeadRig.gd")
const HATS := HeadRig.HATS
const BELTS := [
	["ornaments",Rect2i(143,718,169,514),Vector2i(12,38)],
	["ornaments",Rect2i(469,767,300,392),Vector2i(24,32)],
	["ornaments",Rect2i(959,718,152,510),Vector2i(11,37)],
	["travel",Rect2i(55,700,233,379),Vector2i(24,40)],
	["travel",Rect2i(409,696,277,338),Vector2i(25,31)],
	["travel",Rect2i(832,687,172,380),Vector2i(18,40)],
	["travel",Rect2i(1153,691,247,389),Vector2i(21,34)],
	["trinkets",Rect2i(819,295,185,349),Vector2i(19,36)],
	["trinkets",Rect2i(1180,291,151,375),Vector2i(16,40)],
	["trinkets",Rect2i(85,656,197,420),Vector2i(20,43)],
	["trinkets",Rect2i(461,650,120,427),Vector2i(12,43)],
	["trinkets",Rect2i(765,653,245,394),Vector2i(24,39)],
	["trinkets",Rect2i(1148,669,213,385),Vector2i(21,38)]
]
# Neck centre and belt centre (x, y, x, y). Clothing has its own shoulder / waist motion.
const ANCHORS := [
	[[141,51,141,115],[135,51,135,115],[130,51,132,115],[129,61,140,134],[129,51,131,114],[56,202,124,197],
	[124,49,121,112],[122,51,124,114],[108,51,111,115],[117,63,131,127],[132,54,131,111],[51,195,121,194],
	[131,46,132,111],[124,45,125,111],[112,46,116,112],[114,59,111,131],[122,47,121,110],[151,177,105,201],
	[138,49,138,114],[132,51,135,115],[121,51,119,115],[111,62,104,127],[132,55,127,112],[190,190,123,194]],
	[[144,57,145,108],[138,57,138,107],[134,57,133,107],[136,68,139,124],[132,58,134,109],[76,198,128,194],
	[119,58,121,111],[111,62,119,111],[100,65,110,112],[105,72,128,127],[120,63,127,114],[67,192,125,193],
	[133,57,134,110],[132,57,124,111],[119,57,119,111],[108,71,111,125],[122,57,124,109],[149,175,105,202],
	[143,58,148,113],[124,60,135,112],[112,60,120,112],[105,70,111,119],[118,64,128,112],[183,192,116,199]],
	[[131,42,138,107],[129,44,133,105],[128,44,133,105],[124,50,129,118],[126,49,129,110],[62,190,124,196],
	[115,44,112,111],[115,45,113,109],[102,45,103,110],[110,58,129,122],[123,47,128,108],[52,191,118,193],
	[131,42,131,105],[126,42,127,105],[124,42,125,105],[113,51,120,111],[127,43,129,106],[166,188,106,192],
	[132,43,132,111],[134,49,135,110],[123,48,124,111],[114,56,115,122],[128,48,135,111],[198,190,128,195]],
	[[128,50,128,98],[128,50,128,98],[128,50,128,98],[132,53,133,105],[126,50,128,99],[49,185,111,193],
	[121,52,115,101],[113,53,111,102],[109,53,108,102],[108,61,119,116],[119,55,119,104],[49,185,111,193],
	[129,51,129,104],[128,51,128,104],[126,51,126,104],[122,64,123,114],[127,52,128,105],[210,179,135,192],
	[139,56,144,101],[124,56,123,102],[123,56,121,102],[122,63,120,113],[126,57,127,108],[198,185,126,191]],
	[[140,51,144,118],[136,51,136,117],[130,51,133,117],[139,60,140,123],[128,53,131,119],[65,190,131,197],
	[120,56,111,117],[116,60,117,117],[107,60,108,117],[112,67,127,127],[119,59,126,117],[62,190,126,193],
	[132,50,134,111],[127,50,127,111],[117,50,118,111],[114,60,117,122],[124,52,124,109],[151,181,104,200],
	[138,54,148,114],[130,59,137,115],[118,59,120,115],[112,62,113,119],[126,58,127,116],[179,191,115,199]],
	[[138,53,141,119],[136,53,138,119],[133,53,137,119],[129,60,130,128],[128,53,130,120],[67,191,124,195],
	[118,55,114,119],[115,58,116,119],[106,57,107,119],[107,63,113,131],[122,62,124,122],[61,192,117,196],
	[136,49,135,115],[136,50,137,116],[118,50,116,116],[108,60,112,124],[127,51,127,117],[175,183,115,193],
	[142,55,143,117],[125,57,130,118],[120,56,122,119],[111,62,110,126],[125,56,127,118],[178,192,121,195]],
	[[127,34,128,103],[126,35,127,103],[126,35,127,103],[125,38,128,107],[125,35,128,104],[52,181,112,190],
	[127,39,113,101],[123,39,116,101],[118,39,110,101],[108,45,114,105],[115,45,115,105],[52,181,112,190],
	[126,33,126,99],[126,33,126,99],[125,33,125,99],[122,45,121,107],[123,43,122,104],[214,188,138,194],
	[131,41,142,100],[118,44,126,102],[120,45,128,103],[117,55,120,108],[116,53,122,105],[203,189,125,194]],
	# 金蓑短衣
	[[141,47,141,108],[138,47,138,108],[135,47,136,108],[133,58,129,125],[130,48,136,110],[70,187,126,196],
	[118,49,111,110],[115,53,119,112],[104,55,107,114],[113,64,121,128],[121,55,130,116],[64,189,124,199],
	[133,49,133,110],[130,49,129,110],[116,49,116,110],[118,60,120,119],[124,50,124,110],[166,178,105,196],
	[143,49,150,110],[131,50,134,113],[118,50,117,113],[117,56,110,119],[126,55,130,114],[164,176,112,196]],
	# 紫蝶绣裙
	[[128,33,128,87],[128,33,128,87],[127,33,127,87],[128,35,133,86],[126,35,128,87],[53,170,111,184],
	[128,37,114,85],[121,37,113,85],[116,37,108,85],[107,41,105,91],[116,41,113,91],[53,171,111,187],
	[126,31,126,86],[126,31,126,86],[126,31,126,86],[120,43,123,96],[123,41,126,96],[211,182,146,181],
	[126,41,139,84],[117,43,129,85],[119,43,130,85],[114,51,119,98],[115,51,118,98],[194,184,139,181]],
	# 玄铁云纹甲
	[[141,52,142,115],[137,51,139,113],[135,51,137,113],[132,61,130,126],[130,52,131,116],[65,191,128,200],
	[117,55,111,115],[114,58,119,115],[103,56,110,115],[109,63,114,127],[122,57,128,117],[64,191,127,202],
	[133,54,133,113],[129,54,129,112],[116,54,116,113],[113,60,119,118],[124,54,125,114],[175,188,128,207],
	[144,55,148,113],[134,54,133,113],[119,54,119,113],[108,62,113,121],[124,58,126,118],[170,187,119,205]]
]
static var _sources:Dictionary={}

static func read_sheet(key:String) -> Image:
	var tex:Texture2D=load(ROOT+key+".png")
	var img:=tex.get_image()
	if img.has_mipmaps(): img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	return img

static func clear_matte(pixels:PackedByteArray,start:int,end:int) -> void:
	for i in range(start+3,end,4):
		if pixels[i]<16: pixels[i]=0

static func source(key: String) -> Image:
	if not _sources.has(key):
		var img:=read_sheet(key)
		# These sheets have a faint matte beyond the painted outlines. Clear it
		# once per source so it cannot tint the world behind every actor.
		if COLUMN_EDGES.has(key):
			var pixels:=img.get_data()
			clear_matte(pixels,0,pixels.size())
			img.set_data(img.get_width(),img.get_height(),false,Image.FORMAT_RGBA8,pixels)
		_sources[key]=img
	return _sources[key]

static func head(person: int, hat: int, row: int) -> Dictionary:
	var material:=source(HATS[hat-1][0]) if hat>0 else null
	return HeadRig.assemble(source(HeadRig.FACES[person][0]),material,person,hat,row)

static func _place(canvas: Image, part: Image, centre: Vector2i, roll: int = 0) -> void:
	if roll!=0:
		part=part.duplicate()
		part.rotate_90(CLOCKWISE if roll>0 else COUNTERCLOCKWISE)
	canvas.blend_rect(part,Rect2i(Vector2i.ZERO,part.get_size()),centre-part.get_size()/2)

static func _ornament(entry: Array, magnification:int=1) -> Image:
	var img:=source(entry[0]).get_region(entry[1])
	var size:Vector2i=entry[2]*magnification
	img.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
	return img

const CELL := 160

# Keep the same scale for every face and every pose. Reserve room for the tallest
# hat above the shoulders, or toward the outside edge when lying down.
const RAW := 288
const MARGIN := Vector2i(16,32)
const HEAD_CLEARANCE := 64

# The idle and walking profiles expose the shoulder contour. Follow its centre,
# with a small limit so a loose sleeve cannot drag the head across the collar.
static func _shoulder_shift(suit: int, row: int, frame: int, socket: Vector2i) -> int:
	var pixels:=source(OUTFITS[suit])
	var sample:=Vector2i(frame,row)*256+socket+Vector2i(0,15)
	var left:=0
	var right:=0
	while left>-40 and pixels.get_pixelv(sample+Vector2i(left,0)).a>0.5: left-=1
	while right<40 and pixels.get_pixelv(sample+Vector2i(right,0)).a>0.5: right+=1
	return clampi(roundi((right+left)*0.34),-8,8)

static func pose(suit: int, row: int, frame: int) -> Dictionary:
	var anchor:Array=ANCHORS[suit][row*6+frame]
	var roll:=(1 if row>=2 else -1) if frame==5 else 0
	var margin:=MARGIN
	if roll!=0:
		margin.x=clampi(margin.x+anchor[0],HEAD_CLEARANCE,RAW-HEAD_CLEARANCE)-anchor[0]
	var collar:=Vector2i(anchor[0],anchor[1])
	var neck:=collar
	if row in [1,3] and frame<3:
		neck.x+=_shoulder_shift(suit,row,frame,collar)
	return {"margin":margin,"roll":roll,"neck":margin+neck,"collar":margin+collar,
		"waist":margin+Vector2i(anchor[2],anchor[3])}

# Only span the opening between the lapels. Profile poses can expose the same
# opening when an arm swings forward. Never draw a flat rectangle over a shoulder.
static func clothing(suit: int, row: int, frame: int, mount: Dictionary) -> Image:
	var cloth:=source(OUTFITS[suit])
	var start:=Vector2i(frame,row)*256
	var neck:Vector2i=mount.collar
	var centre:Vector2i=start+neck-mount.margin
	var lining:=source("body")
	var cell:=Image.create(RAW,RAW,false,Image.FORMAT_RGBA8)
	for y in range(-6,27):
		var radius:=mini(27,14+(y+6)*5)
		var left:=-radius
		var right:=radius
		while left<right and cloth.get_pixelv(centre+Vector2i(left,y)).a<0.65: left+=1
		while right>left and cloth.get_pixelv(centre+Vector2i(right,y)).a<0.65: right-=1
		if right<=left: continue
		# Curve the inner seam down toward the throat and shade it under the chin.
		for x in range(left,right+1):
			var at:=centre+Vector2i(x,y)
			if cloth.get_pixelv(at).a>0.98: continue
			var rim:=-3.0-minf(3.0,x*x*0.016)
			if y<rim: continue
			var fabric:=lining.get_pixel(141+x,81+y)
			cell.set_pixelv(neck+Vector2i(x,y),fabric.darkened(0.4*(1.0-smoothstep(rim,rim+12.0,y))))
	var crop:=Rect2i(start,Vector2i(256,256))
	if COLUMN_EDGES.has(OUTFITS[suit]):
		var edges:Array=COLUMN_EDGES[OUTFITS[suit]]
		crop.position.x=edges[frame]
		crop.size.x=edges[frame+1]-edges[frame]
	cell.blend_rect(cloth,crop,mount.margin+crop.position-start)
	return cell

# 只在衣领和肩头处理环境光，保留原衣料的明暗和绣纹。使用动作格原尺寸，
# 不让生成一张近景的开销随窗口尺寸增长。
static func _lapel(cloth:Image,neck:Vector2i,profile:bool) -> void:
	var base:=cloth.duplicate() as Image
	for y in range(maxi(0,neck.y-14),cloth.get_height()):
		for x in cloth.get_width():
			var px:=base.get_pixel(x,y)
			if px.a<0.02: continue
			# 贴着原图的衣褶找明暗交界。先在动作格尺寸收紧边缘，透明衣缘不卷入取样。
			if x>0 and x+1<cloth.get_width() and y>0 and y+1<cloth.get_height():
				var local:Color=(base.get_pixel(x-1,y)+base.get_pixel(x+1,y)+base.get_pixel(x,y-1)+base.get_pixel(x,y+1))*0.25
				if local.a>0.965 and px.a>0.965:
					var delta:=clampf((px.get_luminance()-local.get_luminance())*0.52,-0.074,0.074)
					px=Color(px.r+delta,px.g+delta,px.b+delta,px.a)
			var dx:=x-neck.x
			var dy:=y-neck.y
			var sun:=smoothstep(-30.0,24.0,float(dx))
			var fall:=smoothstep(8.0,45.0,float(dy))
			var shadow:=(1.0-smoothstep(7.0,21.0,absf(dx-(4 if profile else 0))))*(1.0-smoothstep(1.0,13.0,float(dy)))
			var weight:=1.0-0.23*shadow-0.17*fall-0.08*(1.0-sun)
			px=Color(px.r*(weight+0.10*sun),px.g*(weight+0.03*sun),px.b*(weight+0.055-0.07*sun),px.a)
			cloth.set_pixel(x,y,px)

# 从药囊上方未绣花的一小片麻布取细纹。扣除缓慢的明暗起伏，避免把囊袋的褶皱也带进衣服。
static var _grain:=PackedFloat32Array()
static func _fabric(cloth:Image,neck:Vector2i,suit:int,profile:bool) -> void:
	const W:=56
	const H:=32
	if _grain.is_empty():
		var swatch:=source("ornaments").get_region(Rect2i(554,925,W,H))
		var shade:=swatch.duplicate() as Image
		shade.resize(9,5,Image.INTERPOLATE_LANCZOS)
		shade.resize(W,H,Image.INTERPOLATE_CUBIC)
		for y in H:
			for x in W:
				_grain.append(clampf(swatch.get_pixel(x,y).get_luminance()-shade.get_pixel(x,y).get_luminance(),-0.16,0.16))
	var strength:float=[0.39,0.30,0.17,0.20,0.26,0.41,0.21,0.20,0.23,0.17][suit]
	for y in range(maxi(0,neck.y-48),cloth.get_height()):
		var v:=(y-neck.y+2*H)%(2*H)
		if v>=H: v=2*H-1-v
		var slant:=roundi((y-neck.y)*(0.29 if profile else 0.17))
		for x in cloth.get_width():
			var px:=cloth.get_pixel(x,y)
			if px.a<=0.04: continue
			var u:=(x+slant+2*W)%(2*W)
			if u>=W: u=2*W-1-u
			var dv:=_grain[v*W+u]*strength*(0.52+px.get_luminance())
			# 收住肩缘的毛边，暗衣用暖色反光，浅衣不漂白。
			var a:=smoothstep(0.09,0.93,px.a)
			var rim:=(1.0-a)*0.14
			cloth.set_pixel(x,y,Color(px.r+dv+rim,px.g+dv+rim*0.76,px.b+dv+rim*0.42,a))

# 原五官图只画到颈根。用本人的颈部色泽接入交领，正面弧形收口，侧面让前襟遮住颈根。
# 取样和过渡均在肖像尺寸下完成，绝不涂改头部、领子的外轮廓或原始动作图集。
static func _collar(canvas:Image,headpiece:Image,neck:Vector2i,m:int,suit:int,front:bool) -> void:
	var fitted:=front and suit in [3,8]
	var pivot:=headpiece.get_size()/2
	if front and suit==0:
		# 素麻立领开口只有十六个原画像素。宽下颌的颈肌在颏下逐渐收窄，不能留两只方角。
		for y in range(-8*m,5*m):
			var down:=float(y)/m
			var taper:=smoothstep(-7.2,-1.2,down)
			var width:=lerpf(16.5,8.15,taper)
			for x in range(-16*m,16*m+1):
				var side:=absf(float(x)/m)
				if side<width-0.8: continue
				var pos:=pivot+Vector2i(x,y)
				var col:=headpiece.get_pixelv(pos)
				col.a*=1.0-smoothstep(width-0.8,width+0.55,side)
				headpiece.set_pixelv(pos,col)
	var extent:=(8 if fitted else 12)*m
	# 只取颈根的平均色，避免把原图的笔触拉成长条。
	var tone:=Color(0,0,0,0)
	if fitted:
		for i in range(-4*m,4*m+1):
			tone+=headpiece.get_pixelv(pivot+Vector2i(i,-2*m))
		tone/=float(8*m+1)
		tone.a=1
	for x in range(-extent,extent+1):
		var offset:=float(x)/m
		var donor:=headpiece.get_pixelv(pivot+Vector2i(clampi(x,-5*m,5*m),-2*m))
		if donor.a<0.75: continue
		var lip:=1.0-0.022*offset*offset
		if not front: lip+=clampf(-offset*0.34,-2,2)
		for y in range(-4*m,(14 if fitted else 4)*m):
			var depth:=float(y)/m
			var coord:=neck+Vector2i(x,y)
			var pixel:=canvas.get_pixelv(coord)
			var skin:=headpiece.get_pixelv(pivot+Vector2i(x,y))
			if fitted:
				var width:=minf(7.0,7.25-depth*0.51)
				var mask:=1.0-smoothstep(width-1.25,width+0.20,absf(offset))
				if mask>0:
					var gradient:=smoothstep(-5.0,5.0,offset)
					var fill:=tone.lightened(0.04+0.13*gradient).lerp(donor,0.38*(1.0-smoothstep(-2.0,1.0,depth)))
					# 内领在颈下交叠。由外襟限定宽度，合襟处保留两侧的投影。
					var seam:=depth+absf(offset-0.8)*0.68
					var shade:=smoothstep(0.6,3.1,width-absf(offset))
					var fold:=depth+(offset-0.8)*0.68
					var silk:=Color("ad8899") if suit==8 else Color("9a8961")
					silk=silk.lerp(Color("fff2d9"),(0.30+gradient*0.37)*(0.50+shade*0.50))
					silk=silk.darkened(0.18*(1.0-smoothstep(0.0,1.4,absf(fold-3.3))))
					silk=silk.lightened(0.35*(1.0-smoothstep(0.15,0.85,absf(seam-4.15))))
					fill=fill.lerp(silk,smoothstep(2.6,3.95,seam)).darkened((1.0-shade)*0.12)
					pixel=pixel.lerp(fill,mask)
					canvas.set_pixelv(coord,pixel)
			if depth>lip-3.0 and pixel.a>0.95:
				skin.a*=1.0-smoothstep(lip-3.0,lip+0.45,depth)
				headpiece.set_pixelv(pivot+Vector2i(x,y),skin)

# 肩部上方从五官原图和头饰原图分别取样，按头饰的实际边界留出顶空。
# 以眼部和领口为取景中心，侧身给视线留白。绝不放大整张行走姿态。
static func close_up(d:Dictionary,sitting:int=1) -> Image:
	const M:=4
	# 素麻高领在侧面动作格中带有一截旧脖颈，近景改取同套衣装的正面肩位。
	var profile:bool=sitting>=3 and d.costume!=0
	var row:=3 if profile else 0
	var frame:=sitting%3
	var mount:=pose(d.costume,row,frame)
	var material:=source(HATS[d.headdress-1][0]) if d.headdress>0 else null
	var headpiece:Image=HeadRig.assemble(source(HeadRig.FACES[d.person][0]),material,d.person,d.headdress,row,M).image
	var occupied:=headpiece.get_used_rect()
	var above:=ceili(HeadRig.PIVOT.y-float(occupied.position.y)/M)+6
	var width:=maxi(65 if d.person in [2,3,5,8,10,11] else 68,ceili(occupied.size.x/float(M))+9)
	var centre:=roundi(float(occupied.get_center().x)/M)-HeadRig.PIVOT.x
	var lead:int=mini(4,(width-ceili(occupied.size.x/float(M)))/2-1) if profile else frame-1
	var cut:=Rect2i(mount.neck-Vector2i(width/2-centre-lead,above),Vector2i(width,ceili(width*1.32)))
	var body:=clothing(d.costume,row,frame,mount)
	var cloth:=body.get_region(cut)
	var neck:Vector2i=mount.neck-cut.position
	_lapel(cloth,neck,profile)
	cloth.resize(cut.size.x*M,cut.size.y*M,Image.INTERPOLATE_LANCZOS)
	_fabric(cloth,neck*M,d.costume,profile)
	_collar(cloth,headpiece,neck*M,M,d.costume,not profile)
	_place(cloth,headpiece,neck*M)
	# 从本人的小件中选择能系在交领上的玉坠、铃、铜牌或盘结。葫芦和背篓仍在腰间。
	if d.pendant in [1,3,9,10,11] and not profile:
		var item:Array=BELTS[d.pendant-1]
		var ornament:=source(item[0]).get_region(item[1])
		var h:=23*M
		var w:=roundi(h*float(ornament.get_width())/ornament.get_height())
		ornament.resize(w,h,Image.INTERPOLATE_LANCZOS)
		var clasp:Vector2i=[Vector2i(6,11),Vector2i(7,13),Vector2i(8,12),Vector2i(6,15),Vector2i(5,11),
			Vector2i(8,12),Vector2i(0,10),Vector2i(5,13),Vector2i(5,13),Vector2i(7,12)][d.costume]
		_place(cloth,ornament,(neck+clasp)*M+Vector2i(0,h/2))
	return cloth

# 场上只组当前格，检查界面和存档预览可复用同一套裁剪规则组完整图集。
# cell 由调用者独占，头饰与挂件可以跨角色共享。
static func finish_cell(cell:Image,suit:int,row:int,mount:Dictionary,assembled:Image,belt:Image,resolution:int,m:int=1) -> void:
	var roll:int=mount.roll
	_place(cell,assembled,mount.neck*m,roll)
	var wide:bool=OUTFITS[suit] in WIDE_SLEEVES
	if belt!=null and not (wide and row in [1,3]):
		var side:=-1 if row in [1,2] else 1
		var offset:=Vector2i(side*(23 if wide else 14)*m,belt.get_height()/2-2*m) if roll==0 else Vector2i(-roll*14,9)*m
		_place(cell,belt,mount.waist*m+offset,roll)
	if resolution!=RAW*m: cell.resize(resolution,resolution,Image.INTERPOLATE_CUBIC)

# 查看动作时按最大显示宽度单独组装。先放衣料，再从原始图集取五官、发饰和腰饰。
# 界面只持有正在查看的人的当前方向，绝不将大图塞进场上的共享动作缓存。
const STUDY_SIZE:=RAW*2
static func study_pose(d:Dictionary,row:int,frame:int) -> Texture2D:
	const M:=2
	var mount:=pose(d.costume,row,frame)
	var cell:=clothing(d.costume,row,frame,mount)
	cell.fix_alpha_edges()
	cell.resize(STUDY_SIZE,STUDY_SIZE,Image.INTERPOLATE_LANCZOS)
	var material:=source(HATS[d.headdress-1][0]) if d.headdress>0 else null
	var face:Image=HeadRig.assemble(source(HeadRig.FACES[d.person][0]),material,d.person,d.headdress,row,M).image
	if row==0: _collar(cell,face,mount.neck*M,M,d.costume,true)
	var belt:=_ornament(BELTS[d.pendant-1],M) if d.pendant>0 else null
	finish_cell(cell,d.costume,row,mount,face,belt,STUDY_SIZE,M)
	cell.fix_alpha_edges()
	cell.generate_mipmaps()
	return ImageTexture.create_from_image(cell)

static func sheet(d: Dictionary, resolution: int = CELL) -> Image:
	var atlas:=Image.create(resolution*6,resolution*4,false,Image.FORMAT_RGBA8)
	var suit:int=d.costume
	var belt:Image=_ornament(BELTS[d.pendant-1]) if d.pendant>0 else null
	for row in 4:
		var assembled:Image=head(d.person,d.headdress,row).image
		for frame in 6:
			var mount:=pose(suit,row,frame)
			var cell:=clothing(suit,row,frame,mount)
			finish_cell(cell,suit,row,mount,assembled,belt,resolution)
			atlas.blit_rect(cell,Rect2i(0,0,resolution,resolution),Vector2i(frame,row)*resolution)
	return atlas
