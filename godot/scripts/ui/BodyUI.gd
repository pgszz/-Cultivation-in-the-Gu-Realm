class_name BodyUI
extends Control

var player: Player
var game: Node
var selected_part := "torso"
var diagram: BodyDiagram
var rows := {}
var _row_values := {}
var _row_bars := {}
var _vitals := {}
var summary: Label
var hp_label: Label
var hp_bar: ProgressBar
var priority_button: Button
var supplies: Label
var part_name: Label
var status: Label
var durability: ProgressBar
var armor: Label
var detail: RichTextLabel
var advice: Label
var treat_button: Button
var next_button: Button
var _wounds: Array[String]=[]
var _inventory: Inventory
var _priority:=""
var _receipt:=""
var _elapsed:=0.0

func _ready() -> void:
	var columns:=HBoxContainer.new()
	UIStyle.fill(columns)
	columns.add_theme_constant_override("separation",14)
	add_child(columns)
	var panel:=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",UIStyle.box(Color("0c1e20"),Color("395955"),7))
	panel.size_flags_horizontal=SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio=1.52
	columns.add_child(panel)
	diagram=BodyDiagram.new()
	diagram.part_selected.connect(select_part)
	for id in BodyComponent.PARTS:
		var b:=_part_button(id)
		diagram.add_child(b)
		rows[id]=b
		diagram.buttons[id]=b
	next_button=UIStyle.button("定位伤处  →",_next_wound)
	diagram.add_child(next_button)
	diagram.buttons.next=next_button
	panel.add_child(diagram)
	var right:=VBoxContainer.new()
	right.size_flags_horizontal=SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation",10)
	columns.add_child(right)
	var overview:=UIStyle.card(right)
	overview.get_parent().size_flags_vertical=SIZE_FILL
	overview.add_theme_constant_override("separation",6)
	var top:=HBoxContainer.new()
	overview.add_child(top)
	top.add_child(UIStyle.label("周身状况",20,UIStyle.GOLD))
	summary=UIStyle.label("",14,UIStyle.JADE)
	summary.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	summary.size_flags_horizontal=SIZE_EXPAND_FILL
	top.add_child(summary)
	var health:=HBoxContainer.new()
	health.add_theme_constant_override("separation",12)
	overview.add_child(health)
	health.add_child(UIStyle.label("气血",16,UIStyle.INK))
	hp_bar=UIStyle.meter(0,100,UIStyle.RED)
	hp_bar.size_flags_horizontal=SIZE_EXPAND_FILL
	hp_bar.size_flags_vertical=SIZE_SHRINK_CENTER
	health.add_child(hp_bar)
	hp_label=UIStyle.label("",16,UIStyle.INK)
	health.add_child(hp_label)
	var grid:=GridContainer.new()
	grid.columns=2
	grid.add_theme_constant_override("h_separation",22)
	grid.add_theme_constant_override("v_separation",8)
	overview.add_child(grid)
	for spec in [["血液余量",Color("d78899")],["意识",UIStyle.JADE],["疼痛",UIStyle.GOLD],["视野",Color("93c7dd")]]:
		var col:=VBoxContainer.new()
		col.size_flags_horizontal=SIZE_EXPAND_FILL
		grid.add_child(col)
		var line:=HBoxContainer.new()
		col.add_child(line)
		line.add_child(UIStyle.label(spec[0],15,UIStyle.DIM))
		var value:=UIStyle.label("",15)
		value.size_flags_horizontal=SIZE_EXPAND_FILL
		value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(value)
		var meter:=UIStyle.meter(0,100,spec[1])
		meter.custom_minimum_size.y=6
		col.add_child(meter)
		_vitals[spec[0]]=[value,meter]
	var triage:=HBoxContainer.new()
	triage.add_theme_constant_override("separation",12)
	overview.add_child(triage)
	priority_button=UIStyle.button("",_locate_priority)
	priority_button.size_flags_horizontal=SIZE_EXPAND_FILL
	priority_button.add_theme_stylebox_override("normal",UIStyle.box(Color("412b29"),Color("ad6653")))
	priority_button.add_theme_stylebox_override("hover",UIStyle.box(Color("593630"),UIStyle.RED))
	priority_button.add_theme_color_override("font_color",UIStyle.RED)
	triage.add_child(priority_button)
	supplies=UIStyle.label("",16,UIStyle.GOLD)
	triage.add_child(supplies)
	var card:=UIStyle.card(right)
	card.add_theme_constant_override("separation",6)
	var heading:=HBoxContainer.new()
	card.add_child(heading)
	part_name=UIStyle.label("",24,UIStyle.GOLD)
	part_name.size_flags_horizontal=SIZE_EXPAND_FILL
	heading.add_child(part_name)
	status=UIStyle.label("",16)
	heading.add_child(status)
	durability=UIStyle.meter(0,100,UIStyle.JADE)
	card.add_child(durability)
	armor=UIStyle.label("",14,UIStyle.DIM)
	card.add_child(armor)
	detail=UIStyle.rich(15)
	card.add_child(detail)
	advice=UIStyle.label("",15,UIStyle.JADE)
	advice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	card.add_child(advice)
	treat_button=UIStyle.button("",_treat)
	treat_button.custom_minimum_size.y=42
	UIStyle.primary(treat_button)
	card.add_child(treat_button)
	var links:=HBoxContainer.new()
	links.add_theme_constant_override("separation",8)
	card.add_child(links)
	for item in [["背包药物  →","inventory"],["人物属性  →","character"]]:
		var link:=UIStyle.button(item[0],game.open_journal.bind(item[1]))
		link.size_flags_horizontal=SIZE_EXPAND_FILL
		links.add_child(link)
	visibility_changed.connect(func(): _receipt="")
	_inventory=get_node("/root/Inv")
	refresh()

