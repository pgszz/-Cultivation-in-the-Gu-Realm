class_name BodyDiagram
extends Control

signal part_selected(id: String)

const FIGURE := preload("res://assets/ui/meridian_figure.png")
# 标记使用原画的像素坐标。正面朝向，角色左侧在画面右方。
const POINTS := {
	"head":Vector2(509,97), "neck":Vector2(508,252),
	"eye_r":Vector2(484,148), "eye_l":Vector2(533,148),
	"ear_r":Vector2(450,163), "ear_l":Vector2(566,163),
	"nose":Vector2(509,174), "mouth":Vector2(509,199),
	"torso":Vector2(509,419), "pelvis":Vector2(511,617), "groin":Vector2(511,746),
	"hand_r":Vector2(280,562), "hand_l":Vector2(729,562),
	"leg_r":Vector2(393,1036), "leg_l":Vector2(626,1036)
}
# 伤痕按原画的肌肉、腰带和裤腿定位，避开选中引线的落点。xy 为中心，zw 为贴花尺寸。
const WOUNDS := {
	"head":Vector4(501,115,72,38), "neck":Vector4(508,250,80,53),
	"eye_r":Vector4(481,156,48,39), "eye_l":Vector4(536,156,48,39),
	"ear_r":Vector4(454,166,26,37), "ear_l":Vector4(561,166,26,37),
	"nose":Vector4(508,176,37,32), "mouth":Vector4(508,201,46,25),
	"torso":Vector4(478,375,214,151), "pelvis":Vector4(461,627,131,76),
	"groin":Vector4(513,754,105,92),
	"hand_r":Vector4(332,441,86,108), "hand_l":Vector4(686,441,86,108),
	"leg_r":Vector4(410,920,171,167), "leg_l":Vector4(604,920,171,167)
}
const FACE := ["eye_l","eye_r","nose","mouth","ear_l","ear_r"]
const STUMPS := {
	"hand_r":Vector2(344,427), "hand_l":Vector2(669,427),
	"leg_r":Vector2(414,934), "leg_l":Vector2(600,934)
}
const SIDES := [
	["head","eye_r","ear_r","nose","torso","hand_r","groin","leg_r"],
	["neck","eye_l","ear_l","mouth","pelvis","hand_l","next","leg_l"]
]
var body: BodyComponent
var selected := "torso"
var hovered := ""
var hit_regions := {}
var buttons := {}
var _figure: ImageTexture
var _silhouette:=BitMap.new()
var _origin := Vector2.ZERO
var _scale := 1.0
var _blood_clock := 0.0

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_blood_clock+=delta
	queue_redraw()

func _ready() -> void:
	set_process(false)
	InjuryArt.prepare()
	# 缩小经脉细线和面部时保留平滑边缘，导入设置不依赖本地缓存。
	var image:=FIGURE.get_image()
	_silhouette.create_from_image_alpha(image,0.65)
	image.generate_mipmaps()
	_figure=ImageTexture.create_from_image(image)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_exited.connect(func(): highlight(""))
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	if size.x<1 or size.y<1: return
	var width:=clampf(size.x*0.235,144,172)
	var step:=(size.y-12)/8.0
	_scale=minf((size.y-14)/1536.0,(size.x-2*width-36)/720.0)
	_origin=(size-Vector2(1024,1536)*_scale)*0.5
	for side in 2:
		for row in 8:
			var id:String=SIDES[side][row]
			var b:Button=buttons[id]
			b.position=Vector2(10 if side==0 else size.x-width-10,10+row*step).round()
			b.size=Vector2(width,step-8).round()
			if id=="next": continue
			var point:Vector2=_origin+_anchor(id)*_scale
			var extent:=Vector2(8,8) if id in FACE else Vector2(22,22)
			hit_regions[id]=Rect2(point-extent/2,extent)
	queue_redraw()

func _anchor(id: String) -> Vector2:
	return STUMPS[id] if body!=null and body.parts[id].severed else POINTS[id]

static func status_color(status: String) -> Color:
	match status:
		"离断","毁损","重伤": return UIStyle.RED
		"受伤","轻伤": return UIStyle.GOLD
	return UIStyle.JADE

func highlight(id: String) -> void:
	if hovered==id: return
	hovered=id
	queue_redraw()

# 在经脉原图的坐标中沿腋下、裤缝裁剪。微弱的原轮廓保留点选位置。
func _draw_figure() -> void:
	var rect:=Rect2(_origin,Vector2(1024,1536)*_scale)
	var p:=body.parts
	var missing:=false
	for id in STUMPS:
		hit_regions[id]=Rect2(_origin+_anchor(id)*_scale-Vector2(11,11),Vector2(22,22))
		if p[id].severed: missing=true
	if not missing:
		draw_texture_rect(_figure,rect,false)
		return
	draw_texture_rect(_figure,rect,false,Color(0.55,0.72,0.69,0.11))
	var edge:=PackedVector2Array([Vector2.ZERO,Vector2(1024,0)])
	if p.hand_l.severed:
		edge.append_array([Vector2(1024,463),Vector2(648,421),Vector2(638,438),Vector2(617,548),Vector2(681,742),Vector2(714,877)])
	var left_y:=945 if p.leg_l.severed else 1536
	var right_y:=945 if p.leg_r.severed else 1536
	edge.append(Vector2(1024,left_y))
	if left_y!=right_y:
		edge.append(Vector2(509,left_y))
		edge.append(Vector2(509,right_y))
	edge.append(Vector2(0,right_y))
	if p.hand_r.severed:
		edge.append_array([Vector2(300,877),Vector2(331,742),Vector2(398,548),Vector2(374,438),Vector2(366,421),Vector2(0,463)])
	var uv:=PackedVector2Array()
	for point in edge: uv.append(point/Vector2(1024,1536))
	draw_colored_polygon(Transform2D(0,Vector2.ONE*_scale,0,_origin)*edge,Color.WHITE,uv,_figure)

