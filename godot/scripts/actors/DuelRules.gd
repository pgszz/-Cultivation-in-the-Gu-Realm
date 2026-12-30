class_name DuelRules
extends RefCounted

## 双方只提交移动、朝向、按下与维持的招式。每拍先移动、再采样双方命中，最后一起结算。
## 数值为等装切磋专用。这里不读设备输入、正式人物、场景树或存档。
const HZ := 60
const LIMIT := 90*HZ
const BOUNDS := Rect2(0,0,1000,390)
const WALK := 210.0/HZ
const SEPARATION := 42.0
const GUARD_TICKS := 24
const PRECISE := 6
const CANCEL_TICKS := 15
const DASH_TICKS := 9
const DEFENCE_REFUND := 8
const BLADE_RADIUS := 24.0
static var MOVES:=_moves()

static func _moves() -> Dictionary:
	var actions:={
		"light":{"cost":10,"wind":17,"recover":16,"miss":6,"damage":9,"reach":92,"arc":0.92,"step":15},
		"heavy":{"cost":23,"wind":33,"recover":26,"miss":10,"damage":19,"reach":117,"arc":1.04,"step":26}
	}
	for id in DuelGu.book: actions[DuelGu.key(id)]=DuelGu.book[id]
	return actions

const GUARD_COST := 15
const DASH_COST := 23
const GUARD_CD := 60
const DASH_CD := 66
const COUNTER_BONUS := 4
const COUNTER_WINDOW := 45
const CONTROL_PROTECTION := 60
const INPUT_WINDOW := 5
const DRAW := 2
const PLAYING := -1

class Intent:
	var move: Vector2
	var aim: Vector2
	var press: String
	var held: String
	func _init(motion:=Vector2.ZERO, facing:=Vector2.ZERO, button:="",holding:="") -> void:
		move=motion.limit_length() if motion.is_finite() else Vector2.ZERO
		aim=facing.normalized() if facing.is_finite() else Vector2.ZERO
		press=button
		held=holding

class Fighter:
	var pos: Vector2
	var facing: Vector2
	var hp:=100
	var stamina:=100.0
	var essence:=60
	var channel:=""
	var pulse_at:=0
	var paid_until:=0
	var action:=""
	var began:=0
	var ready:=0
	var regen:=0
	var guard_ready:=0
	var dash_ready:=0
	var dash_origin:Vector2
	var dash_clean:=false
	var slots:=DuelGu.row(["moon_blade"])
	var cooldowns:={}
	var effects:={}
	var primed:={}
	var armor:=""
	var resist:=""
	var haste:=""
	var healing:=""
	var shell:=0
	var clashes:=0
	var wins:=0
	var arts:=0
	var dots:={}
	var mortal:=false

	func has(id:String) -> bool:
		return effects.has(id)

	func problem(id:String,t:int) -> String:
		if mortal or id=="" or id not in slots or not DuelGu.book.has(id): return "未配此蛊"
		var item:Dictionary=DuelGu.book[id]
		if t<cooldowns.get(id,0): return "尚未回气"
		if essence<item.price: return "真元不足"
		if stamina+0.00001<item.cost: return "体力不足"
		if has(id): return "仍在生效"
		if id=="little_light" and not "moon_blade" in slots: return "需配月光蛊"
		if id=="vigor_grub" and stamina>=100: return "体力已满"
		if (id in DuelGu.HEALS or id in DuelGu.REGEN) and hp>=100: return "气血已满"
		if id in DuelGu.CLEAN:
			for tag in DuelGu.CLEAN[id]:
				if has(tag): return ""
			return "无需解除"
		return ""

	func remove(id:String) -> void:
		effects.erase(id)
		dots.erase(id)
		if id==armor:
			armor=""
			shell=0
		if id==resist: resist=""
		if id==haste: haste=""
		if id==healing: healing=""

	func speed() -> float:
		var rate:=1.0+float(DuelGu.HASTE.get(haste,0))/100
		if has("frozen"): return 0
		if has("bind"): return rate*0.35
		return rate*0.62 if has("slow") else rate

	var counter_until:=0
	var protected_until:=0
	var counter:=false
	var parries:=0
	var evades:=0
	var misses:=0
	var counters:=0
	var breaks:=0
	var interrupts:=0
	var last_hit:=""
	var last_damage:=0
	var last_hurt_tick:=-60
	var hits:=0
	var feedback:=""
	var feedback_until:=0
	var buffered:Intent
	func _init(point:Vector2, direction:Vector2) -> void:
		pos=point
		facing=direction

