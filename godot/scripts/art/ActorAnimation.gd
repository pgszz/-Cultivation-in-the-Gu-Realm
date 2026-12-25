class_name ActorAnimation
extends RefCounted

## Presentation only: never deals damage, moves a collider or grants loot.
var action := "idle"
var elapsed := 0.0
var duration := 0.0
var clock := 0.0
var direction := 0.0
var moving := false
var walk_distance := 0.0
var beat := 0
var _combo_index := 0
var _last_strike := -10.0
var cast_id := ""
var style := ""
var form := "focus"
const DEATH_SECONDS := 0.72
const EXTRA := preload("res://assets/painted_world/hero_motion.png")
const RUN_SPEED := 128.0
var gait_speed := 0.0
var turn := 0.0
var stop_left := 0.0
var _last_facing := 0.0

func play(next: String, facing: float, seconds: float = 0.32, manner: int = 0) -> void:
	if action=="death": return
	if next=="strike":
		var combo:Array=SkillLibrary.STANCES[manner].combo
		_combo_index=(_combo_index+1)%combo.size() if clock-_last_strike<1.65 else 0
		beat=combo[_combo_index]
		_last_strike=clock
	cast_id=""
	style=""
	form="focus"
	action=next
	direction=facing
	elapsed=0.0
	duration=DEATH_SECONDS if next=="death" else maxf(seconds,0.01)

func cast(id: String, facing: float, seconds: float) -> void:
	if action=="death": return
	play("cast",facing,seconds)
	cast_id=id
	form=SkillLibrary.form(id)
	if GameData.GU.get(id,{}).get("skill",{}).get("kind","")=="utility_projectile":
		style=GuSpellArt.motif(id)

func restore_dead(is_dead: bool) -> void:
	_last_strike=-10
	cast_id=""
	style=""
	action="death" if is_dead else "idle"
	duration=DEATH_SECONDS if is_dead else 0.0
	elapsed=duration
	moving=false
	walk_distance=0.0
	gait_speed=0.0
	turn=0.0
	stop_left=0.0

func advance(delta: float, walking: bool, facing: float, distance: float = -1.0) -> void:
	clock+=delta
	var was_moving:=moving
	moving=walking and action!="death" and distance!=0.0
	turn*=exp(-delta*13.0)
	if moving:
		var travel:=distance if distance>=0 else delta*140.0
		walk_distance+=travel
		if delta>0.0:
			gait_speed=lerpf(gait_speed,minf(travel/delta,270.0),1.0-exp(-delta*22.0))
		if was_moving and action=="idle":
			turn=clampf(turn+wrapf(facing-_last_facing,-PI,PI)*0.05,-0.09,0.09)
		stop_left=0.0
	else:
		if was_moving and gait_speed>65 and action=="idle": stop_left=0.14
		else: stop_left=maxf(0.0,stop_left-delta)
		walk_distance=0.0
		gait_speed=0.0
	_last_facing=facing
	if action!="idle":
		elapsed=minf(duration,elapsed+delta)
		if elapsed>=duration and action!="death": action="idle"
	if action=="idle": direction=facing

func facing_row() -> int:
	var v:=Vector2.from_angle(direction)
	return (2 if v.y<0 else 0) if absf(v.y)>=absf(v.x) else (3 if v.x>0 else 1)

func progress() -> float:
	return clampf(elapsed/maxf(duration,0.01),0,1)

func frame(resident: bool = false) -> int:
	match action:
		"brace": return 4
		"death": return 5 if progress()>=0.5 else (4 if resident else 0)
		"strike":
			var p:=progress()
			# The original resident atlas uses frame 4 for recoil, never for a palm.
			if p<[0.14,0.18,0.22,0.25,0.21,0.19][beat]:
				return [1,2,1,2,1,2][beat] if resident else [1,2,4,2,4,1][beat]
			if p<[0.62,0.72,0.68,0.64,0.74,0.59][beat]:
				return 4 if not resident and beat in [1,3,5] else 3
			if p<0.88: return [2,1,2,1,2,1][beat] if resident else [2,1,2,3,1,4][beat]
			return 0
		"cast":
			if progress()<0.15: return 1
			if progress()>0.83: return 0
			match style:
				"water","venom","wind": return 4
				"thunder": return 3 if progress()>0.47 else 4
				"metal": return 3 if progress()<0.55 else 4
				"ice": return 3
			if form in ["work","thrust"] and progress()>0.30: return 3
			if form=="step": return 2
			return 4
		"hurt": return 4 if resident else 0
	return [1,0,2,0][int((walk_distance+0.0001)/16.0)%4] if moving else 0

