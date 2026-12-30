class_name InventoryUI
extends Control

enum Category {ALL,FOOD,MATERIAL,MEDICINE,GU}
var game: Node
var inventory: Inventory
var current_category := Category.ALL
var slots: Array = []
var slot_pictures: Array[TextureRect] = []
var slot_names: Array[Label] = []
var slot_counts: Array[Label] = []
var status_label: Label
var detail_name: Label
var portrait: TextureRect
var detail_info: RichTextLabel
var detail_use: Button
var detail_drop: Button
var drop_all: Button
var category_buttons: Dictionary = {}
var grid: GridContainer
var scroll: ScrollContainer
var detail_sell: Button
var selected_id := ""
var title_label: Label
var search: LineEdit
var clear_search: Button
var empty_label: Label
var feed_target: OptionButton
var feed_summary: Label
var _entries: Array = []
var _filtered_id := ""
var _selected_capture: Dictionary = {}
var _feed_id := ""
var _character_id := ""

func _ready() -> void:
	inventory = get_node_or_null("/root/Inv")
	var columns := HBoxContainer.new()
	UIStyle.fill(columns)
	columns.add_theme_constant_override("separation",16)
	add_child(columns)
	var left := UIStyle.card(columns,470)
	left.get_parent().size_flags_horizontal = SIZE_FILL
	var header:=HBoxContainer.new()
	header.add_theme_constant_override("separation",8)
	left.add_child(header)
	title_label=UIStyle.section("")
	header.add_child(title_label)
	search=LineEdit.new()
	search.placeholder_text="搜索物品或蛊虫名称"
	search.size_flags_horizontal=SIZE_EXPAND_FILL
	search.text_changed.connect(func(_text:String): _apply_filter())
	search.text_submitted.connect(func(_text:String):
		if selected_id.is_empty() and not _entries.is_empty(): _select_index(0)
		search.release_focus()
	)
	header.add_child(search)
	clear_search=UIStyle.button("清除",func():
		search.clear()
		_apply_filter()
	)
	header.add_child(clear_search)
	var filters := HBoxContainer.new()
	left.add_child(filters)
	for item in [["全部",Category.ALL],["药物",Category.MEDICINE],["蛊食",Category.FOOD],["材料",Category.MATERIAL],["外部蛊",Category.GU]]:
		var button := UIStyle.button(item[0],_on_category_changed.bind(item[1]))
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		filters.add_child(button)
		category_buttons[item[1]]=button
	scroll=ScrollContainer.new()
	scroll.follow_focus=true
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	empty_label=UIStyle.label("",16,UIStyle.DIM)
	empty_label.size_flags_vertical=SIZE_EXPAND_FILL
	empty_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	empty_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	left.add_child(empty_label)
	grid=GridContainer.new()
	grid.columns=7
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	scroll.add_child(grid)
	status_label=UIStyle.label("选择物品查看用途。",14,UIStyle.DIM)
	status_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	left.add_child(status_label)
	var right:=UIStyle.card(columns,290)
	var heading:=HBoxContainer.new()
	heading.add_theme_constant_override("separation",14)
	right.add_child(heading)
	portrait=GuArt.portrait(88)
	heading.add_child(portrait)
	detail_name=UIStyle.detail_title("物品详情")
	detail_name.size_flags_horizontal=SIZE_EXPAND_FILL
	detail_name.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	heading.add_child(detail_name)
	detail_info=UIStyle.rich(16)
	right.add_child(detail_info)
	feed_summary=UIStyle.label("",15,UIStyle.JADE)
	right.add_child(feed_summary)
	feed_target=OptionButton.new()
	feed_target.custom_minimum_size.y=38
	feed_target.add_theme_font_size_override("font_size",15)
	feed_target.get_popup().add_theme_color_override("font_disabled_color",Color("94a9a1"))
	feed_target.item_selected.connect(_select_feed_target)
	right.add_child(feed_target)
	detail_use=UIStyle.button("使用",_use_selected)
	UIStyle.primary(detail_use)
	detail_use.add_theme_color_override("font_disabled_color",UIStyle.DIM)
	right.add_child(detail_use)
	var drop_row:=HBoxContainer.new()
	right.add_child(drop_row)
	detail_drop=UIStyle.button("放下 1 份",_drop_selected)
	drop_all=UIStyle.button("放下整叠",_drop_selected.bind(true))
	for button in [detail_drop,drop_all]:
		button.size_flags_horizontal=SIZE_EXPAND_FILL
		button.tooltip_text="物品留在脚边，关闭背包后按 G 拾回。"
		drop_row.add_child(button)
	detail_sell=UIStyle.button("出售 1 份",func():
		game.sell_supply(selected_id)
		_set_status(game.last_action_message)
		refresh_inventory()
	)
	right.add_child(detail_sell)
	right.add_child(UIStyle.quiet_button("查看治疗目标与伤势 →",func(): game.open_journal("body")))
	if inventory:
		inventory.item_added.connect(func(_id,_amount): refresh_inventory())
		inventory.item_removed.connect(func(_id,_amount): refresh_inventory())
	visibility_changed.connect(_on_visibility_changed)
	refresh_inventory()

