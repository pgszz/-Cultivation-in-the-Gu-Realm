class_name DuelPractice
extends Control

signal finished

const FLOOR_ART:=preload("res://assets/shang_city/arena_floor.png")
const PANORAMA:=preload("res://assets/shang_city/panorama.png")
const JADE:=Color("89f4d0")
const CORAL:=Color("ff9a7f")
const GOLD:=Color("ffdc94")
const SKY:=Color("9ce5ff")
const DARK:=Color("0c2024")
const NAMES:={"light":"轻拳","heavy":"重拳","moon":"月刃","dash":"疾步","guard":"架招","recover":"收势","stun":"失衡","":"游走"}

var game:Node
var duel:DuelRules
var partner:DuelPartner
var bodies:Array[Node2D]=[]
var poses:Array[ActorAnimation]=[]
var overlay:Control
var started:=false
var pending:=""
var pointer:Vector2
var flash:Array[float]=[0.0,0.0]
var impact_kind:=["",""]
var pulse_at:=0
var loadout:=DuelLoadout.new()
var clashes:=ClashVfx.new()
var attacks:=AttackLayers.new()
var held:=""
var last_wave:=""
var wave_until:=0

func _ready() -> void:
	UIStyle.fill(self)
	mouse_filter=MOUSE_FILTER_STOP
	attacks.setup(self,true)
	for i in 2:
		var body:=Node2D.new()
		body.scale=Vector2.ONE*1.65
		body.draw.connect(_paint_body.bind(i))
		bodies.append(body)
		add_child(body)
	overlay=Control.new()
	UIStyle.fill(overlay)
	overlay.mouse_filter=MOUSE_FILTER_IGNORE
	overlay.draw.connect(_paint_overlay)
	add_child(overlay)
	_restart()

func _restart() -> void:
	var old:=duel
	duel=DuelRules.new(game.player.rank==0)
	if game.player.rank>0:
		for i in 2: duel.equip(i,old.fighters[i].slots if old else DuelGu.SETS["月刃守势"])
	loadout.open=false
	clashes.clear()
	last_wave=""
	wave_until=0
	partner=DuelPartner.new()
	poses=[ActorAnimation.new(),ActorAnimation.new()]
	started=false
	held=""
	pending=""
	flash=[0.0,0.0]
	impact_kind=["",""]
	pulse_at=0
	pointer=get_local_mouse_position()
	_render(0.0)

func _origin() -> Vector2:
	return (size-DuelRules.BOUNDS.size)*0.5+Vector2.DOWN*8

func _notification(what:int) -> void:
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		held=""
		pending=""

func _input(event:InputEvent) -> void:
	if not is_visible_in_tree(): return
	if event is InputEventKey and event.keycode==KEY_F11: return
	if loadout.open:
		get_viewport().set_input_as_handled()
		loadout.input(event,game,duel)
		overlay.queue_redraw()
		return
	if event is InputEventMouse: pointer=event.position
	if not (event is InputEventKey or event is InputEventMouseButton): return
	get_viewport().set_input_as_handled()
	if not event.pressed:
		if event is InputEventKey and event.keycode>=KEY_1 and event.keycode<=KEY_9 and duel.fighters[0].slots[event.keycode-KEY_1]==held: held=""
		return
	var key:=""
	if event is InputEventKey:
		if event.echo: return
		match event.keycode:
			KEY_ESCAPE:
				finished.emit()
				return
			KEY_R:
				if duel.winner!=DuelRules.PLAYING: _restart()
				return
			KEY_SPACE: key="dash"
			KEY_G:
				if game.player.rank>0 and not started: loadout.show(duel)
				return
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9:
				if game.player.rank>0: key=DuelGu.key(duel.fighters[0].slots[event.keycode-KEY_1])
			KEY_W,KEY_A,KEY_S,KEY_D,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT: started=true
	elif event.button_index==MOUSE_BUTTON_LEFT: key="heavy" if event.shift_pressed else "light"
	elif event.button_index==MOUSE_BUTTON_RIGHT: key="guard"
	if key!="" and pending=="" and duel.winner==DuelRules.PLAYING:
		if ElementJet.supports(key): held=key
		pending=key
		started=true

