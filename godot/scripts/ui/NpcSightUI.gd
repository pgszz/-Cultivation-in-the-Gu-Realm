class_name NpcSightUI
extends PanelContainer

var game: Node
var row: HBoxContainer
var page := 0
var page_size := 6
var page_count := 1
var heading: Button
var expanded := false
var _character := ""
var _room := ""
var _open_panel := UIStyle.box(Color(0.04,0.10,0.09,0.92),Color("465b50"),7)
var _closed_panel := StyleBoxEmpty.new()
var cards: Dictionary = {}
var previous: Button
var next: Button

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events=false
	add_theme_stylebox_override("panel",_closed_panel)
	var content:=VBoxContainer.new()
	content.add_theme_constant_override("separation",3)
	add_child(content)
	var bar:=HBoxContainer.new()
	content.add_child(bar)
	heading=UIStyle.button("",_toggle)
	heading.name="NearbyPeople"
	heading.focus_mode=FOCUS_NONE
	heading.custom_minimum_size=Vector2(144,28)
	heading.add_theme_color_override("font_color",UIStyle.GOLD)
	for state in ["normal","hover","pressed","focus"]:
		var style:=UIStyle.box(Color("23443d") if state=="hover" else Color(0.04,0.10,0.09,0.92),UIStyle.GOLD if state=="hover" else Color("526d60"),5)
		style.set_content_margin_all(2)
		heading.add_theme_stylebox_override(state,style)
	heading.size_flags_horizontal=SIZE_EXPAND_FILL
	bar.add_child(heading)
	for direction in [-1,1]:
		var button:=UIStyle.button("‹" if direction<0 else "›",turn_page.bind(direction))
		button.focus_mode=FOCUS_NONE
		button.custom_minimum_size=Vector2(26,18)
		button.add_theme_font_size_override("font_size",12)
		for state in ["normal","hover","pressed","focus","disabled"]:
			var style:=UIStyle.box(Color("203b35"),Color("465b50"),3)
			style.set_content_margin_all(0)
			button.add_theme_stylebox_override(state,style)
		bar.add_child(button)
		if direction<0: previous=button
		else: next=button
	row=HBoxContainer.new()
	row.add_theme_constant_override("separation",5)
	content.add_child(row)
	row.hide()
	previous.hide()
	next.hide()
	hide()

func _toggle() -> void:
	game._world_attack_held=false
	_set_expanded(not expanded)
	refresh()

func _set_expanded(value: bool) -> void:
	if expanded==value: return
	expanded=value
	add_theme_stylebox_override("panel",_open_panel if expanded else _closed_panel)
	row.visible=expanded
	if not expanded:
		previous.hide()
		next.hide()
		clear_cards()

func turn_page(direction: int) -> void:
	if not expanded: return
	page=clampi(page+direction,0,page_count-1)
	refresh()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		turn_page(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
		accept_event()

func visible_people(ordered: bool = true) -> Array:
	var result:Array=[]
	for person: Npc in game.active_npcs():
		if is_instance_valid(person) and person.is_visible_in_tree() and game.fog.can_see(person.position): result.append(person)
	# Stable identity order avoids moving targets under the mouse when people walk past.
	if ordered: result.sort_custom(func(a: Npc,b: Npc): return a.resident_id.naturalnocasecmp_to(b.resident_id)<0)
	return result

func refresh() -> void:
	var allowed:bool=game._can_act() and game.hud._show_world_ui() and not game.hud.minimal and game.hud.is_visible_in_tree() and not game.meditating
	if not allowed:
		_set_expanded(false)
		hide()
		return
	if _character!=game.character_id or _room!=game.current_house_id:
		_character=game.character_id
		_room=game.current_house_id
		_set_expanded(false)
	var people:=visible_people(expanded)
	if people.is_empty():
		_set_expanded(false)
		hide()
		return
	show()
	var left:float=game.hud.player_panel.get_global_rect().end.x+12
	var available:=get_viewport_rect().size.x-left-172.0
	page_size=maxi(1,int((minf(720,available)-11)/113))
	page_count=maxi(1,ceili(float(people.size())/page_size))
	page=clampi(page,0,page_count-1)
	var pages:=expanded and page_count>1
	previous.visible=pages
	next.visible=pages
	previous.disabled=page<=0
	next.disabled=page>=page_count-1
	heading.text="附近人物 · %d%s %s"%[people.size(),"    %d / %d"%[page+1,page_count] if pages else "","▴" if expanded else "▾"]
	heading.tooltip_text="点击收起 · 左右箭头或滚轮翻页" if expanded else "展开查看附近人物 · Alt + 左键也可直接查看场景中的人物"
	if expanded: _refresh_cards(people)
	# 收起时把面板本身缩回按钮大小，原来的肖像区域交回世界输入。
	var width:=maxf(216,mini(page_size,people.size())*113+11) if expanded else 144.0
	size=Vector2(width,get_combined_minimum_size().y)
	var top:float=game.hud.waypoint_banner().end.y+6 if game.waypoint!=Vector2.ZERO else 42.0
	if (game.timeline.stage in [7,8] and game.timeline.alive(MountainJourney.BAI)) or game.hud.wolf_alert(): top+=36
	position=Vector2(clampf((get_viewport_rect().size.x-size.x)*0.5,left,maxf(left,left+available-size.x)),top)

func _refresh_cards(people: Array) -> void:
	var shown:Array=people.slice(page*page_size,(page+1)*page_size)
	var ids:Array=[]
	for person: Npc in shown: ids.append(person.resident_id)
	for id in cards.keys():
		if not ids.has(id) or not is_instance_valid(cards[id].person) or not people.has(cards[id].person):
			row.remove_child(cards[id])
			cards[id].queue_free()
			cards.erase(id)
	for i in shown.size():
		var person: Npc=shown[i]
		if not cards.has(person.resident_id):
			var card:=NpcSightCard.new()
			card.person=person
			card.game=game
			row.add_child(card)
			cards[person.resident_id]=card
		if cards[person.resident_id].get_index()!=i: row.move_child(cards[person.resident_id],i)
		cards[person.resident_id].refresh()

func clear_cards() -> void:
	if cards.is_empty(): return
	for card in cards.values():
		row.remove_child(card)
		card.queue_free()
	cards.clear()
	page=0

func _process(_delta: float) -> void:
	refresh()