# Extra poses belong to the painted hero. NPCs use their own sheets.
func extra_pose(dash: bool = false) -> int:
	var p:=progress()
	match action:
		"brace": return 2
		"strike":
			if p<0.14 and beat==0: return 2
			if p<0.18 and beat==1: return 5
			if p<0.18 and beat in [2,3,4]: return 2
			if beat==3 and p<0.66: return 3
			if beat==4 and p<0.71: return 4
			if beat==5 and p<0.19: return 0
			if beat in [2,4] and p>=0.71 and p<0.87: return 2
		"cast":
			match style:
				"fire":
					if p<0.17: return 2
					if p<0.67: return 3
				"earth":
					if p<0.21 or (p>=0.62 and p<0.81): return 2
					if p<0.62: return 4
				"venom":
					if p<0.70: return 5
				"wind":
					if p<0.18: return 0
					if p<0.55: return 1
				"vine":
					if p<0.26: return 2
				"metal":
					if p<0.18: return 0
			if form in ["heal","guard","focus","sense"] and p<0.79: return 5
			if form=="power" and p<0.74: return 2
			if form=="work" and p>0.25 and p<0.74: return 4
			if form=="step" and p<0.82: return 0 if p<0.38 else 1
			if p<0.16: return 5
		"idle":
			if dash: return 1
			if moving and gait_speed>=RUN_SPEED:
				# Transfer weight on the regular left/right foot, then lift the knee and extend.
				var step:=fposmod(walk_distance,32.0)
				if step<9.0: return -1
				return 0 if step<20.0 else 1
	return -1

