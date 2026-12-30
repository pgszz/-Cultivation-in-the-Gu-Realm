class_name PaintedPortrait
extends Control

## 头像和人物画幅共用一个裁切规则。以眼睛为中心取景，不能把相邻格的像素带进来。
var texture:AtlasTexture:
	set(value):
		if value!=texture:
			texture=value
			queue_redraw()
var close_up:=false
var selected:=false:
	set(value):
		selected=value
		queue_redraw()
var fade:=0.0
var highlight:=false
var _wash:GradientTexture2D

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if fade>0:
		_wash=GradientTexture2D.new()
		_wash.fill_to=Vector2.DOWN
		_wash.gradient=Gradient.new()
		_wash.gradient.offsets=PackedFloat32Array([0.0,0.5,1.0])
		_wash.gradient.colors=PackedColorArray([Color("06181800"),Color("07181a99"),Color("061619ff")])
	resized.connect(queue_redraw)

func _draw() -> void:
	if texture==null or size.x<8 or size.y<8: return
	var frame:=PortraitArt.crop(texture,size.aspect(),close_up)
	var bounds:=Rect2(Vector2.ZERO,size)
	draw_texture_rect_region(texture.atlas,bounds,frame)
	if _wash!=null: draw_texture_rect(_wash,Rect2(0,size.y*(1.0-fade),size.x,size.y*fade),false)
	border(self,size,highlight,selected)

static func border(canvas:Control,dimensions:Vector2,accent:bool,chosen:bool) -> void:
	var bounds:=Rect2(Vector2.ZERO,dimensions)
	var ink:=Color("ffdd98") if chosen else Color("bda476")
	canvas.draw_rect(bounds.grow(-1.0),ink if accent or chosen else Color("927d5e"),false,2 if chosen else 1)
	if not chosen and not accent: return
	var d:=minf(10.0,0.06*dimensions.x)
	for corner:Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		var inward:=Vector2.ONE-corner*2
		var c:Vector2=corner*dimensions+inward*d*0.52
		canvas.draw_polyline(PackedVector2Array([c+inward*Vector2(d*1.8,0),c,c+inward*Vector2(0,d*1.8)]),Color("ffe4a9"),1.6,true)
		if accent and dimensions.x>142:
			canvas.draw_circle(c+inward*d*0.52,1.8,ink)
	if chosen:
		canvas.draw_colored_polygon(PackedVector2Array([dimensions,dimensions-Vector2(23,0),dimensions-Vector2(0,23)]),ink)
		canvas.draw_polyline(PackedVector2Array([dimensions-Vector2(12,7),dimensions-Vector2(9,4),dimensions-Vector2(3,12)]),Color("172e2c"),2,true)
