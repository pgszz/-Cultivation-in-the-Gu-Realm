class_name VillageUI
extends Control

var game: Node
var portrait:=StreetPortrait.new()
var speaker_bar:=HBoxContainer.new()
var speaker_name:=UIStyle.title("",34)
var speaker_status:=UIStyle.label("",15,UIStyle.JADE)
var dialog_rule:=HSeparator.new()
var title: Label
var description: Label
var actions: VBoxContainer
var message: Label
var action_scroll: ScrollContainer
var order_buttons: Dictionary = {}
var camp_claim: Button
var camp_treat: Button
var mode := ""
var panel: PanelContainer
var gu_buttons: Dictionary = {}
var repair_button: Button
var object_buttons: Dictionary = {}
var shop_filter: OptionButton
var supply_buttons: Dictionary = {}
var caravan_buttons: Dictionary = {}
var direction_buttons: Dictionary = {}
var clinic_button: Button
var banner:=RegionBanner.new()
var travel_tools:=HBoxContainer.new()
var supplies_search:=LineEdit.new()
var balance:=UIStyle.label("",14,UIStyle.GOLD)
var local_roads:Button
var no_goods:=UIStyle.label("没有匹配商品，清空关键词可查看全部。",14,UIStyle.DIM)

func _ready()->void:
	UIStyle.fill(self)
	var shade:=ColorRect.new()
	shade.color=UIStyle.SHADE
	UIStyle.fill(shade)
	add_child(shade)
	var center:=CenterContainer.new()
	UIStyle.fill(center)
	add_child(center)
	panel=PanelContainer.new()
	panel.custom_minimum_size=Vector2(590,530)
	panel.add_theme_stylebox_override("panel",UIStyle.surface())
	center.add_child(panel)
	var columns:=HBoxContainer.new()
	columns.add_theme_constant_override("separation",22)
	panel.add_child(columns)
	columns.add_child(portrait)
	var layout:=VBoxContainer.new()
	layout.add_theme_constant_override("separation",10)
	layout.size_flags_horizontal=SIZE_EXPAND_FILL
	columns.add_child(layout)
	title=UIStyle.title("")
	layout.add_child(title)
	speaker_bar.add_child(speaker_name)
	speaker_name.size_flags_horizontal=SIZE_EXPAND_FILL
	speaker_bar.add_child(speaker_status)
	layout.add_child(speaker_bar)
	speaker_bar.hide()
	layout.add_child(banner)
	description=UIStyle.label("",16)
	description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size.x=510
	layout.add_child(description)
	dialog_rule.hide()
	layout.add_child(dialog_rule)
	layout.add_child(travel_tools)
	local_roads=UIStyle.button("问路与标记",_local_roads)
	travel_tools.add_child(local_roads)
	supplies_search.placeholder_text="搜商品或蛊食"
	supplies_search.clear_button_enabled=true
	supplies_search.text_changed.connect(_search_stock)
	supplies_search.size_flags_horizontal=SIZE_EXPAND_FILL
	travel_tools.add_child(supplies_search)
	balance.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	balance.size_flags_horizontal=SIZE_EXPAND_FILL
	travel_tools.add_child(balance)
	layout.add_child(no_goods)
	no_goods.hide()
	travel_tools.hide()
	shop_filter=OptionButton.new()
	for label in ["全部商品与服务","蛊虫","供养与补给","其他服务"]: shop_filter.add_item(label)
	shop_filter.item_selected.connect(func(_index:int): _filter_shop())
	layout.add_child(shop_filter)
	shop_filter.hide()
	action_scroll=ScrollContainer.new()
	action_scroll.follow_focus=true
	action_scroll.size_flags_vertical=SIZE_EXPAND_FILL
	action_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	action_scroll.custom_minimum_size.y=270
	layout.add_child(action_scroll)
	actions=VBoxContainer.new()
	actions.size_flags_horizontal=SIZE_EXPAND_FILL
	actions.add_theme_constant_override("separation",10)
	action_scroll.add_child(actions)
	message=UIStyle.label("",15,UIStyle.JADE)
	message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(message)
	layout.add_child(UIStyle.quiet_button("告辞 · Esc",close))
	visible=false

func _prepare(kind: String) -> void:
	mode=kind
	portrait.hide()
	speaker_bar.hide()
	dialog_rule.hide()
	actions.add_theme_constant_override("separation",10)
	description.remove_theme_font_size_override("font_size")
	description.remove_theme_constant_override("line_spacing")
	description.remove_theme_color_override("font_color")
	description.custom_minimum_size.y=0
	panel.custom_minimum_size.x=590
	banner.hide()
	title.show()
	travel_tools.hide()
	no_goods.hide()
	supplies_search.clear()
	panel.custom_minimum_size.y=minf(530,get_viewport_rect().size.y-20)
	action_scroll.custom_minimum_size.y=180 if kind=="conversation" and get_viewport_rect().size.y<620 else 270
	gu_buttons.clear()
	supply_buttons.clear()
	direction_buttons.clear()
	clinic_button=null
	shop_filter.hide()
	shop_filter.select(0)
	order_buttons.clear()
	object_buttons.clear()
	repair_button=null
	camp_claim=null
	camp_treat=null
	for child in actions.get_children():
		actions.remove_child(child)
		child.queue_free()
	action_scroll.scroll_vertical=0
	message.text=""
	visible=true
	game.paused=true
	if game.residents.has(kind):
		var resident:Npc=game.residents[kind]
		if game.service_available(kind):
			var chat:=UIStyle.button("与%s聊聊" % resident.npc_name,func(): show_conversation(resident))
			chat.name="CounterChat"
			actions.add_child(chat)

