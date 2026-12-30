class_name DevProbe
extends Control

## 只读屏幕叠层。格子颜色表示玩家站在格心时的实际碰撞结果。
var game: Node
var sample_cell := Vector2i.ZERO
var blocked := false

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	UIStyle.fill(self)

func _draw() -> void:
	var view:=get_viewport().get_canvas_transform()
	var zoom:=view.get_scale().x
	var cursor:=get_local_mouse_position()
	if not Rect2(Vector2.ZERO,size).has_point(cursor): cursor=size*0.5
	var p:Player=game.player
	var world:World=game.world
	sample_cell=TerrainLayers.cell_at(view.affine_inverse()*cursor)
	var width:=GameData.TILE*zoom
	var half:=Vector2.ONE*width*0.5
	for y in range(-2,3):
		for x in range(-2,3):
			var pos:=TerrainLayers.center(sample_cell+Vector2i(x,y))
			var hit:=world.collides(pos.x,pos.y,p.radius,true)
			var selected:=x==0 and y==0
			if selected: blocked=hit
			var tint:=UIStyle.RED if hit else UIStyle.JADE
			var rect:=Rect2(view*pos-half,half*2)
			draw_rect(rect,Color(tint,0.27 if hit else 0.08))
			draw_rect(rect,Color(tint,1.0 if selected else 0.45),false,2.0 if selected else 1.0)
	for actor in [p]+game.active_npcs()+game.active_enemies():
		if actor.dead or not actor.is_visible_in_tree(): continue
		var center:Vector2=view*actor.position
		if not get_viewport_rect().grow(64).has_point(center): continue
		var tint:=UIStyle.JADE if actor==p else (UIStyle.RED if actor is Enemy or actor.hostile else UIStyle.GOLD)
		draw_arc(center,actor.radius*zoom,0,TAU,32,tint,2,true)
		draw_circle(center,2.0,tint)
	for pr in game.projectiles:
		var center:Vector2=view*pr.pos
		var tint:=UIStyle.JADE if pr.owner=="player" else UIStyle.RED
		draw_arc(center,pr.r*zoom,0,TAU,24,tint,1.5,true)
		draw_line(center,view*(pr.pos+pr.vel*0.1),tint,1.5,true)
	var caption:="格 %s   ·   %s"%[sample_cell,"格心阻挡" if blocked else "格心可站立"]
	var offset:=Vector2(20,22)
	if cursor.x>size.x-250: offset.x=-234
	if cursor.y>size.y-165: offset.y=-112
	var origin:=(cursor+offset).clamp(Vector2(6,6),size-Vector2(220,38))
	draw_rect(Rect2(origin,Vector2(214,32)),UIStyle.HUD_BG)
	draw_string(ThemeDB.fallback_font,origin+Vector2(8,21),caption,HORIZONTAL_ALIGNMENT_LEFT,199,14,UIStyle.RED if blocked else UIStyle.JADE)
