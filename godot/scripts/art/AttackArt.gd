class_name AttackArt
extends RefCounted

const SLASH := preload("res://assets/fx/attacks/sword_slash_arc.png")
const THRUST := preload("res://assets/fx/attacks/thrust_stab.png")
const CLAW := preload("res://assets/fx/attacks/claw_slash.png")
const DASH := preload("res://assets/fx/attacks/dash_streak.png")
const SWEEP := preload("res://assets/fx/attacks/kick_arc.png")
const PUNCH := preload("res://assets/fx/attacks/punch_impact.png")
const CUT := preload("res://assets/fx/attacks/slash_hit.png")
const BLOCK := preload("res://assets/fx/attacks/guard_block_flash.png")
const CRITICAL := preload("res://assets/fx/attacks/critical_hit.png")
const ENERGY := preload("res://assets/fx/attacks/energy_hit.png")
const RING := preload("res://assets/fx/attacks/impact_ring.png")
const SLAM := preload("res://assets/fx/attacks/ground_slam.png")
const SPLASH := preload("res://assets/fx/attacks/water_splash.png")
const SHATTER := preload("res://assets/fx/attacks/ice_shatter.png")
const FLAME := preload("res://assets/fx/attacks/fire_burst.png")
const SHOCK := preload("res://assets/fx/attacks/shock_zap_hit.png")
const LEAVES := preload("res://assets/fx/attacks/nature_leaves_swirl_loop.png")
const WIND := preload("res://assets/fx/attacks/sonic_wave_loop.png")
const VENOM := preload("res://assets/fx/attacks/acid_splash.png")
const ROCK := preload("res://assets/fx/attacks/rock_debris_burst.png")
const FROST := preload("res://assets/fx/attacks/ice_slash.png")
const ICE := preload("res://assets/fx/attacks/ice_shard_projectile_loop.png")
const FIRE := preload("res://assets/fx/attacks/fireball_projectile_loop.png")
const ARROW := preload("res://assets/fx/attacks/light_arrow_loop.png")
const ACID := preload("res://assets/fx/attacks/acid_glob_loop.png")
const WATER := preload("res://assets/fx/attacks/energy_disc_loop.png")

# 原图采用 8×8 等分。每段只选动作有效的帧，投射物的循环相位由实际行程驱动。
static func stamp(c:CanvasItem, sheet:Texture2D, at:Vector2, size:Vector2, frame:float, angle:float=0.0, tint:Color=Color.WHITE) -> void:
	if tint.a<0.01: return
	var index:=clampi(int(frame),0,63)
	var cell:=sheet.get_size()/8.0
	var region:=Rect2(Vector2(index%8,index>>3)*cell,cell)
	c.draw_set_transform(at,angle)
	c.draw_texture_rect_region(sheet,Rect2(-size*0.5,size),region,tint)
	c.draw_set_transform(Vector2.ZERO)

static func contact(c:CanvasItem, at:Vector2, angle:float, t:float, heavy:bool, scale:float=1.0) -> void:
	var size:float=(102.0 if heavy else 68.0)*scale
	stamp(c,CRITICAL if heavy else PUNCH,at,Vector2.ONE*size,1+48*t,angle,Color("ffdd91") if heavy else Color("fff0cb"))

static func block(c:CanvasItem, at:Vector2, angle:float, t:float, perfect:bool, scale:float=1.0) -> void:
	var size:float=(99.0 if perfect else 78.0)*scale
	var tint:=Color("ffdb77") if perfect else Color("93ffe1")
	stamp(c,BLOCK,at-Vector2.from_angle(angle)*size*0.08,Vector2.ONE*size,23*t,angle,tint)
	if perfect:
		stamp(c,RING,at,Vector2.ONE*size,1+48*t,angle,Color("ffda87",0.77))

static func moon_hit(c:CanvasItem, at:Vector2, angle:float, t:float, strong:bool, low:bool) -> void:
	var size:=98.0 if strong else 73.0
	stamp(c,CUT,at,Vector2(size,size*0.83),3+45*t,angle,Color("cdfaff"))
	if strong and not low:
		stamp(c,RING,at,Vector2.ONE*size,1+45*t,angle,Color("fff1be",0.8))