func show_service(kind:String)->void:
	var building:=SettlementData.building(kind)
	if not building.is_empty():
		_show_settlement(building)
		return
	_prepare(kind)
	match kind:
		"clinic":
			title.text="古月药堂 · 普通医者"
			description.text="目前提供普通伤口包扎。缺失的肢体或眼睛，需要具备相应效用的蛊术；这里不会付钱直接再生。"
			actions.add_child(UIStyle.button("包扎出血伤口 · 2 元石",func():
				game.clinic_heal()
				if travel_tools.visible: _balance()
				message.text=game.last_action_message
			))
			actions.add_child(_item_button("绷带 ×1 · 1 元石","bandage",_buy.bind("bandage",1)))
		"shop":
			shop_filter.show()
			title.text="古月商铺 · 补给"
			description.text="蛊虫与专属供养。购得的蛊放进行囊，按 R 炼化，Q 查看键位。库存与三寨上架属于游戏设计；原创蛊有明确标记。"
			var petals:=_item_button("月兰花瓣 ×%d · 1 元石"%SettlementData.supply_count("moon_petals"),"moon_petals",_buy.bind("moon_petals",1))
			supply_buttons["moon_petals"]=petals
			actions.add_child(petals)
			actions.add_child(_item_button("青竹酒 ×1坛 · 2 元石","bamboo_wine",_buy.bind("bamboo_wine",2)))
			actions.add_child(_item_button("玉石 ×2两 · 4 元石","jade",_buy.bind("jade",4)))
			actions.add_child(_item_button("绷带 ×1 · 1 元石","bandage",_buy.bind("bandage",1)))
			actions.add_child(_item_button("整猪肉 · 一头成年猪份 · 12 元石","pork_ration",_buy.bind("pork_ration",12)))
			actions.add_child(UIStyle.button("小光蛊专用供养 · 一日份 · 1 元石",_buy.bind("light_care",1)))
			for id in ["moon_glow","moon_raiment"]:
				actions.add_child(UIStyle.button(GameData.GU[id].name+"专用供养 · 一日份 · 2 元石",_buy.bind(GameData.GU[id].preferred_food,2)))
			for id in GameData.EXPANSION_GU:
				var food:String=GameData.GU[id].preferred_food
				var supply:=UIStyle.button("%s专用供养 · 一日份 · 1 元石" % GameData.GU[id].name,_buy.bind(food,1))
				supply.tooltip_text="具体食材尚待考据；每只蛊独立使用自己的供养，不能通喂。"
				supply_buttons[food]=supply
				actions.add_child(supply)
			for button in actions.get_children(): button.set_meta("shop_group",2)
			_add_utility_food()
			for id in GameData.shop_gu_ids("shop"):
				var remaining:int=game.gu_shop_remaining(id)
				var sold:bool=remaining<=0
				var button:=UIStyle.button("%s · %d 元石 · %s" % [GuProgression.title(id),GameData.GU_SHOP[id],"售罄" if sold else "余%d只"%remaining],_buy_gu.bind(id))
				button.tooltip_text=GuProgression.power(id)+"\n"+GuProgression.routes(id)
				GuArt.decorate(button,id,36)
				button.disabled=sold
				gu_buttons[id]=button
				button.set_meta("shop_group",1)
				actions.add_child(button)
			actions.add_child(UIStyle.button("山寨委托 · 材料与踏查 →",show_commissions))
			actions.add_child(UIStyle.button("出售猎获与材料 →",func():
				close()
				game.open_journal("inventory")
			))
		"home":
			title.text="竹楼居所 · 修行札记"
			description.text="床榻可休息，木箱可整理行囊。按 L 查阅山闻与《人祖传》。"
			var tide:WolfTide=game.timeline.tide
			if tide.fort_active():
				title.text="临时堡垒 · 守寨竹楼"
				description.text="东门的工料暂存于此。每批狼群来袭时可领木料、碎石各一份，错过的批次不补发。靠近东门按 F 修缮。"
				var claim:=UIStyle.button("领用第 %d 批工料"%maxi(1,tide.wave))
				claim.name="FortKit"
				claim.tooltip_text=tide.kit_blocker()
				claim.disabled=claim.tooltip_text!=""
				if claim.disabled: message.text=claim.tooltip_text
				claim.pressed.connect(func():
					message.text=tide.claim_kit()
					claim.tooltip_text=tide.kit_blocker()
					claim.disabled=claim.tooltip_text!=""
				)
				actions.add_child(claim)
				actions.add_child(UIStyle.button("标记古月东门 · 耐久 %d / 120"%game.world.walls.hp,func():
					if game.set_waypoint(WolfTide.GATE,"古月东门"): close()
					else: message.text=game.last_action_message
				))
			actions.add_child(UIStyle.button("查阅青茅纪事",func():
				close()
				game.open_journal("journey")
			))
		"ancestral":
			title.text="古月宗族祠堂"
			description.text="宗族祭祀与家老议事的场所。古月一族以地下灵泉为根基；开窍大典在地下溶洞举行。"
			if not game.player.aperture.is_open(): actions.add_child(UIStyle.button("希望蛊开窍 · 标记地下溶洞",func(): game.guide_awakening()))
		_:
			title.text="古月学堂 · 地理与修行"
			if not game.player.aperture.is_open(): actions.add_child(UIStyle.button("希望蛊开窍 · 标记地下溶洞",func(): game.guide_awakening()))
			description.text="青茅山位于南疆，山上有古月、白家、熊家三寨。黑白两天轮转，五域之间有界壁。"
			actions.add_child(UIStyle.button("山寨委托 · 材料与踏查 →",show_commissions))
			actions.add_child(UIStyle.button("查看地理志",func():
				close()
				game.open_journal("map")
			))

	if PaintedArt.HOUSE_FRAMES.has(kind) and kind not in ["spring_cave","flower_cave"]:
		_illustrate("south",title.text,"古月山寨",PaintedArt.prop("house","house:"+kind))

func _illustrate(region:String,place:String,caption:String,icon:Texture2D=null) -> void:
	title.hide()
	banner.configure(region,place,caption,icon)
	panel.custom_minimum_size.y=minf(615,get_viewport_rect().size.y-24)
	action_scroll.custom_minimum_size.y=185

func _local_roads() -> void:
	var data:=SettlementData.building(mode)
	if not data.is_empty(): show_directions(data.clan,data.name)

func _search_stock(query:String) -> void:
	var term:=query.strip_edges()
	var inventory:=get_node("/root/Inv")
	for child in actions.get_children():
		child.visible=term.is_empty() or (child.has_meta("supply_name") and SettlementData.supply_matches(child.get_meta("supply_name"),term,inventory))
	no_goods.visible=not term.is_empty() and not actions.get_children().any(func(child): return child.visible)
	action_scroll.scroll_vertical=0

func _balance() -> void:
	balance.text="随身元石  %d"%game.player.crystals
	var inv:Inventory=game.get_node("/root/Inv")
	for id in supply_buttons:
		supply_buttons[id].tooltip_text="随身 %d  ·  还能携带 %d"%[inv.get_item_count(id),inv.room_for(id)]

