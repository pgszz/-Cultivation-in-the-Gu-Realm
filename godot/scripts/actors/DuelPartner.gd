class_name DuelPartner
extends RefCounted

## 只提交与玩家相同的意图。观察当前动作，不看本拍输入、缓冲按键或未来位置。
const THINK:=6
const REACTION:=12
var motion:=Vector2.ZERO
var facing:=Vector2.LEFT
var turn:=0
var observed:=-1
var last_jab:=-1000
var pressure_until:=0
var feint:=false
var held:=""

func intent(duel:DuelRules, side:int) -> DuelRules.Intent:
	if duel.tick%THINK!=0: return DuelRules.Intent.new(motion,facing,"",held)
	var me:=duel.fighters[side]
	var foe:=duel.fighters[1-side]
	var distance:=me.pos.distance_to(foe.pos)
	facing=me.pos.direction_to(foe.pos)
	motion=facing if distance>75 else Vector2.ZERO
	var t:=duel.tick
	var age:=t-foe.began
	if held!="" and (me.action==held or me.channel==held) and distance<=430 and t-me.began<168:
		motion=Vector2.ZERO
		# 试探起手后看对面实际施放的招式。未见对向射流起手时，双用蛊以原弹出手。
		if me.channel=="" and not ElementJet.only(held) and t-me.began>=REACTION:
			var spell:=foe.channel if foe.channel!="" else foe.action
			if not ElementJet.supports(spell) or GuClash.school(spell)==GuClash.school(held): held=""
		return DuelRules.Intent.new(motion,facing,"",held)
	held=""
	if foe.action=="light" and age>=REACTION and observed!=foe.began:
		observed=foe.began
		if foe.began-last_jab<=54: pressure_until=t+54
		last_jab=foe.began
	if me.stamina<17 and distance<140: motion=-facing
	# 持续治疗受伤就断。留在能出手的距离，靠近边线则沿侧面绕开。
	if me.healing!="" or me.action in DuelGu.REGEN:
		motion=_retreat(me) if distance<260 else Vector2.ZERO
	var key:=""
	if feint and me.action=="heavy" and t-me.began>=10:
		key="guard"
		feint=false
	elif t+1>=me.ready:
		feint=false
		key=_choose(duel,side,distance,age)
		if key!="": turn+=1
	if ElementJet.supports(key):
		if ElementJet.only(key) or _opposing_slot(foe,key):
			held=key
			motion=Vector2.ZERO
	return DuelRules.Intent.new(motion,facing,key,held)

func _opposing_slot(foe:DuelRules.Fighter,id:String) -> bool:
	for slot in foe.slots:
		if ElementJet.supports(slot) and GuClash.school(slot)!=GuClash.school(id): return true
	return false