func _commands() -> Array:
	var motion:=Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): motion.x-=1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): motion.x+=1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): motion.y-=1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): motion.y+=1
	var aim:=pointer-_origin()-duel.fighters[0].pos
	var cmd:=DuelRules.Intent.new(motion,aim,pending,held)
	pending=""
	return [cmd,partner.intent(duel,1)]

func _process(delta:float) -> void:
	if not is_visible_in_tree(): return
	if started and not loadout.open:
		if duel.winner!=DuelRules.PLAYING: clashes.advance(delta)
		duel.advance(delta,_commands,_after_step)
	_render(delta)

func _after_step() -> void:
	clashes.advance(1.0/DuelRules.HZ)
	for event in duel.events:
		var i:int=event.side
		var pose:=poses[i]
		var angle:=duel.fighters[i].facing.angle()
		match event.kind:
			"light","heavy":
				pose.play("brace",angle,DuelRules.MOVES[event.kind].wind/60.0)
				if event.kind=="heavy": game.combat.sound("warn")
			"flow": game.combat.sound("swing")
			"steam": game.combat.sound("parry")
			"clash":
				clashes.add(event,game)
				last_wave=event.title
				wave_until=duel.tick+55
			"support","art": game.combat.sound("parry")
			"dot": game.combat.sound("hurt")
			_ when DuelGu.template(event.kind) in DuelGu.book:
				pose.cast(DuelGu.template(event.kind),angle,float(DuelRules.MOVES[event.kind].wind)/60.0)
			"guard": pose.play("brace",angle,0.4)
			"feint": pose.play("idle",angle)
			"release":
				pose.play("strike",angle,0.26)
				game.combat.sound("swing")
			"evade","hurt","block","parry":
				flash[i]=0.24
				impact_kind[i]=event.kind
				if event.kind=="hurt":
					var strong:=duel.fighters[i].last_damage>=13
					pose.play("hurt",angle,0.21 if strong else 0.13)
					game.combat.sound("heavy" if strong else ("hurt" if i==0 else "punch"))
				elif event.kind=="evade": game.combat.sound("swing")
				else: game.combat.sound("parry")
	if duel.fighters[0].hp<=25 and duel.winner==DuelRules.PLAYING and duel.tick>=pulse_at:
		pulse_at=duel.tick+48
		game.combat.sound("pulse")
	if duel.winner!=DuelRules.PLAYING:
		for i in 2:
			if duel.fighters[i].hp==0: poses[i].play("death",duel.fighters[i].facing.angle())
		if duel.winner==0: game.combat.sound("victory")

func _render(delta:float) -> void:
	var origin:=_origin()
	attacks.begin(float(duel.tick)/DuelRules.HZ)
	for blade in duel.blades:
		var color:=blade.color()
		if blade.weakened: color=color.darkened(0.24)
		attacks.projectile(blade.id,origin+blade.pos,blade.direction,blade.radius,color,blade.distance,
			blade.combo!="" or blade.id=="moon_glow",game.low_quality)
	attacks.streams(duel.jets[0],duel.jets[1],origin+Vector2.UP*17,1.0,game.low_quality)
	attacks.finish(clashes,origin,1.0,game.low_quality)
	for i in 2:
		var f:=duel.fighters[i]
		var point:=origin+f.pos+Vector2.DOWN*30
		var distance:=bodies[i].position.distance_to(point) if delta>0 else 0.0
		poses[i].advance(delta,distance>0,f.facing.angle(),distance)
		if f.channel!="": poses[i].sustain(f.channel,f.facing.angle())
		bodies[i].position=point
		var heat:=clampf((flash[i]-0.10)/0.14,0,1)
		bodies[i].modulate=Color.WHITE.lerp(CORAL if impact_kind[i]=="hurt" else SKY,heat*0.7)
		bodies[i].queue_redraw()
		flash[i]=maxf(0,flash[i]-delta)
	overlay.queue_redraw()
	queue_redraw()

func _paint_body(i:int) -> void:
	poses[i].draw(bodies[i],i==1,0,duel.fighters[i].action=="dash","navy_escort" if i==1 else "")

func _text(canvas:CanvasItem, at:Vector2, value:String, px:int, tint:Color, width:float, align:=HORIZONTAL_ALIGNMENT_CENTER) -> void:
	canvas.draw_string(get_theme_default_font(),at,value,align,width,px,tint)