func _show_settlement(building: Dictionary) -> void:
	_prepare(building.id)
	title.text=building.name
	var traveler:bool=building.get("travel",false)
	if traveler:
		_illustrate(building.region,building.name,building.resident,RegionArt.counter(building.region,building.service))
	else:
		_illustrate("south",building.name,"白家寨" if building.clan=="bai" else "熊家寨",RegionArt.sprite(building.art))
	if building.service!="spring" and not game.service_available(building.id):
		description.text="住民已死亡或与你敌对，无法提供服务。"
		return
	travel_tools.visible=traveler
	supplies_search.visible=building.service=="shop"
	match String(building.service):
		"tea","atelier","post":
			_street_counter(building)
		"hall":
			description.text=("白家以溪流蛊为家族标志。" if building.clan=="bai" else "熊家以熊力蛊为家族标志，山寨位于青茅山较低的山脚。")+"寨中可补给、包扎、拜访住户和查阅山志。"
		"shop":
			if traveler:
				description.text="货架上有行路补给和蛊食。购买前可悬停查看行囊余量，出售猎获请打开行囊。"
				actions.add_child(UIStyle.button("出售猎获与材料 →",_open_page.bind("inventory")))
			else:
				shop_filter.show()
				description.text="本寨蛊虫、专属蛊食与行路补给。购蛊后按 R 炼化，Q 查看键位。溪流蛊效用为改编，其余新蛊标为原创。三寨均备有本批全部口粮。"
				_add_gu_stock(building.id)
		"clinic":
			description.text="普通医者可包扎出血伤口；毁损部位需要有相应作用的蛊术，普通包扎不会再生。"
			clinic_button=UIStyle.button("包扎出血伤口 · 2 元石",func():
				game.clinic_heal()
				if travel_tools.visible: _balance()
				message.text=game.last_action_message
			)
			actions.add_child(clinic_button)
		"inn":
			description.text="行脚客舍可歇脚、包扎和整理行囊。床榻休息与打坐按原有时间推进，不会瞬间补满气血或真元。"
			actions.add_child(UIStyle.button("就地打坐 · J 收功",func():
				close()
				game.toggle_meditation()
			))
			actions.add_child(UIStyle.button("查看伤势 / 使用绷带",_open_page.bind("body")))
		"archive":
			description.text="学堂记述空窍、用养炼和青茅山地理。温养需要调动真元；猎杀不会直接增长修为。"
			actions.add_child(UIStyle.button("查看空窍与修行",_open_page.bind("aperture")))
		"home":
			description.text=("住户谈起沿溪而建的街巷，商铺在会客楼东侧，药堂在西侧。" if building.clan=="bai" else "住户谈起山脚行旅与竹木生计，商铺在会客楼西侧，药堂在东侧。")+"可到客舍歇脚，沿街往北查看本寨元泉。"
		"workshop":
			description.text="工坊买卖木料与碎石。携带材料靠近受损物件，按 F 检查并修缮；修好房屋不会让已死亡的住民复生。"
		"spring":
			description.text="元泉是家族立寨根基，出产元石。这是受家族管理的资源，观察不会领取元石或瞬间恢复真元。"
	var stock:=SettlementData.stock(building.id)
	for id in stock:
		var button:=_item_button("%s ×%d · %d 元石"%[game.get_node("/root/Inv").get_item_name(id),SettlementData.supply_count(id),stock[id]],id,_buy.bind(id,int(stock[id])))
		supply_buttons[id]=button
		button.set_meta("supply_name",game.get_node("/root/Inv").get_item_name(id))
		button.set_meta("shop_group",2)
		actions.add_child(button)
	if traveler: _balance()
	if not traveler and SettlementData.can_sell(building.id):
		actions.add_child(UIStyle.button("出售木石材料 →" if building.service=="workshop" else "出售猎获与材料 →",_open_page.bind("inventory")))
	actions.add_child(UIStyle.button("整理随身行囊",_open_page.bind("inventory")))
	if not traveler: actions.add_child(UIStyle.button("寨内指路 →",show_directions.bind(building.clan,building.name)))
	if building.service=="hall": _add_directions(building.clan)

func _street_action(key:String,label:String,callback:Callable,hint:String="") -> Button:
	var button:=UIStyle.button(label,callback)
	button.name="Street_"+key
	button.tooltip_text=hint
	actions.add_child(button)
	return button

func _tea_options(building:Dictionary) -> void:
	var effects:GuEffects=game.player.gu_effects
	var keeper:Npc=game.residents[building.id]
	var pot:String=StreetServices.TEAS[building.region]
	description.text="体力 %.0f / 100   ·   蛮力负担 %.0f / 100\n%s说「%s」"%[effects.stamina,effects.strain,keeper.npc_name,StreetServices.tea_hint(effects,keeper)]
	var options:=HBoxContainer.new()
	options.add_theme_constant_override("separation",6)
	actions.add_child(options)
	var group:=ButtonGroup.new()
	var serve:=_street_action("tea","",func(): _service_request(building.id,"tea",group.get_pressed_button().get_index()))
	serve.disabled=(effects.stamina>=100 and effects.strain<=0) or game.player.crystals<StreetServices.COST
	UIStyle.primary(serve)
	for i in StreetServices.BREWS.size():
		var recipe:Array=StreetServices.BREWS[i]
		var pick:=UIStyle.quiet_button("%s  +%d / −%d"%[recipe[1],recipe[2],recipe[3]])
		pick.name="Street_brew_"+str(i)
		pick.size_flags_horizontal=SIZE_EXPAND_FILL
		pick.toggle_mode=true
		pick.button_group=group
		pick.tooltip_text="最多恢复 %d 体力，缓解 %d 蛮力负担。选好口味，点下方按钮才会付茶钱。"%[recipe[2],recipe[3]]
		options.add_child(pick)
		pick.toggled.connect(func(selected:bool):
			UIStyle.current_tab(pick,selected)
			if selected:
				var change:=StreetServices.benefit(effects,i)
				serve.text="喝碗%s · %s  /  1 元石　 体力 +%.1f   负担 −%.1f"%[pot,recipe[1],change.x,change.y])
	group.get_buttons()[StreetServices.familiar_brew(keeper)].button_pressed=true

func _ask_about_locals(building:Dictionary) -> void:
	var group:=GridContainer.new()
	group.columns=2
	group.add_theme_constant_override("h_separation",8)
	group.add_theme_constant_override("v_separation",6)
	actions.add_child(group)
	for i in 4:
		var id:=StreetFolk.key(building.clan,i)
		var data:=StreetFolk.profile(id)
		var button:=UIStyle.quiet_button("聊聊%s  ·  %s"%[data.name,data.job],_local_news.bind(building.id,i))
		button.name="Street_news_"+str(i)
		button.size_flags_horizontal=SIZE_EXPAND_FILL
		button.custom_minimum_size=Vector2(216,52)
		button.icon=PortraitArt.icon(game.population.actors[id])
		button.expand_icon=true
		button.add_theme_constant_override("icon_max_width",40)
		button.add_theme_constant_override("h_separation",10)
		button.texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_color_override("font_color",UIStyle.INK)
		group.add_child(button)

func _street_counter(building:Dictionary) -> void:
	var why:=StreetServices.blocker(game,building.id,building.service)
	if why!="":
		description.text=why
		return
	var streets:StreetLife=game.population.streets
	match building.service:
		"tea":
			actions.add_theme_constant_override("separation",6)
			_tea_options(building)
			_ask_about_locals(building)
		"atelier":
			description.text="带猎获来做工，成品留在坊里，工钱以路上用得着的补给抵付。"
			var inv:Inventory=game.get_node("/root/Inv")
			for i in StreetServices.PROJECTS.size():
				var task:Array=StreetServices.PROJECTS[i]
				var needs:Dictionary=task[1]
				var current:=PackedStringArray()
				var enough:=true
				for item in needs:
					current.append("%s %d/%d"%[inv.get_item_name(item),inv.get_item_count(item),needs[item]])
					if not inv.has_item(item,needs[item]): enough=false
				var label:="%s   ·   %s   →   %s"%[task[0],"  ".join(current),StreetServices.materials(inv,task[2])]
				var button:=_street_action("forge_"+str(i),label,_service_request.bind(building.id,"forge",i))
				button.disabled=not enough
				button.tooltip_text="随身材料 / 所需数量。成品留在工坊，右侧为报酬。"
		"post":
			panel.custom_minimum_size.x=678
			actions.add_theme_constant_override("separation",6)
			description.text="托信一次只带一封。送到本人手上，或交还任意驿站。"
			if not streets.mail.is_empty():
				var note:=streets.mail
				var source:=StreetFolk.profile(note.sender)
				var dest:=StreetFolk.profile(note.to)
				var why_not:=StreetServices.availability(game,note.to)
				description.text="%s托给%s的信%s"%[source.name,dest.name,"，请亲手交付。" if why_not=="" else " · 收信人"+why_not+"，可交还驿站。"]
				var held:=HBoxContainer.new()
				actions.add_child(held)
				var find:=_street_action("recipient","寻访收信人  ·  "+dest.name,_mark_neighbour.bind(building.id,note.to))
				find.reparent(held,false)
				find.disabled=why_not!=""
				find.size_flags_horizontal=SIZE_EXPAND_FILL
				var remove:=_street_action("return","交还信件",_service_request.bind(building.id,"return"))
				remove.reparent(held,false)
				remove.custom_minimum_size.x=160
			for i in 4: _letter_row(building,i,streets.mail.is_empty())

