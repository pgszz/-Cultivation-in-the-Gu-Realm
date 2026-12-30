class_name FxMaterials
extends RefCounted

## One canvas item per shader, below Fx's glyphs and the actual projectile silhouettes.
## The screen reader goes first so it never resamples the additive layers or the HUD.
const SHADERS := {
	"distortion": preload("res://assets/fx/distortion.gdshader"),
	"smoke": preload("res://assets/fx/smoke.gdshader"),
	"trail": preload("res://assets/fx/trail.gdshader"),
	"glow": preload("res://assets/fx/glow.gdshader"),
	"sparks": preload("res://assets/fx/sparks.gdshader"),
}

class Batch extends Node2D:
	static var stamp_uvs:=PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
	var quads:Array[PackedVector2Array]=[]
	var tints:Array[Color]=[]
	var uvs:Array[PackedVector2Array]=[]

	func reset() -> void:
		quads.clear()
		tints.clear()
		uvs.clear()

	func quad(points:PackedVector2Array, tint:Color, uv:PackedVector2Array) -> void:
		quads.append(points)
		tints.append(tint)
		uvs.append(uv)

	func stamp(at:Vector2, radius:float, tint:Color) -> void:
		if radius<0.5 or tint.a<0.005: return
		var x:=Vector2.RIGHT*radius
		var y:=Vector2.DOWN*radius
		quad(PackedVector2Array([at-x-y,at+x-y,at+x+y,at-x+y]),tint,stamp_uvs)

	func _draw() -> void:
		for i in quads.size():
			draw_primitive(quads[i],PackedColorArray([tints[i]]),uvs[i])

var layers:Dictionary={}
var low:=false
var _active:=false

func setup(fx:Node2D) -> void:
	for kind in SHADERS:
		var layer:=Batch.new()
		layer.name="Fx_"+kind
		layer.show_behind_parent=true
		layer.hide()
		var mat:=ShaderMaterial.new()
		mat.shader=SHADERS[kind]
		layer.material=mat
		fx.add_child(layer)
		layers[kind]=layer

func clear() -> void:
	if not _active: return
	_active=false
	for layer in layers.values():
		layer.reset()
		layer.hide()

func refresh(fx:Node) -> void:
	if layers.is_empty(): return
	var flying:bool=fx.game!=null and not fx.game.player.dead
	if fx.rings.is_empty() and fx.gu.events.is_empty() and fx.impacts.is_empty() and fx.clashes.bursts.is_empty():
		if not flying or (fx.game.projectiles.is_empty() and not fx.gu.active.has("light")):
			clear()
			return
	_active=true
	if low!=fx.low_quality:
		low=fx.low_quality
		layers.sparks.material.set_shader_parameter("count",5 if low else 10)
	for layer in layers.values(): layer.reset()
	if flying:
		# Only the decorative passes are capped. TopLayer still paints every missile.
		var shots:Array=fx.game.projectiles
		for i in range(maxi(0,shots.size()-(12 if low else 24)),shots.size()):
			_projectile(GroundPose.effect(fx.game.world,shots[i]))
		if fx.gu.active.has("light"):
			var player:Player=fx.game.player
			var palm:=GroundPose.project(fx.game.world,player.position)+Vector2(14 if cos(player.dir)>=0 else -14,-19)
			layers.glow.stamp(palm,18+sin(fx.gu.clock*4),Color("ffe499",0.62))
	for ring in fx.rings:
		var fade:float=ring.life/ring.max
		var radius:=lerpf(ring.r1,ring.r0,fade)
		layers.glow.stamp(fx.project(ring.pos),radius*1.35+6,Color(ring.color,0.42*fade))
	for e in fx.gu.events: _event(GroundPose.effect(fx.game.world,e) if fx.game!=null else e)
	for mark in fx.impacts:
		var fade:=float(mark.life)/0.45
		var at:Vector2=fx.project(mark.pos)
		_impact(at,Color("ffc267"),fade,1.15 if mark.broken else 0.78,true,true)
		if mark.broken: _smoke(at,Color("e0caaa"),fade,54)
	for e in fx.clashes.bursts:
		var fade:=1.0-float(e.age)/ClashVfx.LIFE
		var color:=Color(e.colors[0]).lerp(e.colors[1],0.5).lightened(0.28)
		_impact(fx.project(e.pos)+GuVfx.CAST_HEIGHT,color,fade,2.1,true,true)
	if not layers.trail.quads.is_empty():
		layers.trail.material.set_shader_parameter("effect_time",fx.gu.clock)
	for layer in layers.values():
		layer.visible=not layer.quads.is_empty()
		if layer.visible: layer.queue_redraw()

