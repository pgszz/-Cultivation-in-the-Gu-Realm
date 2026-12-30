class_name StartScreen
extends Control

var game: Node
var start_button: Button
var settings_button: Button
var create_button: Button
var delete_button: Button
var note: Label
var selected_id := ""
var cards: VBoxContainer
var card_buttons := {}
var detail: Label
var identity: Label
var portrait: PaintedPortrait
var sketch: PaintedPortrait
var guise:=PortraitArt.DEFAULT
var choices:Dictionary={}
var form_title:Label
var outfit_title:Label
var walking:CharacterPreview
var new_overlay: Control
var delete_overlay: Control
var name_input: LineEdit
var create_confirm: Button
var create_cancel: Button
var name_error: Label
var delete_confirm: Button
var delete_cancel: Button
var delete_text: Label
var delete_target := ""

var roster_scroll: ScrollContainer
var overview: VBoxContainer
var list_title: Label
var community: Label
var loading:=CharacterLoading.new()

func _ready() -> void:
	UIStyle.fill(self)
	var landscape:=TextureRect.new()
	landscape.texture=preload("res://assets/ui/moon_valley.png")
	landscape.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	landscape.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	UIStyle.fill(landscape)
	add_child(landscape)
	var veil:=TextureRect.new()
	var fade:=GradientTexture2D.new()
	fade.gradient=Gradient.new()
	fade.gradient.offsets=PackedFloat32Array([0.0,0.32,0.58,1.0])
	fade.gradient.colors=PackedColorArray([Color("061416b5"),Color("0614169c"),Color("06141603"),Color("06141612")])
	veil.texture=fade
	veil.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	UIStyle.fill(veil)
	add_child(veil)
	var root:=VBoxContainer.new()
	root.set_anchors_preset(PRESET_CENTER_LEFT)
	root.offset_left=58
	root.offset_right=458
	root.offset_top=-308
	root.offset_bottom=308
	root.add_theme_constant_override("separation",14)
	add_child(root)
	var title:=UIStyle.title(ProjectSettings.get_setting("application/config/name"),68,Color("ffe7b7"))
	title.add_theme_constant_override("shadow_offset_y",3)
	root.add_child(title)
	var heading:=HBoxContainer.new()
	heading.add_theme_constant_override("separation",14)
	root.add_child(heading)
	list_title=UIStyle.label("选择角色",18,UIStyle.GOLD)
	heading.add_child(list_title)
	var rule:=ColorRect.new()
	rule.color=Color("b99c6588")
	rule.size_flags_horizontal=SIZE_EXPAND_FILL
	rule.size_flags_vertical=SIZE_SHRINK_CENTER
	rule.custom_minimum_size.y=1
	heading.add_child(rule)
	roster_scroll=ScrollContainer.new()
	roster_scroll.size_flags_vertical=SIZE_EXPAND_FILL
	roster_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	roster_scroll.follow_focus=true
	root.add_child(roster_scroll)
	cards=VBoxContainer.new()
	cards.size_flags_horizontal=SIZE_EXPAND_FILL
	cards.add_theme_constant_override("separation",9)
	roster_scroll.add_child(cards)
	settings_button=UIStyle.button("设置  ·  画面与声音",game.open_settings)
	add_child(settings_button)
	settings_button.set_anchors_preset(PRESET_TOP_RIGHT)
	settings_button.offset_left=-188
	settings_button.offset_right=-32
	settings_button.offset_top=28
	settings_button.offset_bottom=68
	overview=VBoxContainer.new()
	add_child(overview)
	overview.anchor_left=0.71
	overview.anchor_right=0.71
	overview.anchor_top=0.5
	overview.anchor_bottom=0.5
	overview.offset_left=-170
	overview.offset_right=170
	overview.offset_top=-280
	overview.offset_bottom=304
	portrait=PaintedPortrait.new()
	portrait.highlight=true
	portrait.fade=0.14
	portrait.size_flags_vertical=SIZE_EXPAND_FILL
	portrait.custom_minimum_size.y=100
	overview.add_child(portrait)
	var summary_panel:=PanelContainer.new()
	summary_panel.add_theme_stylebox_override("panel",UIStyle.box(Color("0b1d20eb"),Color("a28b5d"),6))
	overview.add_child(summary_panel)
	var right:=VBoxContainer.new()
	summary_panel.add_child(right)
	identity=UIStyle.label("",22,UIStyle.GOLD)
	identity.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	identity.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(identity)
	detail=UIStyle.label("",15)
	detail.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	right.add_child(detail)
	note=UIStyle.label("每个角色独立存档。角色陨落后无法复活。",15,UIStyle.DIM)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.y=44
	root.add_child(note)
	start_button=UIStyle.button("开始游戏  →",_enter)
	UIStyle.primary(start_button)
	start_button.custom_minimum_size.y=52
	start_button.add_theme_font_size_override("font_size",19)
	root.add_child(start_button)
	var actions:=HBoxContainer.new()
	actions.add_theme_constant_override("separation",10)
	root.add_child(actions)
	create_button=UIStyle.button("＋ 新建角色",open_create)
	delete_button=UIStyle.button("删除角色",open_delete)
	delete_button.theme_type_variation="DangerButton"
	for button in [create_button,delete_button]:
		button.size_flags_horizontal=SIZE_EXPAND_FILL
		button.custom_minimum_size.y=42
		actions.add_child(button)
	community=UIStyle.label("QQ 交流群：568395119",17,UIStyle.GOLD)
	community.add_theme_color_override("font_shadow_color",Color("061416e0"))
	community.add_theme_constant_override("shadow_offset_y",2)
	add_child(community)
	community.set_anchors_preset(PRESET_BOTTOM_LEFT)
	community.offset_left=58
	community.offset_top=-40
	community.offset_right=458
	community.offset_bottom=-14
	_build_dialogs()
	add_child(loading)
	selected_id=game.character_saves.last_selection()
	refresh()
	if not game.character_saves.last_error.is_empty(): note.text=game.character_saves.last_error

