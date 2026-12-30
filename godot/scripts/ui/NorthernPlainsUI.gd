class_name NorthernPlainsUI
extends Control

signal mode_requested(mode:String)
signal mark_requested(id:String,title:String)
const Data := preload("res://scripts/data/NorthernPlainsData.gd")
var game:Node
var chart:=NorthernPlainsMap.new()
var detail:RichTextLabel
var picker:=OptionButton.new()
var progress:Label
var mark_button:Button
var gate_buttons:Dictionary={}

func _ready() -> void:
	var layout:=VBoxContainer.new()
	UIStyle.fill(layout)
	add_child(layout)
	var nav:=HBoxContainer.new()
	layout.add_child(nav)
	nav.add_child(UIStyle.button("← 山川地表",func(): mode_requested.emit("local")))
	nav.add_child(UIStyle.button("五域全图",func(): mode_requested.emit("world")))
	var territory:=UIStyle.button("全境踏查",func(): mode_requested.emit("field_north"))
	territory.name="FieldChart"
	territory.tooltip_text="查看本域全部可到达地点、街市与行路，含本作原创地点。"
	nav.add_child(territory)
	var title:=UIStyle.section("北原  ·  山川行图")
	title.size_flags_horizontal=SIZE_EXPAND_FILL
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	nav.add_child(title)
	progress=UIStyle.label("",15,UIStyle.JADE)
	nav.add_child(progress)
	var cols:=HBoxContainer.new()
	cols.size_flags_vertical=SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation",12)
	layout.add_child(cols)
	var left:=UIStyle.card(cols,420)
	left.get_parent().size_flags_stretch_ratio=2.45
	chart.size_flags_vertical=SIZE_EXPAND_FILL
	chart.picked.connect(select_site)
	left.add_child(chart)
	left.add_child(UIStyle.label("▲ 营地    ● 踏查点    ┄ 步行路线    青环为自身位置，地名左上亮点为已踏查",13,UIStyle.INK))
	var right:=UIStyle.card(cols,298)
	for id:String in Data.SITES:
		picker.add_item(Data.SITES[id].name)
		picker.set_item_metadata(picker.item_count-1,id)
	picker.item_selected.connect(func(i:int): select_site(picker.get_item_metadata(i)))
	right.add_child(picker)
	detail=UIStyle.rich(15)
	right.add_child(detail)
	mark_button=UIStyle.button("标记步行目的地",func(): mark_requested.emit(chart.selected,Data.SITES[chart.selected].name))
	right.add_child(mark_button)
	right.add_child(UIStyle.label("从南疆北上  ·  标记驿路起点",13,UIStyle.DIM))
	var gates:=HBoxContainer.new()
	right.add_child(gates)
	for id:String in NorthTerrain.GATES.values():
		var label:String=SouthernBorderData.site(id).name
		var button:=UIStyle.quiet_button(label,mark_requested.emit.bind(id,label))
		gate_buttons[id]=button
		button.size_flags_horizontal=SIZE_EXPAND_FILL
		gates.add_child(button)
	var footer:=UIStyle.label("青茅山前期  ·  后文只取地理。具体落点和道路按游戏缩尺布置，查图不会揭开迷雾。",13,UIStyle.DIM)
	footer.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(footer)

func refresh() -> void:
	chart.prepare(game.world.north_terrain)
	chart.traveler=TerrainLayers.cell_at(game.player.position)-NorthTerrain.ORIGIN if game.world.on_surface() else Vector2i.MAX
	chart.visited=game.visited_sites
	var count:=0
	for id:String in Data.SITES:
		if game.visited_sites.has(id): count+=1
	progress.text="已踏查  %d / %d"%[count,Data.SITES.size()]
	select_site(chart.selected)

func select_site(id:String) -> void:
	var entry:Dictionary=Data.SITES[id]
	chart.selected=id
	picker.select(Data.SITES.keys().find(id))
	chart.queue_redraw()
	var supply:String={"timber":"可拾木料","rubble":"可拾碎石","camp":"补给已领" if game.claimed_camps.has(id) else "营地补给","lookout":"观景"}[entry.kind]
	var pos:=Data.destination(id)
	var status:="已踏查" if game.visited_sites.has(id) else "未踏查"
	detail.text="[color=#87ddc1]%s  ·  %s  ·  (%d, %d)[/color]\n\n"%[status,supply,pos.x,pos.y]
	detail.text+="[color=#efd097]%s[/color]\n%s\n\n[color=#efd097]实地行路 · 游戏缩尺[/color]\n%s"%[entry.source,entry.fact,entry.text]
	detail.scroll_to_line(0)