func _letter_row(building:Dictionary,i:int,show_letters:bool) -> void:
	var id:=StreetFolk.key(building.clan,i)
	var who:=StreetFolk.profile(id)
	var friend:=StreetFolk.profile(who.friend)
	var person:WorldPerson=game.population.actors[id]
	var unavailable:=StreetServices.availability(game,id)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	row.name="PostRow_"+str(i)
	actions.add_child(row)
	var face:=TextureRect.new()
	face.custom_minimum_size=Vector2(48,48)
	face.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.texture=PortraitArt.icon(person)
	face.mouse_filter=MOUSE_FILTER_IGNORE
	row.add_child(face)
	var summary:=VBoxContainer.new()
	summary.add_theme_constant_override("separation",1)
	summary.size_flags_horizontal=SIZE_EXPAND_FILL
	row.add_child(summary)
	summary.add_child(UIStyle.label("%s    ·    %s"%[who.name,who.job],16,UIStyle.INK))
	var detail:=UIStyle.label(person.activity if unavailable=="" else unavailable,14,UIStyle.DIM if unavailable=="" else UIStyle.RED)
	detail.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	detail.tooltip_text=detail.text
	summary.add_child(detail)
	var seek:=UIStyle.button("寻访",_mark_neighbour.bind(building.id,id))
	seek.name="Street_find_"+str(i)
	seek.disabled=unavailable!=""
	seek.custom_minimum_size.x=84
	row.add_child(seek)
	if not show_letters: return
	var blocked:=StreetServices.letter_blocker(game,building.id,id)
	var send:=UIStyle.button("捎信给"+friend.name if blocked=="" else blocked,_service_request.bind(building.id,"letter",i))
	send.name="Street_letter_"+str(i)
	send.disabled=blocked!=""
	send.custom_minimum_size.x=160
	send.tooltip_text="%s  →  %s · %s"%[who.name,friend.name,who.bond] if blocked=="" else blocked
	send.add_theme_color_override("font_color",UIStyle.GOLD)
	send.add_theme_stylebox_override("normal",UIStyle.box(Color("2b2c21"),Color("846942"),3))
	row.add_child(send)

func _local_news(id:String,slot:int) -> void:
	var why:=StreetServices.blocker(game,id,"tea")
	message.text=why if why!="" else StreetServices.news(game,SettlementData.building(id).clan,slot)

func _mark_neighbour(id:String,target:String) -> void:
	var why:=StreetServices.blocker(game,id,"post")
	message.text=why if why!="" else StreetServices.mark(game,target)

func _service_request(id:String,action:String,index:int=-1) -> void:
	var result:=""
	match action:
		"tea": result=StreetServices.tea(game,id,index)
		"forge": result=StreetServices.forge(game,id,index)
		"letter": result=StreetServices.take_letter(game,id,StreetFolk.key(SettlementData.building(id).clan,index))
		"return": result=StreetServices.give_back(game,id)
	if visible and mode==id:
		show_service(id)
		message.text=result

func show_directions(clan: String, speaker: String) -> void:
	_prepare("directions")
	title.text=speaker+" · 指路"
	description.text="选择要去的地方，在地图上留下标记。沿街走到门前按 E 进入，关图后可跟随方向提示。"
	if FiveRegions.TOWNS.has(clan):
		var data:Array=FiveRegions.TOWNS[clan]
		_illustrate(data[1],data[0]+" · 问路","街市与沿途去处",RegionArt.sprite(RegionArt.TOWN_VIEWS[clan]))
		description.text=data[2]+"  选一处在山志上标记，门前按 E 进入。"
	elif RegionArt.CLAN_FLAGS.has(clan):
		_illustrate("south",title.text,"白家寨" if clan=="bai" else "熊家寨",RegionArt.sprite(RegionArt.CLAN_FLAGS[clan]))
	_add_directions(clan)
	if FiveRegions.TOWNS.has(clan): _connections(clan,FiveRegions.destination(clan))

func _connections(clan:String,origin:Vector2i) -> void:
	var near:=TravelSettlements.connections(clan)
	if near.is_empty(): return
	actions.add_child(UIStyle.section("相邻行程  ·  直线距离"))
	for site in near:
		var delta:=Vector2(site.pos-origin)
		var button:=UIStyle.button("%s   ·   %s   ·   约 %.0f 步"%[TravelSettlements.direction(delta),site.name,delta.length()],func():
			if game.set_waypoint(TerrainLayers.center(site.pos),site.name):
				message.text="已在山志标记「"+site.name+"」。"
			else: message.text=game.last_action_message
		)
		button.tooltip_text=site.text
		direction_buttons[site.id]=button
		actions.add_child(button)

func _add_directions(clan: String) -> void:
	for house in World.HOUSE_DATA:
		if house.get("clan","guyue")!=clan or house.id in ["flower_cave","spring_cave"]: continue
		var button:=UIStyle.button("标记 · "+house.name,func():
			if game.set_waypoint(house.pos+Vector2(0,40),house.name):
				message.text="已标记「"+house.name+"」，沿街前往。"
			else: message.text=game.last_action_message
		)
		button.icon=PaintedArt.prop(house.get("kind","house"),"house:"+house.id)
		button.expand_icon=true
		button.custom_minimum_size.y=49
		button.add_theme_constant_override("icon_max_width",56)
		button.text=house.name+"    ·    "+house.hint
		direction_buttons[house.id]=button
		actions.add_child(button)

func _buy_gu(id: String) -> void:
	game.buy_gu(id)
	message.text=game.last_action_message
	var remaining:int=game.gu_shop_remaining(id)
	gu_buttons[id].disabled=remaining<=0
	gu_buttons[id].text="%s · %d 元石 · %s" % [GuProgression.title(id),GameData.GU_SHOP[id],"售罄" if remaining<=0 else "余%d只"%remaining]

func _add_gu_stock(shop: String) -> void:
	for id in GameData.shop_gu_ids(shop):
		var remaining:int=game.gu_shop_remaining(id)
		var button:=UIStyle.button("%s · %d 元石 · %s" % [GuProgression.title(id),GameData.GU_SHOP[id],"售罄" if remaining<=0 else "余%d只"%remaining],_buy_gu.bind(id))
		button.tooltip_text=GameData.GU[id].get("origin","")+"\n"+GameData.activation_hint(id)
		GuArt.decorate(button,id,36)
		button.disabled=remaining<=0
		button.set_meta("shop_group",1)
		gu_buttons[id]=button
		actions.add_child(button)

func _add_utility_food() -> void:
	for food in GameData.utility_food_stock():
		var button:=UIStyle.button(FoodSystem.GRAINS[food].name+" · 1 元石",_buy.bind(food,1))
		button.tooltip_text=game.get_node("/root/Food").get_food_description(food)
		button.set_meta("shop_group",2)
		supply_buttons[food]=button
		actions.add_child(button)

