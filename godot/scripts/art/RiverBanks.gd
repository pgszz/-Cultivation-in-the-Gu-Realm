class_name RiverBanks
extends Node2D

## 四个格心之间为一片浅滩。只提交水陆相接的面，河色和桥位均取实际地表。
## 动态水线不参与水深、过桥和攻击判定。深水与沿岸共享世界坐标，镜头移动不重置相位。
const W:=GameData.MAP_W
const WET:=GameData.T_WATER
const DYE:=SouthTerrain.RED|SouthTerrain.BLUE|SouthTerrain.YELLOW
var edge:=ShaderMaterial.new()
var mesh:ArrayMesh
var points:=PackedVector2Array()
var info:=PackedColorArray()
var uv:=PackedVector2Array()
var triangles:=PackedInt32Array()

func _ready() -> void:
	edge.shader=preload("res://assets/landscape/river_bank.gdshader")
	material=edge

func animate(game:Node) -> void:
	if mesh==null: return
	edge.set_shader_parameter("clock",0. if game.low_quality else fposmod(game.weather.now,3600.0))
	edge.set_shader_parameter("surge",1. if game.weather.kind in ["rain","storm","tsunami","wind"] else 0.)

func _quad(w:World,x:int,y:int,i:int,mask:int) -> void:
	var anchors:=w.bridge_tiles
	var deck:=int(anchors.has(i))+2*int(anchors.has(i+1))+4*int(anchors.has(i+W))+8*int(anchors.has(i+W+1))
	if deck==15: return
	var river:=w.south_terrain.rivers
	var flow:=(river[i]|river[i+1]|river[i+W]|river[i+W+1])&DYE
	if deck==0 and y>=NorthTerrain.PASS: w.details.crossing.shore(x,y,mask)
	var color:=Color("629c9e") if y<NorthTerrain.PASS else SouthTerrain.river_ink(x,y,flow)
	if y>=359 and y<479 and x>=0 and x<160: color=color.lerp(Color("987232"),0.55)
	color.a=float(mask+deck*16)/255.
	var base:=points.size()
	var at:=Vector2(x*32+16,y*32+16)
	points.append_array(PackedVector2Array([at,at+Vector2(32,0),at+Vector2(32,32),at+Vector2(0,32)]))
	uv.append_array(PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]))
	info.append_array(PackedColorArray([color,color,color,color]))
	triangles.append_array(PackedInt32Array([base,base+1,base+2,base,base+2,base+3]))

func rebuild(w:World,area:Rect2i) -> void:
	points.clear()
	info.clear()
	uv.clear()
	triangles.clear()
	mesh=null
	var region:=GameData.NORTH_RECT if area.position.y<NorthTerrain.PASS else GameData.SOUTH_RECT
	var bounds:=area.intersection(Rect2i(region.position,region.size-Vector2i.ONE))
	var tiles:=w.map
	for y in range(bounds.position.y,bounds.end.y):
		var row:=GameData.surface_index(0,y)
		for x in range(bounds.position.x,bounds.end.x):
			var i:=row+x
			var wet:=tiles[i]==WET
			if (tiles[i+1]==WET)==wet and (tiles[i+W]==WET)==wet and (tiles[i+W+1]==WET)==wet: continue
			var mask:=int(wet)+2*int(tiles[i+1]==WET)+4*int(tiles[i+W]==WET)+8*int(tiles[i+W+1]==WET)
			_quad(w,x,y,i,mask)
	if not points.is_empty():
		var data:=[]
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX]=points
		data[Mesh.ARRAY_TEX_UV]=uv
		data[Mesh.ARRAY_COLOR]=info
		data[Mesh.ARRAY_INDEX]=triangles
		mesh=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	queue_redraw()

func _draw() -> void:
	if mesh!=null: draw_mesh(mesh,null)