func _choose(duel:DuelRules, side:int, distance:float, age:int) -> String:
	var t:=duel.tick
	var me:=duel.fighters[side]
	var foe:=duel.fighters[1-side]
	var guard:=me.guard_ready<=t+1 and me.stamina>=DuelRules.GUARD_COST
	var dash:=me.dash_ready<=t+1 and me.stamina>=DuelRules.DASH_COST
	var pressured:=t<pressure_until
	if t+1<me.counter_until and distance<=114 and me.stamina>=DuelRules.MOVES.light.cost:
		motion=facing
		return "light"
	for id in me.slots:
		if id in DuelGu.CLEAN and me.problem(id,t+1)=="": return DuelGu.key(id)
		if id in ["bitter_liver","warm_muscle","nerve_lantern"] and me.problem(id,t+1)=="":
			var effect:String={"bitter_liver":"poison","warm_muscle":"slow","nerve_lantern":"bind"}[id]
			if me.has(effect): return id
	if distance>150 and distance<=430:
		for id in me.slots:
			if ElementJet.supports(id) and _opposing_slot(foe,id) and me.problem(id,t+1)=="": return id
	if age>=REACTION and DuelRules.MOVES.has(foe.action) and foe.facing.dot(-facing)>0.36:
		var left:int=DuelRules.MOVES[foe.action].wind-age
		if DuelRules.MOVES[foe.action].get("shot",false):
			var incoming:=GuClash.school(DuelGu.template(foe.action))
			for id in me.slots:
				if me.problem(id,t+1)!="": continue
				if id in DuelGu.SHOTS and GuClash.edge(GuClash.school(id),incoming)>0 and distance>210:
					motion=Vector2.ZERO
					return DuelGu.key(id)
				if DuelGu.RESIST.get(id,"")==incoming or id in DuelGu.SHELLS: return id
			if distance<270 and dash and left<=10: return _sidestep(me)
		if foe.action in ["light","heavy"] and distance<143:
			if dash and (not guard or foe.action=="heavy") and left>=5 and left<=12:
				return _sidestep(me)
			if guard and left<=6:
				motion=Vector2.ZERO
				return "guard"
			if foe.action=="heavy" and left>6 and (dash or guard):
				motion=-facing
				return ""
	# 连续抢拳时先退到轻拳极限之外，留出架招或侧闪的体力。
	if pressured and distance<130 and (guard or dash):
		motion=-facing if distance<DuelRules.MOVES.light.reach+DuelRules.MOVES.light.step else Vector2.ZERO
		return ""
	if me.hp<=72 and me.healing=="" and distance<=165 and me.stamina>=30 and dash:
		for id in me.slots:
			if id in DuelGu.REGEN and me.problem(id,t+1)=="" and _retreat(me)==-facing:
				motion=-facing
				return "dash"
	var spell:=_spell(me,foe,t,distance)
	if spell!="": return spell
	if me.stamina<17: return ""
	if distance<102:
		if turn%3==1 and me.stamina>=DuelRules.MOVES.heavy.cost and not pressured:
			# 曾被精准架住时偶尔主动虚晃。决定在出拳前做出。
			feint=foe.parries>0 and turn%2==0
			return "heavy"
		return "light"
	if me.healing=="" and distance>175 and distance<280 and dash and me.stamina>=50: return "dash"
	return ""

func _spell(me:DuelRules.Fighter,foe:DuelRules.Fighter,t:int,distance:float) -> String:
	for id in me.slots:
		if me.problem(id,t+1)!="": continue
		if id=="vigor_grub" and me.stamina<30: return id
		if distance>165 and me.hp<=72 and (id in DuelGu.REGEN or id in DuelGu.HEALS) and me.healing=="":
			motion=_retreat(me)
			return id
		if (foe.has("wet") and id in DuelGu.FROST) or (foe.armor!="" and id in DuelGu.DRILLS): return id
		for support in me.primed:
			if GuClash.art(id,support)!="" and distance<480: return DuelGu.key(id)
	if distance>215 and distance<480:
		for id in me.slots:
			if id in DuelGu.SHOTS and me.problem(id,t+1)=="": return DuelGu.key(id)
			if id=="brute_longhorn" and "stone_pellet" in me.slots and me.problem(id,t+1)=="": return id
	if distance>110:
		for id in me.slots:
			if me.problem(id,t+1)!="": continue
			if id=="little_light" and me.essence>=22 and me.cooldowns.get("moon_blade",0)<t+150: return id
			if id in DuelGu.SHELLS or id in DuelGu.SKINS or id in DuelGu.HASTE or id in ["yellow_camel","brute_longhorn","sinew_spring","lung_bell"]: return id
			if id=="dragon_cricket" and distance>155: return id
	return ""

func _retreat(me:DuelRules.Fighter) -> Vector2:
	var behind:=me.pos-facing*115
	if DuelRules.BOUNDS.has_point(behind): return -facing
	var away:=facing.orthogonal()
	return -away if (DuelRules.BOUNDS.get_center()-me.pos).dot(away)<0 else away

func _sidestep(me:DuelRules.Fighter) -> String:
	# 沿侧面余地较大的方向离开拳路，靠墙时不朝墙内疾步。
	motion=facing.orthogonal()
	if (DuelRules.BOUNDS.get_center()-me.pos).dot(motion)<0: motion=-motion
	return "dash"
