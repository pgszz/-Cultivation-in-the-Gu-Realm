class_name DevConsole
extends CanvasLayer

## 仅由调试构建创建。世界输入先交给这里，文本和鼠标事件仍走 Godot GUI。
const LOG_LIMIT := 200
const HISTORY_LIMIT := 50
const TINT := {"游戏":UIStyle.DIM,"命令":UIStyle.GOLD,"结果":UIStyle.JADE,"错误":UIStyle.RED}
var game: Node
var commands := DevCommands.new()
var records: Array[Dictionary] = []
var history: Array[String] = []
var _index := 0
var _draft := ""
var _was_paused := false
var _next_tick := 0
var _filter := "全部"
var _group := ""
var _suggestions := PackedStringArray()
var _suggestion_index := 0
var _last_completion := ""

var shade: ColorRect
var panel: PanelContainer
var entry: LineEdit
var output: RichTextLabel
var status: Label
var mode: Label
var enter_button: Button
var hud_button: Button
var probe_button: Button
var probe: DevProbe
var monitor: Label
var monitor_row: HBoxContainer
var metrics: Array[Label] = []
var filters := {}
var tabs := {}
var actions: Array[Button] = []
var shortcuts: VBoxContainer
var browser: VBoxContainer
var search: LineEdit
var results: ItemList
var detail: Label
var amount: SpinBox
var apply_button: Button
var alternate: Button
var guard_button: Button
var rank_select: OptionButton
var stage_select: OptionButton
var rate_buttons := {}

func _ready() -> void:
	layer=30
	set_process(false)

func _exit_tree() -> void:
	commands.restore_speed()

func is_open() -> bool:
	return shade!=null and shade.visible

func open() -> void:
	if is_open() or not OS.is_debug_build() or not game.running or not game.started or game.player.dead: return
	if game.settings_ui.visible or game.save_error_dialog.visible or game.refining: return
	if game.paused and not game.pause_layer.visible: return
	if shade==null:
		commands.setup(game)
		_build()
		record("结果","调试台已就绪。输入 help 查看命令，或在右侧选择工具。")
		record("结果",commands.stats())
	_was_paused=game.pause_layer.visible
	game.pause_layer.hide()
	game.paused=true
	game._world_attack_held=false
	shade.show()
	monitor.hide()
	probe.hide()
	set_process(true)
	_index=history.size()
	_draft=""
	_last_completion=""
	entry.clear()
	entry.grab_focus()
	_sync_realm()
	_refresh()
	_render_log()
	_hint("↑ ↓ 历史    Tab 补全    Enter 执行    Esc 收起",UIStyle.DIM)

func close() -> void:
	if not is_open(): return
	shade.hide()
	game.paused=_was_paused or game.player.dead
	game.pause_layer.visible=_was_paused and not game.player.dead
	game._world_attack_held=false
	set_process(commands.watch or commands.probe or commands.sandbox)
	_next_tick=0

func end_on_death() -> void:
	close()
	monitor.hide()
	probe.hide()
	set_process(false)
	commands.restore_speed()

