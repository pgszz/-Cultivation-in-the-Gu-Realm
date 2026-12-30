class_name WildInstinct
extends RefCounted

## 只为常驻生灵分配。记住吃饱和休养的时间，视线、同伴和攻击目标则重新感知。
const PREY:={"wolf":["deer","rabbit","pheasant"],"fox":["rabbit","pheasant"]}
const ACTIVITY:={"browse":"觅食","sleep":"休息","cover":"避风雨","shelter":"归巢避险","follow":"跟群",
	"warn":"闻警避让","hunt":"追猎","pounce":"扑咬","evade":"躲避天敌","feed":"进食","watch":"警戒",
	"wander":"游荡","return":"回巢","flee":"受惊","chase":"追击","attack":"扑击","cultivate":"修炼"}
const REST_NIGHT:=["deer","pheasant","bear","boar"]
const REST_NOON:=["rabbit","wolf","fox"]
const SCAN:=0.38
const ALERT_SECONDS:=2.6
var home:Vector2
var region:String
var feed_left:=0.0
var full_left:=0.0
var browse_left:=0.0
var alarm_left:=0.0
var watch_left:=0.0
var apex:=Vector2.ZERO
var herd:=""
var quarry:=""
var striking:=""
var storm:=false
var resting:=false
var next_browse:=0.0
var trail_origin:=Vector2.ZERO
var evading:=false

func setup(h:Dictionary,actor:Enemy) -> void:
	home=WildlifeSystem.center(h)
	region=h.get("region","south")
	trail_origin=actor.position
	var seed_value:=posmod(actor.wildlife_slot.hash(),13)
	next_browse=0.8+seed_value*0.56
	full_left=7.0+seed_value*1.3 if PREY.has(actor.kind) else 0.0

static func description(kind:String) -> String:
	if kind in ["green_wolf","iron_bear"]: return "安静时修炼，受扰即停"
	if kind=="fox": return "晨昏出穴，追兔或雉"
	if kind=="wolf": return "日中歇脚，饥时逐鹿"
	if kind=="rabbit": return "日中歇息，晨昏啃草"
	if kind=="pheasant": return "夜栖，白天啄食"
	return "昼觅食，夜归巢"

func save_data() -> Dictionary:
	return {"full":full_left,"meal":feed_left,"browse":browse_left,"next":next_browse}

static func seconds(value:Variant,limit:float,otherwise:float=0.0) -> float:
	if not (value is int or value is float) or not is_finite(float(value)): return otherwise
	return clampf(float(value),0,limit)

func restore(row:Variant) -> void:
	if not row is Dictionary: return
	full_left=seconds(row.get("full"),150.0,full_left)
	feed_left=minf(full_left,seconds(row.get("meal"),6.0))
	browse_left=seconds(row.get("browse"),5.0)
	next_browse=seconds(row.get("next"),40.0,next_browse)

func elapse(dt:float) -> void:
	feed_left=maxf(0.0,feed_left-dt)
	full_left=maxf(0.0,full_left-dt)
	browse_left=maxf(0.0,browse_left-dt)
	next_browse=maxf(0.0,next_browse-dt)
	alarm_left=maxf(0.0,alarm_left-dt)
	watch_left=maxf(0.0,watch_left-dt)

static func awake_to_hunt(e:Enemy) -> bool:
	if not PREY.has(e.kind) or e.growth_ratio()<0.63 or e.hp<e.max_hp*0.5: return false
	var mind:=e.instincts
	return mind.full_left<=0 and not mind.storm and not mind.resting and e.threat_time<=0 and e.stun<=0 and e.status.frozen<=0 and e.state not in ["chase","attack","flee"]

static func visible(w:World,here:Vector2,there:Vector2) -> bool:
	if not w.on_surface() or not w.attack_clear(here,there): return false
	var steps:=ceili(here.distance_to(there)/14.0)
	for i in range(1,steps):
		var pt:=here.lerp(there,float(i)/steps)
		if w.collides(pt.x,pt.y,2): return false
	return true

