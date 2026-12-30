class_name GuVfx
extends RefCounted

## Presentation only. Reads actual Gu state; never changes damage, resources or collision.
const COLORS := {
	"moon_glow":Color("6aa9ff"), "white_jade":Color("fff5d8"), "moon_raiment":Color("a3d8ff"),
	"jade_skin":Color("9de8c1"), "copper_skin":Color("e6a35f"),
	"iron_skin":Color("b5c4d0"), "stone_skin":Color("bcb8a3"),
	"beast_skin":Color("d6a06d"), "brute_longhorn":Color("e67d52"),
	"yellow_camel":Color("e6c96b"), "dragon_cricket":Color("9ce2bf"),
	"little_light":Color("fff2bd"), "white_boar":Color("efe7ca"),
	"black_boar":Color("a99bcc"), "jiu_chong":Color("9bdbc3"),
	"moon_blade":Color("98daee"),
}
const MAX_EVENTS := 80
const CAST_HEIGHT := Vector2(0,-20) # World positions are ground anchors; art projects the hand/chest height.
var events: Array[Dictionary] = []
var active: Dictionary = {}
var clock := 0.0
var low_quality := false
var _last_pos := Vector2.ZERO
var _step_time := 0.0
var shell:GuardSurface

static func tint(id: String) -> Color:
	return COLORS.get(id,Color("e8dfbc"))

func emit(kind: String, pos: Vector2, id: String, duration: float, extra: Dictionary = {}) -> void:
	var e:Dictionary={"kind":kind,"pos":pos,"id":id,"life":duration,"max":duration}
	e.merge(extra,true)
	events.append(e)
	while events.size()>(32 if low_quality else MAX_EVENTS): events.pop_front()

func clear(pos: Vector2 = Vector2.ZERO) -> void:
	events.clear()
	active.clear()
	if is_instance_valid(shell): shell.hide()
	_last_pos=pos
	_step_time=0

func snapshot(game: Node) -> Dictionary:
	var p:Player=game.player
	if not game.running or p==null or p.dead: return {}
	var gus:GuManager=game.get_node("/root/Gus")
	var result:Dictionary={}
	if p.jade_guard:
		for gu in gus.owned_gus:
			if gu.template_id=="jade_skin" and not gu.dead and gu.location!="bag":
				result.guard="jade_skin"
				break
	var skin:=p.gu_effects.usable(gus,p.gu_effects.guard_id)
	if skin!=null: result.guard=skin.template_id
	if game.active_light_gu()!=null: result.light="little_light"
	if p.gu_effects.brute_left>0 and p.gu_effects.usable(gus,p.gu_effects.brute_id)!=null: result.brute="brute_longhorn"
	if p.gu_effects.endurance_left>0 and p.gu_effects.usable(gus,p.gu_effects.endurance_id)!=null: result.endurance="yellow_camel"
	var train:=p.gu_effects.usable(gus,p.boar_cultivation.active_id)
	if train!=null: result.training=train.template_id
	return result

func advance(delta: float, game: Node) -> void:
	low_quality=game.low_quality
	var next:=snapshot(game)
	if next!=active: game.player.queue_redraw()
	if next.has("guard") and not is_instance_valid(shell):
		shell=GuardSurface.new()
		game.player.add_child(shell)
	if game.player.dead:
		clear(game.player.position)
		return
	# State is reconciled even while a menu is open (taking a Gu out must hide its aura).
	for key in active:
		if active.get(key,"")!=next.get(key,""):
			for i in range(events.size()-1,-1,-1):
				if events[i].kind=="awaken" and events[i].id==active[key]: events.remove_at(i)
	if game.paused:
		active=next
		if is_instance_valid(shell): shell.sync(game.player,self,next)
		_last_pos=game.player.position
		return
	clock+=delta
	for i in range(events.size()-1,-1,-1):
		events[i].life-=delta
		if events[i].life<=0: events.remove_at(i)
	for key in next:
		if next[key]!=active.get(key,""):
			emit("awaken",game.player.position,next[key],0.45)
	active=next
	if is_instance_valid(shell): shell.sync(game.player,self,next)
	_step_time+=delta
	var p:Player=game.player
	if p.dash_t>0 and _step_time>=0.035 and _last_pos!=Vector2.ZERO and p.position.distance_to(_last_pos)>2:
		emit("step",p.position,"yellow_camel" if active.has("endurance") else "dragon_cricket",0.28,{"from":_last_pos})
		_step_time=0
	_last_pos=p.position

func guard_hit(pos: Vector2, id: String, reduced: float, broken: bool, incoming:=Vector2.ZERO) -> void:
	var direction:=incoming.normalized() if not incoming.is_zero_approx() else Vector2(0.82,-0.57).normalized()
	emit("guard_break" if broken else "guard_hit",pos,id,0.52 if broken else 0.36,{"reduced":reduced,"incoming":direction})