func show_conversation(person: Npc, response: String = "", discussing_basket:bool=false) -> void:
	var blocker:String=game.person_talk_blocker(person,true)
	if blocker!="":
		message.text=blocker
		return
	_prepare("conversation")
	portrait.present(person)
	if portrait.visible: panel.custom_minimum_size.x=866
	person.facing=(game.player.position-person.position).angle()
	if not person.social.met:
		var before:=person.social.save_data(person)
		if person.social.meet(person) and not game.save_game():
			person.social.load_data(person,before)
			message.text="这次相识未能保存。"
	title.text="%s · %s · 好感 %+d" % [person.npc_name,person.social.label(person),person.social.affinity]
	var profile:Dictionary=person.inspection_data()
	var words:=NpcConversation.greeting(game,person) if response=="" else response
	if portrait.visible:
		title.hide()
		speaker_bar.show()
		speaker_name.text=person.npc_name
		speaker_status.text="%s   ·   好感 %+d"%[person.social.label(person),person.social.affinity]
		speaker_status.add_theme_color_override("font_color",person.social.tint(person))
		dialog_rule.show()
		description.add_theme_font_size_override("font_size",19)
		description.add_theme_constant_override("line_spacing",6)
		description.add_theme_color_override("font_color",Color("f7edda"))
		description.custom_minimum_size.y=78
		action_scroll.custom_minimum_size.y=186
		actions.add_theme_constant_override("separation",6)
	description.text=("「"+words+"」" if not words.contains("\n") else words) if portrait.visible else "%s · %s\n\n「%s」" % [profile.role,profile.activity,words]
	var discussing_wish:=false
	if person is WorldPerson and not person.neighbor.is_empty():
		var streets:StreetLife=game.population.streets
		var friend:=streets.friend_of(person)
		var later:=streets.keepsakes.retell(person)
		if later!="" and response!=later and friend!=null and not StreetLife.knows_loss(person,friend):
			var item:String=streets.keepsakes.design_for(person)[1]
			_street_action("follow","你们后来还聊起过"+item+"吗？",func(): show_conversation(person,later))
		var offered:=streets.offered_dressing(person)
		if offered!="":
			var thanks:="请%s替我包扎%s  ·  用对方的绷带"%[person.npc_name,game.player.body.parts[offered].name]
			var help:=_street_action("help",thanks,func(): show_conversation(person,streets.return_care(person,offered)))
			help.tooltip_text="用对方的一条绷带止血。未毁损的部位可恢复至多 12 点耐久。"
		if streets.waiting_for_word(person) and friend!=null:
			var voice:=_street_action("answer","告诉你一声，%s收到信了。"%friend.npc_name,func(): show_conversation(person,streets.report_back(person)))
			UIStyle.primary(voice)
		if streets.keepsakes.can_offer(person):
			var ideas:=KeepsakeStories.pair(person.neighbor)
			if response==ideas[0]:
				discussing_wish=true
				for option in 2:
					_street_action("idea_"+str(option),ideas[option+2][0],_keepsake_advice.bind(person,option))
				_street_action("idea_own","你最了解"+friend.npc_name+"，照你心里想的做吧。",_keepsake_advice.bind(person,-1))
			elif response=="":
				discussing_wish=true
				_street_action("idea","给"+friend.npc_name+"的那件东西，你拿定主意了吗？",func(): show_conversation(person,ideas[0]))
		if person.resident_id==BasketOrders.CLIENT and streets.orders.receipt!="" and person.conversation.has("life"):
			_street_action("harvest","阿箬做的药篓用着怎么样？",func(): show_conversation(person,streets.orders.review()))
		if streets.orders.available(person):
			if discussing_basket:
				for option in [["rack","编一道能抽出来的竹隔，泥根放底下。"],["lining","缝块能拆洗的棉布，包住嫩叶。"]]:
					var design:=UIStyle.button(option[1],_basket_advice.bind(person,option[0]))
					design.name="Basket_"+option[0]
					actions.add_child(design)
			else:
				var ask:=UIStyle.button("小苓托你编的药篓，打算怎么做？",func(): show_conversation(person,streets.orders.ask(person),true))
				ask.name="Talk_basket"
				actions.add_child(ask)
		if streets.mail.get("to","")==person.resident_id:
			var sender:=StreetFolk.profile(streets.mail.sender)
			var hand:=_street_action("deliver","递上%s寄来的信"%sender.name,_deliver.bind(person))
			UIStyle.primary(hand)
		if person.resident_id==StreetLife.PUPIL and person.conversation.has("life") and streets.advice=="" and streets.lesson<StreetLife.LESSON_TIME and friend!=null and not friend.dead:
			for option in [["soft","把篾梢往里藏半寸试试。"],["try","先自己背一段路，看看哪里磨肩。"]]:
				var choice:=UIStyle.button(option[1],_basket_advice.bind(person,option[0]))
				choice.name="Basket_"+option[0]
				actions.add_child(choice)
	var invitation:String=game.timeline.intervention(person)
	if invitation!="":
		var intervene:=UIStyle.button(invitation,func(): show_conversation(person,game.timeline.intervene(person)))
		intervene.name="Talk_timeline"
		UIStyle.primary(intervene)
		actions.add_child(intervene)
	for topic in NpcConversation.TOPICS:
		if discussing_wish and topic=="life": continue
		var caption:String=NpcConversation.TOPICS[topic]
		if portrait.visible and not person is WorldPerson:
			if topic=="life":
				if person.conversation.has("shop_story"): caption="再听一回店里的旧事。"
				elif person.conversation.has("life"): caption="后来呢？"
				else: caption="听你说说店里的事。"
			if topic=="terrain": caption="出门有哪些事得当心？"
			if topic=="cultivation": continue
		if person is WorldPerson and not person.neighbor.is_empty():
			if topic=="cultivation": continue
			if topic=="terrain": caption="这一带出门要留心什么？"
			if topic=="life":
				if person.resident_id==StreetLife.MASTER: caption="阿箬的手艺，您看怎么样？"
				elif person.resident_id==StreetLife.PUPIL: caption="这只篓子编得怎么样了？"
				elif person.resident_id==BasketOrders.CLIENT and game.population.streets.orders.receipt!="" and not person.conversation.has("life"): caption="阿箬做的药篓用着怎么样？"
				elif not game.population.streets.keepsakes.design_for(person).is_empty():
					var gift:Array=game.population.streets.keepsakes.design_for(person)
					caption="再说说那件"+gift[1]+"吧。"
				elif Keepsakes.is_maker(person): caption="忙过手上的活，还惦记着什么？"
				else: caption="说说你平日的活计吧。"
		var button:=UIStyle.button(caption,_conversation_reply.bind(person,topic))
		button.name="Talk_"+topic
		actions.add_child(button)
	if person.hp<person.max_hp:
		var care:=UIStyle.button("替%s包扎  ·  用我的绷带 ×1  ·  恢复 %.0f 气血"%[person.npc_name,minf(18,person.max_hp-person.hp)],_conversation_reply.bind(person,"care"))
		care.name="Talk_care"
		care.tooltip_text=game.person_talk_blocker(person)
		care.disabled=care.tooltip_text!=""
		actions.add_child(care)
	var service_button:Button
	if person is WorldPerson:
		service_button=UIStyle.button("看看随身物品与行程",func(): show_traveler(person))
	elif person.outdoors:
		service_button=UIStyle.button("询问寨内建筑位置",func(): show_directions(person.settlement_id,person.npc_name))
	elif person.resident_id!="aqing":
		var service_name:="办理事务 · 商铺 / 药堂 / 服务"
		var entry:=StreetFolk.profile(person.resident_id)
		if entry.get("resident",false):
			service_name=["沏碗茶，打听街坊的近况","看看作坊里有哪些活","找人或托带书信"][entry.slot-4]
		service_button=UIStyle.button(service_name,func(): show_service(person.resident_id))
	if service_button!=null:
		service_button.name="Talk_service"
		actions.add_child(service_button)
	if portrait.visible: _conversation_style()