func _part_button(id: String) -> Button:
	var b:=UIStyle.button("",select_part.bind(id))
	b.mouse_entered.connect(diagram.highlight.bind(id))
	b.mouse_exited.connect(diagram.highlight.bind(""))
	var name_label:=UIStyle.label(BodyComponent.PARTS[id].name,15)
	var value:=UIStyle.label("",14,UIStyle.DIM)
	value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	for label in [name_label,value]:
		b.add_child(label)
		UIStyle.fill(label)
		label.offset_left=11
		label.offset_right=-11
		label.offset_bottom=-6
		label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_row_values[id]=value
	var bar:=UIStyle.meter(0,100,Color("72b6a0"))
	bar.mouse_filter=MOUSE_FILTER_IGNORE
	bar.custom_minimum_size.y=3
	b.add_child(bar)
	bar.set_anchors_preset(PRESET_BOTTOM_WIDE)
	bar.offset_left=11
	bar.offset_right=-11
	bar.offset_top=-10
	bar.offset_bottom=-7
	_row_bars[id]=bar
	return b

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_elapsed+=delta
	if _elapsed>=0.2:
		_elapsed=0
		refresh()

func select_part(id: String) -> void:
	if not rows.has(id): return
	if selected_part!=id: _receipt=""
	selected_part=id
	refresh()
	detail.scroll_to_line(0)

func _next_wound() -> void:
	if _wounds.is_empty(): return
	select_part(_wounds[(_wounds.find(selected_part)+1)%_wounds.size()])

func _locate_priority() -> void:
	if _priority!="": select_part(_priority)

func _update_priority(rates: Dictionary, loss: float, bleeding: int) -> void:
	var b:=player.body
	# 同速时固定顺序，避免轮换跳过伤处。颈部急救独立于失血速度。
	_wounds.sort_custom(func(a:String,c:String): return rates[a]>rates[c] if rates[a]!=rates[c] else a<c)
	_priority=_wounds.front() if bleeding>0 else ""
	if b.neck_timer>=0:
		_priority="neck"
		_wounds.erase("neck")
		_wounds.push_front("neck")
	next_button.disabled=_wounds.is_empty()
	next_button.text="全身完好" if _wounds.is_empty() else ("定位伤处  →" if _wounds.size()==1 else "下一处伤势  →")
	diagram.set_process(loss>0)
	summary.text="%d 处受伤    %d 处出血    失血 %s / 秒"%[_wounds.size(),bleeding,String.num(loss,2)]
	if _wounds.is_empty(): summary.text="无伤势  ·  无出血"
	if b.neck_timer>=0: summary.text="颈部急救    %d 处出血    失血 %s / 秒"%[bleeding,String.num(loss,2)]
	summary.add_theme_color_override("font_color",UIStyle.RED if _priority!="" else UIStyle.JADE)
	priority_button.disabled=_priority==""
	if b.neck_timer>=0:
		priority_button.text="定位颈部    致命出血 · 剩 %s 秒  →"%String.num(b.neck_timer,2)
	elif _priority!="":
		var reason:="失血最快" if bleeding>1 else "正在出血"
		priority_button.text="定位%s    %s %s / 秒  →"%[b.parts[_priority].name,reason,String.num(rates[_priority],2)]
	else:
		priority_button.text="无需止血" if _wounds.is_empty() else "当前无出血，可逐处查看伤势"

func _wound_label(part: Dictionary, bleeding: bool, state: String) -> String:
	if part.destroyed:
		if bleeding: return state+"·出血"
		return state+"·止血" if part.bandaged else state
	if bleeding: return "出血"
	return "已包扎" if part.bandaged and state!="完好" else state

func _vital(key: String, amount: float, suffix: String) -> void:
	_vitals[key][0].text="%.0f%s"%[amount,suffix]
	_vitals[key][1].value=amount

func _set_bar(bar: ProgressBar, part: Dictionary, tint: Color) -> void:
	bar.max_value=part.max_hp
	bar.value=part.hp
	var fill:=bar.get_theme_stylebox("fill") as StyleBoxFlat
	fill.bg_color=tint