func _draw() -> void:
	var origin:=_origin()
	var floor_rect:=Rect2(origin,DuelRules.BOUNDS.size)
	draw_texture_rect(PANORAMA,Rect2(Vector2.ZERO,size),false,Color(0.45,0.53,0.52))
	draw_rect(Rect2(Vector2.ZERO,size),Color("07181866"))
	draw_rect(floor_rect.grow(43),Color("0c191ae0"))
	draw_texture_rect(FLOOR_ART,floor_rect.grow(36),true,Color(0.82,0.84,0.83))
	draw_rect(floor_rect.grow(36),Color("13242640"))
	draw_rect(floor_rect.grow(38),Color("af9160"),false,3)
	draw_rect(floor_rect.grow(31),Color("ffe5af88"),false,2)
	draw_rect(floor_rect.grow(2),Color("ffe5af56"),false,1)
	for r in [121,128,179]:
		draw_arc(floor_rect.get_center(),r,0,TAU,96,Color("ffe3a659"),2,true)
	for i in 2:
		var f:=duel.fighters[i]
		var color:=JADE if i==0 else CORAL
		var pos:=origin+f.pos
		if f.action in ["dash","dragon_cricket"] and f.pos.distance_to(f.dash_origin)>2:
			var trail:=origin+f.dash_origin
			draw_line(trail,pos,Color(color,0.22),21,true)
			draw_line(trail,pos,Color(color,0.65),3,true)
		if f.armor!="":
			var col:Color=DuelGu.book[f.armor].color
			draw_circle(pos,45,Color(col,0.12))
			draw_arc(pos,45,0,TAU,40,col,2,true)
		if f.has("frozen") or f.has("bind"):
			draw_arc(pos+Vector2.DOWN*23,28,0,TAU,36,SKY if f.has("frozen") else JADE,4,true)
		draw_arc(pos+Vector2.DOWN*36,23,0,TAU,32,color,3,true)
		if duel.tick<f.counter_until:
			var left:=float(f.counter_until-duel.tick)/DuelRules.COUNTER_WINDOW
			draw_arc(pos,52,-PI/2,TAU*left-PI/2,48,GOLD,4,true)
		var aim:=f.facing if started or i==1 else (pointer-pos).normalized()
		if f.channel=="": draw_line(pos+aim*23,pos+aim*38,color,3,true)
		if f.action=="guard":
			var arc:=CombatBalance.GUARD_ARC
			var guard_color:=GOLD if duel.tick-f.began<DuelRules.PRECISE else SKY
			draw_arc(pos,39,aim.angle()-arc,aim.angle()+arc,32,guard_color,6,true)
		if DuelRules.MOVES.has(f.action):
			var move:Dictionary=DuelRules.MOVES[f.action]
			var progress:float=float(duel.tick-f.began+1)/move.wind
			if move.get("shot",false):
				var sk:Dictionary=GameData.GU[move.id].skill
				var count:=int(sk.get("count",1))
				for j in count:
					var direction:=aim.rotated((j-(count-1)*0.5)*float(sk.get("spread",0)))
					draw_line(pos,pos+direction*move.reach,Color(move.color,0.5),2,true)
					draw_line(pos,pos+direction*move.reach*progress,move.color,3,true)
			elif move.has("id"):
				draw_arc(pos,48,-PI/2,TAU*progress-PI/2,48,move.color,4,true)
			else:
				var center:Vector2=pos+aim*move.step
				var start:float=aim.angle()-move.arc
				var points:=PackedVector2Array([center])
				for j in 25: points.append(center+Vector2.from_angle(start+move.arc*j/12.0)*move.reach)
				draw_colored_polygon(points,Color(color,0.16+progress*0.16))
				draw_arc(center,move.reach,start,start+move.arc*2,32,Color(color,0.5),2,true)
				draw_arc(center,move.reach,start,start+move.arc*2*progress,32,color,5,true)
	for blade in duel.blades:
		var point:=origin+blade.pos
		var color:=blade.color()
		if blade.weakened: color=color.darkened(0.24)
		var radius:=blade.radius
		if blade.combo!="":
			draw_arc(point,radius+6,0,TAU,24,GOLD,2,true)
		if blade.school!="moon":
			var kind:=GuSpellArt.motif(blade.id)
			var base:=point-GuSpellArt.flight_offset(blade.direction,blade.distance,kind)
			GuSpellArt.projectile(self,{"gu_id":blade.id,"pos":base,"vel":blade.direction,"color":color,"travel":blade.distance,"weakened":blade.weakened},game.low_quality)
	clashes.draw(self,origin,1.0,game.low_quality)
	_hud()