func _conversation_style() -> void:
	for button:Button in actions.get_children():
		var specific:=String(button.name).begins_with("Basket_") or String(button.name).begins_with("Street_idea") or button.name in ["Street_deliver","Street_answer","Street_help","Talk_care"]
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		button.text=("答  ·  " if String(button.name).begins_with("Basket_") else "")+button.text
		button.custom_minimum_size.y=41
		button.add_theme_font_size_override("font_size",16)
		button.add_theme_color_override("font_color",UIStyle.GOLD if specific else UIStyle.INK)
		button.add_theme_color_override("font_hover_color",Color("fff3cf"))
		for state in ["normal","hover","pressed","focus"]:
			var regular:bool=state=="normal"
			var face:=UIStyle.box(Color("2b2c21") if specific else Color("12292a"),Color("967441") if specific else Color("234341"),3)
			if not regular:
				face.bg_color=Color("35433c")
				face.border_color=UIStyle.GOLD
			face.border_width_left=3 if specific or not regular else 1
			face.content_margin_left=18
			if state=="focus": face.bg_color=Color.TRANSPARENT
			button.add_theme_stylebox_override(state,face)

func _deliver(person:WorldPerson) -> void:
	show_conversation(person,StreetServices.hand_over(game,person))

func _keepsake_advice(person:WorldPerson,choice:int) -> void:
	show_conversation(person,game.population.streets.keepsakes.suggest(person,choice))

func _basket_advice(person:WorldPerson,choice:String) -> void:
	show_conversation(person,game.population.streets.advise(person,choice))

func _conversation_reply(person: Npc, topic: String) -> void:
	var response:=NpcConversation.reply(game,person,topic)
	show_conversation(person,response)

func show_traveler(person: WorldPerson) -> void:
	_prepare("traveler")
	portrait.present(person)
	if portrait.visible: panel.custom_minimum_size.x=866
	caravan_buttons.clear()
	title.text=person.npc_name+" · "+person.inspection_data().role
	description.text=game.population.description(person)
	actions.add_child(UIStyle.button("坐下聊一聊",func(): show_conversation(person)))
	actions.add_child(UIStyle.button("查看随身物品 · 买卖",func():
		close()
		game.inspect_person(person)
		game.npc_inspect_ui.select_tab("items")
	))
	if person.role=="merchant":
		for item in PopulationSystem.GOODS:
			var goods:Dictionary=PopulationSystem.GOODS[item]
			var amount:int=game.population.stock.get(item,0)
			var button:=_item_button("%s ×1 · %d 元石 · 余 %d"%[goods.name,goods.price,amount],item,_caravan_buy.bind(person,item))
			button.disabled=amount<=0 or not game.population.can_trade(person)
			caravan_buttons[item]=button
			actions.add_child(button)
	if not person.route_names.is_empty():
		var target:Vector2=person.route[person.route_index]
		var destination:String=person.route_names[person.route_index]
		actions.add_child(UIStyle.button("标记下一站 · "+destination,func():
			if game.set_waypoint(target,destination):
				message.text="已在地图标记目的地，需自行沿山路前往。"
			else: message.text=game.last_action_message
		))

func _caravan_buy(person: WorldPerson, item: String) -> void:
	game.population.buy(person,item)
	var result:String=game.last_action_message
	show_traveler(person)
	message.text=result

func _filter_shop() -> void:
	if SettlementData.service(mode)!="shop": return
	for action in actions.get_children():
		action.visible=shop_filter.selected==0 or int(action.get_meta("shop_group",3))==shop_filter.selected
	action_scroll.scroll_vertical=0

# 南境行路口述。地名取自地表，方向按 SouthWilds.ROUTES 的岔路和桥位描述。
const SOUTH_CAMP_ROADS := {
	"southland_ferry":{
		"intro":"渡口在东岸。上游、江心洲和下游都有桥，过江不用涉水。",
		"roads":{
			"southland_willow":["向西过江","出营往西直走，过上游木桥就到西岸。柳树根边常挂着枯枝。"],
			"southland_isle":["沿岸南下，再往西","东岸路口往西过第一座短桥到洲头，第二座桥通西岸。往东偏南到山脚岔口，东北是旧驿路。折向西南上枯松径，南行转东到枯松坳。"],
			"southland_shoal":["沿东岸往南","到江心洲岔口继续往南，河湾里有圆石。往西过下游木桥，出桥向北上沙洲，绕过水湾往西接回西岸旧路。"],
		},
	},
	"southland_ledge":{
		"intro":"崖下营夹在两重石峡之间。北边出峡，西南下坡，去东石门可穿山隘，也可绕山。",
		"roads":{
			"southland_scree":["先北后西","沿峡道往北，顺着石壁向西拐。两壁之间散着浅色碎石，再往北能回山脚望溪台。"],
			"southland_drift":["西南下坡，再往西","下坡到岔口往西，见风折的老松便到了。再往西通黄龙江下滩。出坳往西北走枯松径，到岔口往西偏北回江心洲东岸，往东北上旧驿路。"],
			"southland_gate":["东南有近路","沿石板路往东南穿过山隘，直抵两座石峰间的石门。旧路先往东偏北，再转东南，折回西南也能到。出石门往东通三叉山。"],
		},
	},
	"southland_hollow":{
		"intro":"三条山脊围着谷底。西北是杉林，东边是石崖，南坡上能回望整座山谷。",
		"roads":{
			"southland_fir":["往西北出谷","顺谷道往西北上坡，路一直穿进杉林。林边向西南下山，能绕到白骨山东石门。"],
			"southland_talus":["往东到岔口","走直路稍偏东南，崖脚有碎石。也可在岔口往东北走花径，穿林接上外圈路，往南到东崖，往西回杉林。"],
			"southland_overlook":["往南上坡","南路先往西南弯，再转向东南登台。沿台边的路往东绕，能从南面抵达东崖。"],
		},
	},
}

func _show_camp_roads(site: Dictionary) -> void:
	var guide:Dictionary=SOUTH_CAMP_ROADS[site.id]
	_prepare("camp_roads")
	title.text=site.name+" · 问路"
	description.text=guide.intro
	var names:Dictionary={}
	for place in World.SouthWilds.SITES: names[place.id]=place.name
	for id in guide.roads:
		var road:Array=guide.roads[id]
		var card:=UIStyle.card(actions)
		card.add_theme_constant_override("separation",4)
		var heading:=HBoxContainer.new()
		card.add_child(heading)
		var destination:=UIStyle.label(names[id],17,UIStyle.GOLD)
		destination.size_flags_horizontal=SIZE_EXPAND_FILL
		heading.add_child(destination)
		heading.add_child(UIStyle.label(road[0],15,UIStyle.JADE))
		var detail:=UIStyle.label(road[1],15)
		detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		card.add_child(detail)
	var back:=UIStyle.button("返回营地",show_camp.bind(site))
	back.name="CampRoadsBack"
	actions.add_child(back)

