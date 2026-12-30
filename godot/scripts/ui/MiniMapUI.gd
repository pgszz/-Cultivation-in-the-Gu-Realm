class_name MiniMapUI
extends Control

var game: Node
@onready var inventory:Inventory=get_node("/root/Inv")
var atlas: AtlasMap
var overview: AtlasOverview
var overview_title: Label
var guide_button:Button
var view_owner:=""
var last_player_layer:=-1
var world_atlas: WorldAtlas
var world_tools:=HBoxContainer.new()
var art_button:Button
var chart_fit:Button
var chart_self:Button
var route_switch:=CheckButton.new()
var chart_zoom:=UIStyle.label("",14,UIStyle.GOLD)
var territories:Dictionary={}
var field_note:=UIStyle.label("",13,UIStyle.DIM)
var subject:Button
var book_panel:PanelContainer
var map_panel:PanelContainer
var map_base:StyleBox
var book_base:StyleBox
var paper:=UIStyle.box(Color("efe4c9"),Color("ad9161"),3)
var ink_panel:=UIStyle.box(Color("102f2e"),Color("b29864"),3)
var world_actions:=HBoxContainer.new()
var site_mark:Button
var site_street:Button
var site_art:=TextureRect.new()
var site_close:Button
var world_directory:=WorldDirectory.new()
var organize_button:Button
var links:GridContainer
var dimensions: RichTextLabel
var notes: RichTextLabel
var info: RichTextLabel
var mode := "local"
var destination_buttons: VBoxContainer
var wildlife_view: ScrollContainer
var wildlife_rows: VBoxContainer
var map_tools: HBoxContainer
var map_help: Label
var zoom_label: Label
var clear_button: Button
var target_button: Button
var pin_button: Button
var back_to_sites: Button
var pin_panel: MapPins
var zoom_in: Button
var zoom_out: Button
var search: LineEdit
var category: OptionButton
var status_row: HBoxContainer
var status_buttons: Dictionary={}
var status_filter:=""
var nearest_button: Button
var empty_result: Label
var reset_filters: Button
var site_scroll: ScrollContainer
var cursor_info: Label
var directory_title: Label
var nav_buttons: Dictionary={}
var layer_picker: OptionButton
var main_columns: HBoxContainer
var central: CentralContinentUI
var northern: NorthernPlainsUI
var southern: SouthernBorderUI
var western: WesternDesertUI
var eastern: EasternSeaUI
var south_button: Button
var people_button: Button
var people_mark_buttons: Dictionary = {}

