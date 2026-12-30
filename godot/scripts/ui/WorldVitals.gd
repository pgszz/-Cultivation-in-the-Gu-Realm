class_name WorldVitals
extends Node2D

## 在迷雾下按屏幕像素排版，仅读取当前场景的实体，不接收鼠标事件。
var game: Node
var hovered: Node2D
var _pointer := Vector2.INF
var _occupied: Array[Rect2] = []
var _panel := UIStyle.box(Color("0c211ff2"),Color("82795a"),5)
var _urgent := UIStyle.box(Color("2d1c19f5"),Color("ba7260"),5)
var _plaque := UIStyle.box(Color("0c211fe6"),Color("9b845b"),4)
var _bubble := UIStyle.box(Color("172d2c"),Color("718675"),5)
var _safe: Rect2
var _sight_center: Vector2
var _sight_radius: float
# 当前帧实际占用的名牌与数值。附加文字只在这些位置确定后再排。
var plates: Dictionary = {}
var amounts: Dictionary = {}
var gate_plate:=Rect2()
enum Priority { HOVER, TARGET, CRITICAL, DAMAGED_HOUSE, WOUNDED, NORMAL }

func _input(event: InputEvent) -> void:
	if event is InputEventMouse: _pointer=event.position

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_MOUSE_EXIT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_pointer=Vector2.INF

func _process(_delta: float) -> void:
	visible=game.running
	if visible: queue_redraw()

func _draw() -> void:
	if not game.running: return
	var view:=get_viewport().get_canvas_transform()
	var zoom:=view.get_scale().x
	var screen:=get_viewport_rect()
	_safe=screen.grow(-8)
	_occupied.clear()
	plates.clear()
	amounts.clear()
	gate_plate=Rect2()
	hovered=null
	var picking_up:bool=game.hud.is_visible_in_tree() and not game.ground_drops.nearby().is_empty()
	_reserve_hud(screen.size,picking_up)
	var cursor:=Vector2.INF
	# 排版给 HUD 留出的间距不应扩大控件的鼠标命中区。
	if screen.has_point(_pointer) and not game.paused and get_viewport().gui_get_hovered_control()==null:
		cursor=view.affine_inverse()*_pointer
	var player_pos:Vector2=view*(GroundPose.project(game.world,game.player.position)+Vector2.UP*game.player.impact.height)
	_occupied.append(Rect2(player_pos-Vector2(15,50)*zoom,Vector2(30,60)*zoom))
	var city:bool=game.shang_city.active
	_sight_center=view*game.player.position
	_sight_radius=INF if city or game.world.in_interior else game.fog.radius_world()*zoom
	var visible_units:Array[Node2D]=[]
	# 只给落在视口内的锚点排版。先选前景实体，再考虑它背后的建筑。
	for p:Npc in game.active_npcs():
		if not p.is_visible_in_tree() or (not city and not game.fog.can_see(p.position)): continue
		if p is ShangOpponent and p.defeated: continue
		var base:=view*p.visual_position()
		if not screen.has_point(base): continue
		visible_units.append(p)
		if p.dead: continue
		_occupied.append(Rect2(base-Vector2(14,49)*zoom,Vector2(28,59)*zoom))
		if p.inspection_rect().has_point(cursor-p.visual_position()) and (hovered==null or p.position.y>hovered.position.y): hovered=p
	if game.world.on_surface():
		for e:Enemy in game.active_enemies():
			if not e.is_creature() or e.dead or not e.is_visible_in_tree() or not game.fog.can_see(e.position): continue
			var base:=view*e.visual_position()
			if not screen.has_point(base): continue
			visible_units.append(e)
			var extent:=e.radius*zoom
			_occupied.append(Rect2(base-Vector2(1.8,2.8)*extent,Vector2(3.6,3.8)*extent))
			if Rect2(-2,-3,4,4).has_point((cursor-e.visual_position())/e.radius) and (hovered==null or e.position.y>hovered.position.y): hovered=e
	if city or game.world.on_surface():
		var buildings:Array=game.shang_city.props if city else game.world.houses
		for prop:WorldProp in buildings:
			if not prop.is_visible_in_tree() or not screen.has_point(view*prop.position): continue
			if not city and not game.fog.can_see(prop.position): continue
			var area:=Rect2(-prop.draw_size.x*0.45,-prop.draw_size.y*0.85,prop.draw_size.x*0.9,prop.draw_size.y*0.85+10)
			if hovered==null and not prop.broken and area.has_point(cursor-prop.position): hovered=prop
			if not prop.broken and prop.structure!=null and prop.structure.breached():
				# 破口是可以通行和射击的空间。名牌、对话和按键提示一起避让。
				var wall:=prop.art_box(prop.artwork())
				wall.position+=prop.position+Vector2(0,wall.size.y*0.40)
				wall.size.y*=0.60
				for i in 3:
					if prop.structure.hp[i]<=0:
						_occupied.append(view*HouseStructure.bay(wall,i))
			visible_units.append(prop)
	if game.world.on_surface() and screen.has_point(view*SettlementWalls.GATE) and game.fog.can_see(SettlementWalls.GATE):
		_gate(view*SettlementWalls.GATE,zoom)
	if visible_units.is_empty(): return
	# 同优先级保留原顺序，避免血量细微变化时交换位置。
	var queues:Array[Array]=[]
	for i in Priority.size(): queues.append([])
	for unit in visible_units:
		queues[_priority(unit)].append(unit)
	for rank in queues.size():
		for unit:Node2D in queues[rank]:
			if unit is Npc: _person(unit,view*unit.visual_position(),zoom,rank)
			elif unit is Enemy: _creature(unit,view*unit.visual_position(),zoom,rank)
			else: _building(unit,view*unit.position,rank,zoom)
	for unit:Node2D in plates:
		if unit is Enemy and not unit.carried_gu.is_empty() and unit.hp<=unit.max_hp*0.35 and game.player.capture_target!=unit:
			_hint(plates[unit],"可收蛊 E",UIStyle.GOLD)
	for unit in visible_units:
		if unit is Npc and not unit.dead:
			_person_details(unit,view*unit.visual_position(),zoom,plates.get(unit,Rect2()))

