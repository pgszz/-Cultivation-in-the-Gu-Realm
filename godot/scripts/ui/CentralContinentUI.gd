class_name CentralContinentUI
extends Control

signal mode_requested(mode:String)
signal mark_requested(id:String,title:String)
var mark_button:Button
const Data := preload("res://scripts/data/CentralContinentData.gd")
var map:CentralContinentMap
var detail:RichTextLabel
var search:LineEdit
var filter:OptionButton
var rows:VBoxContainer
var scroll:ScrollContainer
var zoom_label:Label
var zoom_out:Button
var zoom_in:Button
var source_back:Button
var selected_key:="tianti"
var home_toggle:CheckButton
var evidence:CheckButton
var back:Button
var world_button:Button
var summary:Label

func _ready() -> void:
	var layout:=HBoxContainer.new()
	UIStyle.fill(layout)
	layout.add_theme_constant_override("separation",12)
	add_child(layout)
	var left:=UIStyle.card(layout,430)
	left.get_parent().size_flags_stretch_ratio=2.25
	var nav:=HBoxContainer.new()
	left.add_child(nav)
	back=UIStyle.button("← 山川地表",func(): mode_requested.emit("local"))
	world_button=UIStyle.button("五域全图",func(): mode_requested.emit("world"))
	nav.add_child(back)
	nav.add_child(world_button)
	var territory:=UIStyle.button("全境踏查",func(): mode_requested.emit("field_central"))
	territory.name="FieldChart"
	territory.tooltip_text="查看本域全部可到达地点、街市与行路，含本作原创地点。"
	nav.add_child(territory)
	var title:=UIStyle.title("中洲山河志",24)
	title.size_flags_horizontal=SIZE_EXPAND_FILL
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	nav.add_child(title)
	nav.add_child(UIStyle.label("青茅山前期 · 步行",13,UIStyle.DIM))
	map=CentralContinentMap.new()
	map.size_flags_vertical=SIZE_EXPAND_FILL
	map.picked.connect(func(id:String): select_entry(id,false))
	left.add_child(map)
	var bar:=HBoxContainer.new()
	left.add_child(bar)
	zoom_out=UIStyle.button("－",func(): map.zoom_at(map.zoom/1.25,map.size*0.5))
	bar.add_child(zoom_out)
	zoom_label=UIStyle.label("",14,UIStyle.GOLD)
	zoom_label.custom_minimum_size.x=49
	zoom_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(zoom_label)
	zoom_in=UIStyle.button("＋",func(): map.zoom_at(map.zoom*1.25,map.size*0.5))
	bar.add_child(zoom_in)
	bar.add_child(UIStyle.button("全图",map.fit_map))
	map.view_changed.connect(_zoom_changed)
	_zoom_changed()
	home_toggle=CheckButton.new()
	home_toggle.text="驻地"
	home_toggle.button_pressed=true
	home_toggle.tooltip_text="在地名旁标注四处有据可查的古派驻地。"
	home_toggle.toggled.connect(func(on:bool): map.show_sects=on; map.queue_redraw())
	bar.add_child(home_toggle)
	var names:=CheckButton.new()
	names.text="地名"
	names.button_pressed=true
	names.toggled.connect(func(on:bool): map.show_names=on; map.queue_redraw())
	bar.add_child(names)
	evidence=CheckButton.new()
	evidence.text="只看有据"
	evidence.tooltip_text="只显示有正文方位或邻接依据的标记。选取推定条目时恢复全图标记。"
	evidence.toggled.connect(func(on:bool):
		map.evidence_only=on
		if on and not Data.SITES.get(map.selected_site,{}).get("relative",false):
			map.fit_map()
			select_entry("tianti",false)
		map.queue_redraw()
	)
	bar.add_child(evidence)
	var legend:=UIStyle.label("● 方位或邻接有据    ◇ 落点推定",13,UIStyle.JADE)
	legend.size_flags_horizontal=SIZE_EXPAND_FILL
	legend.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	bar.add_child(legend)
	var tip:=UIStyle.label("点选地名或图标查阅 · 滚轮缩放 · 左键拖动    山形、河湾与距离为示意",13,UIStyle.DIM)
	tip.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	left.add_child(tip)
	var right:=UIStyle.card(layout,325)
	summary=UIStyle.section("%d 处山川城地 · 十大古派"%Data.SITES.size())
	right.add_child(summary)
	var tools:=HBoxContainer.new()
	right.add_child(tools)
	filter=OptionButton.new()
	for category in ["全部","山川城地","十大古派","位置待考"]: filter.add_item(category)
	filter.item_selected.connect(func(_choice:int): refresh_rows())
	tools.add_child(filter)
	search=LineEdit.new()
	search.placeholder_text="搜地名、门派或福地"
	search.clear_button_enabled=true
	search.size_flags_horizontal=SIZE_EXPAND_FILL
	search.text_changed.connect(func(_value:String): refresh_rows())
	search.text_submitted.connect(func(_value:String):
		if rows.get_child(0) is Button: select_entry(rows.get_child(0).get_meta("entry"))
	)
	tools.add_child(search)
	scroll=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y=80
	right.add_child(scroll)
	rows=VBoxContainer.new()
	rows.size_flags_horizontal=SIZE_EXPAND_FILL
	scroll.add_child(rows)
	right.add_child(HSeparator.new())
	detail=UIStyle.rich(15)
	detail.size_flags_stretch_ratio=1.55
	detail.meta_clicked.connect(_meta)
	right.add_child(detail)
	mark_button=UIStyle.button("标记地表目的地",_mark)
	right.add_child(mark_button)
	source_back=UIStyle.button("← 返回条目",func(): select_entry(selected_key,false))
	right.add_child(source_back)
	refresh_rows()
	select_entry(selected_key,false)

