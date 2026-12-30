class_name EasternSeaUI
extends Control

signal mode_requested(mode:String)
signal mark_requested(id:String,title:String)
var mark_button:Button
const Data := preload("res://scripts/data/EasternSeaData.gd")
var chart:=EasternSeaMap.new()
var world_button:Button
var local_button:Button
var search:=LineEdit.new()
var category:=OptionButton.new()
var sketch:=CheckButton.new()
var rows:=VBoxContainer.new()
var scroll:=ScrollContainer.new()
var detail:=UIStyle.rich(15)
var heading:=UIStyle.detail_title("")
var count:=UIStyle.label("",13,UIStyle.DIM)
var zoom_label:=UIStyle.label("100%",14,UIStyle.JADE)
var selected:="xia"

func _ready() -> void:
	var layout:=VBoxContainer.new()
	add_child(layout)
	UIStyle.fill(layout)
	var nav:=HBoxContainer.new()
	layout.add_child(nav)
	local_button=UIStyle.button("← 山川地表",func(): mode_requested.emit("local"))
	nav.add_child(local_button)
	world_button=UIStyle.button("五域全图",func(): mode_requested.emit("world"))
	nav.add_child(world_button)
	var territory:=UIStyle.button("全境踏查",func(): mode_requested.emit("field_east"))
	territory.name="FieldChart"
	territory.tooltip_text="查看本域全部可到达地点、街市与行路，含本作原创地点。"
	nav.add_child(territory)
	nav.add_child(UIStyle.button("南疆地图",func(): mode_requested.emit("south")))
	var title:=UIStyle.title("东海舆图",24)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	title.size_flags_horizontal=SIZE_EXPAND_FILL
	nav.add_child(title)
	nav.add_child(UIStyle.label("  浅岸登舟",14,UIStyle.DIM))
	var columns:=HBoxContainer.new()
	layout.add_child(columns)
	columns.size_flags_vertical=SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation",12)
	var left:=UIStyle.card(columns,442)
	left.get_parent().size_flags_stretch_ratio=2.15
	var bar:=HBoxContainer.new()
	left.add_child(bar)
	bar.add_child(UIStyle.button("－",func(): chart.zoom_at(chart.zoom/1.25,chart.size*0.5)))
	zoom_label.custom_minimum_size.x=47
	zoom_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(zoom_label)
	bar.add_child(UIStyle.button("＋",func(): chart.zoom_at(chart.zoom*1.25,chart.size*0.5)))
	bar.add_child(UIStyle.button("全图",chart.reset_view))
	sketch.text="显示示意点"
	sketch.button_pressed=true
	sketch.size_flags_horizontal=SIZE_SHRINK_END | SIZE_EXPAND
	sketch.add_theme_font_size_override("font_size",14)
	sketch.toggled.connect(func(value:bool):
		chart.show_sketch=value
		chart.queue_redraw()
	)
	bar.add_child(sketch)
	chart.size_flags_vertical=SIZE_EXPAND_FILL
	chart.zoom_changed.connect(func(value:float): zoom_label.text="%d%%"%roundi(value*100))
	chart.picked.connect(func(id:String): select_entry(id,false))
	left.add_child(chart)
	left.add_child(UIStyle.label("● 方位有据   ◇ 位置示意    ─ 相对方位    ┄ 海底潜流    ·    各组间距无比例",13,UIStyle.DIM))
	var right:=UIStyle.card(columns,308)
	var filters:=HBoxContainer.new()
	right.add_child(filters)
	for choice in ["全部",Data.RELATIVE,Data.SKETCH,Data.INDEX,"势力","海域","岛屿","地标","海峡","界壁"]:
		category.add_item(choice)
	category.item_selected.connect(func(_index:int): refresh_rows())
	filters.add_child(category)
	search.placeholder_text="地名、势力、篇名"
	search.clear_button_enabled=true
	search.size_flags_horizontal=SIZE_EXPAND_FILL
	search.text_changed.connect(func(_text:String): refresh_rows())
	search.text_submitted.connect(func(_text:String):
		for button in rows.get_children():
			if button.visible:
				select_entry(str(button.name))
				break
	)
	filters.add_child(search)
	right.add_child(count)
	scroll.size_flags_vertical=SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio=0.83
	scroll.custom_minimum_size.y=68
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	right.add_child(scroll)
	rows.size_flags_horizontal=SIZE_EXPAND_FILL
	scroll.add_child(rows)
	for id in Data.ENTRIES:
		var entry:Dictionary=Data.ENTRIES[id]
		var mark:String={Data.RELATIVE:"●",Data.SKETCH:"◇",Data.INDEX:"–"}[Data.placement(id)]
		var button:=UIStyle.button("%s   %s"%[mark,entry.name],select_entry.bind(id))
		button.name=id
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		button.tooltip_text=entry.fact
		rows.add_child(button)
	right.add_child(HSeparator.new())
	right.add_child(heading)
	detail.meta_clicked.connect(func(id:Variant): select_entry(str(id)))
	right.add_child(detail)
	mark_button=UIStyle.button("标记地表航点",func():
		mark_requested.emit("e_"+selected,FiveRegions.COASTS.get(selected,Data.ENTRIES[selected].name))
	)
	right.add_child(mark_button)
	refresh_rows()
	select_entry(selected)