func show_camp(site: Dictionary) -> void:
	_prepare("camp")
	title.text=site.name+" · 歇脚"
	var region:=FiveRegions.region_at(site.pos)
	_illustrate(region,title.text,"补给营地",RegionArt.sprite(RegionArt.site_frame(site)))
	if FiveRegions.TOWNS.has(site.id):
		actions.add_child(UIStyle.button("问路 · 街市与去向",show_directions.bind(site.id,site.name)))
	description.text=site.text+"\n包扎优先处理出血；打坐按时间温养窍壁，毁损部位不会再生。"
	camp_claim=UIStyle.button("领取补给 · 绷带 ×2 / 青竹酒 ×1",func():
		game.claim_camp_supplies(site.id)
		var result:String=game.last_action_message
		show_camp(site)
		message.text=result
	)
	camp_claim.disabled=game.claimed_camps.has(site.id)
	if camp_claim.disabled: camp_claim.text="补给已领取 · 此处不再刷新"
	actions.add_child(camp_claim)
	var bandages:int=game.get_node("/root/Inv").get_item_count("bandage")
	camp_treat=UIStyle.button("包扎紧急伤口 · 绷带 %d"%bandages,func():
		game.field_bandage()
		var result:String=game.last_action_message
		show_camp(site)
		message.text=result
	)
	camp_treat.disabled=bandages<=0
	ItemArt.decorate(camp_treat,"bandage",28)
	actions.add_child(camp_treat)
	actions.add_child(UIStyle.button("就地打坐 · J 可收功",func():
		close()
		game.toggle_meditation()
	))
	actions.add_child(UIStyle.button("查看身体与伤势",_open_page.bind("body")))
	actions.add_child(UIStyle.button("整理行囊",_open_page.bind("inventory")))
	var notes:=UIStyle.button("查看游历记录",func():
		_open_page("map")
		game.minimap_ui.set_mode("notes")
	)
	if not SOUTH_CAMP_ROADS.has(site.id):
		actions.add_child(notes)
		if site.has("region") and not FiveRegions.TOWNS.has(site.id): _connections(site.id,site.pos)
		return
	var row:=HBoxContainer.new()
	actions.add_child(row)
	var ask:=UIStyle.button("问路 · 附近怎么走",_show_camp_roads.bind(site))
	ask.name="CampRoads"
	for button in [ask,notes]:
		button.size_flags_horizontal=SIZE_EXPAND_FILL
		row.add_child(button)

func _open_page(page: String) -> void:
	close()
	game.open_journal(page)

func show_block(block: Dictionary) -> void:
	_prepare("block")
	title.text="方块 · 独立耐久"
	var amount:float=game.player.melee_attack()/float(block.hardness)
	if amount<float(block.hardness): amount=0
	var area:String=TerrainLayers.NAMES[block.layer]
	if block.layer==0:
		area="地表 · "+game.world.zone_name(game.world.zone_at(TerrainLayers.center(block.cell)))
	description.text="%s · 格 (%d, %d) · 高度 %d\n%s\n血量 %.1f / %.0f · 硬度 %.0f\n当前普攻每次伤害 %.1f"%[block.name,block.cell.x,block.cell.y,block.height,area,block.hp,block.max_hp,block.hardness,amount]
	actions.add_child(UIStyle.meter(block.hp,block.max_hp,UIStyle.JADE))
	var note:=UIStyle.label("站在山脚，朝岩壁按住左键或催蛊，击穿底层便能进洞。沿洞继续凿可打通山体。登上山坡可从顶部逐层挖。\n开岩诀窍：先用溪流浸湿，再用霜针冻裂，最后用焰星崩岩。也可先加热再浇水。",15,UIStyle.INK)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	actions.add_child(note)

func show_destruction(selected: String = "") -> void:
	_prepare("destruction")
	title.text="地物 · 检查与修缮"
	var destruct:DestructionSystem=game.world.destruction
	var nearby:=destruct.nearby(game.player.position,game.current_house_id if game.world.in_interior else "")
	if nearby.is_empty():
		description.text="附近没有可检查的物件。靠近树木、岩石、建筑或室内陈设，再按 F。"
		return
	if not destruct.within_reach(selected,game.player.position,game.current_house_id if game.world.in_interior else ""):
		selected=nearby[0].id
	var obj:Dictionary=destruct.objects[selected]
	var physical:=destruct.damage_amount(selected,game.player.melee_attack(),game.destruction_power())
	var supported:bool=game.active_light_gu()!=null
	var moon:=destruct.damage_amount(selected,float(GameData.GU.moon_blade.skill.dmg)*(2.0 if supported else 1.0),game.destruction_power())
	description.text="%s · %s\n耐久 %.1f / %.0f · 硬度 %.1f\n每次命中：普攻 %.1f / %s %.1f"%[destruct.object_name(selected),destruct.state_text(selected),obj.hp,obj.max_hp,obj.hardness,physical,"辅光月刃" if supported else "月刃",moon]
	actions.add_child(UIStyle.meter(float(obj.hp),float(obj.max_hp),UIStyle.RED if float(obj.hp)<float(obj.max_hp)*0.3 else UIStyle.JADE))
	if obj.has("structure"):
		actions.add_child(UIStyle.label(obj.structure.summary(),15,UIStyle.GOLD))
		if obj.structure.breached() and obj.hp>0:
			actions.add_child(UIStyle.label("缺口可通行，修缮前请先让开。",14,UIStyle.DIM))
	var loot:=destruct.salvage_yield(selected)
	var salvage_note:=UIStyle.label("首次拆解："+game.materials_text(loot) if not loot.is_empty() else "回收材料已取尽，修好再拆也不会重复产出。",14,UIStyle.DIM)
	if obj.kind=="plank": salvage_note.text="地板破裂会减速，修缮需木料 ×1，拆除不产料。"
	salvage_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	actions.add_child(salvage_note)
	if physical<=0 and obj.hp>0:
		var required:=destruct.required_attack(selected,game.destruction_power())
		actions.add_child(UIStyle.label("拳力不足，至少需 %s 攻击。可用蛮力天牛或攻击蛊。"%String.num(required,2),14,UIStyle.GOLD))
	var cost:=destruct.repair_cost(selected)
	if destruct.repairable(selected):
		var inv:Inventory=game.get_node("/root/Inv")
		actions.add_child(UIStyle.label("行囊：木料 %d / 碎石 %d"%[inv.get_item_count("timber"),inv.get_item_count("rubble")],14,UIStyle.DIM))
		repair_button=UIStyle.button(("重建" if destruct.broken(selected) else "修缮")+" · "+game.materials_text(cost) if not cost.is_empty() else "完好 · 无需修缮",func():
			game.repair_world_object(selected)
			var result:String=game.last_action_message
			show_destruction(selected)
			message.text=result
		)
		var reason:String=game.repair_unavailable_reason(selected)
		repair_button.disabled=reason!=""
		repair_button.tooltip_text=reason
		actions.add_child(repair_button)
		if not cost.is_empty() and reason!="":
			var note:=UIStyle.label(reason,14,UIStyle.GOLD)
			note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			actions.add_child(note)
	else:
		actions.add_child(UIStyle.label("自然地物暂不支持修复或再生。",14,UIStyle.DIM))
	if obj.kind=="house":
		var note:=UIStyle.label("重建恢复入口；屋内陈设单独修复，住民的死亡与敌对状态保留。",14,UIStyle.DIM)
		note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		actions.add_child(note)
	actions.add_child(UIStyle.label("附近物件 · 选择查看 · F / Esc 返回",15,UIStyle.GOLD))
	for entry in nearby:
		var button:=UIStyle.button("%s%s · %s · %.1f 步"%["● " if entry.id==selected else "",destruct.object_name(entry.id),destruct.state_text(entry.id),float(entry.distance)/GameData.TILE],show_destruction.bind(entry.id))
		button.disabled=entry.id==selected
		object_buttons[entry.id]=button
		actions.add_child(button)

