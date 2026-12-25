class_name NpcInjuries
extends BloodTrail

## xy 为衣襟、zw 为下摆。固定图集每格 256 像素，最后一格为侧卧。
const FIXED := [
	Vector4(136,90,124,153),Vector4(132,91,120,153),Vector4(128,91,119,153),
	Vector4(119,100,111,163),Vector4(116,93,135,154),Vector4(163,202,104,207)
]
static var _anchors: Dictionary = {}

static func anchors(appearance: String, row: int, frame: int) -> Vector4:
	var parts:=CharacterLibrary.parts(appearance)
	if parts.is_empty(): return FIXED[frame]/256.0
	# 分层角色按服装、朝向、动作格共享坐标，换脸和头饰不改变衣物位置。
	var key:=Vector3i(parts.costume,row,frame)
	if not _anchors.has(key):
		var mount:=LayeredActor.pose(parts.costume,row,frame)
		var waist:=Vector2(mount.waist)
		var chest:=Vector2(mount.collar).lerp(waist,0.52)
		var hem:=waist+(Vector2(-24*mount.roll,0) if frame==5 else Vector2(-10,29))
		_anchors[key]=Vector4(chest.x,chest.y,hem.x,hem.y)/float(LayeredActor.RAW)
	return _anchors[key]

## 立绘与场景共用同一格内坐标。只在世界中投下血滴，查看页不改变时钟。
func draw_pose(canvas: CanvasItem, person: Npc, rect: Rect2, row: int, frame: int, motion: Transform2D = Transform2D.IDENTITY, cut: Dictionary = {}) -> void:
	if person.hp>=person.max_hp and cut.is_empty(): return
	InjuryArt.prepare()
	var points:=anchors(person.get_appearance(),row,frame)
	var chest:=rect.position+Vector2(points.x,points.y)*rect.size
	var hem:=rect.position+Vector2(points.z,points.w)*rect.size
	var loss:=1.0-person.hp/person.max_hp
	var bleeding:=person.is_bleeding()
	var scale:=rect.size/64.0
	if row in [1,3] and frame!=5 and not CharacterLibrary.parts(person.appearance_id).is_empty():
		scale.x*=0.76
	var angle:=(hem-chest).angle()-PI/2 if frame==5 else 0.0
	canvas.draw_set_transform_matrix(motion*Transform2D(angle,scale,0,chest))
	if person.hp<=0:
		InjuryArt.stamp(canvas,InjuryArt.STAIN,Vector2.ZERO,Vector2(18,15),Color(0.8,0.55,0.5))
	if loss>0: InjuryArt.draw_mark(canvas,Vector2(16,13),loss,true,bleeding and not person.limb_bleeding(),person.bandaged)
	if loss>0 and not bleeding and not person.bandaged and person.hp>0:
		InjuryArt.stamp(canvas,InjuryArt.SCRATCH,Vector2(0,0.6),Vector2(9,7),Color(1.08,0.8,0.66,0.88))
	if loss>=0.35:
		canvas.draw_set_transform_matrix(motion*Transform2D(angle-0.36,scale*Vector2(-1,1),0,hem))
		InjuryArt.stamp(canvas,InjuryArt.TEAR,Vector2.ZERO,Vector2(13,11)*lerpf(0.67,1.08,loss),Color(0.96,0.89,0.74))
		if loss>=0.75:
			InjuryArt.stamp(canvas,InjuryArt.STAIN,Vector2.ZERO,Vector2(11,9),Color(0.9,0.63,0.6,0.7))
	var origin:=chest
	if frame!=5:
		for id in person.limbs:
			var part:Dictionary=person.limbs[id]
			if part.hp>=part.max_hp: continue
			if cut.is_empty(): cut=LimbArt.layout(person.get_appearance(),row,frame)
			var joint:=rect.position+Vector2(cut.joints[id])*rect.size
			var open:bool=bleeding and not part.bandaged and BodyComponent.heavy_wound(part)
			if open: origin=joint
			canvas.draw_set_transform_matrix(motion*Transform2D(0,scale,0,joint))
			InjuryArt.draw_mark(canvas,Vector2(9,8),1.0-float(part.hp)/part.max_hp,true,open,part.bandaged)
	canvas.draw_set_transform(Vector2.ZERO)
	if bleeding and canvas==person: draw_falling_drop(canvas,motion*origin)
