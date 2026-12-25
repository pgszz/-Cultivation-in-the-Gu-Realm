class_name CombatBalance
extends RefCounted

## 实时试玩的战斗配置。转数是出场配置，人物不随玩家升转。
const MORTAL_ATTACK := 4.0
const OPEN_ATTACK := 6.0
const MORTAL_INTERVAL := 0.58
const OPEN_INTERVAL := 0.46
const COMBO_WINDOW := 1.15
const INTERRUPT := 12.0
# 面向鼠标架招，只接一次正面近战。反击奖励不传递给同一扇区的其他目标。
const GUARD_TIME := 0.42
const PARRY_TIME := 0.18
const GUARD_CD := 1.10
const GUARD_COST := 18.0
const GUARD_ARC := PI/3.0
const GUARD_DAMAGE := 0.40
const COUNTER_TIME := 0.85
const COUNTER_BONUS := 14.0
const STAGGER := 0.60
const DESPERATE_HP := 0.40
const STRIKE_WINDUP := 0.28
const STRIKE_RECOVERY := 0.27
const STRIKE_TIME := STRIKE_WINDUP+STRIKE_RECOVERY
const STRIKE_REACH := 55.0
const STRIKE_DOT := 0.4
const RUSH_MIN := 64.0
const RUSH_BONUS := 3.0
const RUSH_RANGE := 168.0
const RUSH_WINDUP := 0.40
const RUSH_TIME := 0.22
const RUSH_SPEED := 630.0
const RUSH_WIDTH := 26.0
const RUSH_RECOVERY := 0.65
const RUSH_COOLDOWN := 3.6
const GATE_HIT := 12.0

# HP、徒手伤害、交战移速、出手间隔、修为。日常步速由行程单独管理。
const PEOPLE := {
	"resident":{"hp":100,"attack":5,"speed":108,"interval":1.30,"rank":0},
	"villager":{"hp":96,"attack":4,"speed":98,"interval":1.35,"rank":0},
	"gatherer":{"hp":108,"attack":6,"speed":110,"interval":1.25,"rank":0},
	"porter":{"hp":112,"attack":6,"speed":105,"interval":1.25,"rank":0},
	"merchant":{"hp":96,"attack":4,"speed":100,"interval":1.35,"rank":0},
	"traveler":{"hp":102,"attack":5,"speed":114,"interval":1.30,"rank":0},
	"bandit":{"hp":132,"attack":11,"speed":148,"interval":1.10,"rank":1},
	"guard":{"hp":180,"attack":13,"speed":152,"interval":1.05,"rank":1},
	"escort":{"hp":170,"attack":12,"speed":148,"interval":1.10,"rank":1},
	"gatekeeper":{"hp":160,"attack":11,"speed":144,"interval":1.10,"rank":1},
	"aqing":{"hp":150,"attack":10,"speed":136,"interval":1.15,"rank":1},
	"canon_fang_zheng":{"hp":144,"attack":9,"speed":140,"interval":1.10,"rank":1},
	"canon_fang_yuan":{"hp":168,"attack":12,"speed":156,"interval":1.00,"rank":1},
	"canon_qing_shu":{"hp":234,"attack":14,"speed":158,"interval":0.95,"rank":2},
	"canon_bai_ning_bing":{"hp":312,"attack":16,"speed":164,"interval":0.90,"rank":3},
}

static func person(id: String, role: String) -> Dictionary:
	if PEOPLE.has(id): return PEOPLE[id]
	if id.ends_with("_gatekeeper"): return PEOPLE.gatekeeper
	return PEOPLE.get(role,PEOPLE.resident)

static func former_hp(role: String) -> float:
	match role:
		"guard","escort": return 160.0
		"bandit": return 85.0
		"","cultivator": return 100.0
		_: return 65.0
