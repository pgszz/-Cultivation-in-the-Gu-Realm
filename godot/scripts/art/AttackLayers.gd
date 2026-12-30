class_name AttackLayers
extends RefCounted

## 实战和对练共用攻击材质。弹体不受装饰性拖尾数量上限影响。
const SHADERS := {
	"wave":preload("res://assets/fx/attacks/clash.gdshader"),
	"knot":preload("res://assets/fx/attacks/energy_knot.gdshader"),
	"jet":preload("res://assets/fx/attacks/jet.gdshader"),
	"steam":preload("res://assets/fx/attacks/steam.gdshader"),
	"arc":preload("res://assets/fx/attacks/arc.gdshader"),
	"wake":preload("res://assets/fx/attacks/lunar_wake.gdshader"),
	"crescent":preload("res://assets/fx/attacks/crescent.gdshader"),
}
var layers:Dictionary={}
var spirits:Array[JetSpirit]=[]
var effect_time:=0.

func setup(parent:CanvasItem, duel:bool=false) -> void:
	# 实战已有按历史轨迹分段的拖尾，对练只记录方向与飞行距离。
	var shaders:Dictionary=SHADERS.duplicate()
	if duel: shaders.trail=FxMaterials.SHADERS.trail
	for kind in shaders:
		var batch:=FxMaterials.Batch.new()
		var mat:=ShaderMaterial.new()
		mat.shader=shaders[kind]
		batch.material=mat
		batch.name="Attack_"+kind
		batch.hide()
		parent.add_child(batch)
		layers[kind]=batch
	for i in (2 if duel else 1):
		var spirit:=JetSpirit.new()
		spirit.setup(parent,layers.jet)
		spirits.append(spirit)

func begin(seconds:float=0.0) -> void:
	effect_time=seconds
	for batch in layers.values(): batch.reset()
	for kind in ["jet","steam","trail","wake","knot"]:
		if layers.has(kind): layers[kind].material.set_shader_parameter("effect_time",seconds)

# 出掌图只有四个朝向。让近端跟住该帧的手，远端仍取真实落点；近身时不能越过目标。
static func palm(beam:ElementJet,duel:bool) -> Vector2:
	var d:=beam.direction
	var offset:=Vector2(0,signf(d.y)*10)
	if absf(d.x)>=absf(d.y):
		offset=Vector2(signf(d.x)*23.5,-2.5)
		if duel: offset=Vector2(signf(d.x)*40,-8)
	return offset.limit_length(beam.start.distance_to(beam.tip)*0.56)

func windup(game:Node) -> void:
	var s:StreamCombat=game.streams
	if s.gu==null or s.hero!=null or game.player.dead: return
	var id:=s.gu.template_id
	var sun:=id=="sun_ember_scarab"
	var pressure:=smoothstep(0.04,0.98,s.age/ElementJet.HOLD)
	if pressure<0.01: return
	var base:=GroundPose.project(game.world,game.player.position)
	var direction:=s.windup_dir
	if direction.is_zero_approx(): direction=Vector2.from_angle(game.player.dir)
	var outlet:=base+Vector2.UP*29
	if absf(direction.x)>=absf(direction.y): outlet+=Vector2(signf(direction.x)*23.5,-2.5)
	else: outlet+=Vector2(0,signf(direction.y)*10.0)
	var at:=outlet+Vector2.UP*(1.0-pressure)*(25 if sun else 8)
	var r:=lerpf(9.0,41.0 if sun else 23.0,pressure)
	layers.knot.material.set_shader_parameter("low_quality",game.low_quality)
	layers.knot.stamp(at,r,Color(float(id!="stream_gu"),float(sun),pressure,pressure))