func _event(e:Dictionary) -> void:
	var fade:float=e.life/e.max
	var at:Vector2=e.pos+GuVfx.CAST_HEIGHT
	match e.kind:
		"moon_hit":
			_impact(at,GuVfx.tint(e.id),fade,1.4 if e.strong else 1.0,true,e.strong)
		"guard_hit","guard_break":
			var impact:Vector2=e.incoming*GuardSurface.SIZE*0.88
			var col:=GuVfx.tint(e.id)
			layers.glow.stamp(at+impact,30,Color(col,fade*fade*0.58))
			if not low: layers.sparks.stamp(at+impact,28,Color(col,fade*0.88))
			if not low and e.kind=="guard_break": layers.distortion.stamp(at,45+32*(1-fade),Color(Color.WHITE,fade*0.56))
		"moon_cast":
			var hand:=at+Vector2.from_angle(e.angle)*22
			layers.glow.stamp(hand,39 if e.get("strong",false) else 28,Color(GuVfx.tint(e.id),0.48*fade))
		"punch","block":
			if not low and (e.get("strong",false) or e.get("perfect",false)):
				layers.glow.stamp(e.pos,31,Color("ffbc62",0.34*fade))
				layers.distortion.stamp(e.pos,13+39*(1.0-fade*fade),Color(Color.WHITE,fade*0.55))
		"element_hit":
			var kind:=GuSpellArt.motif(e.id)
			at=e.pos+GuSpellArt.flight_offset(Vector2.from_angle(e.angle),e.travel,kind)
			_impact(at,e.color,fade,1.0,kind in ["fire","metal","thunder"],kind in ["thunder","earth","fire"])
			if kind=="fire": _smoke(at,Color("8d776c"),fade,29)
			if kind=="earth": _smoke(e.pos if e.surface else at,Color("dbbc8f"),fade,34)

func _impact(at:Vector2, color:Color, fade:float, scale:float, sparks:bool, wave:bool) -> void:
	layers.glow.stamp(at,scale*(45-16*fade),Color(color,0.85*fade*fade))
	if sparks and (not low or scale>=1.0):
		layers.sparks.stamp(at,43*scale,Color(color,fade))
	if wave and not low and fade>0.18:
		var radius:=scale*(12+48*(1.0-fade*fade))
		layers.distortion.stamp(at,radius,Color(Color.WHITE,smoothstep(0.18,0.8,fade)))

func _smoke(at:Vector2, color:Color, fade:float, size:float) -> void:
	if low: return
	layers.smoke.stamp(at+Vector2(8,-27)*(1.0-fade),size*(1.2-0.65*fade),Color(color,fade))

func _projectile(pr:Dictionary) -> void:
	var id:String=pr.get("gu_id","")
	var direction:=Vector2(pr.vel).normalized()
	var head:=Vector2.ZERO
	var path:=PackedVector2Array()
	if GameData.is_utility_gu(id):
		var kind:=GuSpellArt.motif(id)
		head=GuSpellArt.flight_offset(direction,pr.travel,kind)
		path=GuSpellArt.flight_path(pr,kind,low)
	else:
		# Plain missiles in TopLayer use ground coordinates. Only crescents are raised.
		if id in ["moon_blade","moon_glow"]: head=GuVfx.CAST_HEIGHT
		var history:Array=pr.get("trail",[])
		if not history.is_empty(): path.append(history[0]-pr.pos+head)
	var lunar:=id in ["moon_blade","moon_glow"]
	layers.glow.stamp(pr.pos+head,pr.r*3.1+6,Color(pr.color,0.34 if low else (0.47 if lunar else 0.64)))
	if path.is_empty() or direction==Vector2.ZERO: return
	if path[-1].distance_to(head)>0.1: path.append(head)
	if path.size()<2: return
	# Project along the true flight direction, so the small last segment never stretches the tip.
	var length:=direction.dot(head-path[0])
	if length<1: return
	var width:=maxf(7,pr.r*1.6)*(0.68 if low else 1.0)
	var n:=direction.orthogonal()*width
	var tint:=Color(pr.color,0.34 if lunar else (0.44 if low else 0.74))
	var u:=0.0
	for i in range(1,path.size()):
		var a:Vector2=pr.pos+path[i-1]
		var b:Vector2=pr.pos+path[i]
		var v:=clampf(direction.dot(path[i]-path[0])/length,0,1)
		layers.trail.quad(PackedVector2Array([a-n,b-n,b+n,a+n]),tint,
			PackedVector2Array([Vector2(u,0),Vector2(v,0),Vector2(v,1),Vector2(u,1)]))
		u=v
