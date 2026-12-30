class_name CharacterPreview
extends Control

class Figure extends Node2D:
	var animation:=ActorAnimation.new()
	var body: BodyComponent
	var attire:=""
	func _draw() -> void:
		if body==null or not LimbArt.missing(body.parts):
			animation.draw(self,false,0,false,attire)
			return
		var pose:=LimbArt.layout(attire,0,0)
		var rect:=Rect2(-32,-52,64,64)
		var texture:Texture2D=PaintedArt.HERO if attire.is_empty() else NpcAppearance.texture(attire)
		var region:=PaintedArt.actor_region(0,0) if attire.is_empty() else NpcAppearance.region(attire,0)
		LimbArt.draw(self,texture,rect,region,Color.WHITE,body.parts,pose)
		for id in BodyComponent.LIMBS:
			if not body.parts[id].severed: continue
			draw_set_transform(rect.position+Vector2(pose.joints[id])*rect.size)
			InjuryArt.draw_wound(self,body,id,Vector2(8,7),true,0,false)
		draw_set_transform(Vector2.ZERO)

var figure: Figure
var likeness:=PortraitArt.DEFAULT:
	set(value):
		likeness=PortraitArt.safe(value)
		if figure:
			figure.attire=PortraitArt.outfit(likeness)
			figure.queue_redraw()
var animate := true
var bust := false
var body: BodyComponent

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	figure=Figure.new()
	figure.body=body
	figure.attire=PortraitArt.outfit(likeness)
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
		factor=maxf(0.3,minf(size.x/21.0,size.y/29.0))
		figure.scale=Vector2.ONE*factor
		figure.position=Vector2(size.x*0.45,size.y*0.5+34*factor)
		return
	figure.scale=Vector2.ONE*factor
	figure.position=Vector2(size.x*0.5,size.y*0.5+20*factor)

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	figure.animation.advance(delta,false,PI/2)
	figure.queue_redraw()