class Blade:
	var owner:int
	var pos:Vector2
	var direction:Vector2
	var distance:=0.0
	var id:="moon_blade"
	var damage:=14
	var force:=1
	var school:="moon"
	var radius:=12.0
	var weakened:=false
	var combo:=""
	var delta:Vector2
	var gone:=false

	func color() -> Color:
		return DuelGu.book[id].color

# 只记录本拍采样结果。月刃可在施放者已经接近并出拳后抵达。
class Impact:
	var damage:=0
	var statuses:Array[String]=[]
	var absorbed:=0
	var evaded:=false
	var source:=""
	var push:=Vector2.ZERO
	var guarded:=false
	var parried:=false
	var broken:=false
	var interrupt:=false
	var counter:=false
	var hits:=0

var fighters:Array[Fighter]=[Fighter.new(Vector2(315,195),Vector2.RIGHT),Fighter.new(Vector2(685,195),Vector2.LEFT)]
var blades:Array[Blade]=[]
var jets:Array[ElementJet]=[null,null]
var clash_ticks:=0
const PULSE:=12
var tick:=0
var winner:=PLAYING
var events:Array[Dictionary]=[]
var _fraction:=0.0

func _init(mortal:=false) -> void:
	if mortal:
		for f in fighters:
			f.essence=0
			f.mortal=true
			f.slots=DuelGu.row([])

func equip(side:int, slots:Array) -> bool:
	if tick!=0 or side not in [0,1] or slots.size() not in [3,GuBar.WIDTH] or fighters[side].mortal: return false
	for id in slots:
		if id!="" and (not DuelGu.book.has(id) or slots.count(id)>1): return false
	if "little_light" in slots and not "moon_blade" in slots: return false
	fighters[side].slots=DuelGu.row(slots)
	return true

# source 每拍提供两份意图，只有按下当拍携带 press。渲染帧不决定判定顺序。
func advance(delta:float, source:Callable, after_step:=Callable()) -> void:
	if winner!=PLAYING: return
	_fraction+=delta*HZ
	while _fraction+0.000001>=1.0 and winner==PLAYING:
		_fraction-=1.0
		var pair:Array=source.call()
		step(pair[0],pair[1])
		if after_step.is_valid(): after_step.call()

func step(a:Intent, b:Intent) -> void:
	events.clear()
	if winner!=PLAYING: return
	tick+=1
	var previous:Array[Vector2]=[fighters[0].pos,fighters[1].pos]
	var previous_axis:=previous[1]-previous[0]
	for i in 2: _tick_effects(i)
	if mini(fighters[0].hp,fighters[1].hp)<=0:
		_judge()
		return
	_move(0,a)
	_move(1,b)
	_separate(previous_axis)
	var impacts:Array[Impact]=[Impact.new(),Impact.new()]
	# 同拍出手的双方都已进入收势。先登记两招，再读对手状态，防止把另一方当作仍在蓄力。
	var releases:=["",""]
	for i in 2:
		var f:=fighters[i]
		if MOVES.has(f.action) and tick-f.began==MOVES[f.action].wind:
			releases[i]=f.action
			f.action="recover"
			var id:=DuelGu.template(releases[i])
			var command:=a if i==0 else b
			if ElementJet.supports(id) and command.held==id:
				f.channel=id
				f.action="channel"
				f.pulse_at=tick+PULSE
				f.paid_until=tick+(PULSE if ElementJet.only(id) else 5*PULSE)
				f.ready=tick+2
				releases[i]=""
				_event(i,"flow")
	for i in 2:
		var id:=DuelGu.template(releases[i])
		if id in DuelGu.book and not DuelGu.book[id].shot:
			_support(i,id)
			releases[i]=""
	for i in 2:
		if releases[i]!="": _release(i,releases[i],impacts[1-i])
	_streams(impacts)
	_fly(impacts,previous)
	for i in 2:
		_apply(i,impacts[i])
		var f:=fighters[i]
		if f.channel!="" and (f.action!="channel" or f.has("frozen")): _end_stream(i)
	_separate()
	_judge()

