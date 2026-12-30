class_name WeatherSystem
extends RefCounted

## 只根据角色与青茅历取样。无第二个计时器，关游戏或切换场景都不会重抽。
const WAVE_SECONDS := 6.0
const WAVE_HALF_WIDTH := 0.65
const TOXIC_FLOOR := 25.0
const TOXIC_RATE := 0.6
const WARNING_SECONDS := 8.0
# 上一档结束时的水量和积雪量。各档 30 秒，足够完成最长的 24 秒退水。
const SURFACE := {
	"drizzle":Vector2(0.45,0),"rain":Vector2(0.86,0),"storm":Vector2(1,0),
	"toxic":Vector2(0.64,0),"hail":Vector2(0.35,0),
	"flurries":Vector2(0,0.34),"snow":Vector2(0,0.74),"blizzard":Vector2(0,1),
}
var _previous_surface:=Vector2.ZERO
var world_seed:=0
var region:="south"
var kind:="clear"
var next_kind:="clear"
var slot:=-1
var now:=MountainJourney.START
var period:="早晨"
var night:=0.0
var shelter:=""
var at_sea:=false
var _local_override:=""
var _override_region:=""
var _regional:Dictionary={}
var _raining:Dictionary={}

func reset(character_id:String) -> void:
	world_seed=character_id.hash()
	slot=-1
	_regional.clear()
	_raining.clear()
	_local_override=""
	_override_region=""

func forecast(area:String,offset:int=0) -> String:
	if area==_override_region: return _local_override
	if offset==0 and _regional.has(area): return _regional[area]
	return WeatherData.at_slot(area,maxi(0,slot+offset),world_seed)

func title() -> String:
	return WeatherData.TYPES[kind].name

func remaining() -> float:
	return (slot+1)*WeatherData.SLOT-now

func dangerous() -> bool:
	return WeatherData.TYPES[kind].get("danger",false)

func warning() -> String:
	if remaining()>WARNING_SECONDS or next_kind==kind or not WeatherData.TYPES[next_kind].get("danger",false): return ""
	return "%s将至  ·  %d 秒后"%[WeatherData.TYPES[next_kind].name,ceili(remaining())]

func exposed() -> bool:
	return shelter.is_empty() and (kind!="tsunami" or at_sea)

func protection() -> String:
	if not shelter.is_empty(): return shelter+"避护"
	if kind=="tsunami" and not at_sea: return "岸上安全"
	return ""

func rainy() -> bool:
	return exposed() and WeatherData.TYPES[kind].get("rain",false)

# 与人物湿身、真实水体、冻水碰撞分开。相同角色、地域和青茅历时刻可直接还原。
func ground_cover() -> Vector2:
	if not shelter.is_empty(): return Vector2.ZERO
	var target:Vector2=SURFACE.get(kind,Vector2.ZERO)
	if region==_override_region: return target
	var age:=now-slot*WeatherData.SLOT
	var dry:=5.0 if kind=="heat" else 24.0
	var wet:=lerpf(_previous_surface.x,target.x,smoothstep(0.0,9.0 if target.x>_previous_surface.x else dry,age))
	var snow:=lerpf(_previous_surface.y,target.y,smoothstep(0.0,14.0 if target.y>_previous_surface.y else dry,age))
	return Vector2(wet,snow)

func toxic() -> bool:
	return exposed() and kind=="toxic"

func sight_factor() -> float:
	if not shelter.is_empty(): return 1.0
	return (1.0-0.18*night)*float(WeatherData.TYPES[kind].get("sight",1.0))

func pace_factor() -> float:
	if not exposed(): return 1.0
	if kind=="tsunami": return 0.55
	return WeatherData.TYPES[kind].get("pace",1.0)

func recovery() -> float:
	return WeatherData.TYPES[kind].get("recovery",8.0) if exposed() else 8.0

func sight_source() -> String:
	if night<=0: return title()
	if WeatherData.TYPES[kind].has("sight"): return "夜色与"+title()
	return "夜色"

