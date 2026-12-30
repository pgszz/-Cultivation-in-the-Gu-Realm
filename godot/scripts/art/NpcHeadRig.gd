extends RefCounted

## Head-local coordinates. The neck socket stays at the centre when mirrored or rotated.
const PIVOT := Vector2i(72,72)
const SIZE := Vector2i(145,145)
# Each sheet has its own cell size and row boundaries. Coordinates below are
# local source pixels, measured from each crop, never from a specific NPC.
const SHEETS := {
	"faces":[296,2,291,[[0,288],[296,288],[590,288]]],
	"women":[418,0,418,[[0,415],[418,402],[821,433]]],
	"highlands":[296,0,293,[[0,299],[300,288],[590,297]]]
}
# Sheet, column, render width, then front / right / rear landmarks:
# neck root x/y, skull centre x, eye line y, hair attachment x/y.
# Profiles use the ear axis and underside of the jaw instead of the painted
# neck tip. Otherwise a long or sloping cutout pushes the whole face forward.
const FACES := [
	["faces",0,49,[158,269,153,166,154,45],[151,221,148,150,107,51],[153,268,151,157,149,54]],
	["faces",1,51,[161,260,158,125,149,37],[145,224,148,124,87,42],[151,265,152,130,148,37]],
	["women",0,45,[220,391,219,211,129,109],[210,327,214,184,130,147],[215,396,214,212,165,237]],
	["women",1,46,[210,391,210,206,119,103],[188,329,206,182,95,158],[211,397,211,210,154,232]],
	["faces",4,51,[139,258,137,136,141,52],[137,225,132,133,99,59],[136,258,137,132,141,56]],
	["women",2,44,[209,390,209,210,123,91],[194,332,210,185,116,99],[209,394,209,207,177,87]],
	["highlands",0,47,[161,276,160,148,100,77],[134,242,143,132,87,85],[156,265,155,145,104,83]],
	["highlands",1,49,[151,270,151,148,117,52],[132,234,149,132,110,46],[151,266,151,144,150,41]],
	["highlands",2,45,[155,275,155,164,62,116],[133,244,149,142,69,107],[150,268,150,152,58,116]],
	["highlands",3,51,[146,272,146,136,104,81],[108,234,134,128,77,87],[145,261,145,135,101,76]],
	["highlands",4,46,[142,275,142,155,79,113],[127,243,144,136,61,142],[143,266,143,152,126,182]],
	["highlands",5,45,[150,276,150,161,86,108],[133,245,149,141,70,156],[148,270,148,155,124,187]]
]
# A piece attaches at its painted contact point, which can be far from its centre.
# Headwear entries: view crops (front / right / rear), width relative to head, seat u/v.
# Pins: sheet, crop, relative width, attachment, seat u/v.
const HATS := [
	["headwear", [Rect2i(21,119,256,89),Rect2i(19,358,251,79),Rect2i(21,596,257,86)],1.54,"brim",0.50,0.92],
	["ornaments",Rect2i(443,82,367,227),0.75,"crown",0.5,0.56],
	["ornaments",Rect2i(832,64,391,254),0.54,"pin",0.37,0.61],
	["headwear",[Rect2i(277,125,238,120),Rect2i(275,356,258,122),Rect2i(279,590,237,141)],1.20,"band",0.69,0.44],
	["ornaments",Rect2i(441,342,369,390),0.46,"pin",0.47,0.53],
	["ornaments",Rect2i(850,416,362,163),0.62,"knot",0.50,0.78],
	["headwear",[Rect2i(548,68,196,154),Rect2i(566,304,178,174),Rect2i(549,542,195,169)],0.83,"cap",0.5,0.85],
	["headwear",[Rect2i(787,102,204,123),Rect2i(794,331,201,147),Rect2i(792,572,198,132)],0.92,"cap",0.5,0.80],
	["headwear",[Rect2i(1007,102,267,126),Rect2i(1008,331,269,132),Rect2i(1007,572,270,139)],1.31,"brim",0.5,0.94],
	["headwear",[Rect2i(1283,84,233,148),Rect2i(1291,313,229,171),Rect2i(1284,558,231,160)],0.98,"cap",0.50,0.84],
	["travel",Rect2i(13,408,344,246),0.50,"pin",0.54,0.54],
	["travel",Rect2i(380,384,335,290),0.58,"pin",0.50,0.68],
	["travel",Rect2i(728,414,356,215),0.84,"crown",0.50,0.61],
	["travel",Rect2i(1104,395,318,261),0.48,"pin",0.65,0.48],
	["trinkets",Rect2i(26,29,326,265),0.46,"pin",0.54,0.57],
	["trinkets",Rect2i(366,14,331,283),0.51,"pin",0.58,0.53],
	["trinkets",Rect2i(719,39,366,222),0.66,"crown",0.50,0.69],
	["trinkets",Rect2i(1093,43,323,210),0.54,"knot",0.50,0.75],
	["trinkets",Rect2i(47,305,333,338),0.54,"pin",0.43,0.61],
	["trinkets",Rect2i(396,323,338,320),0.57,"pin",0.53,0.46]
]