func _judge() -> void:
	var left:=fighters[0].hp
	var right:=fighters[1].hp
	if mini(left,right)<=0 or tick>=LIMIT:
		winner=DRAW if left==right else (0 if left>right else 1)
		for i in 2:
			if fighters[i].channel!="": _end_stream(i)

func _event(i:int, kind:String) -> void:
	events.append({"side":i,"kind":kind})

func _message(f:Fighter, text:String) -> void:
	f.feedback=text
	f.feedback_until=tick+32

func _recover(f:Fighter, frames:int) -> void:
	f.action="recover"
	f.ready=tick+frames

func _spend(f:Fighter, amount:int) -> bool:
	if f.stamina+0.00001<amount:
		_message(f,"体力不足")
		return false
	f.stamina=maxf(0,f.stamina-amount)
	f.regen=tick+27
	return true

func _start(i:int, cmd:Intent) -> void:
	var f:=fighters[i]
	var key:=cmd.press
	if f.action=="heavy" and key=="guard" and tick-f.began<CANCEL_TICKS:
		# 收拳保留已付体力，收势时不能直接架招。
		_recover(f,9)
		_message(f,"虚晃")
		_event(i,"feint")
		return
	if f.action!="": return
	if cmd.aim!=Vector2.ZERO: f.facing=cmd.aim
	if key=="": return
	if (key=="guard" and tick<f.guard_ready) or (key=="dash" and tick<f.dash_ready):
		_message(f,"尚未回气")
		return
	if key=="guard":
		if not _spend(f,GUARD_COST): return
		f.guard_ready=tick+GUARD_CD
		f.ready=tick+GUARD_TICKS+11
	elif key=="dash":
		if f.has("frozen"):
			_message(f,"冻足")
			return
		if not _spend(f,12 if f.has("yellow_camel") else DASH_COST): return
		if cmd.move!=Vector2.ZERO: f.facing=cmd.move.normalized()
		f.dash_origin=f.pos
		f.dash_clean=true
		f.dash_ready=tick+DASH_CD
		f.ready=tick+DASH_TICKS+8
	elif MOVES.has(key):
		var id:=DuelGu.template(key)
		var spell:=id in DuelGu.book
		if spell:
			if ElementJet.only(id) and cmd.held!=id:
				_message(f,"只能长按喷射")
				return
			var problem:=f.problem(id,tick)
			if problem!="":
				_message(f,problem)
				return
			if id=="dragon_cricket":
				if f.has("frozen"):
					_message(f,"冻足")
					return
				f.dash_origin=f.pos
		var cost:int=MOVES[key].cost
		if not spell and f.has("yellow_camel"): cost=ceili(cost*0.5)
		if not ElementJet.only(id) and not _spend(f,cost): return
		if spell and not ElementJet.only(id):
			f.essence-=MOVES[key].price
			f.cooldowns[id]=tick+MOVES[key].cd
		f.counter=key=="light" and tick<f.counter_until
		f.counter_until=0
		f.ready=tick+MOVES[key].wind+MOVES[key].recover
		if not spell and f.has("sinew_spring"): f.ready-=5
	else:
		return
	f.action=key
	f.began=tick
	_event(i,key)

