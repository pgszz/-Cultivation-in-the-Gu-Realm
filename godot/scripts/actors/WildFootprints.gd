class_name WildFootprints
extends Node2D

## 短时足迹只来自真实位移。和南境预设的旧痕分开，不写进存档。
const LIFE:=12.0
const LIMIT:=72
var marks:Array[Dictionary]=[]
var game:Node
var refresh_left:=0.0

func setup(main:Node) -> void:
	game=main
	z_index=-4
	name="WildFootprints"
	game.enemies_root.add_child(self)

func clear() -> void:
	marks.clear()
	refresh_left=0
	queue_redraw()

func advance(system:WildlifeSystem,dt:float) -> void:
	refresh_left-=dt
	if refresh_left>0: return
	var step:=0.20-refresh_left
	refresh_left=0.20
	var dirty:=not marks.is_empty()
	var weather:Dictionary=WeatherData.TYPES[game.weather.kind]
	var decay:=step*(3.0 if weather.get("rain",false) or weather.get("danger",false) else 1.0)
	for i in range(marks.size()-1,-1,-1):
		marks[i].left-=decay
		if marks[i].left<=0: marks.remove_at(i)
	for e:Enemy in system.actors.values():
		if e.dead or e.instincts==null: continue
		var d:=e.position-e.instincts.trail_origin
		if d.length_squared()<28*28: continue
		var p:=e.instincts.trail_origin
		e.instincts.trail_origin=e.position
		if d.length_squared()>104*104 or p.distance_squared_to(game.player.position)>720*720: continue
		var cell:=TerrainLayers.cell_at(p)
		var tile:int=game.world.tile_at(cell.x,cell.y)
		if game.world.is_solid_tile(tile) or game.world.road_tiles.has(GameData.surface_index(cell.x,cell.y)) or system.is_safe_area(p): continue
		marks.append({"pos":p,"kind":e.kind,"rot":d.angle()+PI*0.5,"left":LIFE,"scale":clampf(e.radius/15.0,0.60,1.22)})
		while marks.size()>LIMIT: marks.pop_front()
	if dirty or not marks.is_empty(): queue_redraw()

func _draw() -> void:
	if game==null or not game.world.on_surface(): return
	for mark in marks:
		var p:Vector2=mark.pos
		if not game.fog.can_see(p) or not WildInstinct.visible(game.world,game.player.position,p): continue
		var angle:float=mark.rot
		var ink:=Color("352719",0.60*smoothstep(0.0,LIFE*0.88,mark.left))
		var lip:=Color("ffe2a8",ink.a*0.50)
		var kind:String=mark.kind
		draw_set_transform(p,angle,Vector2.ONE*mark.scale)
		if kind in ["deer","boar","rabbit"]:
			for side in [-1,1]:
				var a:=Vector2(side*1.6,-3.4)
				var b:=Vector2(side*2.6,3.1)
				draw_line(a,b+Vector2(0,1.6),lip,3.4,true)
				draw_line(a,b,ink,3.1,true)
		elif kind=="pheasant":
			for side in [-1,0,1]: draw_line(Vector2(0,3),Vector2(side*4,-5+absf(side)*2),ink,1.65,true)
		else:
			draw_circle(Vector2(0,2.6),3.3,lip,true,-1,true)
			draw_circle(Vector2(0,1.5),3.1,ink,true,-1,true)
			for toe in [-1.5,-0.5,0.5,1.5]: draw_circle(Vector2(toe*3.0,-4.7+absf(toe)*1.45),1.37,ink,true,-1,true)
	draw_set_transform(Vector2.ZERO)
