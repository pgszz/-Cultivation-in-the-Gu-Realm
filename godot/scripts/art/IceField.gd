class_name IceField
extends Node2D

var game:Node
var foreground:=false
var _last_view:=Rect2()
var _last_age:=-INF
var _low:=false
var _last_center:=Vector2.ZERO

func _process(_delta:float) -> void:
	var t:MountainJourney=game.timeline
	var age:=t.ice_age()
	visible=game.running and game.world.on_surface() and age>=-10 and (not foreground or age<8)
	if not visible: return
	var view:=get_global_transform_with_canvas().affine_inverse()*get_viewport_rect()
	var point:=t.ice_center()
	visible=view.grow(IceBloom.RADIUS+165).has_point(point)
	if not visible: return
	if _last_view!=view or _last_age!=minf(age,8) or _last_center!=point or _low!=game.low_quality:
		_last_view=view
		_last_age=minf(age,8)
		_last_center=point
		_low=game.low_quality
		queue_redraw()

func _draw() -> void:
	if visible and _last_age>=-10: IceBloom.draw_layer(self,_last_center,_last_age,_low,foreground)

# 以人物脚下为原点分前后绘制，冰棱随附近的波锋生长，冰隙中央仍能看清原角色。
static func draw_prison(actor:Node2D, front:bool) -> void:
	var t:MountainJourney=actor.game.timeline
	var distance:=clampf(actor.position.distance_to(t.center)/IceBloom.RADIUS,0,1)
	var arrival:=1.6*(1.0-pow(1.0-distance,1.0/2.4))
	var age:=t.ice_age()-arrival
	if age<=0: return
	var rise:=smoothstep(0,0.65,age)
	var pale:=Color(IceBloom.SNOW,0.86)
	if not front:
		actor.draw_set_transform(Vector2(0,5),0,Vector2(1,0.32))
		actor.draw_circle(Vector2.ZERO,37*rise,Color(IceBloom.DEEP,0.52))
		actor.draw_arc(Vector2.ZERO,36*rise,-2.9,0.2,28,pale,1.5,true)
		actor.draw_set_transform(Vector2.ZERO)
		_shard(actor,Vector2(-17,2),Vector2(-29,-55),10,rise)
		_shard(actor,Vector2(9,-2),Vector2(16,-70),14,rise)
		_shard(actor,Vector2(22,1),Vector2(38,-36),9,rise)
		return
	if rise<0.015: return
	var rim:=PackedVector2Array([Vector2(-23,4),Vector2(-22,-39),Vector2(-10,-63),Vector2(17,-54),Vector2(24,-27),Vector2(20,5),Vector2(1,11)])
	actor.draw_set_transform(Vector2.ZERO,0,Vector2(1,rise))
	actor.draw_colored_polygon(rim,Color(IceBloom.GLASS,0.24))
	actor.draw_colored_polygon(PackedVector2Array([rim[0],rim[1],rim[3],rim[4]]),Color(IceBloom.SNOW,0.1))
	actor.draw_colored_polygon(PackedVector2Array([rim[0],rim[4],rim[5],rim[6]]),Color(IceBloom.BLUE,0.35))
	actor.draw_polyline(rim,pale,1.25,true)
	actor.draw_line(rim[1],rim[3],Color(IceBloom.SNOW,0.56),0.8,true)
	actor.draw_line(rim[0],rim[4],Color(IceBloom.GLASS,0.68),1.3,true)
	actor.draw_set_transform(Vector2.ZERO)
	_shard(actor,Vector2(-15,8),Vector2(-34,-22),10,rise)
	_shard(actor,Vector2(14,9),Vector2(29,-27),9,rise)
	_shard(actor,Vector2(-2,12),Vector2(-4,-8),8,rise)
	if actor.game.low_quality: return
	for i in 3:
		var p:Vector2=rim[[2,4,0][i]]*Vector2(1,rise)
		var width:=2.0+1.4*sin(age*2.3+i*2.0)
		actor.draw_line(p+Vector2.LEFT*width,p+Vector2.RIGHT*width,pale,1.1,true)
		actor.draw_line(p+Vector2.UP*width*1.7,p+Vector2.DOWN*width*1.7,pale,1.1,true)

static func _shard(actor:Node2D, base:Vector2, tip:Vector2, width:float, rise:float) -> void:
	if rise<0.015: return
	tip=base.lerp(tip,rise)
	var side:=(tip-base).normalized().orthogonal()*width*rise
	var left:=base.lerp(tip,0.36)+side
	var right:=base.lerp(tip,0.56)-side*0.9
	actor.draw_colored_polygon(PackedVector2Array([base+side*0.6,left,tip,base]),Color(IceBloom.BLUE,0.85))
	actor.draw_colored_polygon(PackedVector2Array([base,tip,right,base-side*0.6]),Color(IceBloom.GLASS,0.86))
	actor.draw_polyline(PackedVector2Array([left,tip,right]),Color(IceBloom.SNOW,0.95),1.15,true)
	actor.draw_line(base,tip,Color(IceBloom.SNOW,0.67),1.0,true)
