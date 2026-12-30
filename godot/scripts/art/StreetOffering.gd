class_name StreetOffering
extends RefCounted

## 茶桌边递东西的短动作。持有人在见面时已经确定，此处只读双方的位置和游戏时钟。
const DURATION:=1.75
const PALMS:=[Vector2(188,120),Vector2(195,119),Vector2(186,118),Vector2(174,118),
	Vector2(193,120),Vector2(199,120),Vector2(175,112),Vector2(194,120),Vector2(175,111),Vector2(194,119)]
static var _arms:Dictionary={}

static func progress(p:WorldPerson) -> float:
	if p.neighbor.is_empty() or p.route_index!=2: return -1.
	var all:PopulationSystem=p.game.population
	var gifts:=all.streets.keepsakes
	if gifts.handovers.is_empty(): return -1.
	var id:=Keepsakes.maker(p)
	if not gifts.handovers.has(id) or all.actors.get(p.resident_id)!=p: return -1.
	var elapsed:=NpcSocial.now(p)-float(gifts.handovers[id])
	if elapsed<0.0 or elapsed>=DURATION: return -1.
	var other:=all.streets.friend_of(p)
	if not StreetLife.can_meet(p,other) or not p.game.world.on_surface(): return -1.
	for who:WorldPerson in [p,other]:
		if not who.visible or who.hostile or who.animation.action!="idle" or LimbArt.missing(who.limbs) or not p.game.fog.can_see(who.position): return -1.
	return elapsed/DURATION

static func extend(t:float,giving:bool) -> float:
	if giving: return smoothstep(0.035,0.41,t)*(1.-smoothstep(0.55,0.86,t))
	return smoothstep(0.18,0.5,t)*(1.-smoothstep(0.61,0.985,t))

static func contact(p:WorldPerson) -> Vector2:
	var other:WorldPerson=p.game.population.streets.friend_of(p)
	var delta:=other.visual_position()-p.visual_position()
	return (delta*0.5+Vector2(0,-22.2))/StreetGesture.build(p)

# 两只手在桌边短暂停一下，物件交到另一只手里再收回。
static func object_position(p:WorldPerson,t:float,rest:Vector2,grip:Vector2=Vector2(3.7,-16.5)) -> Vector2:
	var other:WorldPerson=p.game.population.streets.friend_of(p)
	var diff:=other.visual_position()-p.visual_position()
	var start:=Vector2(-signf(diff.x)*grip.x,grip.y)
	var from:=(diff+start*StreetGesture.build(other))/StreetGesture.build(p)
	var middle:=contact(p)
	if t<0.50: return from.lerp(middle,extend(t,true))
	return rest.lerp(middle,extend(t,false))

# 同一件衣服右向迈步时的远臂，贴着衣袖分离。朝左照原骨点反向取样。
static func _arm(suit:int) -> Texture2D:
	if _arms.has(suit): return _arms[suit]
	var wide:=suit in [3,6,8]
	var image:=LayeredActor.source(LayeredActor.OUTFITS[suit]).get_region(Rect2i(256+103,768+51,117,96))
	var upper:=Vector2(124,75)
	var elbow:=Vector2(142,98) if wide else Vector2(155,98)
	var palm:Vector2=PALMS[suit]
	for y in image.get_height():
		for x in image.get_width():
			var at:=Vector2(x+103,y+51)
			var px:=image.get_pixel(x,y)
			if px.a<0.01: continue
			var a:=at.distance_to(Geometry2D.get_closest_point_to_segment(at,upper,elbow))
			var b:=at.distance_to(Geometry2D.get_closest_point_to_segment(at,elbow,palm))
			var radius:=lerpf(16.0,10.8,smoothstep(elbow.x-6.,palm.x-6.,at.x))
			var weight:=1.-smoothstep(radius-2.,radius,minf(a,b))
			px.a*=weight*smoothstep(104.,121.,at.x)
			image.set_pixel(x,y,px)
	image.fix_alpha_edges()
	image.generate_mipmaps()
	_arms[suit]=ImageTexture.create_from_image(image)
	return _arms[suit]

static func draw_arm(p:WorldPerson,suit:int,row:int,t:float) -> void:
	if row not in [1,3]: return
	var giving:=Keepsakes.is_maker(p)
	var weight:=extend(t,giving)
	if weight<0.01: return
	var side:=1. if row==3 else -1.
	var joint:=Vector2(-side*0.9,-28.2)
	var end:=contact(p)+Vector2(-side*0.9,0.6 if giving else -0.6)
	if end.x*side<3: return
	var goal:=Vector2(side*3.7,-16.5).lerp(end,weight)
	var palm:Vector2=PALMS[suit]
	var raw:=palm-Vector2(124,75)
	var axis:=(goal-joint)*Vector2(side,1.)
	var turn:=raw.angle_to(axis)
	var length:=clampf(axis.length()/raw.length(),0.16,0.325)
	var unit:=raw.normalized()
	var tex:=_arm(suit)
	var uv:=PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
	var shape:=PackedVector2Array()
	for corner:Vector2 in uv:
		var pin:=corner*tex.get_size()-Vector2(21,24)
		var bend:=pin*StreetGesture.FACTOR+unit*unit.dot(pin)*(length-StreetGesture.FACTOR)
		shape.append(joint+bend.rotated(turn)*Vector2(side,1.))
	p.draw_colored_polygon(shape,Color(0.91,0.86,0.82,smoothstep(0.03,0.28,weight)),uv,tex)