func _move(i:int, cmd:Intent) -> void:
	var f:=fighters[i]
	if f.channel!="":
		if cmd.held!=f.channel or f.channel not in f.slots or f.has("frozen"): _end_stream(i)
		else:
			f.ready=tick+2
			if not cmd.aim.is_zero_approx(): f.facing=cmd.aim
	elif ElementJet.only(f.action):
		if cmd.held!=f.action:
			_message(f,"只能长按喷射")
			_recover(f,3)
		elif tick-f.began==MOVES[f.action].wind:
			_spend(f,MOVES[f.action].cost)
			f.essence-=MOVES[f.action].price
			f.cooldowns[f.action]=tick+MOVES[f.action].cd
	if tick>=f.ready: f.action=""
	if tick>=f.regen and f.action=="": f.stamina=minf(100,f.stamina+(30.0 if f.has("lung_bell") else 20.0)/HZ)
	# 收势最后五拍只暂存一次按下的招式和方向。能行动时才检查消耗，行走仍取当前输入。
	if f.action in ["recover","stun"] and f.ready-tick<=INPUT_WINDOW and cmd.press!="":
		f.buffered=Intent.new(cmd.move,cmd.aim,cmd.press,cmd.held)
	if f.action=="" and f.buffered!=null:
		_start(i,f.buffered if cmd.press=="" else cmd)
		f.buffered=null
	else:
		_start(i,cmd)
	var age:=tick-f.began
	var speed:=1.0
	match f.action:
		"dash":
			if age<DASH_TICKS:
				f.pos+=f.facing*13.0*minf(1,f.speed())
				speed=0.0
			else: f.action="recover"
		"guard":
			if age>=GUARD_TICKS: f.action="recover"
			speed=0.28
		"stun": speed=0.0
		"recover": speed=0.65
		"channel": speed=0.38
		_ when MOVES.has(f.action):
			speed=0.52 if f.action=="light" else 0.28
			if f.action=="dragon_cricket" and age>1:
				f.pos+=f.facing*12.0*minf(1,f.speed())
				speed=0.0
			elif age==MOVES[f.action].wind and not f.has("frozen"): f.pos+=f.facing*float(MOVES[f.action].step)
	f.pos+=cmd.move*WALK*speed*f.speed()

func _clamp_pos(p:Vector2) -> Vector2:
	return p.clamp(BOUNDS.position,BOUNDS.end)

func _separate(previous_axis:=Vector2.ZERO) -> void:
	var a:=fighters[0]
	var b:=fighters[1]
	a.pos=_clamp_pos(a.pos)
	b.pos=_clamp_pos(b.pos)
	var gap:=b.pos-a.pos
	if gap.length()>=SEPARATION: return
	# 同时踏步出拳不能穿过彼此。用上拍连线修正接触，换边后方向也反转。
	var normal:=gap.normalized()
	if previous_axis!=Vector2.ZERO and previous_axis.dot(gap)<=0: normal=previous_axis.normalized()
	var middle:=(a.pos+b.pos)*0.5
	var half:=normal*(SEPARATION*0.5)
	middle=middle.clamp(BOUNDS.position+half.abs(),BOUNDS.end-half.abs())
	a.pos=middle-half
	b.pos=middle+half

func _release(i:int, key:String, hit:Impact) -> void:
	var f:=fighters[i]
	var move:Dictionary=MOVES[key]
	_event(i,"release")
	if move.get("shot",false):
		_shoot(i,move.id)
		return
	var target:=fighters[1-i]
	if _in_arc(f,target.pos,move):
		_sample(1-i,hit,key,f.pos.direction_to(target.pos),f.counter)
	else:
		f.misses+=1
		f.ready+=move.miss
		_message(f,"落空")
		if target.action=="dash" and _in_arc(f,target.dash_origin,move):
			hit.evaded=true

static func _in_arc(f:Fighter, point:Vector2, move:Dictionary) -> bool:
	var offset:=point-f.pos
	return offset.length()<=move.reach and offset.normalized().dot(f.facing)>=cos(move.arc)

