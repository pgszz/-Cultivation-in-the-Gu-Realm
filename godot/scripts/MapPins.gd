class_name MapPins
extends VBoxContainer

# 只记录地表固定位置。图钉不持有地点、人物或导航状态。
signal changed
signal picked(pin: Dictionary)
const LIMIT := 24
const NAME_LENGTH := 10
var game: Node
var entries:Array[Dictionary]=[]
var name_input: LineEdit
var save_button: Button
var hint: Label
var rows: VBoxContainer
var scroll: ScrollContainer
var rename_input: LineEdit

func _ready() -> void:
	size_flags_vertical=SIZE_EXPAND_FILL
	set_process_input(false)
	visibility_changed.connect(func():
		if not is_visible_in_tree() and rename_input!=null: refresh()
	)
	var editor:=HBoxContainer.new()
	add_child(editor)
	name_input=LineEdit.new()
	name_input.size_flags_horizontal=SIZE_EXPAND_FILL
	name_input.placeholder_text="图钉名（可选）"
	name_input.max_length=NAME_LENGTH
	name_input.clear_button_enabled=true
	name_input.text_submitted.connect(func(_text:String): _store())
	editor.add_child(name_input)
	save_button=UIStyle.button("保存标点",_store)
	editor.add_child(save_button)
	hint=UIStyle.label("",14,UIStyle.DIM)
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	add_child(hint)
	scroll=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=SIZE_EXPAND_FILL
	scroll.follow_focus=true
	add_child(scroll)
	rows=VBoxContainer.new()
	rows.size_flags_horizontal=SIZE_EXPAND_FILL
	scroll.add_child(rows)

func _known(pos: Vector2) -> bool:
	return pos.is_finite() and pos!=Vector2.ZERO and game.fog.discovered_on(pos,0)

func _contains_cell(pos: Vector2) -> bool:
	var cell:=TerrainLayers.cell_at(pos)
	return entries.any(func(pin): return TerrainLayers.cell_at(pin.pos)==cell)

func _pin(pos: Vector2, raw_name: String) -> Dictionary:
	# 目的地名也用于富文本、人物跟踪和事件判断，玩家输入仅作固定图钉的简称。
	var label:=raw_name.strip_escapes().strip_edges().left(NAME_LENGTH).replace("[","［").replace("]","］")
	var cell:=TerrainLayers.cell_at(pos)
	var coords:="(%d, %d)"%[cell.x,cell.y]
	var title:="图钉 "+coords if label.is_empty() else "图钉 · "+label
	return {"kind":"图钉","pos":pos,"label":label,"coords":coords,"name":title,"short":coords if label.is_empty() else label}

func save_data() -> Array:
	var data:=[]
	for pin in entries:
		if _known(pin.pos): data.append({"x":pin.pos.x,"y":pin.pos.y,"name":pin.label})
	return data

func load_data(data: Variant) -> void:
	entries.clear()
	name_input.clear()
	scroll.scroll_vertical=0
	if not data is Array: return
	for item in data:
		if entries.size()>=LIMIT: break
		if not item is Dictionary or item.get("layer",0)!=0: continue
		if typeof(item.get("x")) not in [TYPE_INT,TYPE_FLOAT] or typeof(item.get("y")) not in [TYPE_INT,TYPE_FLOAT]: continue
		var pos:=Vector2(item.x,item.y)
		if _known(pos) and not _contains_cell(pos) and item.get("name","") is String:
			entries.append(_pin(pos,item.get("name","")))

func _blocker() -> String:
	if game.waypoint_layer!=0 or not _known(game.waypoint): return "先在已探索的地表点选目的地。"
	if _contains_cell(game.waypoint): return "这格已有图钉，可在左图另选一处。"
	if entries.size()>=LIMIT: return "图钉已满，请先删除一枚。"
	return ""

func _store() -> void:
	if not is_visible_in_tree() or rename_input!=null or not _blocker().is_empty(): return
	entries.push_front(_pin(game.waypoint,name_input.text))
	if not game.save_game():
		entries.pop_front()
		hint.text="保存失败，图钉尚未添加。"
		return
	name_input.clear()
	name_input.release_focus()
	scroll.scroll_vertical=0
	changed.emit()

