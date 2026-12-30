class_name JetSpirit
extends RefCounted

## 仅把已经发出的射流画成展翅的蛊影。前后两层共用同一份空间姿态和材质。
## 网格只在第一次搭建时生成，两侧复用同一张翼纹。顶点颜色记录部件号和左右侧。
const ATLAS:=preload("res://assets/landscape/spirits.png")
const FLIGHT:=preload("res://assets/fx/attacks/jet_spirit.gdshader")
static var surfaces:Dictionary={}
var back:=MeshInstance2D.new()
var front:=MeshInstance2D.new()
var ink:=ShaderMaterial.new()
var born:=-1.
var source:=""
var used:=false
var span:=0.

static func _surface(body:bool) -> ArrayMesh:
	if surfaces.has(body): return surfaces[body]
	var points:=PackedVector2Array()
	var coords:=PackedVector2Array()
	var colors:=PackedColorArray()
	var indices:=PackedInt32Array()
	# 后层从尾流、后翅画到前翅。胸甲独立盖在射流前方，前端仍留出可见的落点。
	var panels:=[0] if body else [3,2,1]
	for panel:int in panels:
		var cols:=16 if panel==3 else 12
		var rows:=10 if panel==3 else 14
		for side in (1 if body else 2):
			var base:=points.size()
			for y in rows+1:
				for x in cols+1:
					var uv:=Vector2(float(x)/cols,float(y)/rows)
					# 顶点程序展开后也保持足够的本地包围框，避免翅尖进屏时整组消失。
					points.append((uv-Vector2(0.5,0.5))*286.)
					coords.append(uv)
					colors.append(Color(panel/3.,float(side),0.,1.))
					if x>=cols or y>=rows: continue
					var k:=base+y*(cols+1)+x
					var next:=k+cols+1
					indices.append_array(PackedInt32Array([k,k+1,next,next,k+1,next+1]))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_TEX_UV]=coords
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	surfaces[body]=mesh
	return mesh

func setup(parent:CanvasItem,jet:Node2D) -> void:
	ink.shader=FLIGHT
	for part:MeshInstance2D in [back,front]:
		part.mesh=_surface(part==front)
		part.texture=ATLAS
		part.material=ink
		part.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		part.hide()
		parent.add_child(part)
	parent.move_child(back,jet.get_index())
	parent.move_child(front,jet.get_index()+1)

func trace(beam:ElementJet,a:Vector2,b:Vector2,clock:float,age:float,duel:bool) -> void:
	if beam.id not in ["sun_ember_scarab","stream_gu"]: return
	if source!=beam.id or clock<born:
		source=beam.id
		born=clock
	used=true
	if age<0.: age=clock-born
	var gold:=source=="sun_ember_scarab"
	span=a.distance_to(b)
	var reach:=smoothstep(40.,120.,span)
	var opened:=smoothstep(0.,0.24 if gold else 0.18,age)
	# 小场对练和短射程按比例收拢。最大翼根位置距真实终点仍留出四成射程。
	var surge:=sin(minf(age/0.68,1.)*PI)
	var size:=minf(span/224.,1. if gold else 0.77)*(0.7+0.30*opened+0.12*surge)
	if duel: size*=0.82
	var t:=0.37+0.15*opened+0.075*surge+0.012*sin(age*6.2)
	var angle:=a.angle_to_point(b)
	var center:=a.lerp(b,t)
	ink.set_shader_parameter("gold",gold)
	ink.set_shader_parameter("age",age)
	ink.set_shader_parameter("emerge",opened)
	ink.set_shader_parameter("strength",reach*smoothstep(0.,0.12,age))
	ink.set_shader_parameter("up",Vector2.UP.rotated(-angle))
	ink.set_shader_parameter("limits",Vector2(-t,1.-t)*span/maxf(0.01,size))
	for part:MeshInstance2D in [back,front]:
		part.transform=Transform2D(angle,Vector2.ONE*size,0.,center)
		part.visible=reach>0.0 and age>0.0

func finish() -> void:
	if not used and source!="":
		back.hide()
		front.hide()
		source=""
		span=0.
		born=-1.
	used=false