func impact(pr: Dictionary, surface: bool = false) -> void:
	var id:String=pr.get("gu_id","")
	if GameData.is_utility_gu(id):
		emit("element_hit",pr.pos,id,0.36,{"angle":Vector2(pr.vel).angle(),"color":pr.color,"surface":surface,"travel":pr.travel})
		return
	if id not in ["moon_blade","moon_glow"]:
		emit("projectile_hit",pr.pos,id,0.25,{"angle":Vector2(pr.vel).angle(),"color":pr.color})
		return
	emit("moon_hit",pr.pos,pr.gu_id,0.34,{"angle":Vector2(pr.vel).angle(),"strong":float(pr.r)>6,"surface":surface})

static func _star(c:CanvasItem,pos:Vector2,r:float,color:Color,rotation:float=0) -> void:
	if r<0.25 or color.a<=0.005: return
	var pts:=PackedVector2Array()
	for i in 10: pts.append(pos+Vector2.from_angle(rotation-PI/2+i*PI/5)*(r if i%2==0 else r*0.42))
	c.draw_colored_polygon(pts,color)

static func _line(c:CanvasItem,points:Array,color:Color,width:float=1.0) -> void:
	c.draw_polyline(PackedVector2Array(points),color,width,true)

static func _plate(c:CanvasItem,pos:Vector2,size:Vector2,col:Color,shape:int=0) -> void:
	if minf(size.x,size.y)<0.15 or col.a<=0.005: return
	var pts:=PackedVector2Array()
	if shape==0:
		pts=PackedVector2Array([pos+Vector2(0,-size.y),pos+Vector2(size.x,0),pos+Vector2(0,size.y),pos+Vector2(-size.x,0)])
	else:
		pts=PackedVector2Array([pos+Vector2(-size.x,-size.y*0.7),pos+Vector2(size.x*0.6,-size.y),pos+size,pos+Vector2(-size.x*0.8,size.y*0.8)])
	c.draw_colored_polygon(pts,Color(col,0.20*col.a))
	pts.append(pts[0])
	c.draw_polyline(pts,Color(col,0.8*col.a),1.2,true)

func draw_player(c:CanvasItem,game:Node,front:bool) -> void:
	var p:Player=game.player
	if p.dead: return
	# Read truth at draw time too, so UI mutations cannot leave a one-frame phantom guard.
	var state:=snapshot(game)
	var pulse:=0.7+sin(clock*3.4)*0.15
	if not front:
		if game.streams.gu!=null:
			CombatDepth.formation(c,game.streams,clock,low_quality)
		if state.has("training"):
			var col:=tint(state.training)
			c.draw_set_transform(Vector2(0,6),0,Vector2(1,0.35))
			c.draw_arc(Vector2.ZERO,25,clock*0.7,clock*0.7+PI*1.5,32,Color(col,0.65),2,true)
			c.draw_arc(Vector2.ZERO,31,-clock*0.5,-clock*0.5+PI,24,Color(col,0.3),1.5,true)
			c.draw_set_transform(Vector2.ZERO)
		if state.has("guard"):
			CombatDepth.guard_orbit(c,tint(state.guard),clock,false,low_quality)
		return
	if state.has("guard"):
		CombatDepth.guard_orbit(c,tint(state.guard),clock,true,low_quality)
	if state.has("brute"):
		for side in [-1,1]:
			var center:=Vector2(side*15,-19)
			c.draw_arc(center,7+sin(clock*9)*1.2,-PI*0.8,PI*0.8,16,Color(tint("brute_longhorn"),0.8),2.5,true)
			_line(c,[center+Vector2(-3,7),center+Vector2(side*7,1),center+Vector2(side*4,-9)],Color("ffcd8d"),1.4)
	if state.has("endurance"):
		for side in [-1,1]:
			var pos:=Vector2(side*10,1)
			c.draw_arc(pos,7,-clock*2+side,-clock*2+side+PI*1.3,18,Color(tint("yellow_camel"),0.8),1.8,true)
		for i in (2 if low_quality else 4):
			var f:=fposmod(clock*0.65+i*0.25,1.0)
			c.draw_circle(Vector2(sin(i*2+clock)*16,6-f*23),1.4,Color(tint("yellow_camel"),(1-f)*0.65))
	if state.has("light"):
		var palm:=Vector2(14 if cos(p.dir)>=0 else -14,-19)
		c.draw_circle(palm,8,Color(tint("little_light"),0.09))
		_star(c,palm,5.2+sin(clock*4)*0.7,tint("little_light"),clock*0.2)
		if not low_quality:
			for i in 3:
				var mote:=palm+Vector2.from_angle(clock+i*TAU/3)*10
				c.draw_circle(mote,1,Color(tint("little_light"),0.7))
	if state.has("training"):
		var col:=tint(state.training)
		for i in (3 if low_quality else 6):
			var f:=fposmod(clock*0.45+i/6.0,1.0)
			var pos:=Vector2(sin(i*2.4+clock*1.5)*(17-7*f),5-f*43)
			c.draw_line(pos,pos+Vector2(0,5),Color(col,sin(f*PI)*0.65),2,true)
		# Two converging streams signify bodily training, rather than an attack aura.
		for side in [-1,1]:
			c.draw_arc(Vector2(side*7,-17),12,-PI/2 if side>0 else PI/2,PI/2 if side>0 else PI*1.5,20,Color(col,0.5*pulse),1.3,true)

