class_name GroundPose
extends RefCounted

## 角色站在陡坡上时，沿用 RidgeLight 构网时选定的三角形插值。
## 采样原点为地格中心。坡面挖开后立即使用实际可行走高度，不使用旧的峰顶。
const RISE:=4.5
const SHADER:=preload("res://assets/landscape/ground_pose.gdshader")
static var _poses:Dictionary={}

static func lift_at(w:World,foot:Vector2) -> float:
	if w==null or not w.on_surface() or w.blocks==null or w.blocks.heights.is_empty(): return 0.
	var blocks:=w.blocks
	var grid:=foot/32.-Vector2(0.5,0.5)
	var a:=Vector2i(grid.floor())
	if not GameData.MAP_RECT.has_point(a) or not GameData.MAP_RECT.has_point(a+Vector2i.ONE): return 0.
	var raw:=blocks.heights
	var ix:=GameData.surface_index(a.x,a.y)
	var sw:=ix+GameData.MAP_W
	if raw[ix]+raw[ix+1]+raw[sw]+raw[sw+1]==0: return 0.
	var nw:=raw[ix]
	var ne:=raw[ix+1]
	var left:=raw[sw]
	var right:=raw[sw+1]
	if not blocks.damage.is_empty():
		if blocks.tunnel_at(TerrainLayers.cell_at(foot)): return 0.
		nw=maxi(0,blocks.walk_height(a))
		ne=maxi(0,blocks.walk_height(a+Vector2i.RIGHT))
		left=maxi(0,blocks.walk_height(a+Vector2i.DOWN))
		right=maxi(0,blocks.walk_height(a+Vector2i.ONE))
	var t:=grid-Vector2(a)
	var h:=0.0
	if absi(right-nw)<absi(ne-left):
		if t.x>=t.y: h=nw+(ne-nw)*t.x+(right-ne)*t.y
		else: h=nw+(left-nw)*t.y+(right-left)*t.x
	elif t.x+t.y<=1.: h=nw+(ne-nw)*t.x+(left-nw)*t.y
	else: h=right+(left-right)*(1.-t.x)+(ne-right)*(1.-t.y)
	return snappedf(h*RISE,0.25)

static func project(w:World,at:Vector2) -> Vector2:
	return at-Vector2(0,lift_at(w,at))

# 仅在需要投影时分配绘制用的浅副本，不改动战斗系统的命中点、飞行距离或轨迹。
static func effect(w:World,source:Dictionary) -> Dictionary:
	var pos:=project(w,source.pos)
	var from:Vector2=source.get("from",source.pos)
	var start:=project(w,from) if source.has("from") else pos
	# 弹头走出坡面时后半条轨迹仍可能留在高处。保留整条轨迹，直到最后一点落地。
	var trail:Array=source.get("trail",[])
	if source.pos==pos and start==from:
		var flat:=true
		if w!=null and w.on_surface():
			for point:Vector2 in trail:
				if lift_at(w,point)>0.:
					flat=false
					break
		if flat: return source
	var shown:=source.duplicate()
	shown.pos=pos
	if source.has("from"): shown.from=start
	if source.has("trail"):
		shown.trail=[]
		for point:Vector2 in trail: shown.trail.append(project(w,point))
	return shown

static func align_body(actor:Node2D,w:World) -> float:
	if actor.material!=null and (not actor.material is ShaderMaterial or actor.material.shader!=SHADER): return 0.
	var height:=lift_at(w,actor.position)
	if height==0.:
		if actor.material!=null: actor.material=null
		return 0.
	if not _poses.has(height):
		var surface:=ShaderMaterial.new()
		surface.shader=SHADER
		surface.set_shader_parameter("lift",height)
		_poses[height]=surface
	if actor.material!=_poses[height]: actor.material=_poses[height]
	return height

# 世界中的太阳与灯火共用同一投影。沿光线转动横向基，穿过灯芯所在纬线时不镜像跳变。
static func shade(w:World,foot:Vector2) -> Vector3:
	if w==null or not w.on_surface() or w.sun==null: return Vector3.ZERO
	var light:=Vector3(w.sun.ray.x,w.sun.ray.y,w.sun.density)
	var game:=w.get_parent()
	if game==null or game.weather_view==null or game.weather.night<=0.12: return light
	var local:Vector3=game.weather_view.lights.shadow_at(foot)
	var weight:=smoothstep(0.,0.14,local.z)*smoothstep(-0.1,0.1,local.z-light.z)
	return light.lerp(local,weight)

static func cast_basis(ray:Vector2,base:Vector2) -> Transform2D:
	var across:=Vector2(ray.y/0.71,-ray.x).normalized()*Vector2(1.,0.40)
	return Transform2D(across,-ray,base)