func refresh() -> void:
	if player==null or player.body==null or detail==null: return
	var b:=player.body
	diagram.body=b
	diagram.selected=selected_part
	diagram.queue_redraw()
	VitalBar.sync_player_hp(player,hp_bar,hp_label)
	_vital("血液余量",b.blood,"%")
	_vital("意识",b.consciousness,"%")
	_vital("疼痛",b.pain," / 100")
	_vital("视野",b.get_vision_multiplier()*100,"%")
	_wounds.clear()
	var rates:Dictionary={}
	var bleeding_count:=0
	for id in rows:
		var p:Dictionary=b.parts[id]
		var condition:=b.part_status(id)
		var tint:=BodyDiagram.status_color(condition)
		var hp:="%s/%s"%[String.num(p.hp,2),String.num(p.max_hp,2)]
		rates[id]=b.part_bleed_rate(id)
		var bleeding:bool=rates[id]>0
		if bleeding: bleeding_count+=1
		if condition!="完好": _wounds.append(id)
		var wound:=_wound_label(p,bleeding,condition)
		_row_values[id].text=hp if condition=="完好" else wound
		var ink:=UIStyle.DIM if condition=="完好" else tint
		if p.bandaged and condition!="完好": ink=UIStyle.JADE
		_row_values[id].add_theme_color_override("font_color",ink)
		_set_bar(_row_bars[id],p,tint if condition!="完好" else Color("619f8c"))
		rows[id].tooltip_text="%s · %s  %s"%[p.name,wound,hp]
		UIStyle.selected(rows[id],id==selected_part)
	_update_priority(rates,b.total_bleed_rate(),bleeding_count)
	var part:Dictionary=b.parts[selected_part]
	var state:=b.part_status(selected_part)
	var color:=BodyDiagram.status_color(state)
	var bleed:float=rates[selected_part]
	part_name.text=part.name
	if bleed>0: state+=" · 出血"
	elif part.bandaged and state!="完好": state+=" · 已包扎"
	status.text="%s    耐久 %s / %s"%[state,String.num(part.hp,2),String.num(part.max_hp,2)]
	status.add_theme_color_override("font_color",color)
	_set_bar(durability,part,color)
	armor.text="护甲 %.1f    部位减伤 %.0f%%    出血 %s / 秒"%[part.armor,part.armor*30.0,String.num(bleed,2)]
	var text:="[color=#ebcc90]部位作用[/color]\n%s\n[color=#ebcc90]身体改造与蛊效[/color]\n%s"%[b.part_description(selected_part),player.body_gu.part_description(selected_part)]
	if detail.text!=text: detail.text=text
	_update_treatment(part,bleed)

func _update_treatment(part: Dictionary, bleed: float) -> void:
	var count:=_inventory.get_item_count("bandage")
	supplies.text="绷带 × %d"%count
	supplies.add_theme_color_override("font_color",UIStyle.GOLD if count>0 else UIStyle.RED)
	var needed:bool=game.needs_bandage(selected_part)
	if not part.bandaged: _receipt=""
	advice.add_theme_color_override("font_color",UIStyle.RED if bleed>0 else UIStyle.JADE)
	if _receipt!="": advice.text=_receipt
	elif part.severed:
		advice.text="肢体已离断。立即包扎断口可止血，无法接回。" if needed else "断口已止血。离断的肢体不会自行恢复。"
	elif part.destroyed:
		advice.text="包扎只能止血，无法恢复毁损部位。" if needed else "已止血，绷带无法恢复毁损部位。"
	elif not needed: advice.text="此处完好。"
	elif bleed>0: advice.text="包扎可止血，并恢复至多 12 点耐久。"
	elif part.bandaged: advice.text="继续包扎只恢复耐久。全身止血且 8 秒未受击可自愈。"
	else: advice.text="此处未出血，包扎可恢复至多 12 点耐久。"
	treat_button.disabled=not needed or count<=0
	if not needed:
		treat_button.text="已止血，无需再包扎" if part.destroyed else "无需包扎"
	elif count<=0: treat_button.text="缺少绷带  ·  可在药堂或商铺购买"
	else:
		var action:="继续包扎" if part.bandaged else "包扎"
		treat_button.text="%s%s  ·  H    消耗 1 份绷带"%[action,part.name]

# 按钮与 H 走同一结算入口，保存成功后再显示前后差额。
func show_treatment(id: String, hp: float, loss: float) -> void:
	if not is_visible_in_tree() or selected_part!=id: return
	game.journal.footer.text=JournalUI.PAGE_HINTS["body"]
	var b:=player.body
	var part:Dictionary=b.parts[id]
	var remaining:=b.total_bleed_rate()
	if not part.bandaged or (hp==part.hp and loss==remaining): return
	var effect:="毁损无法修复" if part.destroyed else "耐久 %s → %s"%[String.num(hp,2),String.num(part.hp,2)]
	if part.severed: effect="断肢未再生"
	_receipt="已包扎    "+effect
	if loss>remaining:
		_receipt="此处已止血    全身失血 %s → %s / 秒    %s"%[String.num(loss,2),String.num(remaining,2),effect]
	refresh()

func _treat() -> void:
	if not treat_button.disabled: game.treat_part(selected_part)
	refresh()