func _remove(pin: Dictionary) -> void:
	var index:=entries.find(pin)
	if index<0: return
	entries.remove_at(index)
	if not game.save_game():
		entries.insert(index,pin)
		hint.text="保存失败，已保留图钉。"
		return
	changed.emit()

func _pick(pin: Dictionary) -> void:
	if is_visible_in_tree() and entries.has(pin) and _known(pin.pos): picked.emit(pin)

func _input(event: InputEvent) -> void:
	if rename_input!=null and event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE and is_visible_in_tree():
		get_viewport().set_input_as_handled()
		refresh()

func _rename(pin: Dictionary) -> void:
	var index:=entries.find(pin)
	if index<0 or rename_input==null or not is_visible_in_tree() or not _known(pin.pos): return
	var replacement:=_pin(pin.pos,rename_input.text)
	if replacement.label==pin.label:
		refresh()
		return
	# 同名、同一格的普通步行目标都不应被改写。只改该图钉的显示名，保留到达提示状态。
	var active:bool=game.waypoint_layer==0 and game.waypoint==pin.pos and game.waypoint_name==pin.name
	entries[index]=replacement
	if active: game.waypoint_name=replacement.name
	if not game.save_game():
		entries[index]=pin
		if active: game.waypoint_name=pin.name
		hint.text="改名未保存，已保留原名和标点。可重试。"
		return
	changed.emit()

func _edit_row(row: HBoxContainer, pin: Dictionary) -> void:
	var fields:=VBoxContainer.new()
	fields.size_flags_horizontal=SIZE_EXPAND_FILL
	row.add_child(fields)
	rename_input=LineEdit.new()
	rename_input.max_length=NAME_LENGTH
	rename_input.placeholder_text="留空显示坐标"
	rename_input.text=pin.label
	rename_input.text_submitted.connect(func(_text:String): _rename(pin))
	fields.add_child(rename_input)
	fields.add_child(UIStyle.label(pin.coords,13,UIStyle.JADE))
	var confirm:=UIStyle.button("保存",_rename.bind(pin))
	confirm.name="Confirm"
	row.add_child(confirm)
	var cancel:=UIStyle.button("取消",refresh)
	cancel.name="Cancel"
	row.add_child(cancel)
	# 容器排版前新输入框仍在原点，此时跟随焦点会把长列表滚回第一行。
	scroll.follow_focus=false
	rename_input.grab_focus()
	rename_input.select_all()
	scroll.follow_focus=true
	row.resized.connect(scroll.ensure_control_visible.bind(row),CONNECT_ONE_SHOT | CONNECT_DEFERRED)

func refresh(editing: Dictionary = {}) -> void:
	rename_input=null
	var reason:=_blocker()
	save_button.disabled=not reason.is_empty() or not editing.is_empty()
	name_input.editable=not save_button.disabled
	hint.text=reason if not reason.is_empty() else "保存当前旗标的位置。点图钉名可重新标记。"
	if not editing.is_empty(): hint.text="正在改名 · 回车保存 · Esc 取消"
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	for pin in entries:
		if not _known(pin.pos): continue
		var row:=HBoxContainer.new()
		rows.add_child(row)
		if pin==editing:
			_edit_row(row,pin)
			continue
		var title:String=("图钉" if pin.label.is_empty() else pin.label)+"\n"+pin.coords
		var pick:=UIStyle.button(title,_pick.bind(pin))
		pick.name="Pick"
		pick.size_flags_horizontal=SIZE_EXPAND_FILL
		pick.alignment=HORIZONTAL_ALIGNMENT_LEFT
		pick.clip_text=true
		pick.tooltip_text=title+" · 标记并查看位置"
		UIStyle.selected(pick,game.waypoint_layer==0 and game.waypoint.is_equal_approx(pin.pos))
		row.add_child(pick)
		var rename:=UIStyle.button("改名",refresh.bind(pin))
		rename.name="Rename"
		row.add_child(rename)
		var remove:=UIStyle.button("删除",_remove.bind(pin))
		remove.name="Remove"
		remove.tooltip_text="删除这枚图钉，保留当前步行标点。"
		row.add_child(remove)
	set_process_input(rename_input!=null)
