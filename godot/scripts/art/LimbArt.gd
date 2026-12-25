class_name LimbArt
extends RefCounted

# 共用原画格的纹理坐标。衣袖按胸口对齐，裤脚按膝盖分侧，站姿和倒地格分开处理。
static func missing(parts: Dictionary) -> bool:
	return parts.hand_l.severed or parts.hand_r.severed or parts.leg_l.severed or parts.leg_r.severed

# 固定形象按左右翻转，四向图集按朝向切换。瞄准框和飞出方向共用这一判定。
static func reversed_sides(actor: Node2D) -> bool:
	if actor is Npc and CharacterLibrary.parts(actor.get_appearance()).is_empty():
		return cos(actor.animation.direction)<0
	return actor.animation.facing_row() in [2,3]

static func layout(appearance: String, row: int, frame: int, extra: bool = false) -> Dictionary:
	var layer:=not appearance.is_empty() and not CharacterLibrary.parts(appearance).is_empty()
	var reverse:=row in [2,3] and (layer or appearance=="")
	var arm:="hand_r" if reverse else "hand_l"
	var leg:="leg_r" if reverse else "leg_l"
	var chest:=Vector2(0.52,0.35)
	var knee:=Vector2(0.52,0.76)
	var spread:=0.125
	if appearance=="":
		var pose:Array=ActorInjuries.POSES[row][frame+(5 if extra else 0)]
		chest=Vector2(pose[0])/256.0
		var legs:Vector4=pose[3]
		knee=Vector2(legs.x+legs.z,legs.y+legs.w)/512.0
		spread=(legs.z-legs.x)/512.0
	else:
		var sockets:=NpcInjuries.anchors(appearance,row,frame)
		chest=Vector2(sockets.x,sockets.y)
		knee.x=chest.x
		if layer: knee.y=0.79
	var cuff:=clampf(chest.y+0.06,0.32,0.58)
	var hem:=minf(cuff+0.20,0.69)
	var shin:=clampf(knee.y+0.025,hem+0.04,0.83)
	var width:=0.09 if appearance=="" or layer else 0.115
	if row in [1,3] and (layer or appearance==""): width*=0.78
	# 侧向伸拳在肩高，不能沿用垂臂格的袖口高度。
	if frame in [3,4] and not extra: cuff=chest.y-0.095
	var joints:={}
	for id in BodyComponent.LIMBS:
		var side:=1 if id in [arm,leg] else -1
		if id.begins_with("hand"):
			joints[id]=Vector2(chest.x+side*(width+0.024),cuff)
		else:
			joints[id]=Vector2(knee.x+side*spread,shin)
	# 主角侧面站姿只有近侧手掌可见，垂在腰带正中。将断口对齐袖口，单独补齐被手掌遮挡的衣襟。
	var profile:=appearance=="" and row in [1,3] and frame==0 and not extra
	if profile: joints[arm]=Vector2(146 if row==1 else 132,105)/256.0
	return {"right_arm":arm,"right_leg":leg,"mid":chest.x,"split":knee.x,"width":width,"profile":profile,
		"cuff":cuff,"hem":hem,"shin":shin,"joints":joints}

static func draw(canvas: CanvasItem, tex: Texture2D, rect: Rect2, region: Rect2, tint: Color, parts: Dictionary, pose: Dictionary) -> void:
	var right_arm:bool=parts[pose.right_arm].severed
	var right_leg:bool=parts[pose.right_leg].severed
	var left_arm:bool=parts["hand_r" if pose.right_arm=="hand_l" else "hand_l"].severed
	var left_leg:bool=parts["leg_r" if pose.right_leg=="leg_l" else "leg_l"].severed
	var edge:=PackedVector2Array([Vector2.ZERO,Vector2.RIGHT])
	if right_arm and not pose.profile:
		var x:float=pose.mid+pose.width
		edge.append_array([Vector2(1,pose.cuff),Vector2(x,pose.cuff),Vector2(x,pose.hem),Vector2(1,pose.hem)])
	var right_y:float=pose.shin if right_leg else 1.0
	var left_y:float=pose.shin if left_leg else 1.0
	edge.append(Vector2(1,right_y))
	if left_leg!=right_leg:
		edge.append(Vector2(pose.split,right_y))
		edge.append(Vector2(pose.split,left_y))
	edge.append(Vector2(0,left_y))
	if left_arm and not pose.profile:
		var x:float=pose.mid-pose.width
		edge.append_array([Vector2(0,pose.hem),Vector2(x,pose.hem),Vector2(x,pose.cuff),Vector2(0,pose.cuff)])
	var uv:=Transform2D(0,region.size/tex.get_size(),0,region.position/tex.get_size())*edge
	canvas.draw_colored_polygon(Transform2D(0,rect.size,0,rect.position)*edge,tint,uv,tex)
	if pose.profile and right_arm:
		var x:=float(pose.joints[pose.right_arm].x)*256
		var robe:=PackedVector2Array([Vector2(x-11,105),Vector2(x+11,105),Vector2(151,154),Vector2(128,154)])
		var back:=PaintedArt.actor_region(2,0)
		var fabric:=Rect2(back.position+Vector2(123,105),Vector2(31,49))
		var cloth_uv:=Transform2D(0,fabric.size/tex.get_size(),0,fabric.position/tex.get_size())*PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
		canvas.draw_colored_polygon(Transform2D(0,rect.size/256,0,rect.position)*robe,tint,cloth_uv,tex)

# 只在首次离断时取一次正面格的袖口或裤脚，复用场景飞块的落地、暂停和清理逻辑。
static func fragment(appearance: String, id: String) -> Dictionary:
	var hero:=appearance.is_empty()
	var tex:=PaintedArt.HERO if hero else NpcAppearance.texture(appearance)
	var cell:=PaintedArt.actor_region(0,0) if hero else NpcAppearance.region(appearance,0,0)
	var pose:=layout(appearance,0,0)
	var joint:Vector2=pose.joints[id]
	var arm:=id.begins_with("hand")
	var size:=Vector2(0.108,pose.hem-joint.y) if arm else Vector2(0.168,1-joint.y)
	var corner:=joint-Vector2(size.x*0.5,0)
	return {"texture":tex,"region":Rect2(cell.position+corner*cell.size,size*cell.size),"size":size*64,"joint":joint*64-Vector2(32,52)}
