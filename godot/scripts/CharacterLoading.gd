class_name CharacterLoading
extends Control

## 角色页独占的过场。只把独立存档对象的文件操作交给线程，场景和显示资源留在主线程。
signal finished
var title:Label
var detail:Label
var elapsed:=0.0
var _worker:=Thread.new()

func _ready() -> void:
	UIStyle.fill(self)
	mouse_filter=MOUSE_FILTER_STOP
	focus_mode=FOCUS_ALL
	title=_line(18,25,UIStyle.GOLD)
	detail=_line(60,16,UIStyle.DIM)
	hide()
	set_process(false)

func _line(y:float,font_size:int,tint:Color) -> Label:
	var label:=UIStyle.label("",font_size,tint)
	add_child(label)
	label.set_anchors_preset(PRESET_CENTER)
	label.offset_left=-240
	label.offset_right=240
	label.offset_top=y
	label.offset_bottom=y+38
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	return label

func begin(caption:String,step:String) -> void:
	title.text=caption
	detail.text=step
	elapsed=0
	show()
	grab_focus()
	set_process(true)
	queue_redraw()

func stage(text:String) -> void:
	detail.text=text
	await get_tree().process_frame

func perform(task:Callable) -> Variant:
	if _worker.start(task)!=OK: return task.call()
	while _worker.is_alive(): await get_tree().process_frame
	return _worker.wait_to_finish()

func finish() -> void:
	# 极短的写盘也保留一次可辨识的反馈，防止遮罩闪烁和连续二次提交。
	while elapsed<0.22: await get_tree().process_frame
	hide()
	set_process(false)
	finished.emit()

func _exit_tree() -> void:
	# 关窗也要收完正在写入的存档和删除标记。
	if _worker.is_started(): _worker.wait_to_finish()

func _process(delta:float) -> void:
	elapsed+=delta
	queue_redraw()

func _draw() -> void:
	var center:=size*0.5+Vector2(0,-54)
	draw_rect(Rect2(Vector2.ZERO,size),Color("051419ed"))
	for i in 5:
		draw_circle(center,57-i*6,Color(UIStyle.JADE,0.024))
	draw_circle(center,26,UIStyle.GOLD,true,-1,true)
	draw_circle(center+Vector2(9,-7),23,Color("11292c"),true,-1,true)
	var phase:=elapsed*2.7-PI*0.5
	draw_arc(center,44,0,TAU,72,Color(UIStyle.JADE,0.22),1.1,true)
	for i in 18:
		var end:=phase-i*0.115
		draw_arc(center,44,end-0.117,end,4,Color(UIStyle.JADE,1.0-i/18.0),2.2,true)
	draw_circle(center+Vector2.from_angle(phase)*44,3.1,UIStyle.INK,true,-1,true)
	for i in 4:
		var p:=center+Vector2(sin(elapsed*2+i)*5,11+i*4)
		var w:=Vector2(31-i*4+4*sin(elapsed*3+i),0)
		draw_line(p-w,p+w,Color("11292c"),3.0,true)
		draw_line(p-w*0.6,p+w*0.6,Color(UIStyle.JADE,0.8-i*0.14),1.1,true)
	for side:int in [-1,1]:
		var axis:=Vector2.RIGHT*side
		draw_line(center+axis*67,center+axis*148,Color(UIStyle.GOLD,0.36),1.0,true)
		draw_circle(center+axis*62,2.0,UIStyle.GOLD)