func _ensure_slots(count_needed: int) -> void:
	for i in range(slots.size(),count_needed):
		var slot := UIStyle.button("",_select_index.bind(i))
		slot.custom_minimum_size=Vector2(58,74)
		slot.add_theme_font_size_override("font_size",12)
		slot.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		grid.add_child(slot)
		slots.append(slot)
		var picture:=GuArt.portrait(0)
		picture.position=Vector2(7,4)
		picture.size=Vector2(44,44)
		slot.add_child(picture)
		slot_pictures.append(picture)
		var caption:=UIStyle.label("",12)
		caption.position=Vector2(3,50)
		caption.size=Vector2(52,20)
		caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		caption.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		slot.add_child(caption)
		slot_names.append(caption)
		var count:=UIStyle.label("",12,UIStyle.GOLD)
		count.position=Vector2(2,30)
		count.size=Vector2(52,18)
		count.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		count.add_theme_color_override("font_outline_color",Color("07100f"))
		count.add_theme_constant_override("outline_size",4)
		slot.add_child(count)
		slot_counts.append(count)

func _on_visibility_changed() -> void:
	if not is_visible_in_tree(): return
	if game!=null and _character_id!=game.character_id:
		_character_id=game.character_id
		current_category=Category.ALL
		search.clear()
		selected_id=""
		_filtered_id=""
		_feed_id=""
		_selected_capture={}
	_apply_filter()

func _on_category_changed(category: int) -> void:
	current_category=category
	_apply_filter()

func _apply_filter() -> void:
	status_label.text="选择物品查看用途。"
	scroll.scroll_vertical=0
	refresh_inventory()
	# 清除筛选后，原物品可能重新排到可视区之外。等网格完成布局再定位。
	for i in _entries.size():
		if _entries[i].id==selected_id:
			scroll.ensure_control_visible.call_deferred(slots[i])
			break