func _ready() -> void:
	var cols:=HBoxContainer.new()
	main_columns=cols
	UIStyle.fill(cols)
	cols.add_theme_constant_override("separation",16)
	add_child(cols)
	var left:=UIStyle.card(cols,430)
	map_panel=left.get_parent()
	map_panel.size_flags_stretch_ratio=2.5
	map_base=map_panel.get_theme_stylebox("panel")
	ink_panel.set_content_margin_all(4)
	paper.set_content_margin_all(11)
	var nav:=HBoxContainer.new()
	left.add_child(nav)
	for row in [["山川地表","local"],["南疆地图","south"],["中洲地图","central"],["东海地图","east"],["五域全图","world"],["世界结构","dimensions"],["游历记录","notes"]]:
		var button:=UIStyle.button(row[0],set_mode.bind(row[1]))
		nav.add_child(button)
		nav_buttons[row[1]]=button
		if row[1]=="south": south_button=button
	organize_button=UIStyle.button("按原著整理",_organize_world)
	organize_button.tooltip_text="汇总五域原著条目，按有据关系、推演和未标位置排列。保留步行标点与探索进度。"
	nav.add_child(organize_button)
	nav_buttons.local.tooltip_text="查看五域连续地表与青茅山洞网，标记步行与行舟目的地。"
	south_button.tooltip_text="查阅南疆山川与家族地理志。"
	nav_buttons.central.tooltip_text="查阅中洲山川、十大古派和正文依据。"
	nav_buttons.east.tooltip_text="查阅东海海域、势力方位和原著出处。"
	layer_picker=OptionButton.new()
	for layer in TerrainLayers.NAMES.size():
		layer_picker.add_item("地表 · 山川" if layer==0 else TerrainLayers.NAMES[layer])
	layer_picker.item_selected.connect(view_layer)
	layer_picker.size_flags_horizontal=SIZE_SHRINK_END | SIZE_EXPAND
	nav.add_child(layer_picker)
	map_tools=HBoxContainer.new()
	left.add_child(map_tools)
	atlas=AtlasMap.new()
	atlas.game=game
	atlas.custom_minimum_size=Vector2(430,280)
	atlas.size_flags_vertical=SIZE_EXPAND_FILL
	atlas.destination_selected.connect(_mark)
	atlas.destination_cleared.connect(_clear)
	atlas.view_changed.connect(_refresh_map_tools)
	atlas.hovered.connect(func(text:String): cursor_info.text=text)
	left.add_child(atlas)
	zoom_out=UIStyle.button("－",func(): atlas.zoom_at(atlas.zoom/1.25,atlas.size*0.5))
	map_tools.add_child(zoom_out)
	zoom_label=UIStyle.label("100%",14,UIStyle.GOLD)
	zoom_label.custom_minimum_size.x=48
	zoom_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	map_tools.add_child(zoom_label)
	zoom_in=UIStyle.button("＋",func(): atlas.zoom_at(atlas.zoom*1.25,atlas.size*0.5))
	map_tools.add_child(zoom_in)
	map_tools.add_child(UIStyle.button("全图",func(): atlas.fit_world()))
	map_tools.add_child(UIStyle.button("我的位置",focus_player))
	target_button=UIStyle.button("定位标点",func(): view_layer(game.waypoint_layer); atlas.focus_position(game.waypoint))
	map_tools.add_child(target_button)
	clear_button=UIStyle.button("取消标点",_clear)
	map_tools.add_child(clear_button)
	pin_button=UIStyle.button("个人图钉",_toggle_pins)
	pin_button.tooltip_text="保存已探索的地表标点，或重新取用之前的图钉。"
	map_tools.add_child(pin_button)
	var names:=CheckButton.new()
	names.text="地名"
	names.button_pressed=true
	names.add_theme_font_size_override("font_size",13)
	names.toggled.connect(func(value:bool): atlas.show_names=value; atlas.queue_redraw())
	map_tools.add_child(names)
	cursor_info=UIStyle.label("",13,UIStyle.JADE)
	cursor_info.size_flags_horizontal=SIZE_EXPAND_FILL
	cursor_info.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	cursor_info.clip_text=true
	map_tools.add_child(cursor_info)
	map_help=UIStyle.label("",13,UIStyle.DIM)
	map_help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	left.add_child(map_help)
	world_atlas=WorldAtlas.new()
	world_atlas.game=game
	chart_fit=UIStyle.button("全图",_all_territories)
	territories[""]=chart_fit
	nav.add_child(chart_fit)
	for id in ["central","south","north","west","east"]:
		var tab:=UIStyle.button(WorldLore.REGIONS[id].name,_focus_territory.bind(id))
		territories[id]=tab
		nav.add_child(tab)
	for tab:Button in territories.values():
		tab.size_flags_horizontal=SIZE_EXPAND_FILL
		tab.add_theme_font_size_override("font_size",17)
		tab.custom_minimum_size.y=36
		for state in ["hover","pressed","focus"]:
			var style:=UIStyle.box(Color.TRANSPARENT if state=="focus" else Color("305449"),Color("e3c17c"),0)
			style.set_border_width_all(0)
			style.border_width_bottom=2
			style.set_content_margin_all(5)
			tab.add_theme_stylebox_override(state,style)
	nav.move_child(organize_button,-1)
	art_button=UIStyle.button("山水画卷",world_atlas.toggle_art)
	art_button.tooltip_text="切换水墨山川示意图与按地格比例绘制的实地行图。"
	world_tools.add_child(art_button)
	world_tools.add_child(UIStyle.button("－",func(): world_atlas.zoom_at(0.8,world_atlas.panel.get_center())))
	chart_zoom.custom_minimum_size.x=46
	chart_zoom.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	world_tools.add_child(chart_zoom)
	world_tools.add_child(UIStyle.button("＋",func(): world_atlas.zoom_at(1.25,world_atlas.panel.get_center())))
	chart_self=UIStyle.button("我的位置",_locate_self)
	world_tools.add_child(chart_self)
	route_switch.text="商路与航线"
	route_switch.button_pressed=true
	route_switch.add_theme_font_size_override("font_size",13)
	route_switch.toggled.connect(func(value:bool): world_atlas.routes=value; world_atlas.queue_redraw())
	world_tools.add_child(route_switch)
	field_note.size_flags_horizontal=SIZE_EXPAND_FILL
	field_note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	field_note.clip_text=true
	world_tools.add_child(field_note)
	subject=UIStyle.button("地理志",func(): set_mode(world_atlas.selected))
	world_tools.add_child(subject)
	world_atlas.view_changed.connect(_world_view)
	world_atlas.site_selected.connect(func(site:Dictionary):
		_preview_site(site,site.has("house") and (world_atlas.painted or world_atlas.zoom<12.0)))
	world_directory.map_filtered.connect(world_atlas.set_filter)
	world_directory.category.item_selected.connect(_directory_changed)
	world_directory.search.text_changed.connect(_directory_changed)
	world_atlas.size_flags_vertical=SIZE_EXPAND_FILL
	world_atlas.region_selected.connect(set_mode)
	left.add_child(world_atlas)
	left.add_child(world_tools)
	dimensions=UIStyle.rich(16)
	left.add_child(dimensions)
	for d in WorldLore.DIMENSIONS:
		dimensions.text+="[color=#d8bc7c]"+d[0]+"[/color]\n"+d[1]+"\n\n"
	notes=UIStyle.rich(15)
	notes.meta_clicked.connect(_note_mark)
	left.add_child(notes)
	wildlife_view=ScrollContainer.new()
	wildlife_view.size_flags_vertical=SIZE_EXPAND_FILL
	wildlife_view.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(wildlife_view)
	wildlife_rows=VBoxContainer.new()
	wildlife_rows.size_flags_horizontal=SIZE_EXPAND_FILL
	wildlife_rows.add_theme_constant_override("separation",10)
	wildlife_view.add_child(wildlife_rows)
	var right:=UIStyle.card(cols,340)
	book_panel=right.get_parent()
	book_base=book_panel.get_theme_stylebox("panel")
	var heading:=HBoxContainer.new()
	right.add_child(heading)
	directory_title=UIStyle.section("")
	directory_title.size_flags_horizontal=SIZE_EXPAND_FILL
	heading.add_child(directory_title)
	world_directory.game=game
	for id in WorldDirectory.SCOPES:
		world_directory.scope.add_item("全五域" if id.is_empty() else WorldLore.REGIONS[id].name)
	world_directory.scope.item_selected.connect(func(index:int): _focus_territory(WorldDirectory.SCOPES[index]))
	world_directory.scope.tooltip_text="筛选所在地域。选全五域恢复全部地名。"
	heading.add_child(world_directory.scope)
	overview_title=UIStyle.label("概览 · 可拖动",13,UIStyle.JADE)
	heading.add_child(overview_title)
	guide_button=UIStyle.button("沿路指引",_toggle_guide)
	guide_button.tooltip_text="切换沿路或直线指引。金线走实际商路和浮标航道，离开路线后重新寻路。不会自动移动。"
	heading.add_child(guide_button)
	back_to_sites=UIStyle.button("返回地点索引",_toggle_pins)
	heading.add_child(back_to_sites)
	var status:=HBoxContainer.new()
	status.add_theme_constant_override("separation",8)
	right.add_child(status)
	info=UIStyle.rich(15)
	info.size_flags_horizontal=SIZE_EXPAND_FILL
	status.add_child(info)
	site_art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	site_art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	site_art.custom_minimum_size.x=83
	site_art.texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	site_art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	status.add_child(site_art)
	right.add_child(world_actions)
	site_mark=UIStyle.button("标记地表目的地",_mark_preview)
	site_mark.size_flags_horizontal=SIZE_EXPAND_FILL
	world_actions.add_child(site_mark)
	site_street=UIStyle.button("街巷",_street_view)
	site_street.tooltip_text="放大街市，按房屋选择歇脚、交易或医治。"
	world_actions.add_child(site_street)
	site_close=UIStyle.button("收起",func(): world_atlas.show_point({}); refresh())
	world_actions.add_child(site_close)
	world_directory.picked.connect(_open_entry)
	right.add_child(world_directory)
	overview=AtlasOverview.new()
	overview.atlas=atlas
	status.add_child(overview)
	pin_panel=MapPins.new()
	pin_panel.game=game
	pin_panel.visible=false
	pin_panel.picked.connect(_select_site)
	pin_panel.changed.connect(refresh)
	right.add_child(pin_panel)
	atlas.pins=pin_panel.entries
	var filters:=HBoxContainer.new()
	right.add_child(filters)
	category=OptionButton.new()
	for kind in ["全部","建筑","探索","营地","通道","地标","栖息地"]: category.add_item(kind)
	category.item_selected.connect(func(_index:int): _filter_sites())
	filters.add_child(category)
	search=LineEdit.new()
	search.size_flags_horizontal=SIZE_EXPAND_FILL
	search.placeholder_text="搜地点或现有物资 · 回车定位"
	search.tooltip_text="按本层已知地名或现有物资搜索，回车标记第一项。"
	search.clear_button_enabled=true
	search.text_changed.connect(func(_value:String): _filter_sites())
	search.text_submitted.connect(_submit_search)
	filters.add_child(search)
	status_row=HBoxContainer.new()
	right.add_child(status_row)
	for title in ["待踏查","可采集","可领补给"]:
		var button:=UIStyle.button(title,_toggle_status.bind(title))
		button.size_flags_horizontal=SIZE_EXPAND_FILL
		button.tooltip_text="只看%s的已知地点，再点取消。数量随分类和搜索更新。"%title
		status_row.add_child(button)
		status_buttons[title]=button
	nearest_button=UIStyle.button("标记最近",_submit_search.bind(""))
	nearest_button.tooltip_text="标记筛选结果中直线距离最近的地点"
	status_row.add_child(nearest_button)
	site_scroll=ScrollContainer.new()
	site_scroll.size_flags_vertical=SIZE_EXPAND_FILL
	site_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	site_scroll.follow_focus=true
	right.add_child(site_scroll)
	var results:=VBoxContainer.new()
	results.size_flags_horizontal=SIZE_EXPAND_FILL
	site_scroll.add_child(results)
	destination_buttons=VBoxContainer.new()
	destination_buttons.size_flags_horizontal=SIZE_EXPAND_FILL
	results.add_child(destination_buttons)
	empty_result=UIStyle.label("本层已知地点中没有匹配结果。",14,UIStyle.DIM)
	empty_result.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	empty_result.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	results.add_child(empty_result)
	reset_filters=UIStyle.button("清除筛选",_clear_filters)
	reset_filters.size_flags_horizontal=SIZE_SHRINK_CENTER
	results.add_child(reset_filters)
	links=GridContainer.new()
	links.columns=2
	right.add_child(links)
	links.add_child(UIStyle.button("山寨委托",func():
		game.journal.close()
		game.village_ui.show_commissions()
	))
	people_button=UIStyle.button("青茅人物",set_mode.bind("people"))
	links.add_child(people_button)
	for item in [["动物图鉴 · 7 种","wildlife"],["妖兽图鉴 · 2 种","beasts"]]:
		links.add_child(UIStyle.button(item[0],set_mode.bind(item[1])))
	for button in links.get_children(): button.size_flags_horizontal=SIZE_EXPAND_FILL
	central=CentralContinentUI.new()
	central.mode_requested.connect(set_mode)
	central.mark_requested.connect(mark_region_site)
	add_child(central)
	UIStyle.fill(central)
	central.visible=false
	northern=NorthernPlainsUI.new()
	northern.game=game
	northern.mode_requested.connect(set_mode)
	northern.mark_requested.connect(mark_region_site)
	add_child(northern)
	UIStyle.fill(northern)
	northern.visible=false
	southern=SouthernBorderUI.new()
	southern.game=game
	southern.mode_requested.connect(set_mode)
	add_child(southern)
	UIStyle.fill(southern)
	southern.visible=false
	western=WesternDesertUI.new()
	western.map.terrain=game.world.regions.desert
	western.visible=false
	western.mode_requested.connect(set_mode)
	western.mark_requested.connect(mark_region_site)
	add_child(western)
	UIStyle.fill(western)
	eastern=EasternSeaUI.new()
	eastern.mode_requested.connect(set_mode)
	eastern.mark_requested.connect(mark_region_site)
	add_child(eastern)
	UIStyle.fill(eastern)
	eastern.visible=false
	refresh()