func draw(canvas: CanvasItem, resident: bool = false, role: int = 0, dash: bool = false, appearance: String = "", water_depth: float = 0.0, low: bool = false, injuries: ActorInjuries = null, impact: ActorImpact = null) -> void:
	var row:=role
	if not resident:
		row=facing_row()
	var texture: Texture2D=PaintedArt.RESIDENTS if resident else PaintedArt.HERO
	var region:=PaintedArt.actor_region(row,frame(resident))
	if not resident and water_depth<=0.0:
		var pose:=extra_pose(dash)
		if pose>=0:
			texture=EXTRA
			region=PaintedArt.actor_region(row,pose)
			# Raised fists reach the boundary between two rows in this drawing.
			if pose==3 and row==1: region.size.y-=5
	var layered:=resident and not CharacterLibrary.parts(appearance).is_empty()
	if resident and appearance!="":
		texture=NpcAppearance.texture(appearance)
		region=NpcAppearance.region(appearance,frame(not layered),facing_row())
	var rect:=Rect2(-32,-52,64,64)
	if resident and appearance!="": rect=NpcAppearance.actor_rect(appearance)
	var limbs:Dictionary={}
	if canvas is Player: limbs=canvas.body.parts
	elif canvas is Npc: limbs=canvas.limbs
	var cut:={}
	var pose_row:=facing_row()
	var pose_frame:=frame(not layered) if resident else int(region.position.x/region.size.x)
	if not limbs.is_empty() and LimbArt.missing(limbs):
		# 原倒地格的四肢互相遮住。沿用已裁过的正面格完成倒地，读档也保留同一终态。
		if action=="death":
			pose_row=0
			pose_frame=0
			region=NpcAppearance.region(appearance,0) if resident else PaintedArt.actor_region(0,0)
		cut=LimbArt.layout(appearance,pose_row,pose_frame,texture==EXTRA)
	var p:=progress()
	var offset:=Vector2.ZERO
	var rotation:=0.0
	var scale_vector:=Vector2(-1 if resident and not layered and cos(direction)<0 else 1,1)
	var tint:=Color.WHITE
	var manner:=ActorMotion.npc_manner(appearance) if resident else 0
	if action=="idle":
		if moving:
			var stride:=walk_distance/32.0*PI
			var pace:=smoothstep(55,200,gait_speed)
			var lift:=pow(sin(stride-0.55*pace),2.0)
			offset.y=-lift*(0.75+pace*1.5)*[1.0,0.6,0.8][manner]
			offset.x=sin(stride)*sin(direction)*0.85
			rotation=turn+sin(stride)*0.021+cos(direction)*pace*[0.07,0.038,0.048][manner]
			if dash: rotation+=cos(direction)*0.10
			if water_depth<=0.0 and not low and gait_speed>100 and not dash:
				ActorMotion.footfall(canvas,direction,walk_distance,pace)
		else:
			var phase:float=(appearance.hash()%100)*0.0628 if resident else 0.0
			scale_vector.y=1.0+sin(phase+clock*[2.7,2.0,2.3][manner])*0.012
			rotation=sin(phase+clock*1.7)*0.012
			if stop_left>0:
				var brake:=sin(PI*stop_left/0.14)
				rotation+=cos(direction)*brake*0.045
				offset.y+=brake*0.7
	if action in ["strike","cast","brace"]:
		var motion:=ActorMotion.transform(action,p,direction,manner,beat,form,style)
		offset=motion.origin
		rotation=motion.get_rotation()
		scale_vector*=motion.get_scale()
	if action=="hurt":
		offset=-Vector2.from_angle(direction)*sin(p*PI)*5
		rotation=sin(p*PI)*-0.15
		tint=Color.WHITE.lerp(Color("f19c85"),sin(p*PI)*0.7)
	if action=="death" and not cut.is_empty():
		var fall:=smoothstep(0.0,0.78,p)
		rotation=fall*PI*0.5
		scale_vector.y=1.0-0.15*fall
		offset=Vector2(-17,3)*fall
	elif action=="death" and p<0.5:
		rotation=p*1.0
		scale_vector.y=1.0-p*0.6
		offset=Vector2(p*9,p*5)
	if water_depth>0.0:
		offset.y+=water_depth+sin(clock*4.0)*1.2
	var ground:=Vector2(0,9)
	if not cut.is_empty() and action!="death" and limbs.leg_l.severed and limbs.leg_r.severed:
		offset.y+=rect.size.y*(0.95-float(cut.shin))
	var airborne:=impact!=null and impact.active and action!="death"
	if airborne:
		# Turn about the torso so the head stays close to the contact plane.
		var pivot:=Vector2(0,-25)
		rotation=impact.lean if impact.height>0 else rotation
		offset=pivot-pivot.rotated(rotation)+Vector2.UP*impact.height
		scale_vector*=Vector2(1+impact.squash*0.55,1-impact.squash)
		if not low: impact.draw_trail(canvas,Vector2.UP*impact.height)
	if layered and action=="strike":
		# The four-way drawings already contain a long step. Follow their support foot.
		offset.y*=0.38
		ground+=offset
		ground.y+=minf(1.8,absf(rotation)*19.0)
	var shadow:=1.0-clampf(impact.height/100,0,0.45) if airborne else 1.0
	canvas.draw_set_transform(ground,0,Vector2(1,0.28)*shadow)
	canvas.draw_circle(Vector2.ZERO,13 if action!="death" else 20,Color(0.03,0.09,0.07,0.32))
	var pose_transform:=Transform2D(rotation,scale_vector,0,offset)
	canvas.draw_set_transform_matrix(pose_transform)
	if dash and action!="death" and not low and cut.is_empty():
		for i in range(3,0,-1):
			canvas.draw_texture_rect_region(texture,Rect2(rect.position-Vector2.from_angle(direction)*i*7,rect.size),region,Color(0.7,0.9,0.83,0.1))
	if cut.is_empty():
		canvas.draw_texture_rect_region(texture,rect,region,tint)
	else:
		LimbArt.draw(canvas,texture,rect,region,tint,limbs,cut)
	if injuries!=null and (action!="death" or not cut.is_empty()):
		injuries.draw_actor(canvas,pose_transform,pose_row,pose_frame,texture==EXTRA,clock,cut)
	elif resident and canvas is Npc and (canvas.hp<canvas.max_hp or not cut.is_empty()):
		canvas.wounds.draw_pose(canvas,canvas,rect,pose_row,pose_frame,pose_transform,cut)
	canvas.draw_set_transform(Vector2.ZERO)
	if action=="cast": ActorMotion.cast_marks(canvas,form,cast_id,direction,p,low,style,texture==EXTRA)
	if action=="strike" and p>0.12 and p<0.78:
		ActorMotion.strike_marks(canvas,direction,beat,(p-0.12)/0.66)
