class_name WesternDesertUI
extends Control

signal mode_requested(mode:String)
signal mark_requested(id:String,title:String)
var mark_button:Button
const Data := preload("res://scripts/data/WesternDesertData.gd")
var map:=WesternDesertMap.new()
var search:LineEdit
var rows:VBoxContainer
var detail:RichTextLabel
var title:Label
var zoom_label:Label
var smaller:Button
var larger:Button
var route_button:Button
var routes:CheckButton
var status:Label
var back:Button

func _ready() -> void:
	var layout:=VBoxContainer.new()
	add_child(layout)
	UIStyle.fill(layout)
	var nav:=HBoxContainer.new()
	layout.add_child(nav)
	back=UIStyle.button("← 五域全图",func(): mode_requested.emit("world"))
	nav.add_child(back)
	nav.add_child(UIStyle.button("山川地表",func(): mode_requested.emit("local")))
	var territory:=UIStyle.button("全境踏查",func(): mode_requested.emit("field_west"))
	territory.name="FieldChart"
	territory.tooltip_text="查看本域全部可到达地点、街市与行路，含本作原创地点。"
	nav.add_child(territory)
	var heading:=UIStyle.section("西漠地理志  ·  沙海与绿洲")
	heading.size_flags_horizontal=SIZE_EXPAND_FILL
	heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	nav.add_child(heading)
	var cols:=HBoxContainer.new()
	cols.add_theme_constant_override("separation",12)
	cols.size_flags_vertical=SIZE_EXPAND_FILL
	layout.add_child(cols)
	var left:=UIStyle.card(cols,410)
	left.get_parent().size_flags_stretch_ratio=2.25
	var controls:=HBoxContainer.new()
	left.add_child(controls)
	smaller=UIStyle.button("－",func(): map.zoom_at(map.zoom/1.25,map.size*0.5))
	controls.add_child(smaller)
	zoom_label=UIStyle.label("100%",14,UIStyle.GOLD)
	zoom_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	zoom_label.custom_minimum_size.x=49
	controls.add_child(zoom_label)
	larger=UIStyle.button("＋",func(): map.zoom_at(map.zoom*1.25,map.size*0.5))
	controls.add_child(larger)
	controls.add_child(UIStyle.button("全图",map.fit_map))
	routes=CheckButton.new()
	routes.text="推演商路"
	routes.button_pressed=true
	routes.toggled.connect(func(value:bool): map.show_roads=value; map.queue_redraw())
	controls.add_child(routes)
	var north:=UIStyle.label("↑ 北",14,UIStyle.GOLD)
	north.size_flags_horizontal=SIZE_EXPAND_FILL
	north.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	controls.add_child(north)
	map.size_flags_vertical=SIZE_EXPAND_FILL
	map.picked.connect(func(id:String): select(id,false))
	map.view_changed.connect(_zoom)
	left.add_child(map)
	var legend:=UIStyle.label("◆ 沙漠与戈壁    ● 绿洲    ■ 城村    金色长带为怎渡丘迁徙范围",13,UIStyle.DIM)
	legend.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	left.add_child(legend)
	var route_row:=HBoxContainer.new()
	left.add_child(route_row)
	route_button=UIStyle.button("设为起点",_toggle_route)
	route_row.add_child(route_button)
	status=UIStyle.label("",14,UIStyle.JADE)
	status.size_flags_horizontal=SIZE_EXPAND_FILL
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	route_row.add_child(status)
	var right:=UIStyle.card(cols,290)
	search=LineEdit.new()
	search.placeholder_text="搜地名、家族或地貌 · %d 处"%Data.SITES.size()
	search.clear_button_enabled=true
	search.text_changed.connect(_filter)
	search.text_submitted.connect(_submit)
	right.add_child(search)
	var scroll:=ScrollContainer.new()
	scroll.size_flags_vertical=SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y=76
	scroll.follow_focus=true
	right.add_child(scroll)
	rows=VBoxContainer.new()
	rows.size_flags_horizontal=SIZE_EXPAND_FILL
	scroll.add_child(rows)
	for id:String in Data.SITES:
		var site:Dictionary=Data.SITES[id]
		var button:=UIStyle.button(site.name+"    ·    "+site.kind,select.bind(id,true))
		button.name=id
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		rows.add_child(button)
	var empty:=UIStyle.label("没有匹配地点",14,UIStyle.DIM)
	empty.name="Empty"
	empty.visible=false
	rows.add_child(empty)
	right.add_child(HSeparator.new())
	title=UIStyle.section("")
	right.add_child(title)
	detail=UIStyle.rich(15)
	detail.size_flags_stretch_ratio=1.5
	detail.meta_clicked.connect(_source)
	right.add_child(detail)
	mark_button=UIStyle.button("标记地表目的地",func(): mark_requested.emit("w_"+map.selected,Data.SITES[map.selected].name))
	right.add_child(mark_button)
	var footer:=UIStyle.label("青茅山前期  ·  后文仅补地理。坐标和商路为缩尺推演，查阅不会移动角色。",13,UIStyle.DIM)
	footer.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(footer)
	select(map.selected,false)
	_zoom()