func route_input(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed:
		if event.keycode in [KEY_F12,KEY_QUOTELEFT,KEY_ASCIITILDE] and not event.echo:
			if is_open(): close()
			else:
				open()
				if not is_open(): return false
			get_viewport().set_input_as_handled()
			return true
		if is_open():
			if event.keycode==KEY_ESCAPE:
				if not event.echo: close()
			elif entry.has_focus() and event.keycode in [KEY_UP,KEY_DOWN]:
				_history(-1 if event.keycode==KEY_UP else 1)
			elif entry.has_focus() and event.keycode==KEY_TAB:
				_complete()
			else: return true
			get_viewport().set_input_as_handled()
	return is_open()

func _history(step: int) -> void:
	if _index==history.size(): _draft=entry.text
	_index=clampi(_index+step,0,history.size())
	_set_input(_draft if _index==history.size() else history[_index])

func _set_input(value: String) -> void:
	entry.text=value
	entry.caret_column=value.length()
	_last_completion=""

func _typing(value: String) -> void:
	_last_completion=""
	var cmd:=value.strip_edges().get_slice(" ",0).to_lower()
	if not commands.usage.has(cmd):
		_hint("↑ ↓ 历史    Tab 补全    Enter 执行    Esc 收起",UIStyle.DIM)
		return
	var syntax:String=commands.usage[cmd]
	var info:String=DevCommands.READ.get(syntax,DevCommands.WRITE.get(syntax,""))
	if DevCommands.WRITE.has(syntax) and not commands.sandbox: info="需要沙盒   ·   "+info
	_hint(syntax+"    "+info,UIStyle.JADE)

func _complete() -> void:
	if entry.text!=_last_completion or _suggestions.is_empty():
		_suggestions.clear()
		_suggestion_index=0
		var parts:=entry.text.to_lower().split(" ",true,1)
		if parts.size()==1:
			for cmd in commands.usage:
				if cmd.begins_with(parts[0]):
					_suggestions.append(cmd+(" " if " " in commands.usage[cmd] else ""))
		else:
			var group:="gu" if parts[0]=="capture" else parts[0]
			for id in commands.catalog.match_ids(group,parts[1].strip_edges()):
				_suggestions.append(parts[0]+" "+id+(" " if group=="give" else ""))
	if _suggestions.is_empty():
		_hint("无匹配项。输入 help 查看命令。",UIStyle.GOLD)
		return
	_set_input(_suggestions[_suggestion_index])
	_last_completion=entry.text
	_hint("%d / %d    %s    ·    Tab 轮换"%[_suggestion_index+1,_suggestions.size(),commands.usage[entry.text.get_slice(" ",0)]],UIStyle.JADE)
	_suggestion_index=(_suggestion_index+1)%_suggestions.size()

func record(kind: String, message: String) -> void:
	var seconds:=int(game.play_time)
	records.append({"stamp":"%02d:%02d"%[seconds/60,seconds%60],"kind":kind,"text":message})
	if records.size()>LOG_LIMIT: records.pop_front()

func execute(raw: String) -> void:
	if not is_open(): return
	var line:=raw.strip_edges()
	if line.is_empty(): return
	if history.is_empty() or history.back()!=line:
		history.append(line)
		if history.size()>HISTORY_LIMIT: history.pop_front()
	_index=history.size()
	_last_completion=""
	var result:=commands.run(line)
	if result.ok and line.to_lower()=="clear":
		records.clear()
		_hint("记录已清空。",UIStyle.JADE)
	else:
		record("命令",line)
		record("结果" if result.ok else "错误",result.text)
		_hint(result.text.get_slice("\n",0),UIStyle.JADE if result.ok else UIStyle.RED)
	if not is_open(): return
	if result.ok:
		if line.to_lower().begins_with("rank "): _sync_realm()
		entry.clear()
	elif entry.text==raw: entry.select_all()
	_refresh()
	_select_filter("全部")
	entry.grab_focus()

func _select_filter(key: String) -> void:
	_filter=key
	for id in filters: UIStyle.selected(filters[id],id==key)
	_render_log()

func _render_log() -> void:
	output.clear()
	var last_start:=0
	for row in records:
		if _filter!="全部" and _filter!=row.kind: continue
		last_start=output.get_paragraph_count()-1
		output.push_color(Color("789a97"))
		output.add_text(row.stamp+"   ")
		output.pop()
		output.push_color(TINT[row.kind])
		output.add_text(row.kind+"   ")
		if row.kind=="结果":
			output.pop()
			output.push_color(UIStyle.INK)
		output.add_text(row.text+"\n")
		output.pop()
	if output.get_parsed_text().is_empty(): output.add_text("暂无记录")
	output.scroll_to_paragraph.call_deferred(last_start)

func _copy_report() -> void:
	var lines:=PackedStringArray(["Godot "+str(Engine.get_version_info().string)+"  "+OS.get_name()+"  "+str(get_window().size),
		mode.text,commands.stats(),commands.location(),commands.performance()])
	for row in records: lines.append("%s  %s  %s"%[row.stamp,row.kind,row.text])
	DisplayServer.clipboard_set("\n".join(lines))
	_hint("已复制角色、位置、性能和本台全部记录。",UIStyle.JADE)

func _hint(message: String, tint: Color) -> void:
	status.text=message
	status.tooltip_text=message
	status.add_theme_color_override("font_color",tint)

func _process(_delta: float) -> void:
	var opened:=is_open()
	var playing:bool=not opened and not game.paused and not game.player.dead
	probe.visible=playing and commands.probe
	if probe.visible: probe.queue_redraw()
	monitor.visible=playing and (commands.sandbox or commands.watch)
	if Time.get_ticks_msec()<_next_tick: return
	_next_tick=Time.get_ticks_msec()+250
	if opened: _metrics()
	elif monitor.visible:
		var combat:CombatFlow=game.combat
		var has_results:bool=not game.hud.minimal and ((combat.defeats>0 and combat.quiet>=0.65) or combat.receipt_left>0)
		var lines:=PackedStringArray()
		if commands.sandbox:
			lines.append("F12   沙盒 · 不保存   ×%s%s"%[Engine.time_scale,"   受击保护" if commands.guard else ""])
		if commands.watch:
			lines.append("%d FPS    绘制 %d    弹道 %d"%[Engine.get_frames_per_second(),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),game.projectiles.size()])
			lines.append("%s   %s"%[commands.area(),TerrainLayers.cell_at(game.player.position)])
			lines.append("气血 %.0f    真元 %.1f    体力 %.0f"%[game.player.hp,game.player.yuan,game.player.gu_effects.stamina])
		monitor.text="\n".join(lines)
		monitor_row.position.y=312 if has_results else 156