func _priority(unit: Node2D) -> int:
	if unit==hovered: return Priority.HOVER
	if unit==game.target_hint or unit==game.player.capture_target: return Priority.TARGET
	if unit.hp>0 and unit.hp<=unit.max_hp*0.3: return Priority.CRITICAL
	if unit is WorldProp and not unit.broken and unit.hp<unit.max_hp: return Priority.DAMAGED_HOUSE
	if unit.hp>0 and (unit.hp<unit.max_hp or (unit is Npc and unit.hostile)): return Priority.WOUNDED
	return Priority.NORMAL

func _reserve_hud(size: Vector2, picking_up: bool) -> void:
	var hud:HUD=game.hud
	if not hud.is_visible_in_tree() or not hud.player_panel.is_visible_in_tree(): return
	_occupied.append(hud.player_panel.get_global_rect())
	if game.npc_sight_ui.is_visible_in_tree(): _occupied.append(game.npc_sight_ui.get_global_rect())
	if not hud.minimal:
		_occupied.append(hud.map_hitbox.get_global_rect().grow_individual(3,3,3,24))
		_occupied.append(Rect2(size.x*0.5-110,6,220,31))
		_occupied.append(Rect2(0,size.y-94,size.x,94))
		if hud.wolf_alert() or game.timeline.stage in [7,8]:
			_occupied.append(Rect2(size.x*0.5-144,42,288,60))
	if game.waypoint!=Vector2.ZERO: _occupied.append(hud.waypoint_banner())
	if game.meditating: _occupied.append(Rect2(size.x*0.5-167,42,334,43))
	if not game.reaction_events.is_empty():
		var top:=maxf(164,game.npc_sight_ui.get_global_rect().end.y+6) if game.npc_sight_ui.visible else 164.0
		_occupied.append(Rect2(size.x*0.5-150,top,300,10+game.reaction_events.size()*20))
	_occupied.append(Rect2(size.x*0.5-198,size.y-(132 if game.target_hint!=null else 105),396,60))
	if picking_up: _occupied.append(Rect2(size.x*0.5-225,size.y-166,450,96))

