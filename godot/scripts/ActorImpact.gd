class_name ActorImpact
extends RefCounted

## Transient motion for people. Position stays at the feet for collision and Y sorting.
const LIFT_THRESHOLD := 16.0
const STEP := 3.0
const LAND_TIME := 0.12
var active := false
var direction := Vector2.ZERO
var height := 0.0
var lean := 0.0
var squash := 0.0
var _force := 0.0
var _speed := 0.0
var _flight := 0.0
var _age := 0.0
var _peak := 0.0
var _start_height := 0.0
var _rebound := false
var _spent := false
var _can_break := false
var _start_tier := 0

func clear() -> void:
	active=false
	height=0
	lean=0
	squash=0

func launch(actor: Node2D, game: Node, push: Vector2, amount: float, from_player: bool = false) -> void:
	if actor.dead or actor.hp<=0 or amount<4 or push.is_zero_approx(): return
	if active and amount<_force and _age<_flight: return
	direction=push.normalized()
	lean=0
	squash=0
	_force=minf(amount,55)
	_start_height=height
	_age=0
	_rebound=false
	_spent=false
	_can_break=from_player
	_start_tier=maxi(0,game.world.blocks.walk_height(TerrainLayers.cell_at(actor.position))) if game.world.on_surface() else 0
	var heavy:=amount>=LIFT_THRESHOLD
	_peak=clampf(_force*0.87,12,42) if heavy else 0.0
	_flight=0.25+_force*0.004 if heavy else 0.12
	var travel:=minf(174,3.5*_force) if heavy else _force*1.08
	_speed=travel/(_flight*0.72)
	active=true
	if actor is Player:
		actor.dash_t=0
		game.pending_melee.clear()
	elif actor is WorldPerson:
		actor.path.clear()
		actor.strike_left=0
	elif actor is ShangOpponent:
		actor.windup=0
	actor.animation.play("hurt",(-direction).angle(),_flight+LAND_TIME)
	actor.queue_redraw()

func advance(actor: Node2D, game: Node, delta: float) -> void:
	if not active or game.paused or delta<=0: return
	if actor.dead or actor.hp<=0:
		clear()
		return
	var flying:=_age<_flight
	var remaining:=delta
	var others:Array=[]
	if _peak>0 and not _spent:
		others=game.active_npcs()
		if actor!=game.player: others.append(game.player)
	while remaining>0.000001 and _age<_flight:
		var dt:=minf(remaining,minf(_flight-_age,STEP/maxf(absf(_speed),1.0)))
		if dt<=0: break
		var t:=(_age+dt*0.5)/_flight
		_age+=dt
		remaining-=dt
		var u:=clampf(_age/_flight,0,1)
		height=_start_height*(1-u)+4*_peak*u*(1-u)
		lean=clampf(height/32,0,1)*direction.x*0.77
		var step:=direction*_speed*(1-0.56*t)*dt
		var next:=actor.position+step
		if not _free(actor,game.world,next):
			if _rebound:
				_speed=0
			elif not _collide(actor,game,next,t):
				_bounce()
			if _rebound: continue
		if not _spent and _peak>0 and _bump(actor,game,others,next):
			_bounce()
			continue
		actor.position=next
	if _age>=_flight:
		if flying and _peak>0:
			var pos:=actor.position+Vector2(0,7)
			var wet:bool=game.world.water_at(actor.position)
			game.fx.burst(pos.x,pos.y,Color("a5d7e3") if wet else Color("c5ac87"),6,48,0.22)
		_age+=remaining
		var landing:=clampf((_age-_flight)/LAND_TIME,0,1)
		squash=sin(landing*PI)*0.2 if _peak>0 else 0.0
		if landing>=1: clear()
	actor.queue_redraw()

func _free(actor: Node2D, world: World, point: Vector2) -> bool:
	if world.in_interior and not actor is Player and not HouseInterior.BOUNDS.grow(-actor.radius).has_point(point-HouseInterior.ORIGIN): return false
	if world.on_surface() and world.blocks.walk_height(TerrainLayers.cell_at(point))>_start_tier: return false
	return world.can_step(actor,point,actor.radius)

func _collide(actor: Node2D, game: Node, next: Vector2, t: float) -> bool:
	if _spent or _peak<=0: return false
	_spent=true
	var obstacle:Dictionary=game.world.attack_obstacle(next,_start_tier,actor.radius)
	var id:=String(obstacle.get("id",""))
	var point:Vector2=next+direction*actor.radius
	var kind: String=game.world.destruction.objects.get(id,{}).get("kind","")
	if _can_break and kind in ["tree","bamboo","house","wall","furniture","rock","bonfire","furnace"]:
		# Resolve only this obstacle. Never hit a second character or award salvage twice.
		var rect:Rect2=game.world.destruction.objects[id].rect
		point=next.clamp(rect.position,rect.end)
		game.strike_world(point,actor.radius,_force*1.5*(1-0.55*t),"none",Vector2.ZERO,-1,false,id,true,direction)
	var through:=_free(actor,game.world,next)
	_impact_fx(game,point,kind,through)
	if through: _speed*=0.56
	return through

func _bump(actor: Node2D, game: Node, others: Array, next: Vector2) -> bool:
	for other in others:
		if other==actor or other.dead or other.hp<=0 or other.impact.active: continue
		if other is Player and other.iframes>0: continue
		var gap:Vector2=other.position-next
		if gap.dot(direction)<=0 or gap.length()>=actor.radius+other.radius: continue
		if not game.world.attack_clear(actor.position,other.position): continue
		other.impact.launch(other,game,direction,clampf(_force*0.42,6,14))
		_impact_fx(game,next+gap*0.5,"person",false)
		return true
	return false

func _bounce() -> void:
	_rebound=true
	_spent=true
	_start_height=height
	_peak=minf(_peak*0.2,5)
	_age=0
	_flight=0.16 if _peak>0 else 0.07
	_speed=-minf(112,_speed*0.18)

func _impact_fx(game: Node, point: Vector2, kind: String, through: bool) -> void:
	var wood:=kind in ["tree","bamboo","furniture","bonfire"]
	var tint:=Color("ebbd7e") if wood else Color("ddd2b8")
	point.y-=height+12
	game.fx.impact_mark(point,direction,false)
	game.fx.burst(point.x,point.y,tint,12,105,0.29)
	game.fx.ring(point.x,point.y,Color(tint,0.75),3,24,0.18)
	if point.distance_to(game.player.position)<360:
		game.shake=maxf(game.shake,3.0 if through else 4.5)
		game._play_tone(145 if wood else 92,0.12,0.13)

func draw_trail(canvas: CanvasItem, offset: Vector2) -> void:
	if height<6 or _rebound: return
	var center:=offset+Vector2(0,-20)
	for i in 3:
		var end:=center+direction.orthogonal()*(i-1)*7-direction*10
		canvas.draw_line(end-direction*(9+height*0.52+i*3),end,Color(1,0.93,0.74,0.4),1.2,true)
