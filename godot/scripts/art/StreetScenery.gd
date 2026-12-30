class_name StreetScenery
extends Node2D

## 街道装饰独立按落地位置排序。无碰撞、无交互，不注册为额外的商店。
var frame:int
var art:AtlasTexture
var box:Rect2
var district:String
var pennant:=Color.TRANSPARENT

static func mount(w:World,area:Rect2) -> void:
	var stage:=w.street_props
	var wanted:=area.grow(470)
	for id:String in FiveRegions.TOWNS:
		var p:=TerrainLayers.center(FiveRegions.destination(id))
		if not area.has_area() or not wanted.has_point(p):
			if stage.has(id):
				for item:StreetScenery in stage[id]:
					item.hide()
					item.queue_free()
				stage.erase(id)
			continue
		if stage.has(id): continue
		stage[id]=[]
		for entry in RegionArt.street_items(id):
			var item:=StreetScenery.new()
			item.frame=entry[0]
			item.district=id
			item.art=RegionArt.street_sprite(item.frame)
			item.position=p+Vector2(entry[1],entry[2])
			item.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
			var width:float=entry[3]
			var h:=width*item.art.get_height()/item.art.get_width()
			if item.frame in [12,13,14]: h=166.0
			# 图集四周有留白。脚点对齐图中轮子、树根和井脚。
			var inset:=h*(0.02 if item.frame<0 else (0.09 if item.frame in [38,39,45] else 0.042))
			item.box=Rect2(-width*0.5,-h+inset,width,h)
			item.material=w.sun.nearby
			w.props.add_child(item)
			stage[id].append(item)

func _draw() -> void:
	if pennant.a>0.:
		var tip:=Vector2(0,box.position.y-26)
		draw_line(tip,tip+Vector2(0,34),Color("513929"),3.)
		draw_line(tip+Vector2(-1,1),tip+Vector2(-1,31),Color("a68660"),1.)
		draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(24,3),tip+Vector2(18,10),tip+Vector2(24,16),tip+Vector2(0,14)]),pennant.darkened(0.15))
		draw_line(tip+Vector2(2,1),tip+Vector2(21,3),Color("e9cb89"),1.5,true)
	draw_texture_rect(art,box,false)