func _apply(i:int, hit:Impact) -> void:
	var f:=fighters[i]
	if hit.evaded and hit.damage==0 and f.dash_clean:
		f.dash_clean=false
		f.evades+=1
		f.stamina=minf(100,f.stamina+DEFENCE_REFUND)
		f.counter_until=tick+COUNTER_WINDOW
		_message(f,"险避 · 体力 +%d"%DEFENCE_REFUND)
		_event(i,"evade")
	if hit.parried:
		f.counter_until=tick+COUNTER_WINDOW
		f.parries+=1
		if hit.damage==0: f.stamina=minf(100,f.stamina+DEFENCE_REFUND)
		_recover(f,5)
		_message(f,"破招 · 轻拳 +4")
		_event(i,"parry")
	elif hit.guarded or hit.broken:
		_recover(f,10)
	if hit.absorbed>0 and hit.damage==0:
		_message(f,"护壳挡下 %d"%hit.absorbed)
		_event(i,"block")
	if hit.damage==0: return
	if f.healing!="": f.remove(f.healing)
	for id in hit.statuses: _afflict(f,id)
	var attacker:=fighters[1-i]
	attacker.hits+=hit.hits
	if hit.broken: attacker.breaks+=1
	if hit.counter and not hit.guarded: attacker.counters+=1
	f.dash_clean=false
	f.last_hit=hit.source
	f.last_damage=hit.damage
	f.last_hurt_tick=tick
	f.hp=maxi(0,f.hp-hit.damage)
	var interrupted:=false
	# 只打断未完成的动作，已命中的招式保留自己的后摇。
	if hit.interrupt and tick>=f.protected_until:
		f.pos+=hit.push.limit_length(29)
		if f.action!="recover" or hit.broken:
			interrupted=MOVES.has(f.action) or f.action=="channel"
			if interrupted: attacker.interrupts+=1
			f.action="stun"
			f.buffered=null
			f.ready=tick+9
			f.protected_until=tick+CONTROL_PROTECTION
	var label:String={"heavy":"重拳","light":"轻拳","moon":"月刃"}.get(hit.source,DuelGu.name_of(hit.source))
	if hit.broken: label="破防"
	elif hit.guarded: label="卸力"
	elif interrupted: label="打断"
	elif hit.counter: label="反击"
	_message(f,"%s −%d"%[label,hit.damage])
	_event(i,"block" if hit.guarded and not hit.broken else "hurt")

func _prime(f:Fighter,id:String) -> void:
	for pair in NpcGuArts.ARTS.values():
		if pair.support==id and pair.main in f.slots:
			f.primed[id]=tick+180

func _support(i:int,id:String) -> void:
	var f:=fighters[i]
	var item:Dictionary=DuelGu.book[id]
	if id in DuelGu.SKINS or id in DuelGu.SHELLS:
		f.remove(f.armor)
		f.armor=id
		f.shell=DuelGu.SHELLS.get(id,0)
	elif id in DuelGu.RESIST:
		f.remove(f.resist)
		f.resist=id
	elif id in DuelGu.HASTE:
		f.remove(f.haste)
		f.haste=id
	elif id in DuelGu.REGEN:
		f.remove(f.healing)
		f.healing=id
	elif id in DuelGu.HEALS:
		f.hp=mini(100,f.hp+DuelGu.HEALS[id])
	elif id in DuelGu.CLEAN:
		for tag in DuelGu.CLEAN[id]: f.remove(tag)
	elif id=="vigor_grub": f.stamina=minf(100,f.stamina+30)
	if item.duration>0: f.effects[id]=tick+item.duration
	_prime(f,id)
	_message(f,DuelGu.name_of(id))
	_event(i,"support")

func _tick_effects(i:int) -> void:
	var f:=fighters[i]
	for id in f.primed.keys():
		if f.primed[id]<=tick: f.primed.erase(id)
	for id in f.effects.keys():
		if not f.has(id): continue
		if (id=="poison" and f.has("bitter_liver")) or (id=="slow" and f.has("warm_muscle")) or (id=="bind" and f.has("nerve_lantern")):
			f.effects[id]-=3
		var left:int=f.effects[id]-tick
		if id==f.healing and left>=0 and left%HZ==0:
			f.hp=mini(100,f.hp+DuelGu.REGEN[id])
		if id in f.dots and f.dots[id]<=tick and left>=0:
			f.dots[id]+=30
			f.hp=maxi(0,f.hp-2)
			if f.healing!="": f.remove(f.healing)
			_message(f,DuelGu.STATES[id]+" −2")
			_event(i,"dot")
		if left<=0: f.remove(id)