func _locate_self() -> void:
	var actual:=MapPlaces.origin(game)/GameData.TILE
	var region:=FiveRegions.region_at(Vector2i(actual.floor()))
	if not world_atlas.territory.is_empty() and world_atlas.territory!=region: _focus_territory(region)
	world_atlas.zoom=maxf(3.0,world_atlas.zoom)
	world_atlas.focus=actual
	world_atlas._layout()

func _all_territories() -> void:
	world_directory.set_scope("")
	world_atlas.territory=""
	world_atlas.chosen={}
	world_atlas.fit()
	refresh()

func _focus_territory(id:String) -> void:
	if id.is_empty():
		_all_territories()
		return
	world_directory.set_scope(id)
	world_atlas.territory=id
	world_atlas.chosen={}
	world_atlas.selected=id
	if world_atlas.painted:
		world_atlas.show_scroll(id)
	else:
		var bounds:Rect2i=ScrollAtlas.BOUNDS[id]
		world_atlas.focus=Vector2(bounds.get_center())
		world_atlas.zoom=1.84 if id=="south" else (3.0 if id in ["north","central"] else 2.3)
		if id in ["west","east"] and game.world.layer==0:
			var here:=MapPlaces.origin(game)/GameData.TILE
			if bounds.has_point(Vector2i(here.floor())): world_atlas.focus.y=here.y
	mode="world"
	refresh()

func _map_style(show_book:bool) -> void:
	if book_panel.get_theme_stylebox("panel")!=(paper if show_book else book_base):
		book_panel.add_theme_stylebox_override("panel",paper if show_book else book_base)
		map_panel.add_theme_stylebox_override("panel",ink_panel if show_book else map_base)
		map_panel.size_flags_stretch_ratio=3.1 if show_book else 2.5
		book_panel.custom_minimum_size.x=294 if show_book else 340
		main_columns.add_theme_constant_override("separation",6 if show_book else 16)
		world_atlas.get_parent().add_theme_constant_override("separation",4 if show_book else 8)
		directory_title.add_theme_color_override("font_color",ScrollAtlas.INK if show_book else Color("e4ebe3"))
		directory_title.add_theme_font_size_override("font_size",17 if show_book else UIStyle.SECTION_SIZE)
		info.add_theme_color_override("default_color",Color("41372b") if show_book else UIStyle.INK)
	for key:String in nav_buttons:
		nav_buttons[key].visible=not show_book or key in ["local","world"]
	for key:String in territories: territories[key].visible=show_book
	nav_buttons.world.text="五域山河" if show_book else "五域全图"
	if show_book: _world_view()

func _organize_world() -> void:
	world_atlas.show_scroll("")
	world_directory.organize()
	set_mode("world")

