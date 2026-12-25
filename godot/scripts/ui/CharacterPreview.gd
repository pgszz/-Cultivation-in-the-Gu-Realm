class_name CharacterPreview
extends Control

class Figure extends Node2D:
	var animation:=ActorAnimation.new()
	var body: BodyComponent
	func _draw() -> void:
		if body==null or not LimbArt.missing(body.parts):
			animation.draw(self)
			return
		var pose:=LimbArt.layout("",0,0)
		var rect:=Rect2(-32,-52,64,64)
		LimbArt.draw(self,PaintedArt.HERO,rect,PaintedArt.actor_region(0,0),Color.WHITE,body.parts,pose)
		for id in BodyComponent.LIMBS:
			if not body.parts[id].severed: continue
			draw_set_transform(rect.position+Vector2(pose.joints[id])*rect.size)
			InjuryArt.draw_wound(self,body,id,Vector2(8,7),true,0,false)
		draw_set_transform(Vector2.ZERO)

var figure: Figure
var animate := true
var bust := false
var body: BodyComponent

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	figure=Figure.new()
	figure.body=body
	if body!=null and not animate: body.state_changed.connect(figure.queue_redraw)
	figure.animation.direction=PI/2
	set_process(animate)
	add_child(figure)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	if figure==null: return
	var factor:=maxf(0.3,minf(size.x/70.0,size.y/66.0))
	if bust:
		clip_contents=true
		factor=maxf(0.3,minf(size.x/32.0,size.y/36.0))
		figure.scale=Vector2.ONE*factor
		figure.position=Vector2(size.x*0.5,size.y*0.5+38*factor)
		return
	figure.scale=Vector2.ONE*factor
	figure.position=Vector2(size.x*0.5,size.y*0.5+20*factor)

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	figure.animation.advance(delta,false,PI/2)
	figure.queue_redraw()
