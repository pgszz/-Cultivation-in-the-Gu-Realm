class_name RockChips
extends RefCounted

## 用两个不对称锥体共用一圈棱，组成十个有朝向的切面。仅影响破碎时的外观。
const VERTICES:=[
	Vector3(0.53,-0.12,0.05),Vector3(0.19,0.54,0.10),Vector3(-0.44,0.31,-0.07),
	Vector3(-0.51,-0.21,-0.04),Vector3(0.05,-0.48,0.08),
	Vector3(-0.12,0.03,0.48),Vector3(0.16,-0.06,-0.42)]
const VIEW:=Vector3(0.,0.8,0.6)
const DOWN:=Vector3(0.,0.6,-0.8)
static var uv:=PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN])

static func light_direction(world:World) -> Vector3:
	if world==null or world.sun==null or not world.on_surface(): return Vector3(-0.34,0.42,0.84)
	var ray:=world.sun.ray
	return Vector3(-ray.x,-ray.y,0.46+0.56*(1.-minf(1.,ray.length()))).normalized()

static func draw(canvas:CanvasItem,block:Dictionary,foot:Vector2,light:Vector3,low:bool) -> void:
	var alpha:=minf(1.,float(block.life)*3.)
	var size:float=block.size
	var height:float=block.z
	var axis:Vector3=block.axis
	var transform:=Basis(axis,block.angle)*Basis(Vector3.UP,axis.y*2.65)
	var tint:Color=block.color
	# 高处的投影离石块更远、更淡。弹跳的高度来自刚才实际积分的 z。
	var shade:=foot-Vector2(light.x,light.y)*minf(height,48.)*0.67
	var opacity:=alpha*(0.44-0.21*smoothstep(0.,35.,height))
	canvas.draw_set_transform(shade,0.,Vector2(1.,0.44))
	canvas.draw_circle(Vector2.ZERO,size*0.54,Color(0.04,0.07,0.06,opacity))
	canvas.draw_set_transform(Vector2.ZERO)
	var center:=foot-Vector2(0,height+size*0.25)
	if low:
		canvas.draw_texture_rect(LandscapeArt.frame(LandscapeArt.CRAGS,4),Rect2(center-Vector2.ONE*size*0.58,Vector2.ONE*size*1.16),false,Color(tint.lightened(0.25),alpha))
		return
	var points:=PackedVector2Array()
	var stretched:=Vector3(1.19,0.84+absf(axis.x)*0.34,0.85)
	for v:Vector3 in VERTICES:
		var vertex:=transform*(v*stretched)
		points.append(center+Vector2(vertex.x,vertex.dot(DOWN))*size)
	var eye:=transform.transposed()*VIEW
	var sun:=transform.transposed()*light
	for i in 5:
		var j:=(i+1)%5
		for side in 2:
			var top:=5+side
			var n:Vector3=((VERTICES[j]-VERTICES[i])*stretched).cross((VERTICES[top]-VERTICES[i])*stretched)
			if side==1: n=-n
			if n.dot(eye)<=0.001: continue
			var lambert:=n.normalized().dot(sun)
			var value:=smoothstep(-0.55,0.92,lambert)
			var face:=tint.lerp(Color("596463"),0.46)*Color("808ca6").lerp(Color("ffe5b7"),value)
			face=face.lightened(value*0.36)
			canvas.draw_primitive(PackedVector2Array([points[i],points[j],points[top]]),PackedColorArray([Color(face,alpha)]),uv)