static func assemble(faces: Image, material: Image, person: int, hat: int, row: int, magnification:int=1) -> Dictionary:
	# 对话近景直接从原始五官、发饰图按比例读取，不把 160 像素行走格放大。
	var m:=magnification
	var pivot:=PIVOT*m
	var canvas:=SIZE*m
	var view:=2 if row==2 else (0 if row==0 else 1)
	var entry:Array=FACES[person]
	var sheet:Array=SHEETS[entry[0]]
	var fit:Array=entry[3+view]
	var width:int=entry[2]*m
	var row_crop:Array=sheet[3][view]
	var scale:=width/float(sheet[2])
	var face:=faces.get_region(Rect2i(entry[1]*sheet[0]+sheet[1],row_crop[0],sheet[2],row_crop[1]))
	face.resize(width,roundi(row_crop[1]*scale),Image.INTERPOLATE_LANCZOS)
	var profile:=view==1
	var root:=Vector2i(roundi(fit[0]*scale),roundi(fit[1]*scale))
	# Seat the collar two paint pixels below the jaw, just in front of the ear.
	if profile: root+=Vector2i(1,2)*m
	var origin:=pivot-root
	var mid:=origin.x+roundi(fit[2]*scale)
	var eyes:=origin.y+roundi(fit[3]*scale)
	var guard:=Rect2i(mid+(6 if profile else -11)*m,eyes-3*m,(13 if profile else 23)*m,7*m)
	var base:=Image.create(canvas.x,canvas.y,false,Image.FORMAT_RGBA8)
	base.blit_rect(face,Rect2i(Vector2i.ZERO,face.get_size()),origin)
	# Soften the cut edge of the painted neck into the inner collar.
	for y in range(-3*m,origin.y+face.get_height()-pivot.y):
		for x in range(-16*m,16*m+1):
			var point:=pivot+Vector2i(x,y)
			var pixel:=base.get_pixelv(point)
			var depth:=clampf((y+3.0*m+absf(x)*0.18)/(8.0*m),0.0,1.0)
			pixel=pixel.darkened(depth*0.23)
			pixel.a*=1.0-smoothstep(0.5,1.0,depth)
			base.set_pixelv(point,pixel)
	var worn:=Image.create(canvas.x,canvas.y,false,Image.FORMAT_RGBA8)
	if hat>0:
		var piece:Array=HATS[hat-1]
		var crop:Rect2i=piece[1][view] if piece[1] is Array else piece[1]
		var sprite:=material.get_region(crop)
		var kind:String=piece[3]
		var w:=roundi(width*piece[2])
		var h:=roundi(w*float(crop.size.y)/crop.size.x)
		if kind=="band" and not profile: w=roundi(w*0.90)
		if profile and kind=="crown": w=roundi(w*0.68)
		if profile and kind=="cap": h=roundi(h*0.87)
		if kind=="brim": h=roundi(h*0.90)
		sprite.resize(w,h,Image.INTERPOLATE_LANCZOS)
		var contact:=Vector2i(mid,eyes-7*m)
		var seat:=Vector2i(roundi(w*piece[4]),roundi(h*piece[5]))
		match kind:
			"cap","brim","band":
				if view==2: contact.y+=4*m
				if profile: contact.y+=2*m
				if kind=="brim": contact.y+=m
				if kind=="band":
					contact.y-=m
					if view==2: seat.y=roundi(h*0.48)
			"crown": contact+=Vector2i(6 if profile else 0,-5)*m
			"knot":
				# Twin buns and low hairlines start further down the crop.
				contact=Vector2i(origin.x+roundi(fit[4]*scale),origin.y+7*m)
				while contact.y<eyes-7*m and base.get_pixel(contact.x,contact.y-3*m).a<0.5:
					contact.y+=m
			"pin":
				contact=origin+Vector2i(roundi(fit[4]*scale),roundi(fit[5]*scale))
				if view!=2: contact.x=mini(contact.x,mid-8*m)
				contact.y=mini(contact.y,eyes-8*m)
		var at:=contact-seat
		# Check real alpha, not the bounding box of a brim or a dangling ornament.
		if view!=2:
			for y in range(h-1,-1,-1):
				if at.y+y<guard.position.y: break
				for x in range(maxi(0,guard.position.x-at.x),mini(w,guard.end.x-at.x)):
					if sprite.get_pixel(x,y).a>0.12:
						at.y=guard.position.y-y-m
						break
		worn.blit_rect(sprite,Rect2i(0,0,w,h),at)
		# Under a closed hat, hide the topknot behind its crown and brim.
		if kind in ["cap","brim"]:
			var trim:=clampi(at.y+h-10*m,origin.y,eyes-4*m)
			base.fill_rect(Rect2i(0,0,canvas.x,trim),Color.TRANSPARENT)
	if row==1:
		base.flip_x()
		worn.flip_x()
		guard.position.x=canvas.x-guard.end.x
	var combined:=base.duplicate() as Image
	combined.blend_rect(worn,Rect2i(Vector2i.ZERO,canvas),Vector2i.ZERO)
	return {"image":combined,"face":base,"gear":worn,"eyes":guard}