func overlaps(rect: Rect2) -> bool:
	for other in _occupied:
		if rect.intersects(other): return true
	return false

func _width(text: String, size: int) -> float:
	return ceilf(ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x)

func _caption(center: Vector2, text: String, size: int, color: Color) -> void:
	var origin:=(center-Vector2(120,0)).round()
	draw_string_outline(ThemeDB.fallback_font,origin,text,HORIZONTAL_ALIGNMENT_CENTER,240,size,3,VitalBar.INK)
	draw_string(ThemeDB.fallback_font,origin,text,HORIZONTAL_ALIGNMENT_CENTER,240,size,color)

# 每次直接跨过冲突矩形，单向查找最近空位。不会按像素扫描整个屏幕。
func _slide(rect: Rect2, direction: int, limit: float) -> Rect2:
	var start:=rect.position.x
	while absf(rect.position.x-start)<=limit and _safe.encloses(rect):
		var previous:=rect.position.x
		for other in _occupied:
			if not other.intersects(rect.grow(4)): continue
			rect.position.x=ceilf(other.end.x+4) if direction>0 else floorf(other.position.x-rect.size.x-4)
		if previous==rect.position.x: return rect
	return Rect2()

# 头顶与脚下交替试探，再考虑两侧。高优先级允许多找几行，普通信息宁缺勿叠。
func _slot(top: Vector2, bottom: float, size: Vector2, rank: int, below_first: bool = false) -> Rect2:
	var best:=Rect2()
	var cost:=INF
	var rows:=3 if rank==Priority.NORMAL else (4 if rank==Priority.WOUNDED else 10)
	var reach:=size.x*0.55 if rank==Priority.NORMAL else (100.0 if rank==Priority.WOUNDED else 212.0)
	var x:=clampf(roundf(top.x-size.x*0.5),_safe.position.x,_safe.end.x-size.x)
	# 横向贴近迷雾时把牌面稍微往视野中心收，仍保留指向实际位置的三角。
	var clear_width:=_sight_radius*0.8-size.x*0.5
	if clear_width>0:
		var inset:=clampf(top.x-_sight_center.x,-clear_width,clear_width)+_sight_center.x-top.x
		x=clampf(x+roundf(clampf(inset,-size.x*0.45,size.x*0.45)),_safe.position.x,_safe.end.x-size.x)
	for i in rows:
		var rise:=i*(size.y+6)
		if rise>=cost: break
		for below in [below_first,not below_first]:
			var y:=roundf(bottom+rise if below else top.y-size.y-rise)
			var row:=Rect2(Vector2(x,y),size)
			if not _safe.encloses(row): continue
			var penalty:=rise+(0.0 if below==below_first else 24.0)
			if penalty>=cost: continue
			for direction in [-1,1]:
				var candidate:=_slide(row,direction,reach)
				if not candidate.has_area(): continue
				var shift:=absf(candidate.position.x-x)
				# 优先留在清晰视野一侧，防止数字被迷雾盖黑。
				var far_edge:=(candidate.get_center()-_sight_center).abs()+size*0.5
				var shade:=maxf(0,far_edge.length()-_sight_radius*0.78)
				if penalty+shift+shade*2<cost:
					cost=penalty+shift+shade*2
					best=candidate
				if shift==0: break
	if best.has_area(): _occupied.append(best)
	return best

func _hint(rect: Rect2, text: String, color: Color) -> void:
	var size:=Vector2(_width(text,11)+8,18)
	var box:=Rect2((rect.get_center()-size*0.5).round(),size)
	box.position.y=rect.position.y-size.y-5
	if not _safe.encloses(box) or overlaps(box.grow(2)): return
	_occupied.append(box)
	_caption(box.get_center()+Vector2(0,4),text,11,color)

