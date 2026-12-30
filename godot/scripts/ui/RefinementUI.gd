class_name RefinementUI
extends Control

var game: Node
var selected_recipe := "moon_glow"
var picture: TextureRect
var detail: RichTextLabel
var action: Button
var result_note: Label
var recipe_buttons: Dictionary={}
var selected_ids:Array[String]=[]
var material_rows:Array[Button]=[]
var choices:={}
var reset:Button
var confirm:Button
var summary:Label
var heading:Label
var cost:Label
var impact:Label
var material_list:VBoxContainer
var options:ScrollContainer
var option_list:VBoxContainer
var _editing:=-1
var _review:={}
var _shown_ids:Array[String]=[]
var _owner:=""

func _ready() -> void:
	var cols:=HBoxContainer.new()
	UIStyle.fill(cols)
	cols.add_theme_constant_override("separation",12)
	add_child(cols)
	var left:=UIStyle.card(cols,254)
	left.get_parent().size_flags_horizontal=SIZE_FILL
	left.add_child(UIStyle.section("合炼 · 一转 → 二转"))
	for id in GuProgression.RECIPES:
		var button:=UIStyle.button(GuProgression.title(id),select_recipe.bind(id))
		button.add_theme_font_size_override("font_size",13)
		button.custom_minimum_size.y=52
		GuArt.decorate(button,id,40)
		left.add_child(button)
		recipe_buttons[id]=button
	detail=UIStyle.rich(13)
	left.add_child(detail)
	left.add_child(UIStyle.quiet_button("查看空窍与修为 →",func(): game.open_journal("aperture")))
	var right:=UIStyle.card(cols,350)
	var header:=HBoxContainer.new()
	header.add_theme_constant_override("separation",14)
	right.add_child(header)
	picture=GuArt.portrait(72)
	header.add_child(picture)
	var info:=VBoxContainer.new()
	info.size_flags_horizontal=SIZE_EXPAND_FILL
	header.add_child(info)
	heading=UIStyle.detail_title("")
	info.add_child(heading)
	summary=UIStyle.label("",14)
	summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	info.add_child(summary)
	cost=UIStyle.label("",14,UIStyle.JADE)
	info.add_child(cost)
	var controls:=HBoxContainer.new()
	right.add_child(controls)
	var caption:=UIStyle.label("",14,UIStyle.GOLD)
	caption.name="Caption"
	caption.size_flags_horizontal=SIZE_EXPAND_FILL
	controls.add_child(caption)
	reset=UIStyle.button("恢复默认",_reset)
	reset.custom_minimum_size.x=112
	controls.add_child(reset)
	material_list=VBoxContainer.new()
	material_list.size_flags_vertical=SIZE_EXPAND_FILL
	material_list.add_theme_constant_override("separation",6)
	right.add_child(material_list)
	for i in 3:
		var row:=UIStyle.button("",_pick.bind(i))
		row.custom_minimum_size.y=46
		row.alignment=HORIZONTAL_ALIGNMENT_LEFT
		row.clip_text=true
		material_list.add_child(row)
		material_rows.append(row)
	options=ScrollContainer.new()
	options.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	options.size_flags_vertical=SIZE_EXPAND_FILL
	options.theme=UIStyle.field_theme()
	right.add_child(options)
	option_list=VBoxContainer.new()
	option_list.size_flags_horizontal=SIZE_EXPAND_FILL
	options.add_child(option_list)
	impact=UIStyle.label("",14,UIStyle.GOLD)
	impact.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	right.add_child(impact)
	result_note=UIStyle.label("",13,UIStyle.JADE)
	result_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	right.add_child(result_note)
	var buttons:=HBoxContainer.new()
	right.add_child(buttons)
	confirm=UIStyle.button("确认消耗所选材料",_commit)
	confirm.size_flags_horizontal=SIZE_EXPAND_FILL
	confirm.theme_type_variation="DangerButton"
	buttons.add_child(confirm)
	action=UIStyle.button("合炼",_fuse)
	action.size_flags_horizontal=SIZE_EXPAND_FILL
	buttons.add_child(action)
	visibility_changed.connect(_on_visibility_changed)

