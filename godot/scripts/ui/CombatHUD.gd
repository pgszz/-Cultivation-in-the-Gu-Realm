class_name CombatHUD
extends RefCounted

const AMBER := Color("ffcf78")
const MINT := Color("8df4d6")
const RED := Color("ff9682")
const CREAM := Color("fff0cb")

static func draw(hud:HUD, vp:Vector2) -> void:
	var flow:CombatFlow=hud.game.combat
	var p:Player=hud.game.player
	var danger:=flow.danger()
	if danger:
		var pulse:=clampf(1.0-absf(flow.heartbeat-0.58)*5.0,0,1)
		for i in 18:
			var alpha:float=(0.34+0.26*pulse)*pow(1.0-i/18.0,2)
			hud.draw_rect(Rect2(Vector2.ONE*(i*3+1.5),vp-Vector2.ONE*(i*6+3)),Color(0.72,0.035,0.02,alpha),false,3)
	if flow.guard_left>0 or flow.counter_left>0: _arc(hud,p,flow)
	if Input.is_key_pressed(KEY_SHIFT) and hud.game._can_act(): _limb_target(hud,vp,flow)
	if hud.minimal: return
	if flow.alert_left>0 or danger or p.body.total_bleed_rate()>0:
		_controls(hud,vp,flow,p,danger)
	if (flow.defeats>0 and flow.quiet>=0.65) or flow.receipt_left>0:
		_results(hud,vp,flow)

static func _limb_target(hud:HUD, vp:Vector2, flow:CombatFlow) -> void:
	var point:Vector2=hud.game.skill_aim()
	var focus:=flow.limb_aim(point)
	if focus.is_empty(): return
	var part:Dictionary=focus.part
	var cursor:Vector2=hud.game.get_viewport().get_canvas_transform()*point
	var tint:=RED if BodyComponent.heavy_wound(part) else AMBER
	var label:String=BodyComponent.LIMB_NAMES[part.id]+"  ·  "+BodyComponent.status_of(part)
	if part.destroyed: label+="  ·  仅伤气血"
	else: label+="   %s / %d"%[String.num(part.hp,1),part.max_hp]
	var corner:=Vector2(clampf(cursor.x+24,8,vp.x-196),clampf(cursor.y-48,8,vp.y-61))
	if cursor.x>vp.x-220: corner.x=cursor.x-212
	hud._panel(Rect2(corner,Vector2(188,49)))
	hud._text(corner+Vector2(10,19),label,14,tint)
	var hint:="近身左键  ·  刃蛊可斩断"
	if not hud.game.player.body.has_arm(): hint="双臂失用  ·  可催动刃蛊"
	if part.destroyed: hint="移向另一侧或上下换位"
	hud._text(corner+Vector2(10,38),hint,13,CREAM)
	for i in 4:
		hud.draw_arc(cursor,10,i*PI/2+0.22,(i+1)*PI/2-0.22,8,tint,2,true)

static func _arc(hud:HUD, p:Player, flow:CombatFlow) -> void:
	var center:=p.get_viewport().get_canvas_transform()*GroundPose.project(hud.game.world,p.global_position)
	var zoom:float=hud.game.camera.zoom.x
	var target:bool=flow.counter_left>0 and is_instance_valid(flow.opponent) and flow.opponent.is_visible_in_tree() and not flow.opponent.dead
	var angle:=flow.facing.angle()
	if target: angle=(flow.opponent.position-p.position).angle()
	var color:=AMBER if target or flow.guard_left>=CombatBalance.GUARD_TIME-CombatBalance.PARRY_TIME else MINT
	var r:float=32*zoom
	var arc:=CombatBalance.GUARD_ARC
	hud.draw_arc(center,r,angle-arc,angle+arc,32,Color(color,0.20),12,true)
	hud.draw_arc(center,r,angle-arc,angle+arc,32,color,3,true)
	var axis:=Vector2.from_angle(angle)
	var side:=axis.orthogonal()
	var tip:=center+axis*r
	hud.draw_colored_polygon(PackedVector2Array([tip+axis*9,tip+side*5,tip-axis*6,tip-side*5]),CREAM)
	if target:
		var feet:=p.get_viewport().get_canvas_transform()*GroundPose.project(hud.game.world,flow.opponent.global_position)
		hud.draw_set_transform(feet+Vector2.DOWN*8*zoom,0,Vector2(1,0.34))
		hud.draw_arc(Vector2.ZERO,21*zoom,0,TAU,40,Color(AMBER,0.45),3,true)
		hud.draw_arc(Vector2.ZERO,21*zoom,-PI/2,TAU*flow.counter_left/CombatBalance.COUNTER_TIME-PI/2,40,AMBER,5,true)
		hud.draw_set_transform(Vector2.ZERO)
		var clash:=center+axis*20*zoom+Vector2.UP*19*zoom
		if flow.flash<=0: return
		for i in 9:
			var ray:=Vector2.from_angle(i*TAU/9+0.33)
			var spread:=ray.orthogonal()*flow.flash*7
			var end:=clash+ray*(6+flow.flash*(95+55*(i%3)))
			hud.draw_colored_polygon(PackedVector2Array([clash-spread,clash+spread,end]),Color(CREAM,flow.flash*4))

