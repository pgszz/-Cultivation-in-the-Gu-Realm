class_name WarPost
extends Node2D

## 狼潮期间在古月寨广场张榜。收场后仍能结清未兑的战功。
var game:Node
var fort:=false

func setup(main:Node) -> void:
	game=main
	if not fort:
		var storehouse:=WarPost.new()
		storehouse.fort=true
		storehouse.setup(main)
	position=MountainJourney.house("home").pos if fort else WolfTide.SQUARE
	z_index=1
	visible=false
	game.add_child(self)

func _process(_delta:float) -> void:
	visible=game.running and game.world.on_surface() and game.timeline.stage>=3 and game.fog.can_see(position)
	if fort: visible=visible and game.timeline.tide.fort_active()
	if visible and not game.paused: queue_redraw()

func _fortifications() -> void:
	for side:int in [-1,1]:
		var x:=side*60
		for j in 6:
			var a:=Vector2(x+side*(j-3)*10,7)
			draw_line(a,a+Vector2(0,-33-(j%2)*4),Color("392b21"),10)
			draw_line(a,a+Vector2(0,-31-(j%2)*4),Color("866642"),7)
			draw_line(a+Vector2(-2,0),a+Vector2(-2,-28),Color("b78f5a"),1.5)
		for h in [-3,-22]:
			draw_line(Vector2(x-32,h),Vector2(x+32,h),Color("382f25"),6)
			draw_line(Vector2(x-32,h-1),Vector2(x+32,h-1),Color("b4874e"),2)
		draw_line(Vector2(x,-9),Vector2(x,-86),Color("d4a364"),3)
		var flutter:=3.0*sin(game.timeline.clock*3.0+side)
		draw_colored_polygon(PackedVector2Array([Vector2(x,-86),Vector2(x+side*28,-79+flutter),Vector2(x,-66)]),Color("9c3c2b"))
	draw_rect(Rect2(-36,-58,72,24),Color("2c271e"))
	draw_rect(Rect2(-36,-58,72,24),Color("cd9e57"),false,1.5)
	draw_string(ThemeDB.fallback_font,Vector2(-36,-40),"守寨竹楼",HORIZONTAL_ALIGNMENT_CENTER,72,15,UIStyle.GOLD)

func _draw() -> void:
	if fort:
		_fortifications()
		return
	draw_set_transform(Vector2(0,-3),0,Vector2(1,0.24))
	draw_circle(Vector2.ZERO,64,Color(0.02,0.05,0.05,0.45))
	draw_set_transform(Vector2.ZERO)
	for x in [-48,0,48]:
		draw_rect(Rect2(x-6,-8,12,10),Color("60665c"))
		draw_line(Vector2(x,0),Vector2(x,-93),Color("422e24"),6)
		draw_line(Vector2(x-1,0),Vector2(x-1,-93),Color("9d7745"),2)
	for side in [-1,1]:
		var x:int=24*side
		var wind:=sin(game.timeline.clock*2.8+side)*3.0
		var bg:=Color("74352c") if side<0 else Color("21534e")
		var cloth:=PackedVector2Array([Vector2(x-19,-81),Vector2(x+19,-81),Vector2(x+19+wind,-11),Vector2(x+wind,-17),Vector2(x-19+wind,-11)])
		draw_colored_polygon(cloth,bg)
		draw_polyline(cloth,Color("d4ae68"),1.6,true)
		var title:="战功榜" if side<0 else "物资榜"
		for i in 3:
			draw_string(ThemeDB.fallback_font,Vector2(x-14+wind*i/3.0,-62+i*19),title[i],HORIZONTAL_ALIGNMENT_CENTER,28,16,Color("ffe2a2"))
	draw_line(Vector2(-58,-84),Vector2(58,-84),Color("543627"),7)
	draw_line(Vector2(-58,-86),Vector2(58,-86),Color("bc955c"),2)
	for side in [-1,1]:
		draw_circle(Vector2(side*54,-87),4,Color("efbd65"))
