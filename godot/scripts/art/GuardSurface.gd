class_name GuardSurface
extends Node2D

# 投影随人物的真实击飞高度和护体状态移动，动画时钟由 GuVfx 推进。
const SHELL:=preload("res://assets/fx/attacks/guard_surface.gdshader")
const CENTER:=Vector2(0,-21.5)
const SIZE:=Vector2(30.5,36.5)
const TYPES:={"moon_raiment":1,"copper_skin":2,"iron_skin":2,"stone_skin":2,"beast_skin":3}
var paint:=ShaderMaterial.new()
var hue:=Color.WHITE
var source:=""

func _init() -> void:
	name="护体光影"
	paint.shader=SHELL
	material=paint
	hide()

func sync(p:Player,art:GuVfx,state:Dictionary) -> void:
	var id:String=state.get("guard","")
	if id.is_empty() or p.dead:
		hide()
		source=""
		return
	var age:=1.0
	var opened:=1.0
	var direction:=Vector2.RIGHT
	for i in range(art.events.size()-1,-1,-1):
		var e:=art.events[i]
		if e.id!=id: continue
		if e.kind=="guard_hit" and age==1.0:
			age=1.0-float(e.life)/e.max
			direction=e.incoming
		if e.kind=="awaken":
			opened=smoothstep(0.0,0.52,1.0-float(e.life)/e.max)
			break
	if id!=source:
		source=id
		hue=GuVfx.tint(id)
		paint.set_shader_parameter("skin",TYPES.get(id,0))
		queue_redraw()
	scale=Vector2.ONE*(0.93+0.07*opened+0.047*sin(age*PI*2.0)*(1.0-age)+0.012*sin(art.clock*3.0))
	var floor_lift:=GroundPose.lift_at(p.game.world,p.position) if p.game!=null else 0.
	position=CENTER+Vector2.UP*(p.impact.height+floor_lift)
	paint.set_shader_parameter("effect_time",art.clock)
	paint.set_shader_parameter("opened",opened)
	paint.set_shader_parameter("impact_age",age)
	paint.set_shader_parameter("incoming",direction)
	paint.set_shader_parameter("low_quality",art.low_quality)
	show()

func _draw() -> void:
	var x:=Vector2.RIGHT*SIZE.x*1.19
	var y:=Vector2.DOWN*SIZE.y*1.19
	draw_primitive(PackedVector2Array([-x-y,x-y,x+y,-x+y]),PackedColorArray([hue]),FxMaterials.Batch.stamp_uvs)