func _world_view() -> void:
	if art_button==null: return
	art_button.text="实地行图" if world_atlas.painted else "山水画卷"
	chart_self.visible=game.world.layer==0
	chart_zoom.text="%d%%"%roundi(world_atlas.zoom*100)
	field_note.text="山川示意   ·   滚轮缩放   拖动移图" if world_atlas.painted else "右键恢复全图"
	subject.text=WorldLore.REGIONS[world_atlas.selected].name+"图志"
	for id:String in territories:
		var b:Button=territories[id]
		var on:bool=world_atlas.territory==id
		if b.has_meta("active") and b.get_meta("active")==on: continue
		b.set_meta("active",on)
		var face:=UIStyle.box(Color("25453c") if on else Color.TRANSPARENT,Color("f4c579") if on else Color("527162"),0)
		face.set_border_width_all(0)
		face.border_width_bottom=3 if on else 1
		face.set_content_margin_all(5)
		b.add_theme_stylebox_override("normal",face)
		b.add_theme_color_override("font_color",Color("ffdf94") if on else Color("e9e2c9"))

# 用户改查别处时撤下旧的报价和门牌，保留已设的行路旗标。
func _directory_changed(_value:Variant) -> void:
	if mode!="world": return
	if not world_atlas.chosen.is_empty():
		world_atlas.show_point({})
		refresh()
	if world_atlas.painted:
		if not world_atlas.has_nearby_result(): world_atlas.fit()
		return
	if world_atlas.zoom>=12.0 and not world_atlas.has_nearby_result():
		world_atlas.fit()

func _preview_site(site:Dictionary,center:bool=true) -> void:
	if not site.is_empty() and world_directory.scope.selected>0 and FiveRegions.region_at(site.pos)!=WorldDirectory.SCOPES[world_directory.scope.selected]:
		world_directory.set_scope("")
		world_atlas.territory=""
	world_atlas.show_point(site,center)
	set_mode("world")

func _street_view() -> void:
	var site:=world_atlas.chosen
	if site.get("id","")=="shangliang":
		game.shang_city.ui.open("travel")
		return
	if not FiveRegions.TOWNS.has(site.get("id","")): return
	world_atlas.painted=false
	world_atlas.focus=Vector2(site.pos)+Vector2(0.5,0.5)
	world_atlas.zoom=world_atlas.street_zoom()
	world_atlas._layout()
	world_directory.category.select(WorldDirectory.DOORS)
	world_directory.search.text=FiveRegions.TOWNS[site.id][0]
	world_directory.refresh()
	refresh()

func _mark_preview() -> void:
	var site:=world_atlas.chosen
	if site.is_empty(): return
	if site.has("house"):
		if MapPlaces.known_house(game,site.house): _mark_surface(site.target,site.name)
		return
	_mark_ground(site.pos,site.name)

func _door_detail(door:Dictionary,region:String) -> void:
	var h:Dictionary=door.house
	site_art.visible=true
	site_mark.text="标记门前"
	var state:="到门前按 E"
	if game.world.destruction.broken(door.id): state="建筑已毁"
	elif game.residents.has(h.id) and not game.service_available(h.id): state="暂停服务"
	if door.has("visitor"):
		var who:=StreetFolk.profile(door.visitor)
		var person:Npc=game.residents[who.id] if who.resident else game.population.actors[who.id]
		site_art.texture=PortraitArt.icon(person)
		info.text="[font_size=17][color=#7a341a]%s · %s[/color][/font_size]\n"%[who.name,who.job]
		info.text+="[color=#1c6257]%s[/color]\n"%door.name
		if state!="到门前按 E": info.text+=state
		elif who.resident: info.text+="进屋到柜台前按 E"
		else:
			info.text+="找驿使打听行踪"
			site_mark.text="标记驿站"
		return
	site_art.texture=PaintedArt.prop("house",door.id)
	var note:=String(h.get("resident",""))
	if note=="": note=door.district
	info.text="[font_size=17][color=#7a341a]%s[/color][/font_size]\n"%door.name
	var description:String=door.text
	if h.get("service","")=="post":
		var names:=PackedStringArray()
		for local_id in StreetFolk.locals(h.clan): names.append(StreetFolk.profile(local_id).name)
		description="驿站可寻访  "+"、".join(names)
	var offer:Dictionary=world_directory.offers.get(door.id,{})
	if not offer.is_empty() and game.service_available(h.id):
		description=WorldDirectory.price_text(offer)
		if h.get("travel",false): site_art.texture=RegionArt.counter(h.region,h.service)
	info.text+="[color=#1c6257]%s · %s[/color]\n%s\n"%[region,note,description]
	info.text+="%s   (%d, %d)"%[state,door.pos.x,door.pos.y]

func _open_entry(region:String,key:String) -> void:
	if world_directory.folk_doors.has(key):
		var desk:Dictionary=world_directory.doors[world_directory.folk_doors[key]].duplicate()
		desk.visitor=key.trim_prefix("folk:")
		_preview_site(desk)
		return
	if world_directory.doors.has(key):
		var door:Dictionary=world_directory.doors[key]
		if MapPlaces.known_house(game,door.house): _preview_site(door)
		return
	var term:=world_directory.search.text.strip_edges()
	var city_shop:=key=="shangliang" and term!="" and ShangCityData.SERVICES.keys().any(func(id):return ShangCityData.place_name(id).contains(term))
	if city_shop or FiveRegions.EXTRA.has(key) or key.begins_with("site:") or world_directory.category.selected in [WorldDirectory.SURVEY,WorldDirectory.CAMP,WorldDirectory.MARKET,WorldDirectory.UNSEEN,WorldDirectory.VISITED]:
		var id:=key.trim_prefix("site:")
		if not FiveRegions.EXTRA.has(key) and region in ["central","west","east"]: id=region.left(1)+"_"+key
		for site in World.EXPLORATION_SITES:
			if site.id==id:
				_preview_site(site)
				return
	set_mode(region)
	match region:
		"south": southern.select_entry(key)
		"north": northern.select_site(key)
		"central": central.select_entry(key)
		"east": eastern.select_entry(key)
		"west": western.select(key,true)

func set_mode(value: String) -> void:
	if value.begins_with("field_"):
		world_directory.search.clear()
		world_directory.category.select(WorldDirectory.SURVEY)
		world_atlas.painted=false
		_focus_territory(value.trim_prefix("field_"))
		return
	if WorldLore.REGIONS.has(value):
		if not world_atlas.chosen.is_empty(): world_atlas.show_point({})
		world_atlas.selected=value
	mode=value
	refresh()

func show_world() -> void:
	set_mode("world")

func visit_neighbour(id:String="") -> void:
	if game.shang_city.active: return
	game.open_journal("map")
	if not game.journal.visible or game.journal.active_page!="map": return
	show_world()
	world_atlas.show_point({})
	world_atlas.territory=""
	world_directory.category.select(WorldDirectory.NEIGHBOURS)
	var who:=StreetFolk.profile(id)
	world_directory.search.text=who.get("name","")
	world_directory.set_scope("")
	if who.is_empty():
		world_atlas.fit()
		refresh()
	elif world_directory.folk_doors.has("folk:"+id):
		_open_entry("","folk:"+id)

