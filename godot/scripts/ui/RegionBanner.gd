class_name RegionBanner
extends Control

## 不把文字烘进插图，街市名、当值住民和服务随入口变化。
const SCROLL := preload("res://assets/regions/banners.png")
const STRIPS := {"south":0,"north":1,"central":2,"west":3,"east":4}
var region:="south"
var heading:=""
var caption:=""
var icon:Texture2D

func _init() -> void:
	custom_minimum_size.y=106
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	visible=false

func configure(key:String,place:String,info:String,art:Texture2D=null) -> void:
	region=key
	heading=place
	caption=info
	icon=art
	visible=true
	queue_redraw()

static func strip(key:String) -> Rect2:
	var row:int=STRIPS.get(key,0)
	return Rect2(0,roundf(row*250.8)+3,1254,244)

func _draw() -> void:
	draw_texture_rect_region(SCROLL,Rect2(Vector2.ZERO,size),strip(region))
	var left:=Color("061a1cf6")
	var right:=Color("061a1c00")
	draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(size.x*0.85,0),Vector2(size.x*0.85,size.y),Vector2(0,size.y)]),PackedColorArray([left,right,right,left]))
	var font:=ThemeDB.fallback_font
	var x:=14
	if icon!=null:
		var dims:=icon.get_size()
		dims*=minf((size.y-8)/dims.y,102.0/dims.x)
		draw_texture_rect(icon,Rect2(Vector2(55,size.y*0.5)-dims*0.5,dims),false)
		x=114
	var color:Color=WorldLore.REGIONS[region].color
	draw_line(Vector2(x,13),Vector2(x,31),color.lightened(0.4),3)
	for line in [[WorldLore.REGIONS[region].name+"   /   "+caption,28,14,Color("ffe4ac"),8],[heading,65,26,Color("ffefcf"),0],["行旅见闻   ·   "+WorldLore.REGIONS[region].wall,91,13,Color("d5eee5"),0]]:
		var p:=Vector2(x+line[4],line[1])
		draw_string_outline(font,p,line[0],HORIZONTAL_ALIGNMENT_LEFT,size.x-x-12,line[2],5,Color("0e201eb0"))
		draw_string(font,p,line[0],HORIZONTAL_ALIGNMENT_LEFT,size.x-x-12,line[2],line[3])
	draw_rect(Rect2(Vector2.ZERO,size),Color("d8bc7ca0"),false,1)
