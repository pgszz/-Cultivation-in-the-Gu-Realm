class_name WorldLoading
extends CharacterLoading

## 只对尚未加入场景树的 World 填充数据。主线程持有窗口、画面和所有纹理。
const PAINTING:=preload("res://assets/regions/journey.png")
const STEPS:=[
	"丈量南疆三江与北原山川",
	"铺设中洲山路、西漠商道与东海航线",
	"绘制地表与洞窟行图",
	"安置沿途草木与山石",
	"点亮城镇灯火",
]
const HINTS:=[
	"按 M 打开山志，在五域全图里搜索地名、商铺或营地。",
	"金线引路，遇到岔路也可以离开商道，自行探索。",
	"入东海自动登舟，踏上沙滩便能收帆。气海涡心须绕行。",
	"靠近门牌按 E 进屋。可向柜台住民问路，打听附近的去处。",
	"在山志里点亮沿路指引，或切换成直线方向。",
]
var stage_index:=0
var _detached:World
var _residents:=ResidentFrames.new()
var _brushes:=LandscapeBrushes.new()

func _ready() -> void:
	super._ready()
	title.visible=false
	detail.visible=false
	begin("","")

func _process(delta:float) -> void:
	super._process(delta)
	if _detached!=null:
		_residents.warm()
		_brushes.warm(_detached,Time.get_ticks_usec()+2600)

func prepare() -> World:
	_detached=World.new()
	_detached.name="World"
	_detached.prepare_objects()
	_residents.prepare(PopulationSystem.new().definitions())
	var jobs:=[_detached.generate.bind(true),_detached.generate_domains,_detached.prepare_atlas,_detached.prepare_trees]
	var start:=Time.get_ticks_msec()
	for i in jobs.size():
		stage_index=i
		await get_tree().process_frame
		var since:=Time.get_ticks_msec()
		await perform(jobs[i])
		print("WORLD stage=",i," ms=",Time.get_ticks_msec()-since)
	stage_index=jobs.size()
	await get_tree().process_frame
	var prepared:=_detached
	_detached=null
	print("WORLD data ms=",Time.get_ticks_msec()-start)
	return prepared

func _exit_tree() -> void:
	super._exit_tree()
	if is_instance_valid(_detached): _detached.free()

func _draw() -> void:
	var dims:=Vector2(PAINTING.get_size())
	var fit:=maxf(size.x/dims.x,size.y/dims.y)
	draw_texture_rect(PAINTING,Rect2((size-dims*fit)*0.5,dims*fit),false)
	var font:=ThemeDB.fallback_font
	var margin:=maxf(40,size.x*0.057)
	var y:=size.y-66
	var limit:=size.x-2*margin
	for i in 44:
		draw_rect(Rect2(0,size.y-176+i*4,size.x,4),Color(0.01,0.065,0.085,0.78*smoothstep(0,34,i)))
	draw_string_outline(font,Vector2(margin,y-23),"五 域 行 旅",HORIZONTAL_ALIGNMENT_LEFT,265,27,4,Color("0c2327"))
	draw_string(font,Vector2(margin,y-23),"五 域 行 旅",HORIZONTAL_ALIGNMENT_LEFT,265,27,UIStyle.GOLD)
	draw_string(font,Vector2(margin,y-24),STEPS[stage_index],HORIZONTAL_ALIGNMENT_RIGHT,limit-5,17,UIStyle.INK)
	var step:=limit/float(STEPS.size())
	draw_line(Vector2(margin,y),Vector2(margin+limit,y),Color("659e978c"),2)
	draw_line(Vector2(margin,y),Vector2(margin+stage_index*step,y),UIStyle.GOLD,2)
	var head:=Vector2(margin+step*(stage_index+fposmod(elapsed*0.46,1.0)),y)
	var opacity:=sin(fposmod(elapsed*0.46,1.0)*PI)
	draw_line(head-Vector2(18,0),head,Color(UIStyle.JADE,opacity),2)
	draw_circle(head,3.4,Color(UIStyle.INK,opacity),true,-1,true)
	for i in STEPS.size()+1:
		var p:=Vector2(margin+i*step,y)
		var tint:=UIStyle.GOLD if i<=stage_index else Color("71968e")
		if i==stage_index: draw_circle(p,10.0+sin(elapsed*4)*2,Color(UIStyle.GOLD,0.24),true,-1,true)
		draw_colored_polygon(PackedVector2Array([p+Vector2(0,-5),p+Vector2(5,0),p+Vector2(0,5),p+Vector2(-5,0)]),tint)
	draw_string(font,Vector2(margin,y+34),HINTS[stage_index],HORIZONTAL_ALIGNMENT_LEFT,limit-86,15,Color("c6dfd6"))
	draw_string(font,Vector2(margin,y+34),"%02d / %02d"%[stage_index+1,STEPS.size()],HORIZONTAL_ALIGNMENT_RIGHT,limit,15,UIStyle.GOLD)
