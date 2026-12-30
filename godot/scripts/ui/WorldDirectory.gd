class_name WorldDirectory
extends VBoxContainer

## 共用五张详图的记录。这里的“有据”只指相对关系，不代表图面坐标或游戏路线。
signal picked(region:String,key:String)
signal map_filtered(active:bool,points:Dictionary,by_book:bool)
enum { ALL, BOOK, RELATIVE, SKETCH, INDEX, GAME, CAMP, MARKET, SURVEY, UNSEEN, VISITED, DOORS, SUPPLIES, NEIGHBOURS }
const TITLES := ["全部条目","原著条目","关系有据","落点推演","未标位置","游戏地点","补给营地","街市","可踏查","待踏查","已到访","建筑入口","在售补给","街坊寻访"]
const SCOPES:=["","south","north","central","west","east"]
var scope:=OptionButton.new()
var game:Node
var search:=LineEdit.new()
var category:=OptionButton.new()
var scroll:=ScrollContainer.new()
var rows:=VBoxContainer.new()
var summary:=UIStyle.label("",13,Color("675136"))
var entries:Array[Dictionary]=[]
var ordered:Array[Button]=[]
var doors:Dictionary={}
var stock:Dictionary={}
var offers:Dictionary={}
var folk_doors:Dictionary={}

func _ready() -> void:
	size_flags_vertical=SIZE_EXPAND_FILL
	add_theme_constant_override("separation",6)
	var filters:=HBoxContainer.new()
	add_child(filters)
	for title in TITLES: category.add_item(title)
	category.item_selected.connect(func(_i:int): refresh())
	filters.add_child(category)
	search.size_flags_horizontal=SIZE_EXPAND_FILL
	search.placeholder_text="地名、家族、门派"
	search.tooltip_text="全部条目可搜地名、店铺、物资和人名。选「街坊寻访」可按姓名、职业或街区找人。"
	search.clear_button_enabled=true
	search.text_changed.connect(func(_term:String): refresh())
	search.text_submitted.connect(_submit)
	filters.add_child(search)
	add_child(summary)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=SIZE_EXPAND_FILL
	scroll.follow_focus=true
	add_child(scroll)
	rows.size_flags_horizontal=SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation",1)
	scroll.add_child(rows)
	var field:=UIStyle.box(Color("fff6de"),Color("ac9468"),3)
	field.content_margin_top=6
	field.content_margin_bottom=6
	search.add_theme_stylebox_override("normal",field)
	search.add_theme_color_override("font_color",ScrollAtlas.INK)
	search.add_theme_color_override("caret_color",ScrollAtlas.SEAL)
	search.add_theme_color_override("font_placeholder_color",Color("726047"))
	search.add_theme_color_override("clear_button_color",ScrollAtlas.INK)
	search.add_theme_color_override("clear_button_color_pressed",ScrollAtlas.SEAL)
	search.add_theme_color_override("font_selected_color",Color.WHITE)
	search.add_theme_color_override("selection_color",Color("265e55"))
	for name_text in ["grabber","grabber_highlight","grabber_pressed","scroll"]:
		var rail:=UIStyle.box(Color("a2875a") if name_text!="scroll" else Color("e4d6b9"),Color.TRANSPARENT,3)
		rail.set_content_margin_all(4)
		scroll.get_v_scroll_bar().add_theme_stylebox_override(name_text,rail)

func set_scope(region:String) -> void:
	scope.select(maxi(0,SCOPES.find(region)))
	refresh()

func organize() -> void:
	scope.select(0)
	search.clear()
	category.select(BOOK)
	refresh()

func _add(region:String,key:String,row:Dictionary,kind:int) -> void:
	entries.append({"region":region,"key":key,"name":row.name,"fact":row.fact,"kind":kind})