func _dialog(width:float=500) -> Control:
	var overlay:=Control.new()
	UIStyle.fill(overlay)
	add_child(overlay)
	var shade:=ColorRect.new()
	shade.color=Color(0,0,0,0.78)
	UIStyle.fill(shade)
	overlay.add_child(shade)
	var center:=CenterContainer.new()
	UIStyle.fill(center)
	overlay.add_child(center)
	var box:=UIStyle.card(center,width)
	box.get_parent().add_theme_stylebox_override("panel",UIStyle.surface())
	box.add_theme_constant_override("separation",14)
	overlay.set_meta("content",box)
	overlay.hide()
	return overlay

func _build_dialogs() -> void:
	new_overlay=_dialog(960)
	var frame:VBoxContainer=new_overlay.get_meta("content")
	var sides:=HBoxContainer.new()
	sides.add_theme_constant_override("separation",28)
	frame.add_child(sides)
	sketch=PaintedPortrait.new()
	sketch.highlight=true
	sketch.fade=0.30
	sketch.custom_minimum_size=Vector2(358,534)
	sides.add_child(sketch)
	var caption:=VBoxContainer.new()
	caption.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	caption.offset_left=24
	caption.offset_top=-98
	caption.offset_right=-14
	caption.offset_bottom=-22
	sketch.add_child(caption)
	form_title=UIStyle.title("",36,Color("ffdfa6"))
	caption.add_child(form_title)
	outfit_title=UIStyle.label("",16,Color("e3ebd7"))
	caption.add_child(outfit_title)
	var box:=VBoxContainer.new()
	box.alignment=BoxContainer.ALIGNMENT_CENTER
	box.size_flags_horizontal=SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation",12)
	sides.add_child(box)
	var heading:=HBoxContainer.new()
	box.add_child(heading)
	var title:=UIStyle.title("新建角色",34)
	title.size_flags_horizontal=SIZE_EXPAND_FILL
	heading.add_child(title)
	var shuffle:=UIStyle.quiet_button("随选形貌",func(): choose_guise(PortraitArt.KEYS[(PortraitArt.KEYS.find(guise)+randi_range(1,PortraitArt.KEYS.size()-1))%PortraitArt.KEYS.size()]))
	shuffle.focus_mode=FOCUS_NONE
	heading.add_child(shuffle)
	box.add_child(UIStyle.label("点击或 Alt + 方向键挑选形貌。外观不影响资质与装备。",15,UIStyle.DIM))
	var grid:=GridContainer.new()
	grid.columns=6
	for setting in ["h_separation","v_separation"]: grid.add_theme_constant_override(setting,10)
	box.add_child(grid)
	for key in PortraitArt.KEYS:
		var button:=UIStyle.button("",choose_guise.bind(key))
		button.focus_mode=FOCUS_NONE
		button.custom_minimum_size=Vector2(80,89)
		button.size_flags_horizontal=SIZE_EXPAND_FILL
		button.tooltip_text=PortraitArt.HERO[key][0]+" · "+PortraitArt.HERO[key][1]
		grid.add_child(button)
		var thumb:=PaintedPortrait.new()
		thumb.texture=PortraitArt.hero(key)
		thumb.close_up=true
		button.add_child(thumb)
		UIStyle.fill(thumb)
		button.mouse_entered.connect(func(): thumb.modulate=Color(1.14,1.12,1.04))
		button.mouse_exited.connect(func(): thumb.modulate=Color.WHITE)
		choices[key]=thumb
	box.add_child(HSeparator.new())
	var identity_row:=HBoxContainer.new()
	box.add_child(identity_row)
	var identity_col:=VBoxContainer.new()
	identity_col.size_flags_horizontal=SIZE_EXPAND_FILL
	identity_col.alignment=BoxContainer.ALIGNMENT_CENTER
	identity_col.add_theme_constant_override("separation",9)
	identity_row.add_child(identity_col)
	identity_col.add_child(UIStyle.label("角色名（1–16 字）",16,UIStyle.GOLD))
	walking=CharacterPreview.new()
	walking.custom_minimum_size=Vector2(98,96)
	identity_row.add_child(walking)
	name_input=LineEdit.new()
	name_input.max_length=16
	name_input.placeholder_text="为这位尚未开窍的凡人起名"
	name_input.custom_minimum_size.y=42
	name_input.text_submitted.connect(func(_text: String): _create())
	identity_col.add_child(name_input)
	box.add_child(UIStyle.label("凡人开局，随机生于南疆。资质在丁至甲等之间随机。",15,UIStyle.DIM))
	box.add_child(UIStyle.label("每个角色独立存档，死亡后永久陨落。",16,UIStyle.RED))
	name_error=UIStyle.label("",14,UIStyle.RED)
	name_error.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	name_error.custom_minimum_size.x=460
	box.add_child(name_error)
	create_confirm=UIStyle.button("创建角色",_create)
	UIStyle.primary(create_confirm)
	var actions:=HBoxContainer.new()
	box.add_child(actions)
	create_confirm.custom_minimum_size=Vector2(338,46)
	actions.add_child(create_confirm)
	create_cancel=UIStyle.quiet_button("取消",func(): new_overlay.hide(); create_button.grab_focus())
	create_cancel.size_flags_horizontal=SIZE_EXPAND_FILL
	actions.add_child(create_cancel)
	UIStyle.focus_loop(name_input,create_cancel)
	delete_overlay=_dialog()
	box=delete_overlay.get_meta("content")
	box.add_child(UIStyle.title("删除角色存档",28,UIStyle.RED))
	delete_text=UIStyle.label("",16)
	delete_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	delete_text.custom_minimum_size=Vector2(460,100)
	box.add_child(delete_text)
	delete_cancel=UIStyle.button("取消 · 保留角色",func(): delete_overlay.hide(); delete_button.grab_focus())
	box.add_child(delete_cancel)
	delete_confirm=UIStyle.button("永久删除此角色",_delete)
	delete_confirm.theme_type_variation="DangerButton"
	box.add_child(delete_confirm)
	UIStyle.focus_loop(delete_cancel,delete_confirm)