func refresh_inventory() -> void:
	if inventory == null or grid==null: return
	_entries.clear()
	var ids: Array=inventory.items.keys()
	ids.sort_custom(func(a,b): return inventory.get_item_name(a)<inventory.get_item_name(b))
	for id in ids:
		var medicine: bool=id=="bandage"
		if current_category==Category.GU: continue
		if current_category==Category.MEDICINE and not medicine: continue
		if current_category==Category.FOOD and not inventory.is_food(id): continue
		if current_category==Category.MATERIAL and (medicine or inventory.is_food(id)): continue
		_entries.append({"id":id,"name":inventory.get_item_name(id),"count":inventory.get_item_count(id)})
	if current_category in [Category.ALL,Category.GU] and game != null:
		for i in game.player.captured.size():
			var gu: Dictionary=game.player.captured[i]
			_entries.append({"id":"capture:%d"%i,"name":GameData.GU[gu.id].name,"count":1,"gu":gu.id,"capture":i})
	if game!=null and current_category in [Category.ALL,Category.GU]:
		for gu in game.get_node("/root/Gus").owned_gus:
			if gu.location=="bag": _entries.append({"id":"owned:"+gu.id,"name":gu.name+"（外）","count":1,"gu":gu.template_id})
	if game!=null and current_category==Category.ALL:
		_entries.push_front({"id":"currency","name":"元石","count":game.player.crystals})
	for key in category_buttons: UIStyle.selected(category_buttons[key],key==current_category)
	var total:=_entries.size()
	var query:=search.text.strip_edges()
	clear_search.disabled=search.text.is_empty()
	# 只有当前分类中仍存在的物品可在清除搜索后恢复。隐藏期间不能操作它。
	var wanted:=selected_id if not selected_id.is_empty() else _filtered_id
	if wanted.begins_with("capture:") and not _selected_capture.is_empty():
		# 未炼化蛊没有实例 ID。炼化移除前面的蛊时，原下标可能已经指向另一只。
		wanted=""
		for i in game.player.captured.size():
			if is_same(game.player.captured[i],_selected_capture):
				wanted="capture:%d"%i
				break
	_filtered_id=wanted if _entries.any(func(entry:Dictionary): return entry.id==wanted) else ""
	if not query.is_empty():
		_entries=_entries.filter(func(entry:Dictionary): return String(entry.name).containsn(query))
	selected_id=""
	if not _filtered_id.is_empty() and _entries.any(func(entry:Dictionary): return entry.id==_filtered_id):
		selected_id=_filtered_id
		_filtered_id=""
	if selected_id.is_empty():
		detail_info.scroll_to_line(0)
	title_label.text="行囊 · %d 项"%total if query.is_empty() else "行囊 · %d / %d 项"%[_entries.size(),total]
	empty_label.visible=_entries.is_empty()
	scroll.visible=not empty_label.visible
	empty_label.text="本分类暂无物品" if query.is_empty() else "没有匹配的物品\n请清除搜索或切换分类"
	# 默认五行都能放进可视区。超过五行时，只为实际物品滚动。
	var visible_slots:=maxi(grid.columns*5,total) if query.is_empty() else _entries.size()
	_ensure_slots(visible_slots)
	for i in slots.size():
		var slot: Button=slots[i]
		slot.icon=null
		slot.visible=i<visible_slots
		slot_pictures[i].texture=null
		slot_names[i].text=""
		slot_counts[i].text=""
		if i<_entries.size():
			var item: Dictionary=_entries[i]
			slot.text="%s\n× %d" % [String(item.name).left(4),int(item.count)]
			slot.tooltip_text="%s × %d" % [item.name,int(item.count)]
			if item.has("capture"):
				var index:int=item.capture
				slot.tooltip_text="%s · %d 转 · 未炼化 #%02d · 进度 %s\n%s"%[item.name,GameData.GU[item.gu].rank,index+1,_capture_progress(game.player.captured[index]),GuProgression.power(item.gu)]
			elif item.has("gu"):
				slot.tooltip_text=GuProgression.title(item.gu)+" · 已炼化\n"+GuProgression.power(item.gu)
			var picture:Texture2D=GuArt.texture(item.gu) if item.has("gu") else ItemArt.texture(item.id)
			if picture!=null:
				slot_pictures[i].texture=picture
				slot_names[i].text=String(item.name).get_slice("（",0).left(4)
				slot_counts[i].text="×%d" % int(item.count)
				if item.has("gu"): slot_counts[i].text="%d转" % int(GameData.GU[item.gu].rank)
				slot.text=""
			slot.disabled=false
			slot.self_modulate=Color.WHITE
			UIStyle.selected(slot,item.id==selected_id)
		else:
			slot.text=""
			UIStyle.selected(slot,false)
			slot.tooltip_text=""
			slot.disabled=true
			slot.self_modulate=Color(0.6,0.7,0.65,0.36)
	_update_detail()