func _build() -> void:
	for row in SouthernBorderData.SITES:
		_add("south",row.id,row,RELATIVE if row.placement=="relative" else SKETCH)
	for row in SouthernBorderData.CLANS:
		# 已知家族关联的山，含资源地。未确认驻地的家族只能查文字。
		_add("south","clan:"+row.id,row,INDEX if row.site=="" else RELATIVE)
	for key:String in NorthernPlainsData.SITES:
		var row:Dictionary=NorthernPlainsData.SITES[key]
		_add("north",key,row,GAME if row.get("game_only",false) else (RELATIVE if row.get("relative",false) else SKETCH))
	for key:String in CentralContinentData.SITES:
		var row:Dictionary=CentralContinentData.SITES[key]
		_add("central",key,row,INDEX if not row.has("pos") else (RELATIVE if row.get("relative",false) else SKETCH))
	for key:String in CentralContinentData.SECTS:
		var row:Dictionary=CentralContinentData.SECTS[key]
		_add("central",key,row,RELATIVE if row.has("site") else INDEX)
	for key:String in WesternDesertData.SITES:
		var row:Dictionary=WesternDesertData.SITES[key]
		_add("west",key,row,RELATIVE if row.get("relative",false) else SKETCH)
	var kinds:={EasternSeaData.RELATIVE:RELATIVE,EasternSeaData.SKETCH:SKETCH,EasternSeaData.INDEX:INDEX}
	for key:String in EasternSeaData.ENTRIES:
		_add("east",key,EasternSeaData.ENTRIES[key],kinds[EasternSeaData.placement(key)])
	for id:String in FiveRegions.EXTRA:
		var row:Array=FiveRegions.EXTRA[id]
		var kind:=GAME if row.size()<5 else (RELATIVE if id in ["w_evil","w_juling","s_woods","s_trade","s_brick","c_gate","c_trench","e_rainbow"] else SKETCH)
		_add(FiveRegions.PREFIX[id.left(1)],id,{"name":row[0],"fact":FiveRegions.NOTES.get(id,row[3])},kind)
	# 旧商道、渡口和青茅山周围的游戏踏查点也可直接搜索。家族与城镇分列，
	# 未核实的分寨、山口和营地不自动提升为正文地理记录。
	var survey:={}
	for site:Dictionary in World.EXPLORATION_SITES:
		var id:String=site.id
		var region:=FiveRegions.region_at(site.pos)
		var key:=id
		if FiveRegions.EXTRA.has(id) or SouthTerrain.STOPS.has(id) or NorthernPlainsData.SITES.has(id): pass
		elif site.has("key"): key=site.key
		else:
			key="site:"+id
			_add(region,key,{"name":site.name,"fact":site.text},GAME)
		survey[region+"/"+key]=site
	for entry in entries:
		var site:Dictionary=survey.get(entry.region+"/"+entry.key,{})
		entry.site=site.get("id","")
		entry.camp=site.get("kind","")=="camp"
		entry.market=FiveRegions.TOWNS.has(entry.site) or entry.site=="shangliang"
		entry.search=site.get("name","")
		if entry.site=="shangliang":
			for shop:String in ShangCityData.SERVICES: entry.search+=" "+ShangCityData.place_name(shop)
		if FiveRegions.TOWNS.has(entry.site):
			entry.search+=" "+FiveRegions.TOWNS[entry.site][0]
			for role in TravelSettlements.ROLES:
				var h:=TravelSettlements.near_service(entry.site,role)
				entry.search+=" "+h.name+" "+h.resident
	# 先排有依据的关系，再排推演、文字和游戏地点。同组保留各图的目录顺序。
	for kind in [RELATIVE,SKETCH,INDEX,GAME]:
		for entry in entries:
			if entry.kind!=kind: continue
			var region:String=WorldLore.REGIONS[entry.region].name
			_row(entry,region+"   "+entry.name.trim_prefix(region),entry.fact,TITLES[kind],UIStyle.JADE if kind==RELATIVE else UIStyle.DIM)

	# 建筑单列，地理志的正文与游戏地点计数仍只包括地理条目。
	for house in World.HOUSE_DATA:
		var door:=MapPlaces.doorway(house)
		doors[door.id]=door
		stock[door.id]=SettlementData.supplies(house.id,get_node("/root/Inv"))
		var region:=FiveRegions.region_at(door.pos)
		var entry:={"kind":DOORS,"region":region,"key":door.id,"name":house.name,
			"search":door.district+" "+house.hint+" "+house.get("resident","")+" "+door.label}
		if house.get("service","")=="post":
			for local_id in StreetFolk.locals(house.clan):
				var neighbour:=StreetFolk.profile(local_id)
				entry.search+=" "+neighbour.name+" "+neighbour.job
		_row(entry,house.name,"%s · %s\n%s"%[WorldLore.REGIONS[region].name,house.name,house.hint],door.label,UIStyle.GOLD)