func _person(p: Npc, base: Vector2, zoom: float, rank: int) -> void:
	var top:=base+Vector2(0,NpcAppearance.actor_rect(p.appearance_id).position.y*zoom-5)
	var bottom:=base.y+10*zoom+6
	var tint:Color=p.color_for_role() if p is WorldPerson else (UIStyle.RED if p.hostile else UIStyle.GOLD)
	if rank!=Priority.NORMAL:
		_health(p,top,bottom,p.npc_name,tint,p.hurt_timer/0.28,rank)
		return
	# 远处健康路人的身份可指向查看。伤员、敌对者与当前目标仍走上方的完整名牌。
	if not p.dead and p.position.distance_squared_to(game.player.position)>144*144 and p.speech_left<=0: return
	var title:=p.npc_name
	if p.dead:
		title+=" · 已死亡"
		top=base-Vector2(0,17*zoom)
		tint=UIStyle.DIM
	var rect:=_slot(top,bottom,Vector2(_width(title,12)+8,20),rank)
	if not rect.has_area(): return
	plates[p]=rect
	_caption(rect.get_center()+Vector2(0,4),title,12,tint)

func _person_details(p: Npc, base: Vector2, zoom: float, rect: Rect2) -> void:
	var distance:=p.position.distance_to(game.player.position)
	if p.speech_left>0 and not p.hostile:
		var above:=minf(rect.position.y,base.y-52*zoom) if rect.has_area() else base.y-52*zoom
		_speech(above,base+Vector2(0,10*zoom),p.speech)
	if not rect.has_area(): return
	if distance<80 and not p.hostile and (not p is WorldPerson or game.population.nearest_speaker()==p) and game.person_talk_blocker(p).is_empty():
		var tracked:WorldPerson=game._tracked_actor()
		var can_chat:bool=tracked==p or (not game.site_has_priority() and game.world.house_at(game.player.position).is_empty() and (tracked==null or not game.person_talk_blocker(tracked).is_empty()))
		_hint(rect,"Alt + 左键查看 · E 交谈" if can_chat else "Alt + 左键查看",UIStyle.INK)
	if p is WorldPerson and p==hovered and distance<180:
		var feet:=base+Vector2(0,10*zoom+15)
		var width:=_width(p.activity,10)+8
		var activity:=Rect2(feet-Vector2(width*0.5,13),Vector2(width,18))
		if _safe.encloses(activity) and not overlaps(activity.grow(2)):
			_caption(feet,p.activity,10,Color("ced6c5"))
			_occupied.append(activity)

func _speech(above: float, feet: Vector2, words: String) -> void:
	var face:=ThemeDB.fallback_font
	var width:=clampf(_width(words,13)+2,84,234)
	var flags:=TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE
	var measured:=face.get_multiline_string_size(words,HORIZONTAL_ALIGNMENT_CENTER,width,13,-1,flags)
	var size:=Vector2(width+20,ceilf(measured.y)+12)
	var bubble:=_slot(Vector2(feet.x,above-8),feet.y+9,size,Priority.NORMAL)
	if not bubble.has_area(): return
	var dir:float=1 if bubble.end.y<feet.y else -1
	var tail:=Vector2(clampf(feet.x,bubble.position.x+12,bubble.end.x-12),bubble.end.y if dir>0 else bubble.position.y)
	draw_style_box(_bubble,bubble)
	draw_colored_polygon(PackedVector2Array([tail+Vector2(-5,0),tail+Vector2(5,0),tail+Vector2(0,5*dir)]),Color("718675"))
	draw_multiline_string(face,bubble.position+Vector2(10,6+face.get_ascent(13)),words,HORIZONTAL_ALIGNMENT_CENTER,width,13,-1,UIStyle.INK,flags)