func _refresh_feed_targets() -> void:
	var gus:GuManager=get_node("/root/Gus")
	var hunger:HungerSystem=get_node("/root/Hunger")
	var available:=0
	var preferred:=-1
	var previous:=-1
	for i in gus.owned_gus.size():
		var gu:=gus.owned_gus[i]
		if gu.preferred_food!=selected_id: continue
		var data:HungerSystem.GuHungerData=hunger.gu_data.get(gu.id)
		var state:String
		var can_feed:=false
		if gu.dead or (data!=null and data.dead): state="已死亡"
		elif data==null: state="口粮未知"
		elif data.current_hunger>=100: state="已饱腹"
		else:
			can_feed=true
			var percent:="<1%" if data.current_hunger<1 else "%d%%"%floori(data.current_hunger)
			state="断粮 · 濒危" if data.current_hunger<=0 else ("低粮 " if data.current_hunger<25 else "口粮 ")+percent
		var location:String={"aperture":"空窍","body":"掌心","bag":"外携"}[gu.location]
		var vital:=" · 本命" if game!=null and game.player.vital_gu_id==gu.id else ""
		var index:=feed_target.item_count
		# 与空窍页一致，编号按全部持有顺序显示，筛选不重排，结算只使用实例 ID。
		feed_target.add_item("%s #%02d%s · %s · %s"%[gu.name,i+1,vital,location,state])
		feed_target.set_item_metadata(index,gu.id)
		feed_target.set_item_disabled(index,not can_feed)
		if gu.id==_feed_id: previous=index
		if can_feed:
			available+=1
			if preferred<0 or gu==gus.active_gu: preferred=index
	feed_target.visible=feed_target.item_count>0
	feed_target.disabled=feed_target.item_count==0
	if feed_target.disabled:
		feed_summary.text="尚无以此为食的已炼化蛊"
		detail_use.text="暂无匹配蛊虫"
		detail_use.disabled=true
		return
	feed_summary.text="食性匹配 %d 只 · 可喂养 %d 只"%[feed_target.item_count,available]
	# 喂饱后保留这一只，避免连续点击把下一份误喂给另一只。
	feed_target.select(previous if previous>=0 else maxi(preferred,0))
	_update_feed_button()
	if detail_use.disabled and available>0: detail_use.text="请在上方另选一只可喂养的蛊"

func _update_feed_button() -> void:
	var index:=feed_target.selected
	_feed_id=String(feed_target.get_item_metadata(index))
	detail_use.disabled=feed_target.is_item_disabled(index) or not inventory.has_item(selected_id)
	detail_use.text="当前蛊虫无法喂养" if detail_use.disabled else "喂养选定蛊虫 · 消耗 1 份"

func _select_feed_target(index: int) -> void:
	if index<0 or index>=feed_target.item_count or feed_target.is_item_disabled(index): return
	feed_target.select(index)
	_update_feed_button()
	var gus:GuManager=get_node("/root/Gus")
	var gu:=gus.get_gu_by_id(_feed_id)
	if gu!=null:
		gus.set_active_gu(gu)
		if game: game.aperture_ui.selected_id=_feed_id

func _select_index(index: int) -> void:
	if index<0 or index>=_entries.size(): return
	selected_id=_entries[index].id
	_selected_capture=game.player.captured[int(selected_id.get_slice(":",1))] if selected_id.begins_with("capture:") else {}
	status_label.text=slots[index].tooltip_text.get_slice("\n",0)
	detail_info.scroll_to_line(0)
	refresh_inventory()

func _capture_progress(gu: Dictionary) -> String:
	var progress:=clampf(float(gu.get("progress",0)),0,100)
	# 未完成的末段不能四舍五入成已满。
	if progress>99.9 and progress<100: return ">99.9%"
	if progress>0 and progress<0.1: return "<0.1%"
	return "%.1f%%"%progress