func _on_visibility_changed() -> void:
	if is_visible_in_tree(): return
	selected_ids.clear()
	_review.clear()
	_editing=-1
	result_note.text=""

func select_recipe(id: String) -> void:
	selected_recipe=id
	selected_ids.clear()
	_reset()

func _reset() -> void:
	if _editing<0: selected_ids.clear()
	_editing=-1
	result_note.text=""
	refresh()

func _pick(index: int) -> void:
	_editing=index
	result_note.text=""
	refresh()
	options.scroll_vertical=0

func _choose(id: String) -> void:
	if _editing<0 or selected_ids.has(id): return
	selected_ids[_editing]=id
	_editing=-1
	refresh()

func _identity(gu: GuVirtual, number: int) -> String:
	var p:Player=game.player
	var hunger:HungerSystem=game.get_node("/root/Hunger")
	var value:=hunger.get_hunger(gu.id)
	var food:="饱腹 %d%%"%floori(value) if value>=1 else ("饱腹 <1%" if value>0 else "断粮")
	var text:="%s #%02d   ·   %s   ·   %s"%[gu.name,number,ApertureUI.LOCATIONS[gu.location],food]
	if p.vital_gu_id==gu.id: text+="   ·   本命"
	var slot:=p.skill_slots.find(gu.id)
	if slot>=0: text+="   ·   快捷位 %d"%(slot+1)
	return text

func _show_options(pool: Dictionary, numbers: Dictionary, tid: String) -> void:
	for id in pool:
		var gu:GuVirtual=pool[id]
		if gu.template_id!=tid: continue
		var used:=selected_ids.find(id)
		var state:="换用此蛊" if used<0 else ("当前所选" if used==_editing else "材料 %d 已选"%(used+1))
		var row:=UIStyle.button(_identity(gu,numbers[id])+"     "+state,_choose.bind(id))
		row.alignment=HORIZONTAL_ALIGNMENT_LEFT
		row.custom_minimum_size.y=42
		row.clip_text=true
		row.disabled=used>=0
		row.tooltip_text=id
		GuArt.decorate(row,tid,30)
		option_list.add_child(row)
		choices[id]=row

func _impact_text(carry: Dictionary) -> String:
	var parts:=PackedStringArray()
	if carry.vital: parts.append("继承本命")
	if not carry.slots.is_empty():
		parts.append("继承快捷位 %d"%(carry.slots[0]+1))
		var cleared:=PackedStringArray()
		for i in range(1,carry.slots.size()): cleared.append(str(carry.slots[i]+1))
		if not cleared.is_empty(): parts.append("清空快捷位 "+"、".join(cleared))
	parts.append("饱腹 %d%%"%floori(carry.fullness) if carry.fullness>=1 or carry.fullness==0 else "饱腹 <1%")
	if carry.starving>0: parts.append("已断粮 %d 秒"%ceili(carry.starving))
	return "成功后   ·   "+"   ·   ".join(parts)

func _fuse() -> void:
	if not _review.is_empty():
		result_note.text=""
		refresh()
		return
	var inputs:=GuRefinement.materials(game,selected_recipe,_shown_ids)
	if not inputs.is_empty():
		var carry:=GuRefinement.inheritance(game,inputs)
		if carry.vital or not carry.slots.is_empty():
			_review=carry
			confirm.show()
			UIStyle.primary(action,false)
			action.text="取消"
			result_note.text="所选材料含本命或已绑定的蛊，请核对上方继承与清空的快捷位。"
			return
	_commit()

func _commit() -> void:
	var inputs:=GuRefinement.materials(game,selected_recipe,_shown_ids)
	var carry:=GuRefinement.inheritance(game,inputs)
	if _owner!=game.character_id or _shown_ids!=selected_ids or inputs.is_empty() or (not _review.is_empty() and _review!=carry) or (_review.is_empty() and (carry.vital or not carry.slots.is_empty())):
		result_note.text="所选材料或绑定已变化，未扣费。请重新核对。"
	else:
		if GuRefinement.fuse(game,selected_recipe,_shown_ids): selected_ids.clear()
		result_note.text=game.last_action_message
	refresh()

