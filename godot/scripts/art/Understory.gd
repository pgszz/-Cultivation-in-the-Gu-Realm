class_name Understory
extends Node2D

# 单张图集、每个视野一张网格。只在越过预载范围或地表受损时重组。
const ATLAS:=preload("res://assets/landscape/understory.png")
const SLICE:=Vector2(1.0/3,0.5)
const SHADOW:=Color("192a2431")
const WARM:=[Color("dbdaad"),Color("efd5a4"),Color("f7e9c0"),Color("bdd5ab")]
const COOL:=[Color("a0c2a4"),Color("becd99"),Color("abd9af"),Color("bad5be")]
var grass:=ShaderMaterial.new()
var layer:ArrayMesh
var points:=PackedVector2Array()
var colors:=PackedColorArray()
var uvs:=PackedVector2Array()
var indices:=PackedInt32Array()

func _ready() -> void:
	grass.shader=preload("res://assets/landscape/brush.gdshader")
	material=grass
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR

func animate(game:Node) -> void:
	grass.set_shader_parameter("phase",fposmod(game.weather.now,3600.0))
	grass.set_shader_parameter("focus",game.player.position)
	grass.set_shader_parameter("gust",0.0 if game.low_quality else (2.15 if game.weather.kind in ["storm","wind"] else 0.9))

func _stamp(foot:Vector2,kind:int,dim:Vector2,tone:Color,flip:bool,skew:float) -> void:
	var id:=points.size()
	var shift:=Vector2(skew,-dim.y)
	var a:=Vector2(dim.x*0.5,0)
	points.append_array(PackedVector2Array([foot-a+shift,foot+a+shift,foot+a,foot-a]))
	var base:=Vector2(kind%3,kind/3)*SLICE
	var x:float=0.985 if flip else 0.015
	uvs.append_array(PackedVector2Array([base+SLICE*Vector2(x,0.16),base+SLICE*Vector2(1.0-x,0.16),
		base+SLICE*Vector2(1.0-x,0.85),base+SLICE*Vector2(x,0.85)]))
	colors.append_array(PackedColorArray([tone,tone,tone,tone]))
	indices.append_array(PackedInt32Array([id,id+1,id+2,id+2,id+3,id]))

func _add_ground(x:int,y:int,tile:int,v:int,along:bool) -> void:
	var point:=Vector2(x*32+4+v%24,y*32+6+(v>>6)%21)
	var cluster:=LandscapeArt.variety(Vector2i(floori(x/4.0),floori(y/4.0)))
	var fern:=tile==GameData.T_TREE
	var kind:=0
	var extent:=float(18+v%18)
	var shade:Color=WARM[(v>>8)%4]
	if fern:
		kind=1 if v%5 else 2
		shade=COOL[(v>>4)%4]
		extent=34+v%32
		point.y+=12
	elif tile==GameData.T_FLOWER:
		kind=2 if v%4 else 3
		extent=24+v%25
	elif tile==GameData.T_ROCK:
		kind=1 if v%3 else 5
		extent=20+v%19
		point+=Vector2(13 if v%2 else -12,11)
	elif tile==GameData.T_DIRT:
		if v%49!=0: return
		kind=4
		extent=29+v%37
		shade=Color("e7d1b4ad")
	else:
		if v%10>(4 if along else (0 if cluster%4 else 5)): return
		if along: kind=[0,0,5,3,0,4,5][(v>>7)%7]
		elif cluster%7==0: kind=[1,0,1,2][(v>>7)%4]
		elif cluster%5==0: kind=3 if v%3 else 0
		else: kind=[0,0,0,1,3,0,4,0,5][(v>>6)%9]
		if kind==1: shade=COOL[cluster%4]
		if cluster%4==0: extent*=1.22
	var dim:=Vector2(extent,extent*(0.55+0.021*float((v>>5)%13)))
	if (fern or along or cluster%4==0) and (v>>2)%3!=0 and tile!=GameData.T_DIRT:
		var other:=point+Vector2(11 if v%2 else -15,5-(v>>2)%17)
		_stamp(other,1 if fern else 0,dim*0.81,shade.darkened(0.08),v%2==0,2)
		if (v>>4)%2==0: _stamp(other+Vector2(-8,7),3,dim*0.6,shade,false,-2)
	if kind!=4: _stamp(point+Vector2(0,2),kind,dim*Vector2(1.1,0.36),SHADOW,v%2==1,-4.0)
	_stamp(point,kind,dim,shade,v%2==1,(v%9-4)*0.68)

func rebuild(world:World,area:Rect2i) -> void:
	points.clear()
	colors.clear()
	indices.clear()
	uvs.clear()
	var tiles:=world.map
	var rect:=area.intersection(GameData.SOUTH_RECT)
	if rect.has_area():
		for y in range(rect.position.y,rect.end.y):
			var row:=GameData.surface_index(0,y)
			for x in range(rect.position.x,rect.end.x):
				var i:=row+x
				var tile:=tiles[i]
				if tile==GameData.T_WATER or tile>GameData.T_FLOWER or world.bridge_tiles.has(i): continue
				var v:=LandscapeArt.variety(Vector2i(x,y))
				if tile==GameData.T_TREE and v%3==0 or tile==GameData.T_ROCK and v%4!=0: continue
				var edge:=tile==GameData.T_GRASS and (tiles[i-1]==GameData.T_DIRT or tiles[i+1]==GameData.T_DIRT or tiles[i+GameData.MAP_W]==GameData.T_DIRT or tiles[i-GameData.MAP_W]==GameData.T_DIRT)
				if tile==GameData.T_GRASS and v%10>6: continue
				_add_ground(x,y,tile,v,edge)
	layer=null
	if not points.is_empty():
		layer=ArrayMesh.new()
		var data:=[]
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX]=points
		data[Mesh.ARRAY_TEX_UV]=uvs
		data[Mesh.ARRAY_COLOR]=colors
		data[Mesh.ARRAY_INDEX]=indices
		layer.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	queue_redraw()

func _draw() -> void:
	if layer!=null: draw_mesh(layer,ATLAS)