# 角色存档的可选 map_pins 字段。恢复地表迷雾后再读取，新角色和旧档传空数组。
func save_pins() -> Array:
	return pin_panel.save_data()

func load_pins(data: Variant) -> void:
	pin_panel.load_data(data)
	pin_panel.visible=false
	if is_visible_in_tree(): refresh()

func _toggle_guide() -> void:
	game.world.travel_guide.enabled=not game.world.travel_guide.enabled
	refresh()

func _toggle_pins() -> void:
	pin_panel.visible=not pin_panel.visible
	refresh()

func _waypoint_failed() -> void:
	# Main 已还原路标。保留原页面、滚动和输入焦点，让同一操作可以直接重试。
	map_help.visible=true
	map_help.add_theme_color_override("font_color",UIStyle.RED)
	map_help.text=game.last_action_message+"  请重试。"

func mark_region_site(id:String,title:String) -> void:
	var cell:=FiveRegions.destination(id)
	if cell==Vector2i.MAX: return
	_mark_ground(cell,title)

func _mark_ground(cell:Vector2i,title:String) -> void:
	_mark_surface(TerrainLayers.center(cell),title)

func _mark_surface(target:Vector2,title:String) -> void:
	if not game.set_waypoint(target,title,true,0):
		game.journal.footer.text=game.last_action_message+"  请重试。"
		return
	game.journal.footer.text=JournalUI.PAGE_HINTS.map
	mode="local"
	_set_layer(0,true)
	refresh()
	atlas.focus_position(target)

func _mark(pos: Vector2,title: String) -> bool:
	var layer:=atlas.display_layer if mode in ["local","notes"] else 0
	if not game.set_waypoint(pos,title,true,layer):
		_waypoint_failed()
		return false
	if mode in ["notes","people"]:
		mode="local"
		_set_layer(layer)
	refresh()
	return true

func focus_player() -> void:
	mode="local"
	view_layer(game.world.layer)
	_focus_nearby()

func _focus_nearby() -> void:
	atlas.focus_position(MapPlaces.origin(game),AtlasMap.NEARBY_ZOOM if atlas.display_layer==0 else 3.0)

func view_layer(value: int) -> void:
	if atlas==null: return
	_set_layer(value)
	refresh()

func _set_layer(value: int, reset: bool = false) -> void:
	if reset or atlas.display_layer!=value:
		pin_panel.visible=false
		atlas.display_layer=value
		_reset_filter_inputs()
		cursor_info.text=""
		atlas.fit_world()
	layer_picker.select(value)

func _clear() -> bool:
	if not game.clear_waypoint():
		_waypoint_failed()
		return false
	refresh()
	return true

func _refresh_map_tools() -> void:
	if zoom_label==null: return
	zoom_label.text="%.0f%%"%(atlas.zoom*100)
	zoom_in.disabled=atlas.zoom>=atlas.max_zoom()
	zoom_out.disabled=atlas.zoom<=AtlasMap.MIN_ZOOM
	target_button.disabled=game.waypoint==Vector2.ZERO

func _reset_filter_inputs() -> void:
	status_filter=""
	category.select(0)
	search.text=""
	site_scroll.scroll_vertical=0

func _clear_filters() -> void:
	_reset_filter_inputs()
	_filter_sites()

func _toggle_status(title: String) -> void:
	status_filter="" if status_filter==title else title
	_filter_sites()

func _filter_sites(reset_scroll: bool = true) -> void:
	var query:=search.text.strip_edges()
	var kind:=category.get_item_text(category.selected)
	var counts:={"待踏查":0,"可采集":0,"可领补给":0}
	var count:=0
	overview.highlights.clear()
	for button in destination_buttons.get_children():
		var place:Dictionary=button.get_meta("place")
		if (category.selected!=0 and place.kind!=kind) or not _matches_query(place,query):
			button.visible=false
			continue
		# 一个地点可同时待踏查和可采集。切换状态时各按钮仍显示分类与搜索范围内的数量。
		var matches:={"待踏查":place.has("site") and not place.visited,
			"可采集":place.get("gather_seconds",-1)==0,"可领补给":not place.get("camp_claimed",true)}
		for title in matches:
			if matches[title]: counts[title]+=1
		button.visible=status_filter.is_empty() or matches[status_filter]
		if button.visible:
			count+=1
			if not status_filter.is_empty(): overview.highlights.append(place.pos)
	for title in status_buttons:
		var button:Button=status_buttons[title]
		button.visible=atlas.display_layer==0 or title=="待踏查"
		button.text="%s %d"%[title,counts[title]]
		UIStyle.selected(button,status_filter==title)
	nearest_button.visible=atlas.display_layer==game.world.layer
	nearest_button.disabled=count==0
	directory_title.text="地点索引 · %d 处"%count
	var shape:=TerrainLayers.size_for(atlas.display_layer)
	overview_title.text="%d×%d 格 · 拖动概览"%[shape.x,shape.y] if overview.highlights.is_empty() else "青点 · "+status_filter
	overview.queue_redraw()
	empty_result.visible=count==0
	reset_filters.visible=count==0
	destination_buttons.visible=count>0
	if reset_scroll: site_scroll.scroll_vertical=0

func _matches_query(place: Dictionary, query: String) -> bool:
	if query.is_empty() or place.name.contains(query): return true
	for item in place.get("supplies",{}):
		if inventory.get_item_name(item).contains(query): return true
	return false

func _submit_search(_query: String) -> void:
	for button in destination_buttons.get_children():
		if button.visible:
			_select_site(button.get_meta("place"))
			return

func _select_site(place: Dictionary) -> void:
	if not _mark(place.pos,place.name): return
	search.release_focus()
	atlas.focus_position(place.pos,AtlasMap.DISTRICT_ZOOM if place.kind in ["建筑","图钉"] or place.has("symbol") else 0.0)

func _note_mark(meta: Variant) -> void:
	for place in atlas.places:
		if place.has("site") and place.site.id==String(meta):
			_select_site(place)
			return