func _show_capture(index: int) -> void:
	var p:Player=game.player
	var gu:Dictionary=p.captured[index]
	var data:Dictionary=GameData.GU[gu.id]
	# 与炼化列表、完成后创建的实例一致。旧档的 captured.rank 可能缺失或过期。
	var rank:=int(data.rank)
	var a:=p.aperture
	detail_name.text=data.name
	portrait.texture=GuArt.texture(gu.id)
	portrait.visible=true
	var lines:Array[String]=["[color=#ebcc90]外携 · 未炼化 #%02d · %d 转 · 炼化进度 %s[/color]"%[index+1,rank,_capture_progress(gu)]]
	if not a.is_open():
		lines.append("你是凡人，尚无真元。按 Q 在空窍页标记地下溶洞，到月兰花海旁按 E 引动希望蛊开窍。")
	else:
		# R 页负责注入真元。转数要求按实际催动入口判断，不能混作炼化门槛。
		var relation:="与你同转" if rank==a.rank else ("比你高 %d 转"%(rank-a.rank) if rank>a.rank else "比你低 %d 转"%(a.rank-rank))
		lines.append("当前境界 · %s　此蛊%s"%[a.realm(),relation])
		if rank>a.rank:
			lines.append("[color=#ebcc90]当前无法催动。按 J 温养、Q 冲关，催动至少需 %d 转。[/color]"%rank)
		elif data.skill.kind=="relic" and (rank!=a.rank or a.stage==3):
			lines.append("这只舍利蛊只供 %d 转未达巅峰时使用，当前不能服用。"%rank)
		elif gu.id=="jiu_chong" and (a.rank!=1 or a.stage==3):
			lines.append("酒虫只能精炼一转初、中、高阶的真元，当前无法精炼。")
		if a.total()<=0:
			if a.stone_reserve>0: lines.append("真元已空，已有元石余量。返回游戏等待回元。")
			elif p.crystals>0: lines.append("真元已空。可在炼化页吸收元石，再注入真元。")
			else: lines.append("真元、元石已用尽。返回游戏等待真元恢复。")
		else:
			lines.append("在炼化页选「注入真元」磨去意志。中断后进度会回退。")
	if p.vital_gu_id.is_empty():
		lines.append("由你选择先炼哪只，首次完成炼化的蛊才会成为本命。")
		if data.skill.kind=="relic" or data.skill.get("consumed",false):
			lines.append("[color=#ffa195]本命蛊不能主动消耗。想使用此蛊，请先炼化其他蛊。[/color]")
	else:
		lines.append("你已有本命蛊，炼化这只不会替换本命。")
	detail_info.text="\n".join(lines)+"\n\n"+GuProgression.detail(gu.id,a.stage,a.rank)
	detail_use.disabled=not a.is_open()
	detail_use.text="查看炼化列表 · 第 %d 只"%(index+1) if a.is_open() else "尚未开窍 · 按 Q 查看开窍指引"

func _update_detail() -> void:
	feed_target.clear()
	feed_target.visible=false
	feed_summary.visible=inventory.is_food(selected_id)
	var can_drop:=game!=null and Inventory.ordinary_item(selected_id) and inventory.has_item(selected_id)
	detail_drop.disabled=not can_drop
	drop_all.disabled=not can_drop or inventory.get_item_count(selected_id)<2
	portrait.texture=ItemArt.texture(selected_id)
	portrait.visible=portrait.texture!=null
	detail_sell.visible=game!=null and game.world.in_interior and SettlementData.can_sell(game.current_house_id,selected_id) and Inventory.SELL_PRICES.has(selected_id)
	detail_sell.text="售出 1 份 · %d 元石" % int(Inventory.SELL_PRICES.get(selected_id,0))
	detail_sell.disabled=not inventory.has_item(selected_id) or not game.service_available(game.current_house_id)
	if selected_id=="":
		detail_use.text="使用"
		detail_name.text="物品详情"
		detail_info.text="选中左侧物品，查看用途和可用操作。\n\n[color=#87ddc1]绷带[/color]　按 B 选择伤处，再用绷带包扎。\n\n[color=#87ddc1]蛊食[/color]　选中食物后，可查看哪些蛊虫能吃。\n\n[color=#87ddc1]蛊虫[/color]　体外携带的蛊在这里，按 Q 可查看体内的蛊。"
		if _entries.is_empty():
			detail_info.text="这一分类里暂时没有物品。可切换至「全部」查看行囊。" if search.text.strip_edges().is_empty() else "当前分类中没有匹配的物品。可缩短关键词或点击「清除」。"
		detail_use.disabled=true
		return
	if selected_id=="currency":
		detail_name.text="元石 · 随身钱袋"
		detail_info.text="持有 %d 块。用于交易，也可吸收其中的元气补充真元。元石是外物，不存放在普通空窍中。" % game.player.crystals
		var blocker:String=game.stone_absorption_blocker()
		detail_use.disabled=not blocker.is_empty()
		detail_use.text=blocker if detail_use.disabled else "吸收一块元石"
		return
	if selected_id.begins_with("owned:"):
		var gu: GuVirtual=game.get_node("/root/Gus").get_gu_by_id(selected_id.trim_prefix("owned:"))
		if gu==null or gu.location!="bag":
			selected_id=""
			_update_detail()
			return
		detail_name.text=gu.name
		portrait.texture=GuArt.texture(gu.template_id)
		portrait.visible=true
		detail_info.text="已炼化 · 外部携带\n收入空窍后可催动或参与合炼。\n\n"+GuProgression.detail(gu.template_id,game.player.aperture.stage,game.player.aperture.rank)
		detail_use.text="收入空窍"
		detail_use.disabled=gu.dead
		return
	if selected_id.begins_with("capture:"):
		var index:=int(selected_id.get_slice(":",1))
		if game==null or index<0 or index>=game.player.captured.size():
			selected_id=""
			_update_detail()
			return
		_show_capture(index)
		return
	detail_name.text=inventory.get_item_name(selected_id)
	detail_info.text=inventory.get_item_desc(selected_id)+"\n\n持有数量：%d" % inventory.get_item_count(selected_id)
	if inventory.is_food(selected_id):
		_refresh_feed_targets()
		return
	var medicine: bool=selected_id=="bandage"
	if medicine and game!=null:
		detail_info.text+="\n\n当前治疗目标：%s\n止住该处出血，恢复 12 点耐久。普通医者不能恢复毁损部位。" % game.player.body.parts[game.body_ui.selected_part].name
	detail_use.text="使用药物" if medicine else "材料无需直接使用"
	detail_use.disabled=not medicine or not inventory.has_item(selected_id)