func show_commissions() -> void:
	_prepare("commissions")
	title.text="山寨委托 · 自由接取"
	var ledger:CommissionLedger=game.commissions
	var available:=ledger.at_counter(game)
	var counter:=ledger.next_counter(game)
	if available:
		description.text="%s柜台 · 可接取和交付 · 持有 %d 元石"%[game.current_house_name,game.player.crystals]
	elif counter.is_empty():
		description.text="仅查看 · 古月商铺和学堂均无法受理委托。"
	elif game.service_available("shop") and game.service_available("archive"):
		description.text="仅查看 · 可到古月商铺或学堂接取和交付。"
	else:
		description.text="仅查看 · 请到%s柜台接取或交付。"%counter.name
	description.text+="\n委托不限时。到地点按 E 采集或踏查，之前的踏查也计入。"
	var inv:Inventory=game.get_node("/root/Inv")
	var deliverable:=0
	var can_accept:=false
	var has_counter_route:=false
	for id in CommissionLedger.ORDERS:
		var d:Dictionary=CommissionLedger.ORDERS[id]
		var s:=ledger.state(id)
		var finished:bool=s.completed>0 and d.cooldown==0
		var locked:bool=finished or s.remaining>0
		var blocker:="" if locked else ledger.reward_blocker(id,game)
		var card:=UIStyle.card(actions)
		card.size_flags_vertical=SIZE_SHRINK_BEGIN
		card.add_theme_constant_override("separation",5)
		var heading:=HBoxContainer.new()
		card.add_child(heading)
		heading.add_child(UIStyle.label(d.name,18,UIStyle.GOLD))
		var frequency:=UIStyle.label("  一次性" if d.cooldown==0 else "  可重复",13,UIStyle.DIM)
		frequency.size_flags_horizontal=SIZE_EXPAND_FILL
		heading.add_child(frequency)
		var rewards:Array[String]=["元石 %d"%d.stones]
		for item in d.reward: rewards.append("%s ×%d"%[inv.get_item_name(item),d.reward[item]])
		heading.add_child(UIStyle.label("报酬  "+" · ".join(rewards),14,UIStyle.JADE))
		if not locked:
			var summary:=UIStyle.label(ledger.progress(id,game),15)
			summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			card.add_child(summary)
		if not blocker.is_empty(): card.add_child(UIStyle.label("交付前需整理背包 · "+blocker,14,UIStyle.RED))
		var row:=HBoxContainer.new()
		card.add_child(row)
		var button:=UIStyle.button("接取委托" if available else "到柜台接取",_commission_action.bind(id))
		button.size_flags_horizontal=SIZE_EXPAND_FILL
		button.tooltip_text=d.desc
		button.disabled=not available or locked
		row.add_child(button)
		order_buttons[id]=button
		if locked:
			button.text="已完成 · 报酬已领取" if finished else "再游玩 %d 秒后可接取"%ceili(s.remaining)
			continue
		if not s.accepted: can_accept=true
		var met:=ledger.requirements_met(id,game)
		if s.accepted:
			button.disabled=not available or not met or not blocker.is_empty()
			if met and blocker.is_empty() and not counter.is_empty(): deliverable+=1
			if not met:
				button.text="已接取 · 待踏查" if d.has("sites") else "已接取 · 待备料"
			elif counter.is_empty(): button.text="条件已齐 · 柜台停办"
			elif not blocker.is_empty(): button.text="条件已齐 · 奖励空间不足"
			elif not available: button.text="条件已齐 · 回柜台交付"
			else:
				button.text="交付委托"
				UIStyle.primary(button)
		elif counter.is_empty(): button.text="未接取 · 柜台停办"
		elif met:
			button.text="条件已齐 · 接取委托" if available else "条件已齐 · 到柜台接取"
		var marker:Button
		if not met:
			var next:=ledger.next_site(id,game)
			if next.is_empty(): continue
			var verb:="踏查" if d.has("sites") else "采集"
			var wait:=0 if d.has("sites") else ceili(game.poi_cd.get(next.id,0))
			var suffix:=" · %d 秒后可采"%wait if wait>0 else ""
			marker=UIStyle.button("标记%s · %s%s"%[verb,next.name,suffix],_mark_order.bind(next,verb))
		elif not available and not counter.is_empty():
			has_counter_route=true
			marker=UIStyle.button("标记柜台 · "+counter.name,_mark_order.bind(counter,"交付" if s.accepted else "接取"))
		if marker!=null:
			marker.name="OrderRoute_"+id
			row.add_child(marker)
	if deliverable>0:
		title.text="山寨委托 · %d 份可交付"%deliverable if available else "山寨委托 · %d 份待回柜台交付"%deliverable
	if not available and can_accept and not counter.is_empty() and not has_counter_route:
		var route:=UIStyle.button("标记接取处 · "+counter.name,_mark_order.bind(counter,"接取"))
		route.name="OrderRoute_counter"
		actions.add_child(route)
		actions.move_child(route,0)

func _commission_action(id: String) -> void:
	if game.commissions.state(id).accepted: game.commissions.submit(id,game)
	else: game.commissions.accept(id,game)
	var result:String=game.last_action_message
	var scroll:int=action_scroll.scroll_vertical
	show_commissions()
	action_scroll.set_deferred("scroll_vertical",scroll)
	message.text=result

func _mark_order(site: Dictionary, verb: String = "踏查") -> void:
	if site.is_empty(): return
	var counter:bool=site.kind=="counter"
	if counter and not game.service_available(site.id):
		show_commissions()
		message.text="该柜台已停办，已更新委托信息。"
		return
	var marked:bool=game.mark_commission_counter(site.id) if counter else game.set_waypoint(MountainJourney.surface_point(site),site.name)
	if not marked:
		message.text=game.last_action_message
		return
	var hint:="按 E 进屋，M → 山寨委托 → "+verb if counter else "抵达后按 E "+verb
	message.text="已标记「%s」。按 Esc 返回，%s。"%[site.name,hint]

func _item_button(text: String, id: String, callback: Callable) -> Button:
	var button:=UIStyle.button(text,callback)
	button.custom_minimum_size.y=48
	ItemArt.decorate(button,id)
	return button

func _buy(id:String,cost:int)->void:
	game.buy_supply(id,cost)
	if travel_tools.visible: _balance()
	message.text=game.last_action_message

func close()->void:
	visible=false
	game.paused=false