# 人名从街区名册取，地图始终指向可问路的柜台。仅在打开寻访页后建立列表。
func _build_neighbours() -> void:
	for town:String in StreetFolk.LIST:
		var district:=StreetFolk.district(town)
		for slot in 7:
			var who:=StreetFolk.profile(StreetFolk.key(town,slot))
			var key:String="house:"+(who.id if who.resident else StreetFolk.key(town,6))
			var door:Dictionary=doors[key]
			var region:=FiveRegions.region_at(door.pos)
			var title:String=who.name+"  ·  "+who.job
			var hint:String=door.name+(" · 柜台" if who.resident else " · 到驿站打听行踪")
			var entry:={"region":region,"key":"folk:"+who.id,"name":who.name,"job":who.job,
				"search":WorldLore.REGIONS[region].name+district+" "+who.name+" "+who.job+" "+door.name,"kind":NEIGHBOURS}
			folk_doors[entry.key]=key
			_row(entry,title,hint,district,UIStyle.JADE)

func _row(entry:Dictionary,title:String,hint:String,tag:String,color:Color) -> void:
	var button:=UIStyle.button(title,picked.emit.bind(entry.region,entry.key))
	button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text=true
	button.tooltip_text=hint
	button.set_meta("entry",entry)
	button.add_theme_stylebox_override("normal",_row_style(false))
	button.add_theme_stylebox_override("hover",_row_style(true))
	button.add_theme_stylebox_override("pressed",_row_style(true))
	button.add_theme_stylebox_override("focus",UIStyle.box(Color.TRANSPARENT,Color("9a6b2b"),2))
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
		button.add_theme_color_override(state,ScrollAtlas.INK if state=="font_color" else ScrollAtlas.SEAL)
	button.add_theme_font_size_override("font_size",15)
	var badge:=UIStyle.label(tag,13,Color("885122") if color==UIStyle.GOLD else Color("236254"))
	badge.set_anchors_preset(PRESET_CENTER_RIGHT)
	badge.offset_left=-68
	badge.offset_right=-8
	badge.offset_top=-11
	badge.offset_bottom=11
	badge.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	button.add_child(badge)
	rows.add_child(button)
	ordered.append(button)

var _styles:Dictionary={}
func _row_style(is_hover:bool) -> StyleBox:
	if not _styles.has(is_hover):
		var box:=UIStyle.box(Color("e7d1a4") if is_hover else Color("f6ecd4"),Color("bca173") if is_hover else Color("cdb994"),1)
		box.set_border_width_all(0)
		box.border_width_bottom=1
		box.border_width_left=3 if is_hover else 0
		box.content_margin_right=75
		box.content_margin_left=9
		box.content_margin_top=8
		box.content_margin_bottom=8
		_styles[is_hover]=box
	return _styles[is_hover]

func _match_goods(door:Dictionary,term:String) -> Dictionary:
	if term.is_empty() or stock[door.id].is_empty() or not game.service_available(door.house.id): return {}
	var inventory:=get_node("/root/Inv")
	for goods:Dictionary in stock[door.id]:
		if SettlementData.supply_matches(goods.name,term,inventory): return goods
	return {}

static func price_text(goods:Dictionary) -> String:
	return "%s ×%d · %d 元石"%[goods.name,goods.count,goods.price]