func _afflict(f:Fighter,id:String) -> void:
	var sk:Dictionary=GameData.GU[id].skill
	if id in ["stream_gu","rain_needle"]:
		f.remove("burn")
		f.effects.wet=tick+180
	if id in DuelGu.FROST:
		f.remove("burn")
		if f.has("wet"):
			f.remove("wet")
			f.effects.frozen=tick+32
	if sk.get("slow",0)>0: f.effects.slow=tick+72
	if sk.get("bind",0)>0: f.effects.bind=tick+45
	if sk.get("poison",0)>0:
		f.effects.poison=tick+150
		if not f.dots.has("poison"): f.dots.poison=tick+30
	if sk.get("burn",0)>0:
		if f.has("wet") or f.has("frozen"):
			f.remove("wet")
			f.remove("frozen")
			return
		f.remove("bind")
		f.effects.burn=tick+90
		if not f.dots.has("burn"): f.dots.burn=tick+30

func _end_stream(i:int) -> void:
	var f:=fighters[i]
	if f.channel=="": return
	f.cooldowns[f.channel]=tick+DuelGu.book[f.channel].cd
	if f.action=="channel": _recover(f,DuelGu.book[f.channel].recover)
	f.channel=""
	jets[i]=null
	clash_ticks=0

func _streams(impacts:Array[Impact]) -> void:
	if fighters[0].channel=="" and fighters[1].channel=="": return
	var pulses:=[false,false]
	for i in 2:
		var f:=fighters[i]
		var id:=f.channel
		if id=="": continue
		var data:Dictionary=GameData.GU[id].skill.jet
		if tick>=f.pulse_at:
			if tick>f.paid_until:
				if f.essence<data.duel_cost:
					_message(f,"真元耗尽")
					_end_stream(i)
					continue
				f.essence-=data.duel_cost
			pulses[i]=true
			f.pulse_at+=PULSE
		var ray:=ElementJet.new(id,f.pos,f.facing,430)
		ray.clip_actor(fighters[1-i],fighters[1-i].pos,12)
		jets[i]=ray
	if ElementJet.meet(jets[0],jets[1],float(clash_ticks)/HZ):
		if clash_ticks==0:
			for f in fighters: f.clashes+=1
			_event(0,"steam")
		clash_ticks+=1
		return
	clash_ticks=0
	for i in 2:
		var ray:=jets[i]
		if ray==null or not pulses[i] or ray.target==null: continue
		var pulse:=Blade.new()
		pulse.id=ray.id
		pulse.school=ray.school
		pulse.damage=GameData.GU[ray.id].skill.jet.duel_damage
		_sample(1-i,impacts[1-i],DuelGu.key(ray.id),ray.direction,false,pulse)

func _shoot(i:int,id:String) -> void:
	var f:=fighters[i]
	var sk:Dictionary=GameData.GU[id].skill
	var count:=int(sk.get("count",1))
	var combo:=""
	for support in f.primed.keys():
		combo=GuClash.art(id,support)
		if combo!="":
			f.primed.erase(support)
			if support=="little_light": f.remove(support)
			f.arts+=1
			_message(f,combo)
			_event(i,"art")
			break
	_prime(f,id)
	for j in count:
		var blade:=Blade.new()
		blade.pos=f.pos
		blade.direction=f.facing.rotated((j-(count-1)*0.5)*float(sk.get("spread",0)))
		blade.owner=i
		blade.id=id
		blade.school=GuClash.school(id)
		blade.force=GuClash.force(id,combo!="")
		blade.combo=combo
		blade.radius=(12.0 if count==1 else 7.0)+(3 if combo!="" else 0)
		blade.damage=DuelGu.book[id].damage+(ceili(6.0/count) if combo!="" else 0)
		blades.append(blade)

static func _crosses(from:Vector2, to:Vector2) -> bool:
	return GuClash.contact(from,to-from,BLADE_RADIUS)!=INF