func _metrics() -> void:
	var p:Player=game.player
	metrics[0].text=p.aperture.realm()
	metrics[1].text="气血 %.0f    体力 %.0f    元石 %d"%[p.hp,p.gu_effects.stamina,p.crystals]
	metrics[2].text=commands.area()
	metrics[3].text="格 %s    ·    视野缩放 %.0f%%"%[TerrainLayers.cell_at(p.position),game.zoom_level*100]
	metrics[4].text="%d FPS    ×%s"%[Engine.get_frames_per_second(),Engine.time_scale]
	metrics[5].text="绘制 %d 次    节点 %d"%[Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.OBJECT_NODE_COUNT)]
	metrics[6].text=game.timeline.date_at(game.timeline.clock)
	metrics[7].text="弹道 %d    生灵 %d    地表缓存 %d"%[game.projectiles.size(),game.active_enemies().size(),game.world.terrain_chunks.size()]

func _sync_realm() -> void:
	rank_select.select(maxi(0,game.player.rank-1))
	stage_select.select(game.player.aperture.stage)

func _refresh() -> void:
	_metrics()
	mode.text="临时沙盒   ·   本次改动不保存，返回选角即丢弃" if commands.sandbox else "只读   ·   世界已暂停"
	mode.add_theme_color_override("font_color",UIStyle.GOLD if commands.sandbox else UIStyle.JADE)
	enter_button.visible=not commands.sandbox
	if commands.sandbox:
		var menu:VBoxContainer=game.pause_layer.get_meta("vbox")
		menu.get_node("ReturnCharacters").text="结束沙盒并返回角色选择"
	hud_button.text="关闭监视" if commands.watch else "实时监视"
	UIStyle.selected(hud_button,commands.watch)
	probe_button.text="关闭探针" if commands.probe else "碰撞探针"
	UIStyle.selected(probe_button,commands.probe)
	for button in actions: button.disabled=not commands.sandbox
	for rate in rate_buttons: UIStyle.selected(rate_buttons[rate],float(rate)==Engine.time_scale)
	guard_button.text="关闭保护" if commands.guard else "受击保护"
	UIStyle.selected(guard_button,commands.guard)
	if _group!="": _selection()