func _hud() -> void:
	var x:=size.x*0.5
	draw_rect(Rect2(0,0,size.x,111),DARK)
	draw_line(Vector2(0,110),Vector2(size.x,110),Color("987d54"),2)
	_text(self,Vector2(x-100,31),"演武场  ·  单人对练",17,GOLD,200)
	_text(self,Vector2(x-100,74),"%02d"%ceili((DuelRules.LIMIT-duel.tick)/60.0),34,UIStyle.INK,200)
	_text(self,Vector2(x-100,99),"Esc  返回演武场",14,UIStyle.DIM,200)
	for i in 2:
		var f:=duel.fighters[i]
		var left:=x-580 if i==0 else x+118
		var tint:=JADE if i==0 else CORAL
		var name_text:="你" if i==0 else "陪练"
		var action:String=NAMES.get(f.action,DuelGu.name_of(f.action))
		if f.action=="guard" and duel.tick-f.began<DuelRules.PRECISE: action="精准架招"
		if f.action=="recover": action="收势  %.2f 秒"%((f.ready-duel.tick)/60.0)
		if duel.tick<f.counter_until: action="反击 +4  ·  %.2f 秒"%((f.counter_until-duel.tick)/60.0)
		if f.action=="heavy" and duel.tick-f.began<DuelRules.CANCEL_TICKS: action="重拳  ·  可收招"
		if f.action=="light" and f.counter: action="反击"
		if f.channel!="": action=DuelGu.name_of(f.channel)+" · 持续喷射"
		if f.hp<=0: action="倒地"
		_text(self,Vector2(left,32),name_text+"    "+action,19,tint,280,HORIZONTAL_ALIGNMENT_LEFT)
		_text(self,Vector2(left+280,32),"气血   %d / 100"%f.hp,17,UIStyle.INK,182,HORIZONTAL_ALIGNMENT_RIGHT)
		draw_rect(Rect2(left,43,462,13),Color("314344"))
		var bar:=4.62*f.hp
		var chip:=4.62*minf(100-f.hp,f.last_damage)*clampf((32.0-duel.tick+f.last_hurt_tick)/21.0,0,1)
		if chip>0: draw_rect(Rect2(left+bar if i==0 else left+462-bar-chip,43,chip,13),GOLD)
		draw_rect(Rect2(left if i==0 else left+462-bar,43,bar,13),tint if f.hp>25 else Color("ff5547"))
		draw_rect(Rect2(left,61,462,6),Color("314344"))
		bar=4.62*f.stamina
		draw_rect(Rect2(left if i==0 else left+462-bar,61,bar,6),GOLD)
		var resources:="体力 %d"%floori(f.stamina)
		if game.player.rank>0: resources+="    真元 %d"%f.essence
		_text(self,Vector2(left,94),resources,16,SKY,185,HORIZONTAL_ALIGNMENT_LEFT)
		var info:=_cooldown("架招",f.guard_ready)+"   "+_cooldown("疾步",f.dash_ready)

		_text(self,Vector2(left+172,94),info,15,UIStyle.DIM,290,HORIZONTAL_ALIGNMENT_RIGHT)
		if game.player.rank>0: _slots(f,left,i)
	var bottom:=size.y-99
	draw_rect(Rect2(0,bottom,size.x,99),DARK)
	draw_line(Vector2(0,bottom),Vector2(size.x,bottom),Color("987d54"),2)
	var keys:="WASD  移动      鼠标  定向      左键  轻拳      Shift + 左键  重拳      右键  架招 / 收重拳      空格  疾步"
	if game.player.rank>0: keys+="      1 – 9  催蛊"
	_text(self,Vector2(x-615,bottom+36),keys,18,UIStyle.INK,1230)
	var hint:="移动或出招开始    ·    每次按下出一招    ·    限时 90 秒，气血高者胜"
	if game.player.rank>0: hint="G  配蛊    ·    焰星、溪流可点按或长按    ·    日烬只长按    ·    红莲只扇射"
	if started:
		hint="重拳破普通架招    ·    命中前 0.10 秒正面架招可破拳    ·    疾步要躲出范围"
		var hero:=duel.fighters[0]
		var enemy:=duel.fighters[1]
		if hero.hp<=25: hint="气血告急    ·    留体力侧闪，等对方打空再出手"
		if hero.stamina<DuelRules.MOVES.light.cost: hint="体力耗尽    ·    走位回气，留够 15 点架招或 23 点疾步"
		elif enemy.action=="heavy": hint="重拳将至    ·    轻拳打断，或向拳路侧面疾步闪避"
		elif DuelRules.MOVES.get(enemy.action,{}).get("shot",false): hint=_warning(hero,DuelGu.template(enemy.action))
		elif enemy.feedback=="落空" and duel.tick<enemy.feedback_until and enemy.action=="recover": hint="对方打空    ·    趁收势靠近，瞄准后用轻拳追击"
		if hero.protected_until>duel.tick: hint="失衡保护    ·    暂时不会再被打断，仍会受伤"
		if hero.counter_until>duel.tick: hint="金环消失前，靠近并按左键反击    ·    轻拳伤害 9 + 4"
		if hero.channel!="": hint="鼠标转向    ·    松键收势    ·    持续喷射按段消耗真元"
		if duel.clash_ticks>0: hint="水火对波    ·    水势前推，交点截住双方    ·    松键或移开后对方可直接命中"
		if duel.winner!=DuelRules.PLAYING: hint="切磋结束"
	_text(self,Vector2(x-580,bottom+73),hint,17,GOLD,1160)