func choose_guise(key:String) -> void:
	guise=PortraitArt.safe(key)
	sketch.texture=PortraitArt.hero(guise)
	form_title.text=PortraitArt.HERO[guise][0]
	outfit_title.text=PortraitArt.HERO[guise][1]
	walking.likeness=guise
	for item in choices: choices[item].selected=item==guise
	name_input.grab_focus()

func refresh() -> void:
	_render_entries(game.character_saves.entries())

func _render_entries(entries:Array[Dictionary]) -> void:
	for child in cards.get_children():
		cards.remove_child(child)
		child.queue_free()
	card_buttons.clear()
	var selected:Dictionary={}
	for entry in entries:
		if entry.id==selected_id: selected=entry
	if selected.is_empty() and not entries.is_empty():
		selected=entries[0]
		selected_id=selected.id
	overview.visible=not entries.is_empty()
	list_title.text="选择角色  ·  %d"%entries.size() if overview.visible else "初入蛊道"
	roster_scroll.visible=overview.visible
	start_button.visible=overview.visible
	delete_button.visible=overview.visible
	UIStyle.primary(create_button,entries.is_empty())
	create_button.custom_minimum_size.y=52 if entries.is_empty() else 42
	create_button.add_theme_font_size_override("font_size",18 if entries.is_empty() else 14)
	if entries.is_empty():
		selected_id=""
		note.text="你将在南疆的随机地点醒来。\n按 Q 或 M 寻找地下花海中的希望蛊。\n每个角色独立存档，陨落后无法复活。"
	for entry in entries:
		var state: String={"alive":"可继续","dead":"已陨落 · 永久作废","corrupt":"存档损坏 · 无法读取","deleting":"删除未完成 · 可重试"}[entry.status]
		var button:=UIStyle.button("%s  %s\n%s · 游历 %d 分钟"%["◆" if entry.id==selected_id else "◇",entry.name,state,int(entry.play_time/60)],select_character.bind(entry.id))
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		button.texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		button.icon=PortraitArt.face(PortraitArt.hero(entry.likeness))
		button.add_theme_constant_override("icon_max_width",54)
		button.add_theme_constant_override("h_separation",14)
		button.custom_minimum_size.y=72
		button.clip_text=true
		button.tooltip_text=entry.name
		button.add_theme_font_size_override("font_size",16)
		if entry.id==selected_id: UIStyle.selected(button,true)
		if entry.status!="alive": button.add_theme_color_override("font_color",UIStyle.RED)
		cards.add_child(button)
		card_buttons[entry.id]=button
	delete_button.disabled=selected.is_empty()
	start_button.disabled=selected.is_empty() or selected.get("status","")!="alive"
	identity.text=str(selected.get("name","尚无角色"))
	identity.tooltip_text=identity.text
	if not selected.is_empty():
		note.text="每个角色独立存档。角色陨落后无法复活。" if selected.status=="alive" else "该角色无法进入游戏。可选择其他角色或新建角色。"
		_reveal_selection.call_deferred()
	portrait.texture=PortraitArt.hero(selected.get("likeness",PortraitArt.DEFAULT))
	portrait.modulate=Color("777b79") if selected.get("status","")=="dead" else Color.WHITE
	if selected.is_empty(): detail.text="新建凡人角色，在南疆的探索点随机出生。\n借希望蛊开窍后，方可温养空窍、炼化用蛊。"
	elif selected.status=="dead": detail.text="此人已陨落。\n"+selected.death_reason+"\n可保留这段记录，也可删除此角色。"
	elif selected.status!="alive": detail.text="此存档无法继续读取。\n可删除后重新创建角色。"
	else:
		var stages:=["初阶","中阶","高阶","巅峰"]
		var realm:="凡人 · 资质未觉醒" if selected.rank==0 or selected.fresh else "%d 转 · %s"%[selected.rank,stages[clampi(selected.stage,0,3)]]
		detail.text="%s\n%s\nWASD 移动 · E 交互 · Esc 暂停 / 返回"%[realm,"前往地下溶洞花海，借希望蛊开窍" if selected.fresh else "最近保存："+selected.updated_at.replace("T"," ")]