func alarm(from:Vector2,enemy:bool=false) -> void:
	alarm_left=ALERT_SECONDS
	apex=from
	evading=enemy
	browse_left=0
	next_browse=maxf(5.0,next_browse)

# 只在附近同巢伙伴之间传递一次，听到示警的兽不会把同一声警报无限转告。
static func sense(system:WildlifeSystem) -> void:
	var game:Node=system.game
	var w:World=game.world
	var minute:=MountainJourney.minute_of_day(game.day_time)
	var notice:float=game.player.utility_gu.detection_multiplier()
	var groups:={}
	var prey:Array[Enemy]=[]
	var hunters:Array[Enemy]=[]
	var forecast:={}
	for e:Enemy in system.actors.values():
		if e.dead or e.instincts==null: continue
		var m:=e.instincts
		if not groups.has(e.habitat_id): groups[e.habitat_id]=[]
		groups[e.habitat_id].append(e)
		if not forecast.has(m.region):
			var weather:String=game.weather.forecast(m.region)
			forecast[m.region]=bool(WeatherData.TYPES[weather].get("danger",false))
		m.storm=forecast[m.region]
		m.resting=(e.kind in REST_NIGHT and (minute<300 or minute>=1200)) or (e.kind in REST_NOON and minute>=660 and minute<900)
		m.herd=""
		m.quarry=""
		if e.kind in ["deer","rabbit","pheasant"]: prey.append(e)
		if awake_to_hunt(e): hunters.append(e)
	for family:Array in groups.values():
		for member:Enemy in family:
			var m:=member.instincts
			var nearest:=225.0*225.0
			var threatened:bool=member.threat_time>0 or (not game.player.dead and member.position.distance_squared_to(game.player.position)<pow(207.0*notice,2) and visible(w,member.position,game.player.position))
			for other:Enemy in family:
				if member==other: continue
				var distance:=member.position.distance_squared_to(other.position)
				if distance>260*260: continue
				if member.growth_ratio()<0.56 and other.growth_ratio()>=0.89 and distance<nearest and visible(w,member.position,other.position):
					m.herd=other.wildlife_slot
					nearest=distance
				if not threatened or other.is_monster or not visible(w,member.position,other.position): continue
				if other.data.temper=="timid" or other.growth_ratio()<0.5: other.instincts.alarm(game.player.position)
				else: other.instincts.watch_left=ALERT_SECONDS
	for hunter in hunters:
		var m:=hunter.instincts
		var best:=298.0*298.0
		for food in prey:
			if food.kind not in PREY[hunter.kind] or food.dead: continue
			var dist:=hunter.position.distance_squared_to(food.position)
			if dist>=best or food.position.distance_squared_to(m.home)>340*340: continue
			if system.is_safe_area(food.position) or not visible(w,hunter.position,food.position): continue
			best=dist
			m.quarry=food.wildlife_slot
		if m.quarry=="": continue
		var target:Enemy=system.actors[m.quarry]
		if best>=155*155: continue
		target.instincts.alarm(hunter.position,true)
		for other:Enemy in groups[target.habitat_id]:
			if other!=target and other.position.distance_to(target.position)<170 and visible(w,target.position,other.position):
				other.instincts.alarm(hunter.position,true)
	_warn_people(system)

static func _warn_people(system:WildlifeSystem) -> void:
	var game:Node=system.game
	var nearby:Array[Enemy]=[]
	for e:Enemy in system.actors.values():
		if e.dead or e.growth_ratio()<0.5 or e.kind not in ["wolf","green_wolf","bear","iron_bear","boar"]: continue
		if e.position.distance_squared_to(game.player.position)<=880*880: nearby.append(e)
	if nearby.is_empty(): return
	for person:WorldPerson in game.population.actors.values():
		if person.dead or person.hostile or person.target!=null or person.flee_left>0 or person.ice_trapped() or person.impact.active: continue
		if person.role not in ["villager","guard","gatherer","traveler","porter"] or game.timeline.orders.has(person.resident_id): continue
		for beast in nearby:
			if person.position.distance_squared_to(beast.position)>186*186 or not visible(game.world,person.position,beast.position): continue
			var old:=StreetLife.last_memory(person,["beast"],beast.habitat_id)
			if old.is_empty() or NpcSocial.now(person)-float(old.time)>90:
				person.social.record(person,"beast","在%s附近看见了%s，提醒过路人绕开。"%[WildlifeSystem.habitat_for(beast.habitat_id).name,beast.display_name],beast.habitat_id)
				if person.visible and game.social_time>=game.bubbles.next_at:
					game.bubbles._say(game,person,"有%s，别往那边走！"%beast.display_name)
			if person.role!="guard":
				person.attacker_position=beast.position
				person.flee_left=2.5
			break