func _fly(impacts:Array[Impact], previous:Array[Vector2]) -> void:
	if blades.is_empty(): return
	var contacts:Array[Dictionary]=[]
	for blade in blades:
		var victim:=1-blade.owner
		var f:=fighters[victim]
		var sk:Dictionary=GameData.GU[blade.id].skill
		var length:=minf(float(sk.speed)/HZ,DuelGu.book[blade.id].reach-blade.distance)
		blade.delta=blade.direction*length
		var start:=previous[victim] if blade.distance>0 else f.pos
		var time:=GuClash.contact(blade.pos-start,blade.delta+start-f.pos,12+blade.radius)
		if time!=INF: contacts.append({"time":time,"a":blade,"b":null})
	for j in blades.size():
		var a:=blades[j]
		for k in range(j+1,blades.size()):
			var b:=blades[k]
			if a.owner==b.owner: continue
			var time:=GuClash.crossing(a.pos-b.pos,a.delta,b.delta,a.radius+b.radius)
			if time!=INF: contacts.append({"time":time,"a":a,"b":b})
	contacts.sort_custom(func(x,y): return x.time<y.time if x.time!=y.time else x.b!=null and y.b==null)
	for point in contacts:
		var a:Blade=point.a
		if a.gone: continue
		if point.b==null:
			var victim:=1-a.owner
			_sample(victim,impacts[victim],DuelGu.key(a.id),a.direction,false,a)
			a.gone=true
		elif not point.b.gone: _clash(a,point.b,point.time)
	for index in range(blades.size()-1,-1,-1):
		var blade:=blades[index]
		if blade.gone:
			blades.remove_at(index)
			continue
		var f:=fighters[1-blade.owner]
		var end:=blade.pos+blade.delta
		var radius:=12+blade.radius
		if f.action=="dash" and absf(blade.direction.cross(f.pos-end))>radius and GuClash.contact(blade.pos-f.dash_origin,blade.delta,radius)!=INF:
			impacts[1-blade.owner].evaded=true
		blade.pos=end
		blade.distance+=blade.delta.length()
		if blade.distance>=DuelGu.book[blade.id].reach-0.001 or not BOUNDS.grow(25).has_point(end): blades.remove_at(index)

func _clash(a:Blade,b:Blade,time:float) -> void:
	var result:=GuClash.outcome(a.school,a.force,b.school,b.force)
	var at:Vector2=(a.pos+a.delta*time).lerp(b.pos+b.delta*time,a.radius/(a.radius+b.radius))
	events.append({"kind":"clash","side":a.owner,"pos":at,"axis":(a.direction-b.direction).normalized(),
		"colors":[a.color(),b.color()],"result":result,"title":GuClash.title(a.school,b.school,result)})
	a.gone=result<=0
	b.gone=result>=0
	for f in fighters: f.clashes+=1
	if result!=0:
		var winner:=a if result>0 else b
		fighters[winner.owner].wins+=1
		winner.damage=ceili(winner.damage*0.5)
		winner.force-=1
		winner.weakened=true

func _sample(i:int, hit:Impact, key:String, direction:Vector2, counter:bool, blade:Blade=null) -> void:
	var target:=fighters[i]
	var attacker:=fighters[1-i]
	var amount:int=blade.damage if blade else MOVES[key].damage+(COUNTER_BONUS if counter else 0)
	if not blade and attacker.has("brute_longhorn"): amount+=4
	var frontal:=target.action=="guard" and target.facing.dot(-direction)>=cos(CombatBalance.GUARD_ARC)
	if frontal and not blade and tick-target.began<PRECISE:
		hit.parried=true
		return
	var guarded:=frontal and key!="heavy"
	if guarded:
		hit.guarded=true
		amount=ceili(amount*0.35)
	if blade and target.resist!="" and DuelGu.RESIST[target.resist]==blade.school:
		amount=ceili(amount*0.4)
	if not blade or blade.id not in DuelGu.DRILLS:
		if target.shell>0:
			var absorbed:=mini(amount,target.shell)
			target.shell-=absorbed
			amount-=absorbed
			hit.absorbed+=absorbed
			if target.shell==0: target.remove(target.armor)
		elif target.armor in DuelGu.SKINS:
			amount=ceili(amount*(1.0-DuelGu.SKINS[target.armor]/100.0))
	if amount<=0: return
	if not guarded:
		hit.broken=frontal or hit.broken
		hit.interrupt=hit.interrupt or key=="heavy" or (target.action=="channel" and not blade) or (MOVES.has(target.action) and target.action!="light") or (counter and target.action=="light")
		hit.push+=direction*(29 if key=="heavy" else 9)
		if blade and not blade.weakened and not blade.id in hit.statuses: hit.statuses.append(blade.id)
	if hit.source=="" or key=="heavy": hit.source=key
	hit.damage+=amount
	hit.counter=hit.counter or counter
	hit.hits+=1