func _row(parent: Node, gap: int = 8) -> HBoxContainer:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",gap)
	parent.add_child(row)
	return row

func _label(parent: Node, caption: String, size: int, color: Color, expand: bool = false) -> Label:
	var label:=UIStyle.label(caption,size,color)
	if expand:
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(label)
	return label

func _button(parent: Node, caption: String, fn: Callable, expand: bool = false) -> Button:
	var button:=UIStyle.button(caption,fn)
	if expand: button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(button)
	return button

func _action(parent: Node, caption: String, cmd: String) -> Button:
	var button:=_button(parent,caption,execute.bind(cmd),true)
	button.tooltip_text=cmd
	actions.append(button)
	return button

func _build() -> void:
	probe=DevProbe.new()
	probe.game=game
	add_child(probe)
	probe.hide()
	# 区域名、指标和倍率会改变文本宽度，由容器在文字排版后对齐右边缘。
	monitor_row=HBoxContainer.new()
	add_child(monitor_row)
	monitor_row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	monitor_row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	monitor_row.offset_right=-12
	monitor_row.alignment=BoxContainer.ALIGNMENT_END
	monitor=UIStyle.label("",14,UIStyle.GOLD)
	monitor.add_theme_stylebox_override("normal",UIStyle.box(UIStyle.HUD_BG,UIStyle.HUD_EDGE))
	monitor.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	monitor_row.add_child(monitor)
	monitor.hide()
	shade=ColorRect.new()
	shade.color=Color("030e12bd")
	shade.theme=game.get_window().theme
	add_child(shade)
	UIStyle.fill(shade)
	var center:=CenterContainer.new()
	shade.add_child(center)
	UIStyle.fill(center)
	panel=PanelContainer.new()
	panel.custom_minimum_size=Vector2(1168,648)
	panel.add_theme_stylebox_override("panel",UIStyle.surface(18))
	center.add_child(panel)
	var stack:=VBoxContainer.new()
	stack.add_theme_constant_override("separation",12)
	panel.add_child(stack)
	var header:=_row(stack,12)
	header.add_child(UIStyle.title("开发调试台",29))
	mode=_label(header,"",15,UIStyle.JADE,true)
	enter_button=_button(header,"保存并进入沙盒",execute.bind("sandbox"))
	enter_button.tooltip_text="先保存当前角色。此后改动与死亡不会写入存档，返回选角后丢弃。"
	UIStyle.primary(enter_button)
	hud_button=_button(header,"实时监视",func(): execute("hud off" if commands.watch else "hud on"))
	probe_button=_button(header,"碰撞探针",func(): execute("probe off" if commands.probe else "probe on"))
	probe_button.tooltip_text="收起后显示实体半径与弹道方向。鼠标附近红格阻挡，绿格可站立。"
	_button(header,"复制报告",_copy_report)
	_button(header,"收起   Esc",close)
	var summary:=_row(stack,10)
	for caption in ["角色状态","当前位置","渲染统计","青茅历"]:
		var card:=UIStyle.card(summary)
		card.add_theme_constant_override("separation",2)
		_label(card,caption,13,UIStyle.JADE)
		metrics.append(_label(card,"",19,UIStyle.INK,true))
		metrics.append(_label(card,"",14,UIStyle.DIM,true))
	var body:=_row(stack,12)
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_build_log(UIStyle.card(body))
	_build_tools(UIStyle.card(body,470))
	var line:=_row(stack,10)
	_label(line,">_",20,UIStyle.JADE)
	entry=LineEdit.new()
	entry.placeholder_text="输入命令，如 stats、near 或 give 绷带 5"
	entry.max_length=128
	entry.custom_minimum_size.y=40
	entry.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	entry.text_submitted.connect(execute)
	entry.text_changed.connect(_typing)
	line.add_child(entry)
	var submit:=_button(line,"执行   Enter",func(): execute(entry.text))
	submit.custom_minimum_size.x=126
	UIStyle.primary(submit)
	_button(line,"命令帮助",execute.bind("help"))
	status=_label(stack,"",14,UIStyle.DIM,true)
	_select_filter("全部")
	_tab("")

