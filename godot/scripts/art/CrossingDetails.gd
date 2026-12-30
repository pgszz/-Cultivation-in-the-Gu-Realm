class_name CrossingDetails
extends Node2D

## 从实地桥格向四周检查水面，仅在临水边缘搭桩、架梁。桥头、路口和桥中间保持敞开。
## 随视野保留一份绘图命令，跨块的长栏共用世界相位。
const SIDES:=[Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]
const STEP:=[-1,1,-GameData.MAP_W,GameData.MAP_W]
const WOOD:=Color("b79571")
const REEDS:=[Color("c4d68e"),Color("9eb584"),Color("f4e6af"),Color("b6c784")]
var rails:Dictionary={}
var rushes:Array[Vector3i]=[]

func begin() -> void:
	rails.clear()
	rushes.clear()
	queue_redraw()

func record(w:World,x:int,y:int,i:int) -> void:
	for side in 4:
		var neighbor:int=i+STEP[side]
		if w.map[neighbor]==GameData.T_WATER and not w.bridge_tiles.has(neighbor):
			rails[Vector3i(x,y,side)]=true

func shore(x:int,y:int,wet:int) -> void:
	if wet in [6,9]: return
	var v:=LandscapeArt.variety(Vector2i(x,y))
	if v%6>0: return
	# 格心插值的等水位线在角点附近偏向孤立的那一格。
	var d:=Vector2(int((wet&10)!=0)-int((wet&5)!=0),int((wet&12)!=0)-int((wet&3)!=0))
	if wet in [7,11,13,14]:
		var dry:=15^wet
		d=Vector2(-1 if dry&5 else 1,-1 if dry&3 else 1)
	var p:=Vector2i(Vector2(x*32+32,y*32+32)+d*(6 if wet in [1,2,4,8,7,11,13,14] else -3))
	rushes.append(Vector3i(p.x,p.y,v))

func _rim(key:Vector3i) -> void:
	var side:=key.z
	var across:=side>=2
	var normal:=Vector2(SIDES[side])
	var along:=Vector2.RIGHT if across else Vector2.DOWN
	var base:=Vector2(key.x*32+16,key.y*32+16)+normal*15.5-along*16
	var axis:=Vector3i(1,0,0) if across else Vector3i(0,1,0)
	var first:=not rails.has(key-axis)
	var last:=not rails.has(key+axis)
	var even:=posmod(key.x if across else key.y,2)==0
	var full:=even and not last
	if not even and not first: return
	var length:=64.0 if full else 32.0
	var shade:=base+normal*3.
	draw_line(shade,shade+along*length,Color("0c232769"),6.0,true)
	draw_line(shade+normal*3.,shade+normal*3.+along*length,Color("10232838"),5.0,true)
	var rail:=LandscapeArt.frame(LandscapeArt.CROSSING,2)
	var post:=LandscapeArt.frame(LandscapeArt.CROSSING,3)
	var height:=16.0 if full else 13.
	if across:
		# 下缘有一截潮湿的暗梁，竖向的桩脚伸入水里，栏杆从梁上起。
		if normal.y>0:
			draw_texture_rect_region(LandscapeArt.CROSSING,Rect2(base-Vector2(0,2),Vector2(length,8)),Rect2(357,158,235,21),Color("745848"))
		draw_texture_rect(rail,Rect2(base+Vector2(-2,-height),Vector2(length+4,height*1.37)),false,WOOD)
	else:
		# 纵向看不见整张栏杆的正面。两排细竹用木纹沿轴挤出。
		draw_set_transform(base,PI*0.5)
		for dy in [5.0,12.5]:
			draw_texture_rect_region(LandscapeArt.CROSSING,Rect2(-dy,-2,length,4),Rect2(689,129,185,11),WOOD)
		draw_set_transform(Vector2.ZERO)
	var end:=base+along*length
	draw_texture_rect(post,Rect2(base-Vector2(4,16),Vector2(8,21)),false,Color("ceb186"))
	if last or full and not rails.has(key+axis*2):
		draw_texture_rect(post,Rect2(end-Vector2(4,16),Vector2(8,21)),false,Color("c6aa83"))

func _draw() -> void:
	for key:Vector3i in rails: _rim(key)
	if rushes.is_empty(): return
	var reed:=LandscapeArt.frame(LandscapeArt.CROSSING,4)
	for blade in rushes:
		var p:=Vector2(blade.x,blade.y)
		var v:=blade.z
		var height:=float(19+(v>>4)%17)
		var width:=height*(0.68+(v>>6)%10*0.045)
		var tint:Color=REEDS[(v>>9)%REEDS.size()]
		var rect:=Rect2(p-Vector2(width*0.5,height-2),Vector2(width,height))
		if v%4==0: rect.size.x=-width
		draw_texture_rect(reed,Rect2(rect.position.x,p.y-height*0.24,width,height*0.31),false,Color("142a284c"))
		draw_texture_rect(reed,rect,false,tint)