func refresh(keep_scroll:bool=false) -> void:
	if entries.is_empty(): _build()
	var territory:String=SCOPES[maxi(scope.selected,0)]
	var available:=0
	var shopping:=category.selected==SUPPLIES
	var visiting:=category.selected==NEIGHBOURS
	if visiting and folk_doors.is_empty(): _build_neighbours()
	var can_compare:bool=game.world.layer==0
	var origin:=MapPlaces.origin(game)
	if game.shang_city!=null and game.shang_city.active: origin=game.shang_city.return_pos
	search.placeholder_text="输入物资或蛊食名" if shopping else ("地名、人名、货品" if category.selected in [ALL,DOORS] else "地名、家族、门派")
	if visiting: search.placeholder_text="姓名、职业、街区"
	offers.clear()
	var sellers:Array[Button]=[]
	var term:=search.text.strip_edges().replace("中州","中洲")
	var words:=term.replace("·"," ").split(" ",false)
	var exact:Array[Button]=[]
	var names:Array[Button]=[]
	var related:Array[Button]=[]
	for button in ordered:
		var entry:Dictionary=button.get_meta("entry")
		if not territory.is_empty() and entry.region!=territory:
			button.visible=false
			continue
		var kind:int=entry.kind
		if visiting or kind==NEIGHBOURS:
			button.visible=visiting and kind==NEIGHBOURS
			if not button.visible: continue
			available+=1
			for word in words:
				if not entry.search.contains(word):
					button.visible=false
					break
			if not button.visible: continue
			if term==entry.name or term==entry.job or term=="": exact.append(button)
			else: names.append(button)
			continue
		if kind==DOORS:
			var door:Dictionary=doors[entry.key]
			button.visible=(shopping or category.selected==DOORS or (category.selected==ALL and term!="")) and MapPlaces.known_house(game,door.house)
			if shopping and (stock[door.id].is_empty() or not game.service_available(door.house.id)): button.visible=false
			if not button.visible: continue
			available+=1
			var full:String=WorldLore.REGIONS[entry.region].name+entry.name
			var cleaned:=term.replace(" ","").replace("·","")
			var goods:=_match_goods(door,term)
			var badge:Label=button.get_child(0)
			badge.text=door.label
			button.tooltip_text="%s · %s\n%s"%[WorldLore.REGIONS[entry.region].name,door.name,door.text]
			if (shopping and term=="") or not goods.is_empty():
				if not goods.is_empty():
					offers[door.id]=goods
					badge.text="%d 元石"%goods.price
					button.tooltip_text+="\n"+price_text(goods)
				else: badge.text="%d 种"%stock[door.id].size()
				entry.distance=origin.distance_squared_to(door.target)
				sellers.append(button)
			elif shopping: button.visible=false
			elif term=="" or entry.name.replace(" · ","")==cleaned or full.replace(" · ","")==cleaned: exact.append(button)
			elif full.replace(" · ","").contains(cleaned) or entry.search.contains(term): names.append(button)
			else: button.visible=false
			continue
		if category.selected==DOORS or shopping:
			button.visible=false
			continue
		available+=1
		var visited:bool=entry.site!="" and game!=null and game.visited_sites.has(entry.site)
		var badge:Label=button.get_child(0)
		if entry.site!="" and category.selected in [CAMP,MARKET,SURVEY,UNSEEN,VISITED]:
			badge.text="已到访" if visited else ("街市" if entry.market else ("营地" if entry.camp else "待踏查"))
			badge.add_theme_color_override("font_color",Color("236254") if visited else Color("844221"))
		else:
			badge.text=TITLES[kind]
			badge.add_theme_color_override("font_color",Color("236254") if kind==RELATIVE else Color("746049"))
		match category.selected:
			BOOK: button.visible=kind!=GAME
			CAMP: button.visible=entry.camp
			MARKET: button.visible=entry.market
			SURVEY: button.visible=entry.site!=""
			UNSEEN: button.visible=entry.site!="" and not visited
			VISITED: button.visible=visited
			_: button.visible=category.selected in [ALL,kind]
		if not button.visible: continue
		if term=="" or entry.name==term: exact.append(button)
		elif entry.name.contains(term) or button.text.replace(" ","")==term or entry.search.replace(" · ","").contains(term): names.append(button)
		elif button.text.contains(term) or entry.fact.contains(term): related.append(button)
		else: button.visible=false
	if can_compare: sellers.sort_custom(func(a:Button,b:Button): return a.get_meta("entry").distance<b.get_meta("entry").distance)
	var results:=exact+sellers+names+related
	var count:=results.size()
	var active:=category.selected!=ALL or not term.is_empty() or not territory.is_empty()
	var matches:={}
	if active:
		for result:Button in results:
			var item:Dictionary=result.get_meta("entry")
			if visiting:
				matches[folk_doors[item.key]]=true
				continue
			for id:String in MapPlaces.destinations(item):
				if doors.has(id) and not MapPlaces.known_house(game,doors[id].house): continue
				matches[id]=true
	map_filtered.emit(active,matches,category.selected in [BOOK,RELATIVE,SKETCH,INDEX])
	for i in count:
		if results[i].get_index()!=i: rows.move_child(results[i],i)
	summary.text="%d / %d 条   ·   点条目查出处与图注"%[count,available] if count else "没有匹配条目，试试其他分类或地名。"
	if category.selected==DOORS and count: summary.text="%d / %d 处   ·   点门牌可标记门前"%[count,available]
	if shopping:
		summary.text=("%d / %d 家   ·   "%[count,available]+("按直线距离排序" if can_compare else "仅列地表在售补给")) if count else "暂无在售店铺，试试其他货品或地域。"
	if visiting:
		summary.text=("%d / %d 人   ·   点姓名查驿站或柜台"%[count,available]) if count else "查无此人，试试职业名或其他地域。"
	if not keep_scroll: scroll.scroll_vertical=0

func _submit(_term:String) -> void:
	for button:Button in rows.get_children():
		if button.visible:
			search.release_focus()
			button.pressed.emit()
			return