func refresh() -> void:
	if detail==null: return
	_review.clear()
	confirm.hide()
	if _owner!=game.character_id:
		_owner=game.character_id
		selected_ids.clear()
		_editing=-1
		result_note.text=""
	var id:=selected_recipe
	var r:Dictionary=GuProgression.RECIPES[id]
	var p:Player=game.player
	picture.texture=GuArt.texture(id)
	for key in recipe_buttons: UIStyle.selected(recipe_buttons[key],key==id)
	heading.text=GuProgression.title(id)
	summary.text=r.change
	cost.text="元石 %d / 持有 %d     真元 %s 点     成功率 %.0f%%"%[r.stones,p.crystals,GameData.essence_cost_text(p.aperture.cost_at_stage(r.essence)),float(r.chance)*100]
	detail.text="[color=#d8bc7c]蛊方出处 · %s[/color]\n%s\n\n费用、成功率与威力数值为游戏模拟。失败保留材料，未模拟毁蛊或本命反噬。"%[r.source,GuProgression.rarity_note(id)]
	if id=="white_jade": detail.text+="白玉采用双蛊方，未加入雪獠牙改良方。"
	var required:=GuRefinement.requirements(id)
	var pool:=GuRefinement.available(game,id)
	if selected_ids.is_empty(): selected_ids=GuRefinement.defaults(id,pool)
	_shown_ids=selected_ids.duplicate()
	var numbers:={}
	var gus:GuManager=game.get_node("/root/Gus")
	for i in gus.owned_gus.size(): numbers[gus.owned_gus[i].id]=i+1
	var editing:=_editing>=0
	material_list.visible=not editing
	options.visible=editing
	reset.text="返回材料" if editing else "恢复默认"
	var caption:Label=reset.get_parent().get_node("Caption")
	caption.text="替换材料 %d   ·   选择一只%s"%[_editing+1,GameData.GU[required[_editing]].name] if editing else "将消耗的材料   ·   编号与空窍页一致"
	for child in option_list.get_children():
		option_list.remove_child(child)
		child.queue_free()
	choices.clear()
	if editing: _show_options(pool,numbers,required[_editing])
	for i in material_rows.size():
		var row:=material_rows[i]
		row.visible=i<required.size()
		if not row.visible: continue
		var tid:=required[i]
		var gu:GuVirtual=pool.get(selected_ids[i])
		var spare:=false
		for key in pool:
			if pool[key].template_id==tid and not selected_ids.has(key):
				spare=true
				break
		GuArt.decorate(row,tid,34)
		row.disabled=not spare
		row.add_theme_color_override("font_disabled_color",UIStyle.INK if gu!=null else UIStyle.RED)
		var text:="%s   ·   缺少可用材料"%GameData.GU[tid].name
		if gu!=null: text=_identity(gu,numbers[gu.id])
		elif not selected_ids[i].is_empty(): text="%s   ·   原选择已失效"%GameData.GU[tid].name
		row.text="%d    %s%s"%[i+1,text,"      换一只  ›" if spare else ""]
		row.tooltip_text=selected_ids[i]
		UIStyle.selected(row,gu!=null and (p.vital_gu_id==gu.id or p.skill_slots.has(gu.id)))
	var inputs:=GuRefinement.materials(game,id,selected_ids)
	impact.text="仅可选已炼化、存活且有供养记录的蛊。背包中的蛊请先收入空窍。" if inputs.is_empty() else _impact_text(GuRefinement.inheritance(game,inputs))
	if editing: impact.text="已占用的蛊不可重复选择。返回材料可保留原选择。"
	if result_note.text.is_empty(): result_note.text="失败仍消耗元石和真元，保留全部材料蛊。"
	var reason:=GuRefinement.blocker(game,id,selected_ids)
	action.visible=not editing
	action.disabled=reason!=""
	UIStyle.primary(action)
	action.text=reason if reason!="" else "尝试合炼 · %d 元石"%r.stones
	action.tooltip_text=reason