func _draw() -> void:
	if hit_regions.is_empty() or body==null: return
	var center:=size*0.5
	var radius:=minf(size.y*0.43,size.x*0.34)
	for r in [radius,radius-7,radius*0.71]:
		draw_arc(center,r,0,TAU,150,Color("a6c1a220"),1,true)
	for i in 72:
		var direction:=Vector2.from_angle(i*TAU/72)
		draw_line(center+direction*radius,center+direction*(radius+(8 if i%6==0 else 3)),Color("c0bb8433"),1,true)
	_draw_figure()
	for id in WOUNDS:
		if body.part_status(id)=="完好": continue
		var area:Vector4=WOUNDS[id]
		var side:=1.0 if id.ends_with("_l") else -1.0
		var angle:=-side*0.33 if id.begins_with("hand") else 0.0
		var cloth:bool=id.begins_with("leg") or id in ["pelvis","groin"]
		if body.parts[id].severed:
			var joint:Vector2=STUMPS[id]
			var width:=144 if cloth else 74
			draw_set_transform(_origin+joint*_scale,0.0 if cloth else side*0.12,Vector2.ONE*_scale)
			InjuryArt.draw_wound(self,body,id,Vector2(width,55),cloth,_blood_clock,true)
			continue
		var point:=_origin+Vector2(area.x,area.y)*_scale
		draw_set_transform(point,angle,Vector2(-side,1)*_scale)
		InjuryArt.draw_wound(self,body,id,Vector2(area.z,area.w),cloth,_blood_clock,true)
		if body.part_bleed_rate(id)>0 and id in ["torso","hand_l","hand_r","leg_l","leg_r"]:
			var lower:=Vector2(554,492) if id=="torso" else (Vector2(509+side*234,564) if not cloth else Vector2(509+side*119,1118))
			draw_set_transform(_origin+lower*_scale,-0.18,Vector2(side,1)*_scale)
			InjuryArt.stamp(self,InjuryArt.STAIN,Vector2.ZERO,Vector2(area.z,area.w)*0.72,Color(1.15,0.8,0.78,0.86))
			InjuryArt.stamp(self,InjuryArt.TEAR if cloth else InjuryArt.SCRATCH,Vector2.ZERO,Vector2(area.z,area.w)*0.68)
	draw_set_transform(Vector2.ZERO)
	_marker(selected,UIStyle.JADE)
	if hovered!="" and hovered!=selected: _marker(hovered,UIStyle.GOLD)

func _marker(id: String, tint: Color) -> void:
	var point:Vector2=hit_regions[id].get_center()
	var r:=4.0 if id in FACE else 7.0
	var rect:Rect2=buttons[id].get_rect()
	var left:=rect.get_center().x<size.x*0.5
	var start:=Vector2(rect.end.x if left else rect.position.x,rect.get_center().y)
	var elbow:=Vector2(start.x+(22 if left else -22),start.y)
	var line:=PackedVector2Array([start,elbow,point+point.direction_to(elbow)*(r+3)])
	draw_polyline(line,Color("0a1b1bc0"),3.5,true)
	draw_polyline(line,tint,1.4,true)
	draw_circle(start,3,tint,true,-1,true)
	draw_arc(point,r+3,0,TAU,32,tint,1.4,true)
	if body.part_status(id)!="完好": return
	draw_circle(point,r,Color("102222"),true,-1,true)
	draw_circle(point,r*0.62,tint,true,-1,true)

# 五官按最近落点判定。其余区域在原画坐标中划分，臂和腿的宽度随轮廓变化。
func part_at(local: Vector2) -> String:
	var p:=(local-_origin)/_scale
	for id in STUMPS:
		if body!=null and body.parts[id].severed and p.distance_to(STUMPS[id])<34: return id
	if p.y<7 or p.y>1530 or p.x<0 or p.x>=1024: return ""
	if not _silhouette.get_bit(int(p.x),int(p.y)): return ""
	var x:=absf(p.x-509)
	var side:="_l" if p.x>=509 else "_r"
	if p.y<228:
		if x>83: return ""
		var nearest:="head"
		var distance:=22.0
		for id in FACE:
			var d:=p.distance_to(POINTS[id])
			if d<distance:
				nearest=id
				distance=d
		return nearest
	if p.y<279: return "neck" if x<60 else ""
	if p.y<866:
		var arm_center:=clampf(151.0+(p.y-345.0)*0.37,151,320)
		if p.y>297 and absf(x-arm_center)<54: return "hand"+side
		if x>128: return ""
		if p.y<581: return "torso"
		if p.y<687: return "pelvis"
		if x<48 and p.y<810: return "groin"
	if x>224 or (p.y>897 and x<16): return ""
	if p.y>1250 and (x<71 or x>226): return ""
	return "leg"+side

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var id:=part_at(event.position)
		highlight(id)
		mouse_default_cursor_shape=CURSOR_ARROW if id=="" else CURSOR_POINTING_HAND
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var id:=part_at(event.position)
		if id!="":
			part_selected.emit(id)
			accept_event()