func _warning(hero:DuelRules.Fighter,id:String) -> String:
	var school:=GuClash.school(id)
	var text:=DuelGu.name_of(id)+"蓄势   ·   "
	if hero.ready>duel.tick+1: return text+"收势时留意来招方向，尽量横向移动"
	for j in hero.slots.size():
		var held:String=hero.slots[j]
		if held in DuelGu.SHOTS and GuClash.edge(GuClash.school(held),school)>0 and hero.problem(held,duel.tick+1)=="":
			return text+"按 %d 以%s迎击，或横向疾步"%[j+1,DuelGu.name_of(held)]
	return text+"横向走出弹道，或正面架招减伤"

func _slots(f:DuelRules.Fighter,left:float,i:int) -> void:
	var tint:=JADE if i==0 else CORAL
	var compact:=f.slots.slice(3).any(func(id): return id!="")
	for j in (GuBar.WIDTH if compact else 3):
		var id:String=f.slots[j]
		if compact:
			_compact_slot(f,j,Vector2(left+j*52,114),tint)
			continue
		var pos:=Vector2(left+j*156,114)
		draw_rect(Rect2(pos,Vector2(150,37)),Color("0a2024ed"))
		var label:="%d  %s"%[j+1,DuelGu.name_of(id)]
		if id=="":
			_text(self,pos+Vector2(0,25),label,15,UIStyle.DIM,150)
			continue
		var cd:int=0 if f.channel==id else f.cooldowns.get(id,0)-duel.tick
		var item:Dictionary=DuelGu.book[id]
		var price:int=GameData.GU[id].skill.jet.duel_cost if f.channel==id else item.price
		var current:=GOLD if f.channel==id or f.has(id) or id in f.primed else (UIStyle.DIM if cd>0 or price>f.essence else tint)
		draw_texture_rect(GuArt.texture(id),GuArt.fitted_rect(id,Rect2(pos+Vector2(2,2),Vector2(32,32))),false)
		_text(self,pos+Vector2(36,24),label,14,current,86,HORIZONTAL_ALIGNMENT_LEFT)
		_text(self,pos+Vector2(116,24),"%.1f"%(cd/60.0) if cd>0 else str(price),14,current,29,HORIZONTAL_ALIGNMENT_RIGHT)
		if cd>0: draw_rect(Rect2(pos+Vector2(0,35),Vector2(150.0*cd/item.cd,2)),GOLD)
	var tags:=PackedStringArray()
	for id in f.effects:
		var name:String=DuelGu.STATES.get(id,DuelGu.name_of(id))
		if id==f.armor and f.shell>0: name+=" %d"%f.shell
		tags.append("%s %.1f秒"%[name,(f.effects[id]-duel.tick)/60.0])
	var caption:=DuelGu.combo(f.slots) if not started else "   ".join(tags)
	if started:
		for support in f.primed:
			for j in f.slots.size():
				var art:=GuClash.art(f.slots[j],support)
				if art!="" and f.problem(f.slots[j],duel.tick+1)=="" and duel.tick+DuelGu.book[f.slots[j]].wind+1<f.primed[support]:
					caption=("按 %d  " % (j+1) if i==0 else "可接  ")+"%s  %.1f秒   "%[art,(f.primed[support]-duel.tick)/60.0]+caption
	if caption!="":
		draw_rect(Rect2(left,size.y-125,462,25),Color("0a2024ec"))
		_text(self,Vector2(left,size.y-107),caption,15,GOLD,462)