func _supply_text(place: Dictionary, detailed: bool = false) -> String:
	var site:Dictionary=place.site
	var stock:Dictionary=place.supplies
	var items:String=game.materials_text(stock)
	if site.get("kind","")=="city": return "E 进入商家城 · 南门返回城外"
	if place.has("gather_seconds"):
		if place.gather_seconds>0:
			return "%s已采尽 · 地表活动 %d 秒后恢复"%[inventory.get_item_name(site.kind),place.gather_seconds]
		var bonus:int=stock[site.kind]-MapPlaces.BASE_HARVEST
		var line:="E 采集  "+items+("（含当前蛊效 +%d）"%bonus if bonus>0 else " · 可再生")
		if detailed: line+="。采后只在山野地表活动时恢复，采集量以到达时的蛊效为准。"
		return line
	if place.has("camp_claimed"):
		if place.camp_claimed: return "补给已领取 · 不再刷新"
		return "E 打开营地，选择「领取补给」获得%s。每处仅一次。"%items if detailed else "E 领补给  "+items+" · 一次"
	if site.has("loot"):
		if site.loot.is_empty(): return "石台仅记录见闻" if place.visited else "E 踏查石台 · 无补给"
		if stock.is_empty(): return "石台补给已取走 · 不再刷新"
		return "靠近石台，避开遮挡，按 E 踏查并领取%s。仅一次。"%items if detailed else "E 踏查  "+items+" · 一次"
	if GroundDrops.TRAIL_ITEMS.has(site.id):
		if stock.is_empty(): return "散物已取空 · 不再刷新"
		var item:String=stock.keys()[0]
		var room:=inventory.room_for(item)
		if room==0: return "地上  "+items+" · 同类已满，按 I 整理"+("后靠近金环按 G 拾取。散物不再刷新。" if detailed else "")
		var line:="G 拾取  "+items
		if room<stock[item]: line+=" · 还能装 %d 份"%room
		if detailed: line+="。靠近可见、无遮挡的金环拾取，余量留在原地。按 E 踏查不会拾取，散物不再刷新。"
		else: line+=" · 不刷新"
		return line
	return "E 踏查 · "+WorldLore.REGIONS[FiveRegions.region_at(site.pos)].name if site.has("region") else "山路观景点 · 自由踏查"

func _refresh_sites() -> void:
	var previous_scroll:=site_scroll.scroll_vertical
	for child in destination_buttons.get_children():
		destination_buttons.remove_child(child)
		child.queue_free()
	var same_layer:bool=game.world.layer==atlas.display_layer
	var origin:=MapPlaces.origin(game)
	var ordered:=atlas.places.duplicate()
	if same_layer:
		ordered.sort_custom(func(a,b): return origin.distance_squared_to(a.pos)<origin.distance_squared_to(b.pos))
	for place in ordered:
		var title:String=place.kind+"   "+place.name
		if place.has("site"):
			title+=" · 已踏查" if place.visited else " · 待踏查"
		var button:=UIStyle.button(title,_select_site.bind(place))
		button.set_meta("place",place)
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		button.clip_text=true
		button.tooltip_text=title+"  ·  点击标记并查看"
		if place.has("hint"): button.tooltip_text+="\n"+place.hint
		if place.has("site"):
			button.text+="\n"+_supply_text(place)
			button.tooltip_text+="\n"+_supply_text(place,true)
		if same_layer:
			var steps:=UIStyle.label("%.0f 步"%(origin.distance_to(place.pos)/GameData.TILE),13,UIStyle.DIM)
			steps.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			steps.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			UIStyle.fill(steps)
			steps.offset_right=-10
			if place.has("site"):
				steps.vertical_alignment=VERTICAL_ALIGNMENT_TOP
				steps.offset_top=8
			button.add_child(steps)
		if atlas.display_layer==game.waypoint_layer and game.waypoint.is_equal_approx(place.pos):
			UIStyle.selected(button,true)
		destination_buttons.add_child(button)
	_filter_sites(false)
	site_scroll.scroll_vertical=previous_scroll

func _refresh_notes() -> void:
	var heading:="山川行记" if atlas.display_layer==0 else "地下行记"
	notes.text="[font_size=21][color=#d8bc7c]%s[/color][/font_size]\n靠近地点按 E 留下见闻，点击地名可标记。\n\n"%heading
	var found:=false
	for place in atlas.places:
		if not place.has("site"): continue
		found=true
		notes.text+="[url=%s][color=#d8bc7c]%s[/color][/url] · %s\n"%[place.site.id,place.name,"已踏查" if place.visited else "待踏查"]
		if place.visited: notes.text+=place.site.text+"\n"
		notes.text+="[color=#89d6bd]"+_supply_text(place,true)+"[/color]"
		if place.has("camp_claimed"): notes.text+="  营地可包扎与打坐。"
		notes.text+="\n\n"
	if not found: notes.text+="本层还没有发现探索点。"