func _build_log(card: VBoxContainer) -> void:
	var head:=_row(card,6)
	_label(head,"运行记录",18,UIStyle.GOLD,true)
	for key in ["全部","游戏","命令","错误"]:
		filters[key]=_button(head,key,_select_filter.bind(key))
	_button(head,"清空",execute.bind("clear"))
	output=UIStyle.rich(15)
	output.bbcode_enabled=false
	output.selection_enabled=true
	output.add_theme_constant_override("line_separation",5)
	output.add_theme_stylebox_override("normal",UIStyle.box(Color("0a1e22"),UIStyle.EDGE))
	card.add_child(output)
	var row:=_row(card,5)
	var queries:={"stats":"角色","body":"伤势","near":"附近","where":"地形","bag":"行囊","owned":"持蛊","perf":"性能"}
	for cmd in queries:
		_button(row,queries[cmd],execute.bind(cmd),true).tooltip_text=cmd

func _build_tools(card: VBoxContainer) -> void:
	var nav:=_row(card,4)
	tabs[""]=_button(nav,"常用",_tab.bind(""),true)
	for key in DevCatalog.GROUPS:
		tabs[key]=_button(nav,DevCatalog.GROUPS[key],_tab.bind(key),true)
	shortcuts=VBoxContainer.new()
	shortcuts.size_flags_vertical=Control.SIZE_EXPAND_FILL
	shortcuts.add_theme_constant_override("separation",10)
	card.add_child(shortcuts)
	_label(shortcuts,"角色与修行",16,UIStyle.GOLD)
	var rank_row:=_row(shortcuts)
	rank_select=OptionButton.new()
	stage_select=OptionButton.new()
	for rank in ["一转","二转","三转","四转","五转"]: rank_select.add_item(rank)
	for stage in ApertureState.STAGES: stage_select.add_item(stage)
	for pick in [rank_select,stage_select]:
		pick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		rank_row.add_child(pick)
	var apply_rank:=_button(rank_row,"设定境界",func(): execute("rank %d %d"%[rank_select.selected+1,stage_select.selected+1]),true)
	actions.append(apply_rank)
	apply_rank.tooltip_text="凡人会先开窍，获得未炼化月光蛊。设定后温养清零、真元补满。"
	var quick:=_row(shortcuts)
	_action(quick,"恢复身体","heal")
	_action(quick,"补元与体力","fill")
	_action(quick,"喂饱活蛊","feed")
	_action(quick,"温养满值","wall 100")
	shortcuts.add_child(HSeparator.new())
	_label(shortcuts,"战斗与时间",16,UIStyle.GOLD)
	var battle:=_row(shortcuts)
	guard_button=_button(battle,"受击保护",func(): execute("guard off" if commands.guard else "guard on"),true)
	actions.append(guard_button)
	guard_button.tooltip_text="抵挡直接伤害。已有伤势仍会恶化。"
	_action(battle,"受击 10","hurt 10")
	_action(battle,"清除冷却","cooldown")
	_action(battle,"清除临时兽","despawn")
	var rates:=_row(shortcuts)
	for rate in DevCommands.SPEEDS: rate_buttons[rate]=_action(rates,rate+"×","speed "+rate)
	var note:=_label(shortcuts,"进入沙盒前会保存当前角色。\n沙盒中可自由试验，返回角色选择后丢弃改动。",14,UIStyle.DIM)
	note.size_flags_vertical=Control.SIZE_EXPAND_FILL
	note.vertical_alignment=VERTICAL_ALIGNMENT_BOTTOM
	browser=VBoxContainer.new()
	browser.size_flags_vertical=Control.SIZE_EXPAND_FILL
	browser.add_theme_constant_override("separation",8)
	card.add_child(browser)
	search=LineEdit.new()
	search.placeholder_text="按中文名或 ID 筛选"
	search.clear_button_enabled=true
	search.text_changed.connect(_filter_items)
	search.text_submitted.connect(func(_text): results.grab_focus())
	browser.add_child(search)
	results=ItemList.new()
	results.size_flags_vertical=Control.SIZE_EXPAND_FILL
	results.add_theme_stylebox_override("panel",UIStyle.box(Color("0a1e22"),UIStyle.EDGE))
	results.add_theme_stylebox_override("selected",UIStyle.box(Color("255049"),UIStyle.JADE))
	results.add_theme_stylebox_override("selected_focus",UIStyle.box(Color("255049"),UIStyle.JADE))
	results.add_theme_color_override("font_color",UIStyle.INK)
	results.add_theme_font_size_override("font_size",15)
	results.add_theme_constant_override("v_separation",6)
	results.item_selected.connect(func(_i): _selection())
	browser.add_child(results)
	detail=_label(browser,"",14,UIStyle.DIM,true)
	var action_row:=_row(browser)
	amount=SpinBox.new()
	amount.min_value=1
	amount.max_value=Inventory.MAX_STACK*10
	amount.value=10
	amount.prefix="数量"
	amount.custom_minimum_size.x=116
	action_row.add_child(amount)
	apply_button=_button(action_row,"",_apply.bind(false),true)
	UIStyle.primary(apply_button)
	alternate=_button(action_row,"",_apply.bind(true),true)