func draw_world(c:CanvasItem,game:Node) -> void:
	var effects:GuEffects=game.player.gu_effects
	if effects.ward_id!="" and effects.ward_valid(game):
		var center:=GroundPose.project(game.world,effects.ward_target.position)+CAST_HEIGHT
		for i in 3:
			c.draw_arc(center,18+i*5,clock*(1 if i%2==0 else -1)+i,clock*(1 if i%2==0 else -1)+i+PI*1.4,28,Color("a3d8ff",0.65-i*0.15),2.5,true)
		c.draw_line(GroundPose.project(game.world,game.player.position)+CAST_HEIGHT,center,Color("a3d8ff",0.18),1.5,true)
	for source in events:
		var e:=GroundPose.effect(game.world,source)
		var t:float=1.0-float(e.life)/float(e.max)
		var fade:=1.0-t
		var col:=tint(e.id)
		var pos:Vector2=e.pos
		match e.kind:
			"element_hit": GuSpellArt.impact(c,e,t,low_quality)
			"projectile_hit":
				AttackArt.stamp(c,AttackArt.ENERGY,pos,Vector2.ONE*67,2+46*t,e.angle,Color(e.color,fade))
			"moon_cast":
				CombatDepth.release(c,pos,e.angle,t,col,e.get("strong",false),low_quality)
			"moon_hit":
				AttackArt.moon_hit(c,pos+CAST_HEIGHT,e.angle,t,e.strong,low_quality)
				CombatDepth.moon_contact(c,e,t,col,low_quality)
			"punch":
				AttackArt.contact(c,pos,e.angle,t,e.strong)
				CombatDepth.contact(c,pos,e.angle,t,e.strong,low_quality)
			"block":
				AttackArt.block(c,pos,e.angle,t,e.perfect)
			"melee":
				# 六式手势由出拳动作播放。这里只在施力时留下短促的掌风。
				var d:=Vector2.from_angle(e.angle)
				pos+=ActorMotion.strike_center(e.angle,e.beat)
				if e.strong:
					AttackArt.stamp(c,AttackArt.WIND,pos+d*20,Vector2(74,65),t*32,e.angle,Color("ff9960",fade))
				elif not low_quality:
					AttackArt.stamp(c,AttackArt.DASH,pos+d*12,Vector2(40,25),6+t*43,e.angle,Color("ffe4aa",fade*0.66))
			"guard_hit","guard_break":
				CombatDepth.guard_contact(c,e,t,col,low_quality)
			"leap":
				var origin:Vector2=e.from
				var destination:Vector2=e.pos
				var count:=3 if low_quality else 5
				for i in count:
					var f:=float(i)/count
					var at:=origin.lerp(destination,f)+Vector2(0,-sin(f*PI)*13)
					c.draw_arc(at+Vector2(0,-12),13,-0.8,1.4,12,Color(col,fade*(0.2+f*0.3)),2,true)
					c.draw_line(at+Vector2(-6,3),at+Vector2(5,3),Color(col,fade*0.4),2,true)
				c.draw_set_transform(destination+Vector2(0,7),0,Vector2(1,0.35))
				c.draw_arc(Vector2.ZERO,8+t*22,0,TAU,24,Color(col,fade*0.7),2,true)
				c.draw_set_transform(Vector2.ZERO)
			"step":
				c.draw_line(e.from+Vector2(0,7),pos+Vector2(0,7),Color(col,fade*0.35),3,true)
			"refine":
				pos=GroundPose.project(game.world,game.player.position)+Vector2(0,-17)
				for i in (4 if low_quality else 8):
					var a:=i*TAU/8+t*5
					var at:=pos+Vector2(cos(a),sin(a)*0.7)*(26*(1-t)+3)
					c.draw_circle(at,2+sin(t*PI)*2,Color(col,fade*0.45))
				_star(c,pos,3+sin(t*PI)*5,Color("d5f4c3"),t*2)
			"awaken":
				if e.id==active.get("guard",""):
					CombatDepth.opening(c,GroundPose.project(game.world,game.player.position),col,t,low_quality)
					continue
				for i in (4 if low_quality else 7):
					var a:=i*TAU/7
					var at:=pos+Vector2(0,-20)+Vector2(cos(a)*20,sin(a)*26)*(0.8+t*0.5)
					c.draw_line(at,at+Vector2.from_angle(a)*5,Color(col,fade*0.6),1.6,true)