func go(system:WildlifeSystem,e:Enemy,state:String,delta:float,direction:Vector2,speed:float) -> void:
	e.state=state
	e.dir=direction.angle()
	e.moving=true
	system.move_actor(e,direction.normalized()*speed,delta)

func behaviour(system:WildlifeSystem,e:Enemy,dt:float,speed:float,radius:float) -> bool:
	var to_home:=home-e.position
	if alarm_left>0:
		var away:=(e.position-apex).normalized()
		if to_home.length()>radius*1.6: away=(away+to_home.normalized()*1.55).normalized()
		go(system,e,"evade" if evading else "warn",dt,away,speed*1.06)
		return true
	if watch_left>0:
		e.state="watch"
		e.moving=false
		return true
	if e.is_monster: return false
	if storm or resting:
		if to_home.length()>radius*0.54: go(system,e,"shelter" if storm else "return",dt,to_home,speed*0.68)
		else:
			e.state="cover" if storm else "sleep"
			e.moving=false
		return true
	if feed_left>0:
		e.state="feed"
		e.moving=false
		return true
	if quarry!="" and awake_to_hunt(e):
		var food:Enemy=system.actors.get(quarry)
		if food!=null and not food.dead and food.position.distance_to(home)<340:
			var d:=food.position-e.position
			e.dir=d.angle()
			if d.length()>e.radius+food.radius+9:
				go(system,e,"hunt",dt,d,speed*1.18)
			elif e.atk_cd<=0 and visible(system.game.world,e.position,food.position) and e.wildlife_animation.play_attack(d):
				striking=quarry
				e.atk_cd=1.45
				e.state="pounce"
			else: e.state="watch"
			return true
	if herd!="":
		var leader:Enemy=system.actors.get(herd)
		if leader!=null and not leader.dead and leader.position.distance_to(e.position)>68:
			go(system,e,"follow",dt,leader.position-e.position,speed*0.68)
			return true
	if to_home.length()>radius*0.74 or PREY.has(e.kind): return false
	if next_browse<=0:
		next_browse=11.0+float(posmod(e.wildlife_slot.hash(),11))
		browse_left=2.8+e.growth_ratio()
	if browse_left>0:
		e.state="browse"
		e.moving=false
		return true
	return false

# 目标在起跳时就已确定。命中帧重新判断，猎物跑开时不会把攻击转给旁边的玩家。
func strike(system:WildlifeSystem,hunter:Enemy) -> void:
	var prey:Enemy=system.actors.get(striking)
	striking=""
	if prey==null or prey.dead or hunter.dead or hunter.stun>0 or not PREY.has(hunter.kind) or prey.kind not in PREY[hunter.kind]: return
	var d:=prey.position-hunter.position
	if d.length()>hunter.radius+prey.radius+22 or d.normalized().dot(hunter.wildlife_animation.attack_direction)<0.3: return
	if system.is_safe_area(prey.position) or not visible(system.game.world,hunter.position,prey.position): return
	prey.hp=maxf(0,prey.hp-hunter.atk)
	prey.flash=0.12
	prey.instincts.alarm(hunter.position,true)
	if prey.hp>0:
		prey.wildlife_animation.play_hurt(d)
		return
	feed_left=5
	full_left=120
	quarry=""
	hunter.state="feed"
	system.natural_death(prey,hunter)