static func _controls(hud:HUD,vp:Vector2,flow:CombatFlow,p:Player,danger:bool) -> void:
	var x:=vp.x/2-189
	var y:=vp.y-45
	var action:="右键迎击   ·   左键出拳   ·   Shift 瞄四肢   ·   空格疾步"
	var tint:=MINT
	var ratio:=1.0
	if flow.counter_left>0:
		action="破招！  左键反击   ·   +%d 伤害    %.2f 秒"%[CombatBalance.COUNTER_BONUS,flow.counter_left]
		tint=AMBER
		ratio=flow.counter_left/CombatBalance.COUNTER_TIME
	elif flow.guard_left>0:
		var precise:=flow.guard_left>=CombatBalance.GUARD_TIME-CombatBalance.PARRY_TIME
		action="迎击   ·   正面破招" if precise else "卸力   ·   正面减伤 %d%%"%roundi(100*(1-CombatBalance.GUARD_DAMAGE))
		tint=AMBER if precise else MINT
		ratio=flow.guard_left/CombatBalance.GUARD_TIME
	elif flow.guard_cd>0:
		action="架招恢复   %.1f 秒     ·     留意敌人的下一击"%flow.guard_cd
		ratio=1-flow.guard_cd/CombatBalance.GUARD_CD
	elif p.gu_effects.stamina<p.gu_effects.stamina_cost(CombatBalance.GUARD_COST):
		action="体力不足   ·   拉开距离恢复体力"
		tint=RED
	if not p.body.has_arm():
		action="双臂失用    ·    无法出拳或架招    ·    可催蛊"
		tint=RED
	elif not p.body.can_dash() and flow.guard_left<=0 and flow.counter_left<=0:
		action="腿伤无法疾步   ·   右键迎击   ·   左键出拳"
	if danger or p.body.total_bleed_rate()>0:
		var warning:="气血危急   %s   ·   尽快脱身"%VitalBar.amount(p.hp,p.max_hp)
		if p.body.blood<=35: warning="失血危急   ·   血液余量 %.0f%%"%p.body.blood
		if p.body.total_bleed_rate()>0: warning="持续失血  %.1f / 秒   ·   H 包扎"%p.body.total_bleed_rate()
		if p.body.neck_timer>=0: warning="颈部致命伤   %.1f 秒   ·   H 紧急止血"%p.body.neck_timer
		if p.body.unconscious: warning="昏迷中   ·   无法行动"
		elif (p.body.neck_timer>=0 or p.body.total_bleed_rate()>0) and not hud.game.get_node("/root/Inv").has_item("bandage"):
			warning=warning.split("·")[0]+"·   缺少绷带"
		hud.draw_rect(Rect2(x,y-27,378,26),Color("450f0bf4"))
		hud._text(Vector2(x,y-8),warning,15,RED,378,HORIZONTAL_ALIGNMENT_CENTER)
	if p.body.unconscious: return
	if flow.alert_left<=0 and not danger: return
	hud._panel(Rect2(x,y,378,34))
	hud._text(Vector2(x,y+21),action,14,tint,378,HORIZONTAL_ALIGNMENT_CENTER)
	hud.draw_rect(Rect2(x+7,y+29,364*ratio,2),tint)

static func _results(hud:HUD,vp:Vector2,flow:CombatFlow) -> void:
	var collected:=flow.receipt_left>0
	var title:="已入袋" if collected else "击倒  ·  "+flow.last_foe
	var tint:=MINT if collected else AMBER
	var lines:=PackedStringArray()
	if flow.defeats>0:
		lines.append("击倒 %d    反击 %d    损失气血 %d"%[flow.defeats,flow.counters,flow.losses])
	var parts:=flow.receipt if collected else flow.spoils.split(" / ",false)
	if not collected and not parts.is_empty(): lines.append("落在原地   ·   靠近按 G 拾取")
	for i in range(0,mini(6,parts.size()),2):
		var line:=parts[i]
		if i+1<parts.size(): line+="    "+parts[i+1]
		if i==4 and parts.size()>6: line+=" 等"
		lines.append(line)
	var top:=Vector2(vp.x-268,155)
	var height:=44+lines.size()*21
	hud._panel(Rect2(top,Vector2(256,height)))
	hud.draw_rect(Rect2(top+Vector2(1,6),Vector2(3,height-12)),tint)
	hud._text(top+Vector2(16,24),title,17,tint,229)
	hud.draw_line(top+Vector2(15,32),top+Vector2(242,32),Color(tint,0.42),1)
	for i in lines.size():
		hud._text(top+Vector2(16,51+i*21),lines[i],13,UIStyle.INK,230)