func streams(a:ElementJet,b:ElementJet,origin:Vector2,scale:float,low:bool,world:World=null) -> void:
	if a==null and b==null: return
	layers.jet.material.set_shader_parameter("low_quality",low)
	layers.knot.material.set_shader_parameter("low_quality",low)
	layers.steam.material.set_shader_parameter("low_quality",low)
	for i in 2:
		var beam:=a if i==0 else b
		if beam==null: continue
		var length:=beam.start.distance_to(beam.tip)
		if length<2: continue
		var start:=origin+GroundPose.project(world,beam.start)+palm(beam,layers.has("trail"))
		var end:=origin+GroundPose.project(world,beam.tip)
		if not low and i<spirits.size():
			var age:float=world.get_parent().streams.age-ElementJet.HOLD if world!=null else -1.
			spirits[i].trace(beam,start,end,effect_time,age,world==null)
		var sun:=beam.id=="sun_ember_scarab"
		var fire:=beam.school=="fire"
		var radius:float=(43.0 if sun else 22.0)*scale
		layers.knot.stamp(start,radius,Color(float(fire),float(sun),1.0,0.94))
		if not low and not beam.joined and (beam.target!=null or not beam.obstacle.is_empty()):
			layers.knot.stamp(end,radius*0.78,Color(float(fire),float(sun),0.78,0.72))
		var side:=start.direction_to(end).orthogonal()*scale*(64 if beam.id=="sun_ember_scarab" else 51)
		var contact:=1.0 if beam.joined else (0.55 if beam.target!=null or not beam.obstacle.is_empty() else 0.0)
		var tint:=Color(float(beam.school=="fire"),contact,minf(1,length/380),1)
		layers.jet.quad(PackedVector2Array([start-side,end-side,end+side,start+side]),tint,FxMaterials.Batch.stamp_uvs)
	if a!=null and b!=null and a.joined and b.joined: layers.steam.stamp(origin+GroundPose.project(world,a.tip),scale*94,Color.WHITE)

func projectile(id:String, point:Vector2, direction:Vector2, radius:float, color:Color, travel:float, strong:bool, low:bool) -> void:
	if direction.is_zero_approx(): return
	if layers.has("trail") and travel>1:
		var tail:=point-direction*minf(75.0,travel)
		var side:=direction.orthogonal()*radius*(0.92 if low else 1.4)
		layers.trail.quad(PackedVector2Array([tail-side,point-side,point+side,tail+side]),
			Color(color,0.83),FxMaterials.Batch.stamp_uvs)
	if id in ["moon_blade","moon_glow"]:
		if travel>1.0 and layers.wake.quads.size()<(6 if low else 18):
			var start:=point-direction*minf(travel,(75 if low else 118)*(1.25 if strong else 1.0))
			var normal:=direction.orthogonal()*minf(32,maxf(12,2.4*radius))
			layers.wake.material.set_shader_parameter("low_quality",low)
			layers.wake.quad(PackedVector2Array([start-normal,point-normal,point+normal,start+normal]),
				Color(color,1.0 if strong else 0.0),FxMaterials.Batch.stamp_uvs)
		var x:=direction*radius*1.6
		var y:=x.rotated(PI*0.5)
		layers.crescent.quad(PackedVector2Array([point-x-y,point+x-y,point+x+y,point-x+y]),
			Color(color,1.0 if strong else 0.0),FxMaterials.Batch.stamp_uvs)
	elif id in ["red_lotus_moth","ember_moth"] and layers.knot.quads.size()<(6 if low else 14):
		layers.knot.material.set_shader_parameter("low_quality",low)
		layers.knot.stamp(point,16 if id=="red_lotus_moth" else 20,Color(1.0,0.65 if id=="red_lotus_moth" else 0.0,0.67,0.93))
	elif not low and GuSpellArt.motif(id)=="thunder" and travel>1:
		var start:=point-direction*minf(50.0,travel)
		var n:=direction.orthogonal()*13.0
		layers.arc.quad(PackedVector2Array([start-n,point-n,point+n,start+n]),
			Color(color,fposmod(travel/240.0,1.0)),FxMaterials.Batch.stamp_uvs)

func finish(clashes:ClashVfx, origin:Vector2, scale:float, low:bool, world:World=null) -> void:
	for spirit in spirits: spirit.finish()
	if not low:
		for e in clashes.bursts:
			var at:=GroundPose.project(world,e.pos)+origin
			var x:Vector2=e.axis*108.0*scale
			var y:=x.orthogonal()*1.28
			var tone:=Color(e.colors[0]).lerp(e.colors[1],0.5)
			layers.wave.quad(PackedVector2Array([at-x-y,at+x-y,at+x+y,at-x+y]),
				Color(tone,e.age/ClashVfx.LIFE),FxMaterials.Batch.stamp_uvs)
	for batch in layers.values():
		batch.visible=not batch.quads.is_empty()
		if batch.visible: batch.queue_redraw()