func _compact_slot(f:DuelRules.Fighter,j:int,pos:Vector2,tint:Color) -> void:
	var id:String=f.slots[j]
	var rect:=Rect2(pos,Vector2(47,40))
	draw_rect(rect,Color("0a2024ed"))
	if id!="":
		var cd:int=0 if f.channel==id else f.cooldowns.get(id,0)-duel.tick
		var item:Dictionary=DuelGu.book[id]
		draw_texture_rect(GuArt.texture(id),GuArt.fitted_rect(id,Rect2(pos+Vector2(9,0),Vector2(36,36))),false)
		if cd>0 or f.essence<item.price: draw_rect(rect,Color("061617b8"))
		if f.channel==id or f.has(id) or id in f.primed: draw_rect(rect,GOLD,false,2)
		if cd>0:
			_text(self,pos+Vector2(4,29),"%.1f"%(cd/60.0),15,GOLD,40)
		else:
			draw_rect(Rect2(pos+Vector2(24,23),Vector2(23,16)),DARK)
			_text(self,pos+Vector2(24,36),str(item.price),13,SKY,22)
		if rect.has_point(pointer):
			draw_rect(Rect2(pos+Vector2(-33,41),Vector2(118,24)),DARK)
			_text(self,pos+Vector2(-33,58),DuelGu.name_of(id),15,GOLD,118)
	_text(self,pos+Vector2(1,15),str(j+1),14,tint,12)

func _cooldown(label:String, until:int) -> String:
	return label+(" %.1f"%((until-duel.tick)/60.0) if until>duel.tick else " 就绪")

func _paint_impact(i:int, p:Vector2) -> void:
	var f:=duel.fighters[i]
	var age:=1.0-flash[i]/0.24
	var angle:=f.facing.angle()
	match impact_kind[i]:
		"evade":
			AttackArt.stamp(overlay,AttackArt.DASH,p,Vector2(121,91),3+age*42,angle,SKY)
		"block","parry":
			AttackArt.block(overlay,p+f.facing*30,angle,age,impact_kind[i]=="parry",1.52)
		"hurt":
			var id:=DuelGu.template(f.last_hit)
			if id in ["moon_blade","moon_glow"]:
				AttackArt.moon_hit(overlay,p,angle+PI,age,f.last_damage>=13,game.low_quality)
			elif id in DuelGu.SHOTS:
				var col:Color=GameData.GU[id].skill.color
				GuSpellArt.impact_at(overlay,GuSpellArt.motif(id),p,angle+PI,col,age,game.low_quality)
			else:
				AttackArt.contact(overlay,p,angle+PI,age,f.last_damage>=13,1.51)

