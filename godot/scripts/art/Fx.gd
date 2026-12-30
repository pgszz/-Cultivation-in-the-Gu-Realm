class_name Fx
extends Node2D

## 粒子、飘字、圆环、地面危险区。

var game: Node
var particles: Array = []
var texts: Array = []
var rings: Array = []
var hazards: Array = []
var chunks: Array = []
var impacts: Array = []
var materials := FxMaterials.new()
var low_quality := false
var _had_fx := false
var gu := GuVfx.new()
var clashes:=ClashVfx.new()


func _ready() -> void:
	materials.setup(self)


func clear_transients() -> void:
	particles.clear()
	texts.clear()
	rings.clear()
	hazards.clear()
	chunks.clear()
	impacts.clear()
	materials.clear()
	clashes.clear()
	gu.clear(game.player.position if game!=null and game.player!=null else Vector2.ZERO)
	queue_redraw()


func burst(x: float, y: float, color: Color, n: int = 8, speed: float = 120.0, life: float = 0.45) -> void:
	if low_quality:
		n = int(n * 0.5)
	var start:=project(Vector2(x,y))
	for i in n:
		var a := randf() * TAU
		var s := randf_range(speed * 0.3, speed)
		particles.append({
			"pos": start,
			"vel": Vector2(cos(a), sin(a)) * s,
			"life": life, "max": life, "color": color,
			"size": randf_range(1.5, 3.5), "grav": 40.0,
		})


func project(at:Vector2) -> Vector2:
	return GroundPose.project(game.world,at) if game!=null else at

func ring(x: float, y: float, color: Color, r0: float, r1: float, life: float = 0.4) -> void:
	rings.append({"pos": Vector2(x, y), "color": color, "r0": r0, "r1": r1, "life": life, "max": life})

func eject_blocks(pos: Vector2, direction: Vector2, force: float, color: Color) -> void:
	var strong:=force>=32
	for i in (3 if strong else 2):
		var angle:=direction.angle()+randf_range(-0.45,0.45)
		var axis:=Vector3(cos(angle+i),sin(angle+i),0.48+i*0.25).normalized()
		chunks.append({"pos":pos,"vel":Vector2.from_angle(angle)*(clampf(force*4,40,260)+i*12),
			"z":8.0,"vz":(150.0 if strong else 70.0)*(1.-i*0.14),"life":1.4,
			# 先抛起高而轻的碎屑，主块更沉，最后绘制在前景。
			"size":([9.0,12.0,15.0][i] if strong else [4.5,6.0][i]),"axis":axis,
			"angle":angle,"spin":randf_range(-6,6)*2.35,"color":color})
	while chunks.size()>48: chunks.pop_front()

func sever(actor: Node2D, id: String) -> void:
	var piece:=LimbArt.fragment(actor.get_appearance() if actor is Npc else (actor.attire if actor is Player else ""),id)
	var side:=1.0 if id.ends_with("_l") else -1.0
	if LimbArt.reversed_sides(actor): side*=-1
	var pos:=actor.position+Vector2(absf(piece.joint.x)*side,0)
	var height:float=maxf(4,-piece.joint.y)+actor.impact.height
	chunks.append({"pos":pos,"vel":Vector2(side*76,18),"z":height,"vz":83.0,"life":2.4,
		"size":10.0,"angle":0.0,"spin":side*7.0,"piece":piece})
	while chunks.size()>48: chunks.pop_front()
	burst(pos.x,pos.y-height,Color("ad4741"),8,74,0.28)


func text(x: float, y: float, s: String, color: Color = Color("#d8e6d2"), size: int = 12) -> void:
	texts.append({
		"pos": project(Vector2(x,y)), "text": s, "color": color, "size": size,
		"life": 0.9, "max": 0.9, "vy": -28.0,
	})

func impact_mark(pos: Vector2, direction: Vector2, broken: bool) -> void:
	impacts.append({"pos":pos,"angle":direction.angle(),"life":0.45,"broken":broken})
	while impacts.size()>24: impacts.pop_front()
	if broken:
		burst(pos.x,pos.y,Color("c9b797"),20,80,0.8)
	queue_redraw()


func hazard(x: float, y: float, radius: float, color: Color, dps: float, element: String) -> void:
	hazards.append({
		"pos": Vector2(x, y), "r": radius, "color": color,
		"life": 4.0, "max": 4.0, "dps": dps, "element": element,
	})


