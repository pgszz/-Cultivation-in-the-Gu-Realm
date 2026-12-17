class_name InjuryArt
extends RefCounted

## 身体页、场景和人物查看共用伤势贴花，原画和角色图集不变。
const SHEET := preload("res://assets/ui/injury_decals.png")
enum { SCRATCH, BRUISE, TEAR, STAIN, DRIP, WRAP }
static var _marks: Array[ImageTexture] = []

static func prepare() -> void:
	if not _marks.is_empty(): return
	var source:=SHEET.get_image()
	if source.is_compressed(): source.decompress()
	source.convert(Image.FORMAT_RGBA8)
	# 分格后去除原素材低透明度的纸色晕边，再独立生成缩略层，避免相邻贴花串色。
	for tile in 6:
		var img:=source.get_region(Rect2i(tile%3*512,512 if tile>=3 else 0,512,512))
		img.resize(128,128,Image.INTERPOLATE_LANCZOS)
		var pixels:=img.get_data()
		for i in range(0,pixels.size(),4):
			var opacity:=smoothstep(210,248,pixels[i+3])
			if tile!=WRAP: opacity*=1.0-smoothstep(184,229,pixels[i+1])
			pixels[i+3]=roundi(255*opacity)
		img.set_data(128,128,false,Image.FORMAT_RGBA8,pixels)
		img.fix_alpha_edges()
		img.generate_mipmaps()
		_marks.append(ImageTexture.create_from_image(img))

static func stamp(canvas: CanvasItem, which: int, point: Vector2, extent: Vector2, tint: Color = Color.WHITE) -> void:
	canvas.draw_texture_rect(_marks[which],Rect2(point-extent*0.5,extent),false,tint)

# 在部位局部坐标内绘制。绷带只覆盖尚未恢复的位置，兼容全身止血留下的 bandaged 标志。
static func draw_wound(canvas: CanvasItem, body: BodyComponent, id: String, extent: Vector2, cloth: bool, clock: float, diagram: bool) -> void:
	var part:Dictionary=body.parts[id]
	var loss:=1.0-float(part.hp)/float(part.max_hp)
	var rate:=body.part_bleed_rate(id)
	var phase:=fposmod(clock*clampf(0.55+rate*0.25,0.55,2.1)+id.hash()%17*0.1,1.0) if diagram and rate>0 else 0.0
	draw_mark(canvas,extent,loss,cloth,rate>0,part.bandaged,diagram,phase)

static func draw_mark(canvas: CanvasItem, extent: Vector2, loss: float, cloth: bool, bleeding: bool, bandaged: bool, diagram: bool = false, phase: float = 0.0) -> void:
	var wounded:=extent*lerpf(0.62,1.08,loss)
	var center:=Vector2.ZERO
	if not cloth:
		stamp(canvas,BRUISE,center,extent*1.14,Color(1,0.91,0.94,0.26+loss*0.64))
	if bleeding:
		stamp(canvas,STAIN,center,wounded*1.12,Color(1.1,0.79,0.77,0.95))
	if cloth:
		var fabric:=Color.WHITE if diagram else Color(0.91,0.86,0.68)
		stamp(canvas,TEAR,center,wounded,Color(fabric,0.55+loss*0.45))
	else:
		stamp(canvas,SCRATCH,center,wounded,Color(1,0.92,0.86,0.94))
	if bandaged:
		var wrap_size:=Vector2(extent.x*1.29,extent.y*0.91)
		stamp(canvas,WRAP,center,wrap_size)
		stamp(canvas,STAIN,center,extent*0.52,Color(0.74,0.6,0.52,0.25+0.5*loss))
	elif bleeding:
		var length:=extent.y*(0.82+phase*0.28 if diagram else 0.9)
		var drip_size:=Vector2(extent.x*0.62,length)
		stamp(canvas,DRIP,Vector2(0,length*0.3),drip_size,Color(1.29,0.87,0.74,1))
		if diagram:
			var tip:=Vector2(-extent.x*0.036,length*0.63+extent.y*0.25*pow(phase,4))
			canvas.draw_circle(tip,clampf(extent.x*0.043,2,6),Color(0.88,0.115,0.07,1.0-pow(phase,7)),true,-1,true)

static func draw_drop(canvas: CanvasItem, pos: Vector2, phase: float) -> void:
	var height:=2.8+phase*2.8
	canvas.draw_texture_rect_region(_marks[DRIP],Rect2(pos-Vector2(1.45,height*0.85),Vector2(2.9,height)),Rect2(50,91,12,20),Color(1.2,0.85,0.82,1))