func refresh() -> void:
	if atlas==null: return
	# 读档、构建菜单时也会刷新。等到玩家真正打开山志才取当前位置。
	if is_visible_in_tree() and (view_owner!=game.character_id or last_player_layer!=game.world.layer):
		view_owner=game.character_id
		last_player_layer=game.world.layer
		mode="local"
		_set_layer(game.world.layer,true)
		_focus_nearby()
	central.visible=mode=="central"
	western.visible=mode=="west"
	main_columns.visible=mode not in ["south","east","north","central","west"]
	northern.visible=mode=="north"
	if northern.visible: northern.refresh()
	if southern!=null: southern.visible=mode=="south"
	eastern.visible=mode=="east"
	if mode!="local" or atlas.display_layer!=0: pin_panel.visible=false
	if not main_columns.visible: return
	var show_sites:=mode=="local" and not pin_panel.visible
	atlas.visible=mode=="local"
	map_tools.visible=mode=="local"
	layer_picker.visible=mode=="local"
	map_help.visible=mode=="local"
	map_help.add_theme_color_override("font_color",UIStyle.DIM)
	map_help.text="滚轮缩放 · 拖动移图 · 点击标点 · 再点或右键取消"
	if atlas.display_layer==0: map_help.text+=" · Shift + 左键选已探索地面"
	map_help.text+="     ◆ 通道   ● 探索   ▲ 营地   ○ 栖息地"
	pin_button.visible=atlas.display_layer==0
	pin_button.text="个人图钉 %d"%pin_panel.entries.size()
	UIStyle.selected(pin_button,pin_panel.visible)
	back_to_sites.visible=pin_panel.visible
	search.get_parent().visible=show_sites
	status_row.visible=show_sites
	for key in nav_buttons: UIStyle.selected(nav_buttons[key],mode==key)
	directory_title.text="地点索引" if mode=="local" else "地理志 · 青茅山前期"
	world_directory.visible=mode=="world"
	world_directory.scope.visible=mode=="world"
	links.visible=mode!="world"
	info.get_parent().size_flags_vertical=SIZE_FILL if mode in ["local","world"] else SIZE_EXPAND_FILL
	info.custom_minimum_size.y=106 if mode=="local" else (118 if mode=="world" else 0)
	overview.visible=mode=="local"
	guide_button.visible=show_sites and game.waypoint!=Vector2.ZERO and game.waypoint_layer==0 and atlas.display_layer==0 and game.world.on_surface()
	guide_button.text="沿路指引" if game.world.travel_guide.enabled else "直线指引"
	UIStyle.selected(guide_button,game.world.travel_guide.enabled)
	overview_title.visible=show_sites and not guide_button.visible
	clear_button.disabled=game.waypoint==Vector2.ZERO
	_refresh_map_tools()
	world_atlas.visible=mode=="world"
	world_tools.visible=mode=="world"
	_map_style(mode=="world")
	if world_atlas.chosen.has("house") and not MapPlaces.known_house(game,world_atlas.chosen.house):
		world_atlas.show_point({})
	site_art.visible=false
	var merchant:bool=world_atlas.chosen.get("id","")=="shangliang"
	site_street.visible=merchant or FiveRegions.TOWNS.has(world_atlas.chosen.get("id",""))
	site_street.text="商区街图" if merchant else "街巷"
	site_street.tooltip_text="预览商家城内的五处商楼和南门驿站。" if merchant else "放大街市，按房屋选择歇脚、交易或医治。"
	world_actions.visible=mode=="world" and not world_atlas.chosen.is_empty()
	if world_atlas.visible: world_atlas.prepare()
	dimensions.visible=mode=="dimensions"
	notes.visible=mode=="notes"
	wildlife_view.visible=mode in ["wildlife","beasts","people"]
	if mode=="people": _refresh_people()
	elif wildlife_view.visible: _refresh_wildlife()
	site_scroll.visible=show_sites
	if mode in ["local","notes"]:
		atlas.places=MapPlaces.known(game,atlas.display_layer)
		if pin_panel.visible:
			directory_title.text="个人图钉 · %d / %d"%[pin_panel.entries.size(),MapPins.LIMIT]
			overview.highlights.clear()
			pin_panel.refresh()
		elif show_sites: _refresh_sites()
		else: _refresh_notes()
	atlas.queue_redraw()
	overview.queue_redraw()
	world_atlas.queue_redraw()
	if mode=="people":
		info.text="[color=#d8bc7c]青茅山关键人物[/color]\n\n方源、方正、白凝冰、青书。\n\n外貌依照正文；衣纹、部分配色和动作是美术补充。点击人物旁的「原著依据」查看章节。\n\n标记跟随人物，阵亡后指向遗体。抵达后靠近按 E 交谈，或 Alt + 左键查看。\n\n日程与对话为自由探索改编，不强制复演小说。"
	elif mode in ["wildlife","beasts"]:
		info.text="[color=#d8bc7c]普通动物 · 七种[/color]\n\n野兔、鹿、狼、黑熊、野猪、赤狐与山雉。\n\n从幼年长成亚成体、成年，体型和力量随之增长。动物没有修炼阶段，也不会自动变成妖兽。\n\n胆小动物遇人逃离；狼会追击；黑熊、野猪守地反击。" if mode=="wildlife" else "[color=#df8775]妖兽 · 两种[/color]\n\n青狼妖、铁背妖熊是独立妖兽物种。\n\n成年后在巢域内安静、健康时自行修炼。靠近、受伤和异常状态会打断。\n\n阶段：初醒 → 凝息 → 强健 → 精壮。累计修炼 3 / 8 / 15 分钟，各次提升基础力量 18%，不会无限增强。\n\n妖兽与修炼阶段为本作沙盒设计。"
		info.text+="\n\n各自栖息地限量补充，空缺冷却后只在视野外出现幼体。\n生长、修炼与冷却仅计算室外游玩时间，菜单、室内与离线暂停。"
		if game.waypoint!=Vector2.ZERO: info.text+="\n\n目的地："+game.waypoint_name
	elif mode=="world":
		world_directory.refresh(true)
		var d:Dictionary=WorldLore.REGIONS[world_atlas.selected]
		directory_title.text="五域地理志"
		var heading:="[font_size=%d][color=#7a341a]%s[/color][/font_size]"%[UIStyle.DETAIL_SIZE,d.name]
		var progress:Vector2i=world_atlas.region_counts.get(world_atlas.selected,Vector2i.ZERO)
		if world_directory.scope.selected>0:
			directory_title.text="%s · 踏查 %d / %d"%[d.name,progress.x,progress.y]
		info.text=heading+"\n\n"+d.text
		if world_atlas.chosen.has("house"):
			_door_detail(world_atlas.chosen,d.name)
		elif not world_atlas.chosen.is_empty():
			var site:=world_atlas.chosen
			site_art.texture=RegionArt.sprite(RegionArt.site_frame(site))
			site_art.visible=true
			var visited:bool=game.visited_sites.has(site.id)
			var provenance:=FiveRegions.provenance(site)
			var source:String=provenance[0]
			var fact:String=provenance[1]
			var here:=TerrainLayers.cell_at(MapPlaces.origin(game))
			var line:=" · 直线 %.0f 步"%here.distance_to(site.pos) if game.world.layer==0 else ""
			info.text="[font_size=18][color=#7a341a]%s · %s[/color][/font_size]   %s%s\n"%[d.name,site.name,"已到访" if visited else "待踏查",line]
			info.text+="[color=#1c6257]"+source+"[/color]  "+fact+"\n"
			info.text+="[color=#903919]行路[/color]  "+site.text
			site_mark.text="标记航点" if world_atlas.selected=="east" else "标记地表目的地"
			if FiveRegions.TOWNS.has(site.id): site_mark.text="标记街市"
		info.scroll_to_line(0)
	elif mode=="dimensions":
		info.text="时间基准：青茅山前期\n\n界壁尚存，黑白两天轮转。\n\n魂魄、生死门、光阴长河不是三个可随意进出的复活界面。\n\n未开放的领域只提供设定说明。"
	elif mode=="notes":
		info.text=_survey_progress()+" 处\n\n山路见闻可用于可选委托，先前的游历同样有效。\n\n探索与采集无需先接委托。补给进入背包，普通物品不能存入空窍。"
		if atlas.display_layer>0:
			info.text="%s\n%s 处\n\n点击左侧见闻可在本层标点。"%[TerrainLayers.NAMES[atlas.display_layer],_survey_progress()]
		if game.waypoint!=Vector2.ZERO: info.text+="\n\n目的地："+game.waypoint_name
	else:
		var pos:=MapPlaces.origin(game)
		var location:String=game.current_house_name+" · 出口" if game.world.in_interior else game.world.zone_name(game.world.zone_at(pos))
		if game.world.layer>0 or location.begins_with("青茅山 · "): location=location.get_slice(" · ",1)
		info.text="你在 %s  (%d, %d)\n"%[location,floori(pos.x/GameData.TILE),floori(pos.y/GameData.TILE)]
		info.text+="[color=#93a99f]%s[/color]\n"%_survey_progress()
		var guidance:Dictionary=game.waypoint_guidance() if game.waypoint!=Vector2.ZERO else {}
		if not guidance.is_empty():
			info.text+="[color=#ffda73]⚑ %s[/color]\n"%game.waypoint_name
			if guidance.indoor_label!="": info.text+=guidance.indoor_label+(" · E 交互" if guidance.arrived else " · %s %.0f 步"%[guidance.direction,guidance.steps])
			elif guidance.indoors: info.text+="出口 %s %.0f 步 · E 离开"%[guidance.direction,guidance.steps]
			elif guidance.transition!="": info.text+="先到%s · %s %.0f 步"%[guidance.transition.get_slice(" · ",0),guidance.direction,guidance.steps]
			elif guidance.arrived and game.waypoint_name.begins_with("图钉 "): info.text+="已到图钉附近。"
			elif guidance.arrived and game.waypoint_name.begins_with("自定标记"): info.text+="已到标点附近。"
			elif guidance.arrived and _at_landmark(): info.text+="已到地标附近。"
			elif guidance.arrived: info.text+="已到附近，按 E 交互。"
			elif not guidance.route.is_empty():
				var route:Dictionary=guidance.route
				info.text+="%s · 沿路 %.0f 步"%[route.direction,route.steps]
				if route.via!="": info.text+="\n途经 "+route.via
			else: info.text+="%s · 直线 %.0f 步"%[guidance.direction,guidance.steps]
		else:
			info.text+="[color=#76c2aa]点击已探索地表设置标点[/color]\n" if pin_panel.visible else "[color=#76c2aa]点下方地点放大并标记[/color]\n"
			if pin_panel.visible: info.text+="紫色图钉可重复取用"
			else: info.text+="按直线距离由近到远排列" if atlas.display_layer==game.world.layer else "靠近通道按 E 往返"
		info.scroll_to_line(0)