func _reveal_selection() -> void:
	# 同帧再次刷新会替换角色卡，滚动时只取仍在列表中的按钮。
	var card: Button=card_buttons.get(selected_id)
	if is_instance_valid(card) and roster_scroll.is_ancestor_of(card):
		roster_scroll.ensure_control_visible(card)

func select_character(id: String) -> void:
	if loading.visible: return
	selected_id=id
	game.character_saves.remember_selection(id)
	refresh()

func open_create() -> void:
	if loading.visible: return
	name_input.text=""
	name_error.hide()
	new_overlay.show()
	choose_guise(PortraitArt.DEFAULT)

func _create() -> void:
	if loading.visible or not new_overlay.visible: return
	var repo:=CharacterSaves.new(game.character_saves.directory)
	var title:=name_input.text
	loading.begin("新建角色","正在保存角色")
	var id:String=await loading.perform(repo.create_character.bind(title,guise))
	game.character_saves.last_error=repo.last_error
	if id.is_empty():
		name_error.text=repo.last_error
		name_error.show()
		await loading.finish()
		name_input.grab_focus()
		return
	new_overlay.hide()
	selected_id=id
	_render_entries(await loading.perform(repo.entries))
	note.text="角色已创建。点击「开始游戏」踏上修行之路。\n角色陨落后无法复活。"
	await loading.finish()
	start_button.grab_focus()