func _use_selected() -> void:
	_use_item(selected_id)

func _use_item(item_id: String) -> void:
	if item_id=="currency":
		game.absorb_primeval_stone()
		_set_status(game.last_action_message)
		refresh_inventory()
		return
	if item_id.begins_with("owned:"):
		var id:=item_id.trim_prefix("owned:")
		var gu:GuVirtual=game.get_node("/root/Gus").get_gu_by_id(id)
		if gu==null or gu.location!="bag": return
		if not game.move_gu(id,"aperture"):
			_set_status(game.last_action_message)
			return
		_set_status("已将%s收入空窍。"%gu.name)
		selected_id=""
		refresh_inventory()
		return
	if item_id.begins_with("capture:"):
		# 先核对原记录，避免列表移位后误指同名蛊。此处只定位，不代替玩家注入真元。
		refresh_inventory()
		if item_id!=selected_id or not game.player.aperture.is_open(): return
		var index:=int(item_id.get_slice(":",1))
		game.journal.close()
		game.open_refine()
		if game.refine_layer.visible and index<game.refine_list.get_child_count():
			var row:Control=game.refine_list.get_child(index)
			game.refine_scroll.ensure_control_visible.call_deferred(row)
			var buttons:=row.find_children("*","Button",false,false)
			if buttons.size()==1 and not buttons[0].disabled: buttons[0].grab_focus.call_deferred()
		return
	if game!=null and item_id=="bandage":
		game.treat_part(game.body_ui.selected_part)
		_set_status(game.last_action_message)
	elif inventory.is_food(item_id):
		var target: String=String(feed_target.get_item_metadata(feed_target.selected)) if feed_target.selected>=0 else ""
		var name:=feed_target.text.get_slice(" · ",0)
		if target=="":
			_set_status("没有匹配的已炼化蛊，物品未消耗。")
		else:
			var result:=inventory.feed_and_save(game,item_id,target)
			if result.ok: _set_status("已喂养 %s，消耗 1 份。"%name)
			elif result.save_failed: _set_status("保存失败，喂养已撤回，蛊食未消耗。可重新喂养 %s。"%name)
			else: _set_status("喂养未成功，食性不匹配、已饱腹或已死亡；物品未消耗。")
	refresh_inventory()

func _drop_selected(whole_stack: bool = false) -> void:
	if game==null: return
	# 取走最后一份时，item_removed 会在保存结果返回前清空当前选择。
	var item_id:=selected_id
	var count:=inventory.get_item_count(item_id) if whole_stack else 1
	if not game.ground_drops.put_down(item_id,count) and inventory.has_item(item_id):
		selected_id=item_id
		refresh_inventory()
	_set_status(game.last_action_message)

func _set_status(message: String) -> void:
	status_label.text=message