func _mark() -> void:
	var id:=Data.site_id(selected_key)
	if Data.SITES.get(id,{}).has("pos"): mark_requested.emit("c_"+id,Data.SITES[id].name)

func _zoom_changed() -> void:
	zoom_label.text="%.0f%%"%(map.zoom*100)
	zoom_in.disabled=map.zoom>=5
	zoom_out.disabled=map.zoom<=1

func refresh_rows() -> void:
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	for key in Data.SITES:
		var row:Dictionary=Data.SITES[key]
		if filter.selected==2 or (filter.selected==3 and row.get("relative",false)): continue
		var status:String=row.kind if row.has("pos") else "位置保密"
		if Data.matches(key,search.text): _row(key,row.name+"  ·  "+status)
	for key in Data.SECTS:
		var row:Dictionary=Data.SECTS[key]
		if filter.selected==1 or (filter.selected==3 and row.has("site")): continue
		var home:String=Data.SITES[row.site].name if row.has("site") else "驻地待考"
		if Data.matches(key,search.text): _row(key,row.name+"  ·  "+home)
	if rows.get_child_count()==0: rows.add_child(UIStyle.label("没有匹配条目",14,UIStyle.DIM))
	scroll.scroll_vertical=0

func _row(key:String,title:String) -> void:
	var button:=UIStyle.button(title,select_entry.bind(key))
	button.name="Entry_"+key
	button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	button.set_meta("entry",key)
	UIStyle.selected(button,key==selected_key)
	rows.add_child(button)
	var entry:Dictionary=Data.SECTS[key] if Data.SECTS.has(key) else Data.SITES[key]
	if entry.name==search.text.strip_edges(): rows.move_child(button,0)

func select_entry(key:String,focus:bool=true) -> void:
	var sect:=Data.SECTS.has(key)
	var row:Dictionary=Data.SECTS[key] if sect else Data.SITES.get(key,{})
	if row.is_empty(): return
	selected_key=key
	var id:=Data.site_id(key)
	if map.evidence_only and Data.SITES.has(id) and Data.SITES[id].has("pos") and not Data.SITES[id].get("relative",false):
		evidence.button_pressed=false
	if not rows.has_node("Entry_"+key):
		filter.select(0)
		search.clear()
		refresh_rows()
	map.select_site(id,focus)
	mark_button.visible=Data.SITES.get(id,{}).has("pos")
	if mark_button.visible: mark_button.text="标记地表 · "+Data.SITES[id].name
	source_back.visible=false
	for child in rows.get_children():
		if child is Button: UIStyle.selected(child,child.get_meta("entry")==key)
	_scroll_selected.call_deferred()
	var status:String
	if sect: status=Data.SITES[id].name if id!="" else "驻地待考"
	elif not row.has("pos"): status="未标位置"
	else: status="方位或邻接有据" if row.get("relative",false) else "落点推定"
	var lines:=PackedStringArray()
	lines.append("[font_size=20][color=#efd097]%s[/color][/font_size]   [color=#87ddc1]%s[/color]"%[row.name,status])
	lines.append("[color=#efd097]正文[/color]  "+row.fact)
	if not sect: lines.append("[color=#a6beb9]图注  "+row.note+"[/color]")
	elif id=="": lines.append("[color=#a6beb9]未核实驻地，图中不标山门。[/color]")
	var links:=PackedStringArray()
	if sect and id!="": links.append(_link(id,Data.SITES[id].name))
	if not sect:
		for school in Data.SECTS:
			if Data.site_id(school)==key: links.append(_link(school,Data.SECTS[school].name))
	for other in row.get("links",[]): links.append(_link(other,Data.SITES[other].name))
	if not links.is_empty(): lines.append("关联  "+"    ".join(links))
	for source in row.sources:
		lines.append("[url=source:%s][color=#87ddc1]%s[/color][/url]"%[source,Data.SOURCES[source][0]])
	detail.text="\n".join(lines)
	detail.scroll_to_line(0)

func _scroll_selected() -> void:
	var current:=rows.get_node_or_null("Entry_"+selected_key)
	if current!=null: scroll.ensure_control_visible(current)

func _link(id:String,title:String) -> String:
	return "[url=entry:%s][color=#87ddc1]%s[/color][/url]"%[id,title]

func _meta(value:Variant) -> void:
	var action:=str(value).get_slice(":",0)
	var id:=str(value).get_slice(":",1)
	if action=="entry":
		select_entry(id)
		return
	if not Data.SOURCES.has(id): return
	if action=="source":
		var source:Array=Data.SOURCES[id]
		detail.text="[color=#efd097]%s[/color]\n\n%s\n\n[color=#a6beb9]后文仅补充地理线索，不提前改变开局。[/color]\n[url=external:%s][color=#87ddc1]在浏览器中核对本章[/color][/url]"%[source[0],source[2],id]
		detail.scroll_to_line(0)
		source_back.visible=true
	elif action=="external":
		OS.shell_open(Data.source_url(id))