func _zoom() -> void:
	zoom_label.text="%.0f%%"%(100*map.zoom)
	smaller.disabled=map.zoom<=1
	larger.disabled=map.zoom>=map.MAX_ZOOM

func _filter(query:String) -> void:
	var term:=query.strip_edges()
	var direct:=0
	var count:=0
	for id:String in Data.SITES:
		var site:Dictionary=Data.SITES[id]
		var button:=rows.get_node(id)
		# 先列地名，再列正文里提到它的邻近地点。
		var named:bool=term.is_empty() or site.name.contains(term)
		button.visible=named or site.kind.contains(term) or site.fact.contains(term)
		if not button.visible: continue
		rows.move_child(button,direct if named else count)
		if named: direct+=1
		count+=1
	rows.get_node("Empty").visible=count==0
	rows.get_parent().scroll_vertical=0

func _submit(_query:String) -> void:
	var first:=rows.get_child(0)
	if first is Button and first.visible:
		select(first.name,true)
		search.release_focus()

func select(id:String,focus:bool) -> void:
	if not Data.SITES.has(id): return
	if not rows.get_node(id).visible:
		search.clear()
		_filter("")
	if focus: rows.get_parent().ensure_control_visible.call_deferred(rows.get_node(id))
	map.select(id,focus)
	for key:String in Data.SITES: UIStyle.selected(rows.get_node(key),key==id)
	var site:Dictionary=Data.SITES[id]
	title.text=site.name
	mark_button.text="标记地表 · "+site.name
	detail.text="[color=#e6c787]正文[/color]　%s\n\n[color=#8cdbbf]图上推演[/color]　%s\n\n[url=%s][color=#e6c787]查阅%s ↗[/color][/url]"%[site.fact,site.layout,site.source,Data.SOURCES[site.source][0]]
	detail.scroll_to_line(0)
	if map.origin=="":
		status.text="从%s出发，点另一地预览路线。"%site.name
	elif map.origin==id:
		status.text="从%s出发，请选终点。"%site.name
	else:
		status.text="%s → %s  ·  约 %d 格"%[Data.SITES[map.origin].name,site.name,roundi(_length())]

func _length() -> float:
	var distance:=0.0
	for i in range(1,map.preview.size()):
		var delta:=Vector2(map.preview[i]-map.preview[i-1])
		distance+=(delta*Vector2(1,3)).length()
	return distance

func _toggle_route() -> void:
	map.origin=map.selected if map.origin=="" else ""
	route_button.text="结束预览" if map.origin!="" else "设为起点"
	select(map.selected,false)

func _source(meta:Variant) -> void:
	if Data.SOURCES.has(meta): OS.shell_open(Data.SOURCES[meta][1])