func _enter() -> void:
	if loading.visible or game.started or start_button.disabled or selected_id.is_empty(): return
	if new_overlay.visible or delete_overlay.visible: return
	var id:=selected_id
	var repo:=CharacterSaves.new(game.character_saves.directory)
	loading.begin("进入南疆","正在读取「%s」的存档"%identity.text)
	var data:Dictionary=await loading.perform(repo.load_character.bind(id))
	game.character_saves.last_error=repo.last_error
	if data.is_empty():
		_render_entries(await loading.perform(repo.entries))
		note.text=repo.last_error
		await loading.finish()
		if start_button.disabled: create_button.grab_focus()
		else: start_button.grab_focus()
		return
	await game.enter_character(id,data)

func open_delete() -> void:
	if loading.visible or selected_id.is_empty(): return
	delete_target=selected_id
	delete_text.text="确定删除「%s」？\n\n该角色的背包、蛊虫和世界进度将永久删除。\n其他角色不受影响。"%identity.text
	delete_overlay.show()
	delete_cancel.grab_focus()

func _delete() -> void:
	if loading.visible or not delete_overlay.visible or delete_target.is_empty() or delete_target!=selected_id: return
	var repo:=CharacterSaves.new(game.character_saves.directory)
	loading.begin("删除角色","正在删除「%s」的存档"%identity.text)
	var removed:bool=await loading.perform(repo.delete_character.bind(delete_target))
	game.character_saves.last_error=repo.last_error
	if not removed:
		_render_entries(await loading.perform(repo.entries))
		delete_text.text=repo.last_error+"\n可重试删除「%s」，或取消返回角色列表。"%identity.text
		await loading.finish()
		delete_cancel.grab_focus()
		return
	delete_overlay.hide()
	selected_id=""
	delete_target=""
	_render_entries(await loading.perform(repo.entries))
	game.character_saves.remember_selection(selected_id)
	if not selected_id.is_empty(): note.text="角色存档已删除。可选择其他角色继续游历。"
	await loading.finish()
	create_button.grab_focus()

func _input(event: InputEvent) -> void:
	if loading.visible:
		get_viewport().set_input_as_handled()
		return
	if not is_visible_in_tree() or game.settings_ui.visible: return
	if not event is InputEventKey or not event.pressed or event.echo: return
	if new_overlay.visible and event.alt_pressed and event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
		var step:int={KEY_LEFT:-1,KEY_RIGHT:1,KEY_UP:-6,KEY_DOWN:6}[event.keycode]
		choose_guise(PortraitArt.KEYS[posmod(PortraitArt.KEYS.find(guise)+step,PortraitArt.KEYS.size())])
		get_viewport().set_input_as_handled()
		return
	if event.keycode==KEY_ESCAPE:
		if new_overlay.visible:
			new_overlay.hide()
			create_button.grab_focus()
		elif delete_overlay.visible:
			delete_overlay.hide()
			delete_button.grab_focus()
		else: return
		get_viewport().set_input_as_handled()
