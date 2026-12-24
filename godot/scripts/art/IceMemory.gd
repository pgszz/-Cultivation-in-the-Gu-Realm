class_name IceMemory
extends Control

## 纪事中的独立画卷。时间轴只控制本页的两层绘制，不访问人物、地图或存档。
const START := -10.0
const END := 8.0
const FOOT := 52.0
var low:=false
var age:=START
var playing:=true
var stage:=Node2D.new()
var timeline:=HSlider.new()
var caption:Label
var play_button:Button
var replay_button:Button
var back_button:Button
var _dragging:=false

func _ready() -> void:
	clip_contents=true
	mouse_filter=MOUSE_FILTER_STOP
	process_mode=PROCESS_MODE_ALWAYS
	var scene:=TextureRect.new()
	scene.texture=preload("res://assets/ui/moon_valley.png")
	scene.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	scene.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	scene.mouse_filter=MOUSE_FILTER_IGNORE
	scene.modulate=Color("879fc0")
	add_child(scene)
	UIStyle.fill(scene)
	add_child(stage)
	stage.draw.connect(_paint)
	var title:=UIStyle.label("青茅山   /   冰封留影",20,UIStyle.INK)
	title.position=Vector2(18,12)
	title.add_theme_color_override("font_outline_color",Color("0c2232"))
	title.add_theme_constant_override("outline_size",6)
	add_child(title)

	var strip:=PanelContainer.new()
	strip.add_theme_stylebox_override("panel",UIStyle.box(Color("0c1c26ef"),Color("57829a"),3))
	add_child(strip)
	strip.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	strip.offset_top=-FOOT
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	strip.add_child(row)
	caption=UIStyle.label("",15,Color("afeafa"))
	caption.custom_minimum_size.x=114
	row.add_child(caption)
	timeline.min_value=START
	timeline.max_value=END
	timeline.step=0.01
	timeline.size_flags_horizontal=SIZE_EXPAND_FILL
	timeline.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	timeline.tooltip_text="拖动画卷，回看聚寒、冰爆与余霜。"
	timeline.value_changed.connect(seek)
	timeline.drag_started.connect(func(): _dragging=true)
	timeline.drag_ended.connect(func(_changed:bool): _dragging=false)
	row.add_child(timeline)
	play_button=UIStyle.button("暂停",_toggle_play)
	replay_button=UIStyle.button("重播",replay)
	back_button=UIStyle.button("返回世界",_back)
	for button in [play_button,replay_button,back_button]:
		button.custom_minimum_size.x=88 if button==back_button else 66
		row.add_child(button)
	UIStyle.primary(back_button)
	UIStyle.focus_loop(timeline,back_button)
	resized.connect(_frame)
	visibility_changed.connect(_visibility)
	replay()

func _visibility() -> void:
	_dragging=false
	if is_visible_in_tree(): replay()

func _back() -> void:
	playing=false
	get_parent().hide()

func replay() -> void:
	playing=true
	seek(START)

func _toggle_play() -> void:
	if age>=END:
		replay()
		return
	playing=not playing
	_frame()

func seek(seconds: float) -> void:
	age=clampf(seconds,START,END)
	if age>=END: playing=false
	timeline.set_value_no_signal(age)
	_frame()

func _frame() -> void:
	if caption==null: return
	var phase:="聚寒" if age<0.0 else ("冰爆" if age<2.25 else "余霜")
	caption.text="%s   %04.1f / 18s"%[phase,age-START]
	play_button.text="暂停" if playing else ("播放" if age>=END else "继续")
	var height:=maxf(1.0,size.y-FOOT)
	stage.position=Vector2(size.x*0.5,height*0.53)
	# 预兆阶段看清边界，聚寒末段拉近，爆发时逐渐拉远。
	var zoom:=1.0+0.94*smoothstep(-4.8,-0.2,age)*(1.0-smoothstep(0.0,1.4,age))
	stage.scale=Vector2.ONE*maxf(0.01,minf(size.x/1150.0,height/950.0)*zoom)
	stage.queue_redraw()

func _paint() -> void:
	IceBloom.draw_layer(stage,Vector2.ZERO,age,low,false)
	IceBloom.draw_layer(stage,Vector2.ZERO,age,low,true)

func _process(delta: float) -> void:
	if is_visible_in_tree() and playing and not _dragging:
		seek(age+delta)