func _tab(group: String) -> void:
	_group=group
	for key in tabs: UIStyle.current_tab(tabs[key],key==group)
	shortcuts.visible=group==""
	browser.visible=group!=""
	if group=="": return
	search.clear()
	amount.visible=group=="give"
	alternate.visible=group in ["gu","give"]
	alternate.text="未炼化入袋" if group=="gu" else "设为 1000 元石"
	apply_button.text={"give":"添加物品","gu":"已炼化入窍","goto":"前往此处","spawn":"生成一只","weather":"切换天气"}[group]
	_filter_items("")
	search.grab_focus()

func _filter_items(query: String) -> void:
	results.clear()
	for id in commands.catalog.match_ids(_group,query.strip_edges()):
		var data:Dictionary=commands.catalog.entries[_group][id]
		var index:=results.add_item(data.title+"    "+id)
		results.set_item_metadata(index,id)
		results.set_item_tooltip(index,data.name+"    "+id)
	if results.item_count>0:
		results.select(0)
		results.ensure_current_is_visible()
	_selection()

func _selected() -> String:
	var indices:=results.get_selected_items()
	return "" if indices.is_empty() else results.get_item_metadata(indices[0])

func _selection() -> void:
	var id:=_selected()
	apply_button.disabled=not commands.sandbox or id==""
	alternate.disabled=not commands.sandbox or (id=="" and _group=="gu")
	if id=="":
		detail.text="没有匹配项，请修改筛选条件。"
		return
	var info:=id
	match _group:
		"give": info+="   ·   持有 %d 份"%game.get_node("/root/Inv").get_item_count(id)
		"gu": info+="   ·   %s   ·   持有 %d 只"%[GameData.GU[id].dao,game.player.owned.count(id)]
		"goto":
			var target:Dictionary=commands.catalog.entries.goto[id]
			info+="   ·   格 %s"%TerrainLayers.cell_at(target.pos)
		"spawn": info+="   ·   地表野外，成年个体"
		"weather": info+="   ·   当前地域，自动可解除锁定" if id!="tsunami" else "   ·   仅东海行舟"
	detail.text="%d 项    ·    %s"%[results.item_count,info]
	detail.tooltip_text=detail.text

func _apply(other: bool) -> void:
	if _group=="give" and other:
		execute("stones 1000")
		return
	var id:=_selected()
	if id=="": return
	var line:=("capture" if other else _group)+" "+id
	if _group=="give":
		amount.apply()
		line+=" "+str(int(amount.value))
	execute(line)