func _paint_overlay() -> void:
	if loadout.open:
		loadout.draw(overlay)
		return
	if wave_until>duel.tick:
		var x:=size.x/2-100
		overlay.draw_rect(Rect2(x,121,200,34),Color("0b2025ef"))
		_text(overlay,Vector2(x,145),last_wave,19,GOLD,200)
	if duel.winner!=DuelRules.PLAYING:
		_results()
		return
	if duel.fighters[0].hp<=25:
		var power:=0.36+0.37*clampf((pulse_at-duel.tick-30.0)/18.0,0,1)
		for j in 12:
			overlay.draw_rect(Rect2(Vector2.ONE*(j*3+1.5),size-Vector2.ONE*(j*6+3)),Color(0.8,0.06,0.02,power*pow(1-j/12.0,2)),false,3)
	for i in 2:
		var f:=duel.fighters[i]
		var p:=_origin()+f.pos
		if flash[i]>0.005: _paint_impact(i,p)
		if duel.tick<f.feedback_until:
			var tag:=p+Vector2(-66,-84-(32-f.feedback_until+duel.tick)*0.35)
			var other:=duel.fighters[1-i]
			if f.pos.distance_to(other.pos)<145: tag.x+=-68 if f.pos.x<other.pos.x or (f.pos.x==other.pos.x and i==0) else 68
			if tag.y<113: tag.y=p.y+52
			var tint:=CORAL if f.feedback.contains("−") else GOLD
			overlay.draw_rect(Rect2(tag,Vector2(132,28)),Color("0e2022ed"))
			_text(overlay,tag+Vector2(0,20),f.feedback,16,tint,132)

func _advice() -> String:
	var hero:=duel.fighters[0]
	var opponent:=duel.fighters[1]
	if opponent.breaks>0: return "重拳破了你的架招。等拳头快到时再架，或向侧面疾步。"
	if opponent.parries>=2: return "对手摸准了你的出拳节奏。重拳起手后点右键收拳，骗出架招。"
	if hero.misses>=2: return "挥空会延长收势。先贴近，等对方走进扇面再出拳。"
	if opponent.interrupts>=2: return "蓄力时容易被打断。等对方打空再出重拳。"
	if hero.parries+hero.evades>hero.counters: return "金环是反击机会。靠近后按左键，轻拳能多打 4 点。"
	if hero.last_hit=="moon": return "月刃会沿蓝线飞过来，横向躲开比沿直线后退更稳。"
	if duel.winner==0: return "试着在拳头落下时侧闪，趁对方收势回身反打。"
	return "看清扇面，方向键配合空格离开拳路，等对方收势再反击。"

func _results() -> void:
	var center:=size*0.5
	overlay.draw_rect(Rect2(Vector2.ZERO,size),Color("0414149a"))
	overlay.draw_style_box(UIStyle.surface(),Rect2(center-Vector2(364,176),Vector2(728,352)))
	var title:String=["切磋得胜","惜败","平局"][duel.winner]
	var reason:="时间到" if duel.tick==DuelRules.LIMIT else ("同时倒地" if duel.winner==DuelRules.DRAW else "击倒")
	_text(overlay,center+Vector2(-326,-118),title,32,GOLD,320,HORIZONTAL_ALIGNMENT_LEFT)
	_text(overlay,center+Vector2(0,-120),"%s    ·    %.1f 秒"%[reason,duel.tick/60.0],18,UIStyle.DIM,326,HORIZONTAL_ALIGNMENT_RIGHT)
	var labels:=["","气血","命中","挥空","破招","险避","反击","打断","破防"]
	for j in labels.size():
		_text(overlay,center+Vector2(-324+j*72,-73),labels[j],16,UIStyle.DIM,72)
	for i in 2:
		var f:=duel.fighters[i]
		var row:=["你" if i==0 else "陪练",f.hp,f.hits,f.misses,f.parries,f.evades,f.counters,f.interrupts,f.breaks]
		var pos:=center+Vector2(-324,-35+38*i)
		overlay.draw_rect(Rect2(pos-Vector2(0,24),Vector2(648,33)),Color(JADE if i==0 else CORAL,0.07))
		for j in row.size(): _text(overlay,pos+Vector2(j*72,0),str(row[j]),18,JADE if i==0 else CORAL,72)
	_text(overlay,center+Vector2(-335,56),_advice(),17,GOLD,670)
	var tally:="单人练习不计战绩，无元石得失"
	var hero:=duel.fighters[0]
	if hero.clashes>0 or hero.arts>0: tally="我方合催 %d 次    ·    对波 %d 次    ·    我方破势 %d 次    ·    对方破势 %d 次"%[hero.arts,hero.clashes,hero.wins,duel.fighters[1].wins]
	_text(overlay,center+Vector2(-335,97),tally,15,UIStyle.DIM,670)
	_text(overlay,center+Vector2(-335,143),"R   再练一场          Esc   返回演武场",18,UIStyle.INK,670)