func refresh_rows() -> void:
	var found:=0
	for button in rows.get_children():
		button.visible=Data.matches(str(button.name),search.text.strip_edges(),category.get_item_text(category.selected))
		if button.visible: found+=1
	count.text="海图索引   %d / %d     ·     短横线表示仅有文字记载"%[found,Data.ENTRIES.size()] if found else "未找到条目，请更换关键词或分类"
	scroll.scroll_vertical=0

func select_entry(id:String,focus:bool=true) -> void:
	if not Data.ENTRIES.has(id): return
	selected=id
	var entry:Dictionary=Data.ENTRIES[id]
	var placement:=Data.placement(id)
	if placement==Data.SKETCH: sketch.button_pressed=true
	if focus: chart.focus(id)
	else:
		chart.selected=id
		chart.queue_redraw()
	var button:Button=rows.get_node(id)
	if not button.visible:
		category.select(0)
		search.clear()
		refresh_rows()
	for item in rows.get_children(): UIStyle.selected(item,item==button)
	if is_visible_in_tree(): _reveal_selection(button)
	heading.text=entry.name+"  ·  "+placement
	var sources:=PackedStringArray()
	for key in entry.sources: sources.append(Data.SOURCES[key])
	var links:=PackedStringArray()
	for link in entry.links:
		var name_text:String=Data.ENTRIES[link].name
		links.append("[url=%s][color=#87ddc1]%s[/color][/url]"%[link,"\u2060".join(name_text.split(""))])
	var note:String=entry.get("note","仅录所属或关联地点，图上不另设落点。")
	mark_button.visible=FiveRegions.destination("e_"+id)!=Vector2i.MAX
	if mark_button.visible:
		mark_button.text="标记航点 · "+FiveRegions.COASTS.get(id,entry.name)
		if FiveRegions.SEA_POINTS.has(id): note="专题图保留正文关系，地表航点为游戏推演。"
		elif entry.type=="势力": note+=" 地表仅标外港或邻近海岸。"
	detail.text=entry.fact+"\n[color=#b1c9c4]"+note+"[/color]\n\n[color=#efd097]出处[/color]  "+"、".join(sources)+"\n[color=#efd097]关联[/color]  "+"  ".join(links)
	detail.scroll_to_line(0)

func _reveal_selection(button:Button) -> void:
	# 清除筛选后 VBoxContainer 要到下一帧才会排好重新出现的行。
	await get_tree().process_frame
	if is_visible_in_tree() and button.visible and str(button.name)==selected:
		scroll.ensure_control_visible(button)