func _process(delta: float) -> void:
	if game!=null:
		low_quality=game.low_quality
		gu.advance(delta,game)
		if game.paused:
			materials.refresh(self)
			queue_redraw()
			return
	clashes.advance(delta)
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p["life"] -= delta
		if float(p["life"]) <= 0.0:
			particles.remove_at(i)
			continue
		var v: Vector2 = p["vel"]
		v.y += float(p["grav"]) * delta
		v *= pow(0.98,delta*60.0)
		p["vel"] = v
		p["pos"] = p["pos"] + v * delta
	for i in range(impacts.size()-1,-1,-1):
		impacts[i].life-=delta
		if impacts[i].life<=0: impacts.remove_at(i)
	for i in range(chunks.size()-1,-1,-1):
		var block:Dictionary=chunks[i]
		block.life-=delta
		if block.life<=0: chunks.remove_at(i); continue
		var next:Vector2=block.pos+block.vel*delta
		if game!=null and game.world.collides(next.x,next.y,2): block.vel*=-0.3
		else: block.pos=next
		block.vz-=420*delta
		block.z=maxf(0,block.z+block.vz*delta)
		if block.z<=0:
			block.vel*=pow(0.03,delta)
			block.spin*=pow(0.001,delta)
			if block.vz< -30 and block.has("axis"): block.spin*=0.52
			block.vz=-block.vz*0.25 if block.vz<-30 else 0.0
		block.angle+=block.spin*delta

	for i in range(texts.size() - 1, -1, -1):
		var t2: Dictionary = texts[i]
		t2["life"] -= delta
		if float(t2["life"]) <= 0.0:
			texts.remove_at(i)
			continue
		var pos: Vector2 = t2["pos"]
		pos.y += float(t2["vy"]) * delta
		t2["pos"] = pos

	for i in range(rings.size() - 1, -1, -1):
		var r: Dictionary = rings[i]
		r["life"] -= delta
		if float(r["life"]) <= 0.0:
			rings.remove_at(i)

	for i in range(hazards.size() - 1, -1, -1):
		var h: Dictionary = hazards[i]
		h["life"] -= delta
		if float(h["life"]) <= 0.0:
			hazards.remove_at(i)

	while particles.size()>(192 if low_quality else 512): particles.pop_front()
	while texts.size()>48: texts.pop_front()
	while rings.size()>48: rings.pop_front()
	var status_fx:=false
	if game!=null:
		status_fx=game.player.gu_effects.ward_valid(game) or not game.player.utility_gu.person_status.is_empty()
		if not status_fx:
			for actor in game.active_enemies():
				if actor.dead: continue
				if float(actor.status.get("burn",0))+float(actor.status.get("slow",0))+float(actor.status.get("bind",0))>0:
					status_fx=true
					break
	materials.refresh(self)
	if particles.is_empty() and texts.is_empty() and rings.is_empty() and hazards.is_empty() and chunks.is_empty() and impacts.is_empty() and gu.events.is_empty() and not status_fx:
		if _had_fx:
			_had_fx = false
			queue_redraw()
		return
	_had_fx = true
	queue_redraw()


func _draw() -> void:
	for mark in impacts:
		var progress:=1.0-float(mark.life)/0.45
		var at:=project(mark.pos)
		if mark.broken:
			AttackArt.stamp(self,AttackArt.SLAM,at+Vector2.UP*15,Vector2(107,82),3+progress*50)
		else:
			AttackArt.stamp(self,AttackArt.RING,at,Vector2.ONE*75,3+progress*48,mark.angle,Color("ffe2a4",0.64))
	if game!=null: gu.draw_world(self,game)
	if game!=null: game.player.utility_gu.draw_world(self,game)
	var light:=RockChips.light_direction(game.world if game!=null else null) if not chunks.is_empty() else Vector3.ZERO
	for block in chunks:
		var alpha:=minf(1,block.life*3)
		var at:=project(block.pos)
		if block.has("axis"):
			RockChips.draw(self,block,at,light,low_quality)
			continue
		draw_circle(at,block.size*0.4,Color(0.02,0.04,0.04,alpha*0.4))
		draw_set_transform(at-Vector2(0,block.z),block.angle)
		if block.has("piece"):
			var piece:Dictionary=block.piece
			draw_texture_rect_region(piece.texture,Rect2(-piece.size*0.5,piece.size),piece.region,Color(1,1,1,alpha))
			InjuryArt.stamp(self,InjuryArt.STAIN,Vector2(0,-piece.size.y*0.38),Vector2(8,5),Color(1,1,1,alpha))
			draw_set_transform(Vector2.ZERO)
			continue
		draw_set_transform(Vector2.ZERO)
	for h in hazards:
		var a := 0.25 + sin(gu.clock * 6.0) * 0.08
		draw_circle(project(h.pos), h["r"], Color(h["color"], a))

	for p in particles:
		var a: float = clampf(p["life"] / p["max"], 0.0, 1.0)
		var s: float = p["size"]
		var v:Vector2=p.vel
		var ink:=Color(p.color,a)
		if low_quality or v.length_squared()<900.0:
			draw_circle(p.pos,s*0.49,ink,true,-1,true)
		else:
			draw_line(p.pos-v.limit_length(320.0)*0.022,p.pos,Color(ink,a*0.46),maxf(0.8,s*0.62),true)
			draw_circle(p.pos,s*0.45,ink,true,-1,true)

	for r in rings:
		var t: float = 1.0 - r["life"] / r["max"]
		var rad: float = lerpf(r["r0"], r["r1"], t)
		draw_arc(project(r.pos), rad, 0.0, TAU, 32, Color(r["color"], 1.0 - t), 2.0)

	if game==null or game.top==null: draw_texts(self)

func draw_texts(canvas:CanvasItem) -> void:
	var font := ThemeDB.fallback_font
	for t in texts:
		var a: float = clampf(t["life"] / t["max"], 0.0, 1.0)
		var pixel:=Vector2(t.pos).round()
		if not low_quality: canvas.draw_string_outline(font,pixel,t.text,HORIZONTAL_ALIGNMENT_CENTER,120,t.size,3,Color("112120",a*0.87))
		canvas.draw_string(font,pixel,t.text,HORIZONTAL_ALIGNMENT_CENTER,120,t.size,Color(t.color,a))