func _creature(e: Enemy, base: Vector2, zoom: float, rank: int) -> void:
	if rank==Priority.NORMAL and game.world.details.relief.covers_body(game.world,e.position,e.visual_position(),e.radius): return
	var top:=base-Vector2(0,3.6*e.radius*zoom+5)
	var bottom:=base.y+e.radius*zoom+6
	var title:=("妖兽 · " if e.is_monster else "动物 · ")+e.display_name+" · "+e.growth_name()
	if e.instincts!=null and not e.dead and (rank==Priority.HOVER or e.state not in ["wander","return"]):
		title=e.display_name+" · "+e.growth_name()+" · "+str(WildInstinct.ACTIVITY.get(e.state,"游荡"))
	var color:=UIStyle.RED if e.is_monster else Color("f2e1bb")
	if rank!=Priority.NORMAL:
		_health(e,top,bottom,title,color,e.flash/0.12,rank)
		return
	var rect:=_slot(top,bottom,Vector2(_width(title,11)+8,24),rank)
	if not rect.has_area(): return
	plates[e]=rect
	_caption(rect.get_center()+Vector2(0,1),title,11,color)
	VitalBar.draw_meter(self,Rect2(roundf(rect.get_center().x)-29,rect.end.y-5,58,4),1)

func _health(unit: Node2D, top: Vector2, bottom: float, title: String, color: Color, flash: float, rank: int) -> void:
	var amount:=VitalBar.amount(unit.hp,unit.max_hp)
	var ratio:float=unit.hp/unit.max_hp
	var width:=maxf(110,_width(title,12)+_width(amount,11)+30)
	var rect:=_slot(top,bottom,Vector2(width,31),rank)
	if not rect.has_area():
		# 次要伤员先省去名字，仍有空间时保留剩余气血与上限。
		title=""
		width=_width(amount,11)+16
		rect=_slot(top,bottom,Vector2(width,31),rank)
	if not rect.has_area():
		rect=_slot(top,bottom,Vector2(44,8),Priority.WOUNDED)
		if rect.has_area():
			plates[unit]=rect
			VitalBar.draw_meter(self,rect.grow(-1),ratio,flash)
		return
	plates[unit]=rect
	amounts[unit]=amount
	draw_style_box(_urgent if ratio<=0.3 else _panel,rect)
	if title!="": draw_string(ThemeDB.fallback_font,rect.position+Vector2(8,15),title,HORIZONTAL_ALIGNMENT_LEFT,-1,12,color)
	draw_string(ThemeDB.fallback_font,rect.position+Vector2(8,15),amount,HORIZONTAL_ALIGNMENT_RIGHT,width-16,11,VitalBar.tint(ratio).lightened(0.25))
	VitalBar.draw_meter(self,Rect2(rect.position+Vector2(8,20),Vector2(width-16,5)),ratio,flash)
	var dir:=1 if rect.end.y<bottom else -1
	var pivot:=Vector2(clampf(top.x,rect.position.x+7,rect.end.x-7),rect.end.y if dir>0 else rect.position.y)
	draw_colored_polygon(PackedVector2Array([pivot+Vector2(-4,0),pivot+Vector2(4,0),pivot+Vector2(0,4*dir)]),VitalBar.BRASS)
	if rank<=Priority.TARGET:
		var accent:=UIStyle.GOLD if unit==hovered else Color("a9d8e3")
		draw_rect(rect.grow(1),accent,false,1)
		var feet:=Vector2(top.x,bottom-6)
		draw_line(feet-Vector2(9,0),feet+Vector2(9,0),VitalBar.INK,4)
		draw_line(feet-Vector2(8,0),feet+Vector2(8,0),accent,2)

func _gate(base:Vector2,zoom:float) -> void:
	var walls:SettlementWalls=game.world.walls
	var near:=walls.within_reach(game)
	var damaged:=walls.hp<SettlementWalls.MAX_HP
	if not near and not damaged: return
	var title:="东门木栅"
	if near: title+=" · F 修缮" if damaged else " · F 查看"
	var width:=_width(title,13)+26
	gate_plate=_slot(base-Vector2(0,38*zoom),base.y+22*zoom,Vector2(width,31 if damaged else 24),Priority.DAMAGED_HOUSE)
	if not gate_plate.has_area(): return
	var ratio:=walls.hp/SettlementWalls.MAX_HP
	draw_style_box(_urgent if ratio<=0.3 else _plaque,gate_plate)
	draw_string(ThemeDB.fallback_font,gate_plate.position+Vector2(0,17),title,HORIZONTAL_ALIGNMENT_CENTER,width,13,UIStyle.GOLD)
	if damaged:
		VitalBar.draw_meter(self,Rect2(gate_plate.position+Vector2(10,21),Vector2(width-20,5)),ratio)