func sync(game:Node) -> void:
	var w:World=game.world
	var cell:=TerrainLayers.cell_at(game.player.position)
	var local:=FiveRegions.region_at(cell)
	shelter=""
	if w.in_interior:
		local=FiveRegions.region_at(TerrainLayers.cell_at(game.outdoor_return))
		shelter="室内"
	elif w.layer>0:
		local="south"
		shelter="地下"
	elif w.shang!=null and w.shang.active:
		local="south"
		shelter="商区"
	elif w.blocks.tunnel_at(cell):
		shelter="洞顶"
	if local.is_empty(): local="south"
	at_sea=local=="east" and shelter.is_empty() and w.sailing_at(game.player.position)
	now=game.day_time
	period=MountainJourney.period(now)
	night=MountainJourney.daylight_loss(now)
	var index:=floori(now/WeatherData.SLOT)
	if slot==index and region==local: return
	if slot!=index:
		slot=index
		_regional.clear()
		_raining.clear()
		for area:String in WeatherData.REGIONS:
			_regional[area]=WeatherData.at_slot(area,slot,world_seed)
			if WeatherData.TYPES[forecast(area)].get("rain",false): _raining[area]=true
	region=local
	kind=forecast(region)
	next_kind=forecast(region,1)
	_previous_surface=SURFACE.get(forecast(region,-1),Vector2.ZERO) if slot>2 else Vector2.ZERO

# 仅在隔离沙盒中试天气，离开本域仍按当地预报。正式存档不含覆盖值。
func preview(game:Node,id:String) -> bool:
	if not game.in_debug_sandbox() or (id!="auto" and not WeatherData.TYPES.has(id)): return false
	if id=="tsunami" and region!="east": return false
	_local_override="" if id=="auto" else id
	_override_region="" if id=="auto" else region
	slot=-1
	sync(game)
	return true

# 从右向左的浪峰，半程经过船身。积分平滑脉冲使同一段行程在不同帧率下位移一致。
static func wave_progress(at:float) -> float:
	return fposmod(at,WAVE_SECONDS)/WAVE_SECONDS

static func _waves_passed(at:float) -> float:
	var half:=WAVE_SECONDS*0.5
	return floorf(at/WAVE_SECONDS)+smoothstep(half-WAVE_HALF_WIDTH,half+WAVE_HALF_WIDTH,fposmod(at,WAVE_SECONDS))

func apply(game:Node,delta:float) -> void:
	if not exposed() or delta<=0 or game.paused or not game.running or game.player.dead: return
	var p:Player=game.player
	if rainy():
		p.status.burn=0.0
		p.status.wet=maxf(p.status.wet,1.5)
		if toxic() and p.hp>TOXIC_FLOOR:
			p.hp=maxf(TOXIC_FLOOR,p.hp-TOXIC_RATE*delta)
	elif kind=="heat":
		p.status.wet=maxf(0.0,p.status.wet-delta)
	elif kind=="tsunami" and not p.impact.active:
		var drift:=(_waves_passed(now+delta)-_waves_passed(now))*84.0
		if drift<=0: return
		# 每步都核对水面，登陆或触到冰面后不再推船，不跨过挡路的岛屿。
		while drift>0 and game.world.sailing_at(p.position):
			var step:=minf(drift,4.0)
			game.world.move_body(p,-step,0,p.radius)
			drift-=step
		game.update_water_state(false)

# 只查已有燃烧格、受术者与命中落点。雨不会写满地图或越过界壁影响另一域。
func rains_at(w:World,cell:Vector2i) -> bool:
	return not _raining.is_empty() and w.on_surface() and _raining.has(FiveRegions.region_at(cell)) and not w.blocks.tunnel_at(cell)

func flame_lit(w:World,pos:Vector2) -> bool:
	var cell:=TerrainLayers.cell_at(pos)
	return not rains_at(w,cell) and w.environment.state(cell,0).get("wet",0.0)<=0

func soak(w:World,pos:Vector2,status:Dictionary) -> void:
	if not rains_at(w,TerrainLayers.cell_at(pos)): return
	status.burn=0.0
	status.wet=maxf(float(status.get("wet",0)),1.5)