func _at_landmark() -> bool:
	for place in atlas.places:
		if place.kind=="地标" and place.pos==game.waypoint and place.name==game.waypoint_name: return true
	return false

func _survey_progress() -> String:
	var layer:=atlas.display_layer
	if layer==0:
		var count:=0
		for site in World.EXPLORATION_SITES:
			if game.visited_sites.has(site.id): count+=1
		return "地表踏查 %d / %d"%[count,World.EXPLORATION_SITES.size()]
	var total:=0
	var visited:=0
	for site in TerrainLayers.SITES:
		if site.layer!=layer: continue
		total+=1
		if game.world.blocks.visited.has(site.id): visited+=1
	return "%s踏查 %d / %d"%[TerrainLayers.NAMES[layer].get_slice(" · ",0),visited,total]

func _refresh_people() -> void:
	for child in wildlife_rows.get_children():
		wildlife_rows.remove_child(child)
		child.queue_free()
	people_mark_buttons.clear()
	for id in CanonPeople.ORDER:
		var data:Dictionary=CanonPeople.PEOPLE[id]
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",12)
		wildlife_rows.add_child(row)
		var portrait:=GuArt.portrait(112)
		portrait.texture=NpcAppearance.portrait(id)
		row.add_child(portrait)
		var details:=VBoxContainer.new()
		details.size_flags_horizontal=SIZE_EXPAND_FILL
		row.add_child(details)
		details.add_child(UIStyle.label(data.name,21,UIStyle.GOLD))
		var text:=UIStyle.label(data.period+"\n"+data.look,14,UIStyle.INK)
		text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		details.add_child(text)
		var actions:=HBoxContainer.new()
		details.add_child(actions)
		var person:WorldPerson=game.population.actors.get(id)
		var mark:=UIStyle.button("标记所在位置" if person==null or not person.dead else "标记遗体",_mark_person.bind(id))
		mark.name="Mark_"+id
		actions.add_child(mark)
		people_mark_buttons[id]=mark
		actions.add_child(UIStyle.button("原著依据",_show_person_lore.bind(id)))

func _show_person_lore(id: String) -> void:
	info.text=CanonPeople.lore(id)
	info.scroll_to_line(0)

func _mark_person(id: String) -> void:
	var data:Dictionary=CanonPeople.PEOPLE[id]
	var person:WorldPerson=game.population.actors.get(id)
	var point:Vector2=person.position if person!=null else data.home
	if _mark(point,data.name+(" · 遗体" if person!=null and person.dead else " · 行踪")):
		atlas.focus_position(point)

func _refresh_wildlife() -> void:
	for child in wildlife_rows.get_children():
		wildlife_rows.remove_child(child)
		child.queue_free()
	for habitat in WildlifeSystem.HABITATS:
		if WildlifeData.MONSTERS.has(habitat.species)!=(mode=="beasts"): continue
		var data:=WildlifeSystem.species_data(habitat.species)
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",12)
		wildlife_rows.add_child(row)
		var portrait:=GuArt.portrait(104)
		portrait.texture=WildlifeArt.texture(habitat.species)
		row.add_child(portrait)
		var details:=VBoxContainer.new()
		details.size_flags_horizontal=SIZE_EXPAND_FILL
		row.add_child(details)
		details.add_child(UIStyle.label(data.name+(" · 妖兽" if data.is_monster else " · 动物"),18,UIStyle.GOLD))
		var summary:=UIStyle.label("%s · 上限 %d 只\n幼年至成年约 %d 分钟\n空缺冷却 %d 分钟"%[habitat.name,habitat.capacity,int(data.mature/60),int(habitat.cooldown/60)],13,UIStyle.DIM)
		summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		details.add_child(summary)
		var temper:Dictionary={"timid":"胆小，遇人逃离","territorial":"守护领地，近身或受击反击","aggressive":"领地内主动追击"}
		var observed:=PackedStringArray()
		if game.world.on_surface():
			for i in int(habitat.capacity):
				var e:Enemy=game.wildlife.actors.get(habitat.id+":"+str(i))
				if e==null or e.dead or not game.fog.can_see(e.position) or not WildInstinct.visible(game.world,game.player.position,e.position): continue
				var act:String=WildInstinct.ACTIVITY.get(e.state,"游荡")
				if not observed.has(act): observed.append(act)
		var line:String=temper[data.temper]+" · "+WildInstinct.description(habitat.species)
		if not observed.is_empty(): line+="\n眼前所见  "+"、".join(observed)
		var behavior:=UIStyle.label(line,12,UIStyle.INK if observed.is_empty() else UIStyle.JADE)
		behavior.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		details.add_child(behavior)
		details.add_child(UIStyle.button("标记栖息地 (%d, %d)"%[habitat.tile.x,habitat.tile.y],_mark.bind(WildlifeSystem.center(habitat),habitat.name)))