func _building(p: WorldProp, base: Vector2, rank: int, zoom: float) -> void:
	var title:=p.title
	var hint:=""
	if p.broken:
		var falling:=p.collapse_elapsed<CollapseAnimation.DURATION
		title+=" · 坍塌中" if falling else " · 废墟"
		if p.kind=="cave": hint="洞口已毁损"
		elif not falling: hint="F 检查 / 重建"
	elif p.hp<=p.max_hp*0.3: title+=" · 危房" if p.structure!=null else " · 危险"
	elif p.structure!=null and p.structure.breached(): title+=" · 破损"
	var expanded:=not p.broken and (p.hp<p.max_hp or p==hovered)
	var amount:=VitalBar.amount(p.hp,p.max_hp) if expanded else ""
	var width:=_width(title,13)+40
	if expanded: width=maxf(150,width+_width(amount,11)-10)
	var size:=Vector2(width,36 if expanded else 24)
	# 破口与残留承重段是实际可穿行和继续攻击的位置。先在屋脊上留牌，屏顶放不下再向下找。
	var opening:=not p.broken and p.structure!=null and p.structure.breached()
	var above:=base-Vector2(0,10)
	var below:=base.y+13
	if opening:
		var box:=p.art_box(p.artwork())
		above.y=base.y+box.position.y*zoom-3
		below=base.y+box.end.y*zoom+7
	var rect:=_slot(above,below,size,rank,not opening)
	if not rect.has_area(): return
	plates[p]=rect
	if expanded: amounts[p]=amount
	if p==hovered: draw_rect(rect.grow(1),UIStyle.GOLD,false,1)
	draw_style_box(_plaque,rect)
	if not expanded:
		draw_string(ThemeDB.fallback_font,rect.position+Vector2(0,17),title,HORIZONTAL_ALIGNMENT_CENTER,width,13,UIStyle.GOLD)
		for x in [rect.position.x+10,rect.end.x-10]:
			var point:=Vector2(x,rect.get_center().y)
			draw_colored_polygon(PackedVector2Array([point+Vector2(-3,0),point+Vector2(0,-3),point+Vector2(3,0),point+Vector2(0,3)]),VitalBar.BRASS)
		if hint!="": _hint(rect,hint,UIStyle.DIM)
		return
	draw_string(ThemeDB.fallback_font,rect.position+Vector2(9,17),title,HORIZONTAL_ALIGNMENT_LEFT,-1,13,UIStyle.GOLD)
	draw_string(ThemeDB.fallback_font,rect.position+Vector2(9,17),amount,HORIZONTAL_ALIGNMENT_RIGHT,width-18,11,VitalBar.tint(p.hp/p.max_hp).lightened(0.25))
	var meter:=Rect2(rect.position+Vector2(9,23),Vector2(width-18,6))
	if p.structure==null:
		VitalBar.draw_meter(self,meter,p.hp/p.max_hp,p.hit_time/0.28)
		return
	# 三格依次对应左墙、门梁、右墙，破口保留空槽。
	var step:=floorf((meter.size.x+4)/3)
	for i in 3:
		var part:=Rect2(meter.position+Vector2(i*step,0),Vector2(step-4,6))
		var ratio:=p.structure.hp[i]/p.structure.capacity
		VitalBar.draw_meter(self,part,ratio,p.hit_time/0.28 if i==p.structure.last_hit else 0.0)
		if ratio==0:
			for d in [-1,1]:
				var offset:=Vector2(3,d*3)
				draw_line(part.get_center()-offset,part.get_center()+offset,VitalBar.VERMILION,1.5,true)
