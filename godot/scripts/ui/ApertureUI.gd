class_name ApertureUI
extends Control

enum Filter { ALL, NEED, MISSING, VITAL, OUTSIDE, DEAD, TRAVEL }
const LOCATIONS := {"aperture":"空窍中","body":"掌心寄居","bag":"体外携带"}
const TRAVEL_SECONDS := 120.0

var game: Node
var summary: RichTextLabel
var view: ApertureView
var list: VBoxContainer
var detail: RichTextLabel
var selected_id := ""
var selected_slot := 0
var target: OptionButton
var bind_button: Button
var locate_button: Button
var meditate_button: Button
var breakthrough_button: Button
var absorb_button: Button
var guidance_target: Label
var guidance_progress: Label
var guidance_meter: ProgressBar
var guidance_hint: Label
var move_buttons := {}
var cols: HBoxContainer
var mortal_panel: VBoxContainer
var awaken_button: Button
var search: LineEdit
var supply_filter: OptionButton
var scroll: ScrollContainer
var rows := {}
var results: Label
var urgent_button: Button
var overview_status: Label
var travel_status: Label
var travel_foods: MenuButton
var portrait: TextureRect
var identity: Label
var residence: Label
var risk: Label
var ration: ProgressBar
var food: Label
var stock: Label
var feed_button: Button
var feedback: Label
var _supplies: Array[Supply]=[]
var _by_id := {}
var _empty: Label
var _opening := true

# 只读快照。显示编号按持有顺序生成，排序、筛选和操作始终以实例 ID 为准。
class Supply:
	var gu: GuVirtual
	var number: int
	var vital: bool
	var dead: bool
	var food_name: String
	var count: int
	var fullness := -1.0
	var remaining := INF
	var due_on_trip := false
	var color := UIStyle.DIM
	var state := "供养记录缺失"

	func _init(instance: GuVirtual, index: int, player: Player, hunger: HungerSystem, inv: Inventory) -> void:
		gu=instance
		number=index+1
		vital=gu.id==player.vital_gu_id
		food_name=String(FoodSystem.GRAINS.get(gu.preferred_food,{}).get("name","食性未明"))
		count=inv.get_item_count(gu.preferred_food)
		var data:HungerSystem.GuHungerData=hunger.gu_data.get(gu.id)
		dead=gu.dead or (data!=null and data.dead)
		if dead:
			state="已死亡"
			return
		if data==null: return
		fullness=data.current_hunger
		# 断粮后 remaining 表示饿死宽限，不能拿它当作还能吃多久。
		due_on_trip=fullness<=data.hunger_rate*TRAVEL_SECONDS
		if fullness<=0:
			remaining=maxf(0,HungerSystem.GAME_DAY_SECONDS-data.starving_seconds)
			color=UIStyle.RED
			state="断粮 · %s后饿死"%duration(remaining)
		else:
			remaining=fullness/data.hunger_rate if data.hunger_rate>0 else INF
			color=UIStyle.GOLD if needs_food() else UIStyle.JADE
			var percent:="<1%" if fullness<1 else "%d%%"%floori(fullness)
			state=("低粮 " if needs_food() else "口粮 ")+percent
			if is_finite(remaining): state+=" · %s后断粮"%duration(remaining)

	func needs_food() -> bool:
		return fullness>=0 and fullness<25

	func title() -> String:
		return "%s #%02d%s"%[gu.name,number," · 本命" if vital else ""]

	func precedes(other: Supply) -> bool:
		# 断粮看剩余宽限，未断粮看实际消耗速率。同样紧急时优先本命。
		if dead!=other.dead: return not dead
		if needs_food()!=other.needs_food(): return needs_food()
		if (fullness==0)!=(other.fullness==0): return fullness==0
		if remaining!=other.remaining: return remaining<other.remaining
		if vital!=other.vital: return vital
		return number<other.number

	func matches(category: int, query: String) -> bool:
		if query!="" and query not in title() and query not in food_name and query!=gu.id: return false
		match category:
			Filter.NEED: return needs_food()
			Filter.MISSING: return not dead and count==0
			Filter.VITAL: return vital
			Filter.OUTSIDE: return gu.location=="bag"
			Filter.DEAD: return dead
			Filter.TRAVEL: return due_on_trip
		return true

	static func duration(seconds: float) -> String:
		var t:=ceili(seconds)
		if t<60: return "%d秒"%t
		if t<3600: return "%d分%02d秒"%[floori(t/60.0),t%60]
		return "%d小时%02d分"%[floori(t/3600.0),floori(t/60.0)%60]

func _ready() -> void:
	cols=HBoxContainer.new()
	UIStyle.fill(cols)
	cols.add_theme_constant_override("separation",12)
	add_child(cols)
	var left:=_scroll_card(cols,430)
	left.add_child(UIStyle.label("内视 · 空窍元海",22,UIStyle.GOLD))
	var overview:=HBoxContainer.new()
	overview.add_theme_constant_override("separation",14)
	left.add_child(overview)
	view=ApertureView.new()
	view.player=game.player
	overview.add_child(view)
	summary=UIStyle.rich(14)
	summary.fit_content=true
	summary.scroll_active=false
	summary.custom_minimum_size=Vector2(215,210)
	summary.size_flags_horizontal=SIZE_EXPAND_FILL
	overview.add_child(summary)
	var progress_line:=HBoxContainer.new()
	left.add_child(progress_line)
	guidance_target=UIStyle.label("",16,UIStyle.GOLD)
	guidance_target.size_flags_horizontal=SIZE_EXPAND_FILL
	progress_line.add_child(guidance_target)
	guidance_progress=UIStyle.label("",14,UIStyle.JADE)
	progress_line.add_child(guidance_progress)
	guidance_meter=UIStyle.meter(0,100,UIStyle.JADE)
	guidance_meter.step=0.001
	guidance_meter.custom_minimum_size.y=6
	left.add_child(guidance_meter)
	guidance_hint=UIStyle.label("",14)
	guidance_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	left.add_child(guidance_hint)
	var actions:=HBoxContainer.new()
	actions.add_theme_constant_override("separation",8)
	left.add_child(actions)
	meditate_button=UIStyle.button("",func():
		game.journal.close()
		game.toggle_meditation()
	)
	meditate_button.size_flags_horizontal=SIZE_EXPAND_FILL
	actions.add_child(meditate_button)
	absorb_button=UIStyle.button("",func():
		game.absorb_primeval_stone()
		refresh()
	)
	absorb_button.size_flags_horizontal=SIZE_EXPAND_FILL
	actions.add_child(absorb_button)
	breakthrough_button=UIStyle.button("",func(): game.attempt_breakthrough())
	left.add_child(breakthrough_button)
	left.add_child(HSeparator.new())
	overview_status=UIStyle.label("",16,UIStyle.GOLD)
	left.add_child(overview_status)
	var travel:=HBoxContainer.new()
	left.add_child(travel)
	travel_status=UIStyle.label("",14)
	travel_status.size_flags_horizontal=SIZE_EXPAND_FILL
	travel_status.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	travel_status.mouse_filter=MOUSE_FILTER_PASS
	travel.add_child(travel_status)
	travel_foods=MenuButton.new()
	# 窗口底部的清单可能覆盖按钮，松开后再弹出，避免同一次点击又关掉清单。
	travel_foods.action_mode=BaseButton.ACTION_MODE_BUTTON_RELEASE
	travel_foods.flat=false
	travel_foods.add_theme_font_size_override("font_size",14)
	travel_foods.add_theme_stylebox_override("normal",UIStyle.box(Color("1d3a37"),Color("45635b")))
	travel_foods.add_theme_stylebox_override("hover",UIStyle.box(Color("305548"),UIStyle.JADE))
	travel_foods.tooltip_text="选择口粮，查看吃这种食物的蛊中最急的一只。"
	var popup:=travel_foods.get_popup()
	popup.max_size.y=320
	popup.index_pressed.connect(_locate_travel_food)
	popup.visibility_changed.connect(func():
		if popup.visible and popup.is_embedded():
			var rect:=travel_foods.get_global_rect()
			popup.position=Vector2i(rect.end.x,rect.position.y-4)-popup.size
	)
	travel.add_child(travel_foods)
	_build_roster(UIStyle.card(cols))
	_build_detail(UIStyle.card(cols))
	mortal_panel=VBoxContainer.new()
	UIStyle.fill(mortal_panel)
	mortal_panel.add_theme_constant_override("separation",14)
	mortal_panel.alignment=BoxContainer.ALIGNMENT_CENTER
	add_child(mortal_panel)
	var heading:=UIStyle.label("凡人 · 空窍尚未开辟",26,UIStyle.GOLD)
	heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	mortal_panel.add_child(heading)
	var hope:=GuArt.portrait(125)
	hope.texture=GuArt.texture("hope_gu")
	mortal_panel.add_child(hope)
	var explanation:=UIStyle.label("希望蛊是花海中的微弱白色光点。\n借希望蛊开辟空窍，形成光膜与青铜元海，才可成为蛊师。\n\n当前资质：未觉醒 · 无真元 · 无窍壁\n你仍可行走、探索、采集、交易与使用普通物品。",16)
	explanation.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	explanation.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	mortal_panel.add_child(explanation)
	awaken_button=UIStyle.button("标记地下溶洞 · 寻找希望蛊",func(): game.guide_awakening())
	awaken_button.custom_minimum_size=Vector2(360,46)
	awaken_button.size_flags_horizontal=SIZE_SHRINK_CENTER
	UIStyle.primary(awaken_button)
	mortal_panel.add_child(awaken_button)
	visibility_changed.connect(_visibility_changed)
	refresh()

func _scroll_card(parent: Control, width: float) -> VBoxContainer:
	var card:=UIStyle.card(parent,width)
	card.get_parent().size_flags_horizontal=SIZE_FILL
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=SIZE_EXPAND_FILL
	card.add_child(scroll)
	var content:=VBoxContainer.new()
	content.size_flags_horizontal=SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",5)
	scroll.add_child(content)
	return content

func _build_roster(card: VBoxContainer) -> void:
	var heading:=HBoxContainer.new()
	card.add_child(heading)
	heading.add_theme_constant_override("separation",9)
	heading.add_child(UIStyle.label("已炼化蛊",20,UIStyle.GOLD))
	results=UIStyle.label("",14,UIStyle.DIM)
	results.size_flags_horizontal=SIZE_EXPAND_FILL
	heading.add_child(results)
	urgent_button=UIStyle.button("定位最急",_locate_urgent)
	urgent_button.tooltip_text="清除筛选，定位最接近饿死的断粮蛊，其次定位口粮不足 25% 的蛊。"
	heading.add_child(urgent_button)
	var tools:=HBoxContainer.new()
	card.add_child(tools)
	search=LineEdit.new()
	search.placeholder_text="蛊名、食物或编号"
	search.clear_button_enabled=true
	search.size_flags_horizontal=SIZE_EXPAND_FILL
	search.text_changed.connect(func(_text:String): _apply_filter(true))
	search.text_submitted.connect(func(_text:String):
		search.release_focus()
		if rows.has(selected_id): rows[selected_id].grab_focus()
	)
	tools.add_child(search)
	supply_filter=OptionButton.new()
	for caption in ["全部","需喂养","无库存","本命蛊","体外携带","已死亡","行前需喂"]:
		supply_filter.add_item(caption)
	supply_filter.item_selected.connect(func(_i:int): _apply_filter(true))
	tools.add_child(supply_filter)
	scroll=ScrollContainer.new()
	scroll.follow_focus=true
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=SIZE_EXPAND_FILL
	card.add_child(scroll)
	list=VBoxContainer.new()
	list.size_flags_horizontal=SIZE_EXPAND_FILL
	scroll.add_child(list)
	_empty=UIStyle.label("",15,UIStyle.DIM)
	_empty.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	list.add_child(_empty)

func _build_detail(card: VBoxContainer) -> void:
	var heading:=HBoxContainer.new()
	card.add_child(heading)
	portrait=GuArt.portrait(54)
	heading.add_child(portrait)
	var names:=VBoxContainer.new()
	names.size_flags_horizontal=SIZE_EXPAND_FILL
	heading.add_child(names)
	identity=UIStyle.label("",18,UIStyle.GOLD)
	identity.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	names.add_child(identity)
	residence=UIStyle.label("",14,UIStyle.DIM)
	names.add_child(residence)
	risk=UIStyle.label("",16)
	card.add_child(risk)
	ration=UIStyle.meter(0,100,UIStyle.JADE)
	ration.step=0.01
	card.add_child(ration)
	var food_line:=HBoxContainer.new()
	card.add_child(food_line)
	food=UIStyle.label("",15)
	food.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	food.size_flags_horizontal=SIZE_EXPAND_FILL
	food_line.add_child(food)
	stock=UIStyle.label("",15)
	food_line.add_child(stock)
	feed_button=UIStyle.button("",_feed_selected)
	UIStyle.primary(feed_button)
	card.add_child(feed_button)
	feedback=UIStyle.label("",14,UIStyle.DIM)
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	card.add_child(feedback)
	card.add_child(HSeparator.new())
	detail=UIStyle.rich(15)
	card.add_child(detail)
	var binding:=HBoxContainer.new()
	card.add_child(binding)
	target=OptionButton.new()
	target.fit_to_longest_item=false
	target.clip_text=true
	target.custom_minimum_size.x=138
	for i in GuBar.WIDTH: target.add_item("")
	target.tooltip_text="绑定到第一页，原来占用该键的蛊会移入备选页。"
	target.item_selected.connect(func(i:int): selected_slot=i)
	binding.add_child(target)
	bind_button=UIStyle.button("绑定常用",func():
		if not game.equip_gu(selected_id,selected_slot):
			_location_error()
			return
		refresh()
	)
	bind_button.size_flags_horizontal=SIZE_EXPAND_FILL
	binding.add_child(bind_button)
	locate_button=UIStyle.button("定位并返回",_locate_gu)
	locate_button.size_flags_horizontal=SIZE_EXPAND_FILL
	locate_button.tooltip_text="切换到此蛊所在页并返回战场。瞄准后按对应数字催动，不改变常用键。"
	binding.add_child(locate_button)
	var moves:=HBoxContainer.new()
	card.add_child(moves)
	for row in [["收入空窍","aperture"],["取出携带","bag"],["寄居掌心","body"]]:
		var button:=UIStyle.button(row[0],_move.bind(row[1]))
		button.size_flags_horizontal=SIZE_EXPAND_FILL
		moves.add_child(button)
		move_buttons[row[1]]=button
	var links:=HBoxContainer.new()
	card.add_child(links)
	for link in [["查看背包 →","inventory"],["升炼蛊方 →","refinement"]]:
		var button:=UIStyle.button(link[0],game.open_journal.bind(link[1]))
		button.size_flags_horizontal=SIZE_EXPAND_FILL
		links.add_child(button)

func _locate_gu() -> void:
	if not is_visible_in_tree() or locate_button.disabled: return
	var p:Player=game.player
	var index:=p.gu_bar.index_of(p,selected_id)
	var gu:GuVirtual=game.equipped_gu(index)
	if gu==null or gu.id!=selected_id:
		refresh()
		return
	p.gu_bar.page=floori(float(index)/GuBar.WIDTH)
	game.journal.close()
	game._action_message("%s · %s 催动。"%[gu.name,GuBar.label(index)])

func _visibility_changed() -> void:
	if is_visible_in_tree():
		# 用 text 赋值，避免 clear() 的变更信号先按上一页的旧口粮选中目标。
		search.text=""
		supply_filter.select(Filter.ALL)
		scroll.scroll_vertical=0
		_opening=true
	else:
		selected_id=""

func _locate_urgent() -> void:
	if _supplies.is_empty() or not _supplies[0].needs_food(): return
	search.text=""
	supply_filter.select(Filter.ALL)
	_apply_filter(true)

func _locate_travel_food(index: int) -> void:
	search.text=travel_foods.get_popup().get_item_metadata(index)
	supply_filter.select(Filter.TRAVEL)
	_apply_filter(true)

func _feed_selected() -> void:
	if not is_visible_in_tree() or feed_button.disabled or not game.player.aperture.is_open(): return
	var item:Supply=_by_id.get(selected_id)
	if item==null or not rows[selected_id].visible: return
	# 只有手动点击走背包的单份结算，食性、恢复量和断粮计时均由原入口判定。
	var inv:Inventory=game.get_node("/root/Inv")
	var result:=inv.feed_and_save(game,item.gu.preferred_food,selected_id)
	if result.save_failed:
		# 背包已原位还原，保留筛选、列表位置和本次目标，方便直接重试。
		feedback.text="保存失败，已保留食物和原饱食度。可重试。"
		feedback.add_theme_color_override("font_color",UIStyle.RED)
		return
	# 喂后即使退出低粮范围，也保留同一只，防止连点误喂下一只。
	if result.ok and supply_filter.selected in [Filter.NEED,Filter.TRAVEL]: supply_filter.select(Filter.ALL)
	refresh()
	feedback.text="已喂养 %s，消耗 1 份。"%item.title() if result.ok else "喂养失败，未消耗食物。"
	feedback.add_theme_color_override("font_color",UIStyle.JADE if result.ok else UIStyle.RED)

func _location_error() -> void:
	feedback.text=game.last_action_message
	feedback.add_theme_color_override("font_color",UIStyle.RED)

func _move(location: String) -> void:
	if not game.move_gu(selected_id,location):
		_location_error()
		return
	if supply_filter.selected==Filter.OUTSIDE and location!="bag": supply_filter.select(Filter.ALL)
	refresh()

func select_gu(id: String) -> void:
	var gu: GuVirtual=game.get_node("/root/Gus").get_gu_by_id(id)
	if gu==null: return
	if not gu.dead and game.get_node("/root/Hunger").get_hunger_penalty(id)>0:
		game.get_node("/root/Gus").set_active_gu(gu)
	if not is_visible_in_tree():
		selected_id=id
		return
	if not rows.has(id) or not rows[id].visible:
		search.text=""
		supply_filter.select(Filter.ALL)
		selected_id=id
		refresh()
		return
	_show_selection(id)
	_reveal_selection()

func refresh() -> void:
	if summary==null: return
	var p:Player=game.player
	var a:=p.aperture
	cols.visible=a.is_open()
	mortal_panel.visible=not a.is_open()
	if not a.is_open():
		awaken_button.text="引动花海中的希望蛊" if game.world.in_interior and game.current_house_id=="spring_cave" and game.world.interior.interaction_at(p.position)=="spring_cave" else "标记地下溶洞 · 寻找希望蛊"
		return
	p.gu_bar.rebuild(p,game.get_node("/root/Gus"))
	for i in GuBar.WIDTH:
		var bound:GuVirtual=game.equipped_gu(i)
		target.set_item_text(i,"%d · %s"%[i+1,bound.name if bound!=null else "空位"])
	_refresh_guidance(a)
	var blocker:String=game.stone_absorption_blocker()
	absorb_button.disabled=not blocker.is_empty()
	absorb_button.text=blocker if absorb_button.disabled else "吸收 1 块元石"
	view.queue_redraw()
	summary.text="[color=#d8bc7c]%s · %s资质[/color]\n真元 %s · %.0f%%\n资质容量：占整个空窍 %.1f%%\n%s：%.1f 点\n" % [a.realm(),a.aptitude(),a.amount_text(),a.fill_ratio()*100,a.capacity,a.essence_name(),a.essence]
	if a.rank==1 and a.stage<3: summary.text+="精炼真元 %.1f 点 · 温养效力翻倍\n"%a.refined_essence
	summary.text+="元石待吸收余量 %.1f 点\n"%a.stone_reserve
	summary.text+="先天潜力 %.0f%% · 后天 +%.2f / 20 点\n"%[a.potential,a.aptitude_gain]
	summary.text+="[color=#aec4bc]1 点真元占空窍的 1%。\n金色虚线标示元海上限。[/color]"
	_refresh_supplies()

# 显示余量时保留临界点的小额缺口。是否能点击始终取实际判定。
static func _amount(value: float) -> String:
	if value>0 and value<0.01: return "<0.01"
	return String.num(value,2)

func _refresh_guidance(a: ApertureState) -> void:
	var capped:=a.at_limit()
	meditate_button.visible=not capped
	breakthrough_button.visible=not capped
	guidance_meter.visible=not capped
	if capped:
		meditate_button.disabled=true
		breakthrough_button.disabled=true
		meditate_button.text=""
		breakthrough_button.text=""
		guidance_target.text="五转巅峰 · 已达修行上限"
		guidance_progress.text="修行圆满"
		guidance_hint.text="仍可回元、催动蛊虫、供养和游历。"
		summary.tooltip_text="金色虚线标示你的元海上限。"
		return

	summary.tooltip_text="资质蛊扩大容量，舍利蛊只提升对应转数的小阶。普通物品存放在背包。"
	var cross:=a.stage==3
	var destination:="%d 转初阶"%(a.rank+1) if cross else "%d 转%s"%[a.rank,ApertureState.STAGES[a.stage+1]]
	var remaining:=maxf(0,100.0-a.wall_progress)
	var safe:bool=game.can_meditate()
	var reason:String=game.breakthrough_blocker()
	meditate_button.disabled=not game.meditating and (remaining==0 or not safe)
	meditate_button.text="J 打坐温养"
	if game.meditating: meditate_button.text="J 中断冲窍" if a.crossing else "J 收功 · 保留进度"
	elif remaining==0: meditate_button.text="窍壁温养完成"
	elif not safe: meditate_button.text="暂不能打坐"
	breakthrough_button.disabled=not reason.is_empty()
	breakthrough_button.text=reason if breakthrough_button.disabled else ("冲窍至 " if cross else "冲关至 ")+destination
	UIStyle.primary(breakthrough_button,not breakthrough_button.disabled)

	guidance_target.text="目标 · "+destination
	guidance_meter.value=a.wall_progress
	guidance_progress.text="温养完成 · 100%" if remaining==0 else "温养 %s%% · 还差 %s%%"%[String.num(floorf(a.wall_progress*100)/100,2),_amount(remaining)]
	if a.crossing:
		var seconds:=maxf(0,ApertureState.CROSSING_DURATION-a.crossing_seconds)
		var left:=a.crossing_cost()*seconds/ApertureState.CROSSING_DURATION
		guidance_target.text="冲窍中 · "+destination
		guidance_meter.value=100.0*a.crossing_seconds/ApertureState.CROSSING_DURATION
		guidance_progress.text="剩余 %s 秒"%_amount(seconds)
		guidance_hint.text="还需普通真元 %s 点，关闭修行录后继续。\n移动、攻击、受伤或收功会中断，已耗真元不返还。"%_amount(left)
		return

	# 先按左侧元海实际存量折算温养，再单列跨转费用。回元与蛊效会影响耗时。
	var refined:=minf(a.refined_essence,remaining/2.0)
	var ordinary:=maxf(0,remaining-2.0*refined)
	if cross:
		var cost:=a.crossing_cost()
		var lack:=maxf(0,ordinary+cost-a.essence)
		var supply:="普通真元充足" if lack==0 else "普通真元还差 %s 点"%_amount(lack)
		guidance_hint.text="温养还需 %s 点，冲窍另耗普通真元 %s 点。\n"%[_amount(ordinary),_amount(cost)] if remaining>0 else "冲窍需普通真元 %s 点，当前 %s 点。\n"%[_amount(cost),_amount(a.essence)]
		guidance_hint.text+="%s，需在安全处连续冲窍 %d 秒。"%[supply,ApertureState.CROSSING_DURATION]
		if not safe: breakthrough_button.text=_safety_hint()
	elif remaining>0:
		var shortfall:=maxf(0,ordinary-a.essence)
		var needed:="精炼真元 %s 点、普通真元 %s 点"%[_amount(refined),_amount(ordinary)] if refined>0 else "普通真元 %s 点"%_amount(ordinary)
		guidance_hint.text="温养还需%s。\n"%needed
		if not safe: guidance_hint.text+=_safety_hint()
		elif shortfall>0: guidance_hint.text+="还缺 %s 点，可边打坐边回元，温养满后冲关。"%_amount(shortfall)
		else: guidance_hint.text+="已有真元足够，温养至 100% 后可直接冲关。"
	else:
		guidance_hint.text="窍壁已温养至 100%%，可直接冲关，无需额外真元。\n冲关后窍壁蜕变为%s，剩余真元按新境界折算。"%ApertureState.WALLS[a.stage+1]

func _safety_hint() -> String:
	var p:Player=game.player
	if game.world.swimming_at(p.position): return "请先上岸，再找安全处调息。"
	if p.body.total_bleed_rate()>0: return "仍在出血，按 B 查看伤势并止血。"
	if p.status.get("burn",0)>0 or p.status.get("poison",0)>0: return "请先解除灼烧或中毒。"
	if p.body.recovery_delay>0 or p.body.unconscious: return "受伤后需要静养，待身体恢复再试。"
	return "请先远离敌人，找安全处调息。"

func _refresh_supplies() -> void:
	var gus:GuManager=game.get_node("/root/Gus")
	var inv:Inventory=game.get_node("/root/Inv")
	var hunger:HungerSystem=game.get_node("/root/Hunger")
	for button in rows.values():
		list.remove_child(button)
		button.queue_free()
	rows.clear()
	_supplies.clear()
	_by_id.clear()
	var starving:=0
	var low:=0
	var dead:=0
	for i in gus.owned_gus.size():
		var item:=Supply.new(gus.owned_gus[i],i,game.player,hunger,inv)
		_supplies.append(item)
		_by_id[item.gu.id]=item
		if item.dead: dead+=1
		elif item.fullness==0: starving+=1
		elif item.needs_food(): low+=1
	_supplies.sort_custom(func(a:Supply,b:Supply): return a.precedes(b))
	overview_status.text="供养一览     断粮 %d     低粮 %d     已死 %d"%[starving,low,dead]
	overview_status.add_theme_color_override("font_color",UIStyle.RED if starving else UIStyle.GOLD)
	_refresh_travel(_supplies.size()-dead)
	urgent_button.disabled=starving+low==0
	UIStyle.primary(urgent_button,not urgent_button.disabled)
	for item in _supplies:
		var button:=_row(item)
		list.add_child(button)
		rows[item.gu.id]=button
	if _opening:
		if not urgent_button.disabled: selected_id=_supplies[0].gu.id
		elif selected_id=="" and gus.active_gu!=null and not gus.active_gu.dead: selected_id=gus.active_gu.id
	_opening=false
	_apply_filter()

func _refresh_travel(living: int) -> void:
	# 下一轮只算每只喂一次。按食物合并后才抵扣背包库存，独立于列表筛选。
	var groups:={}
	var due:=0
	var unknown:=0
	for item in _supplies:
		if item.dead: continue
		var food_id:=item.gu.preferred_food
		if item.fullness<0 or not FoodSystem.GRAINS.has(food_id):
			unknown+=1
			continue
		if not item.due_on_trip: continue
		if not groups.has(food_id): groups[food_id]={"item":item,"need":0}
		groups[food_id].need+=1
		due+=1
	var popup:=travel_foods.get_popup()
	popup.clear()
	var missing:=0
	var example:=""
	for group in groups.values():
		var item:Supply=group.item
		var lack:=maxi(0,group.need-item.count)
		var line:="%s  需 %d · 库存 %d · %s"%[item.food_name.get_slice("（",0),group.need,item.count,"缺 %d"%lack if lack else "足够"]
		popup.add_item(line)
		popup.set_item_metadata(popup.item_count-1,item.food_name)
		if example.is_empty() or (missing==0 and lack>0): example=line
		missing+=lack
	travel_foods.visible=due>0
	travel_foods.text="清单 %d 种 ▾"%groups.size()
	var horizon:="未来 %d 分钟"%int(TRAVEL_SECONDS/60.0)
	var rule:="低于 25%% 提醒，断粮满 %d 分钟会饿死。"%int(HungerSystem.GAME_DAY_SECONDS/60.0)
	if not living:
		travel_status.text="暂无需要供养的活蛊。\n"+rule
	elif due:
		travel_status.text="%s · %d 只需喂 · %s\n%s"%[horizon,due,"共缺 %d 份"%missing if missing else "库存足够",example]
	else:
		travel_status.text="%s · 暂无断粮风险\n%s"%[horizon,rule]
	if unknown:
		travel_status.text="%s · %d 只记录不全，未计入\n已知需喂 %d 只，缺 %d 份"%[horizon,unknown,due,missing]
	travel_status.add_theme_color_override("font_color",UIStyle.RED if missing or unknown else (UIStyle.GOLD if due else UIStyle.DIM))
	travel_status.tooltip_text="按实际游玩时间估算，翻阅修行录时暂停。\n已断粮或途中会断粮的蛊，下一轮每只计 1 份，需手动喂养。\n"+rule

func _row(item: Supply) -> Button:
	var gu:=item.gu
	var button:=UIStyle.button("",select_gu.bind(gu.id))
	button.custom_minimum_size.y=78
	GuArt.decorate(button,gu.template_id,36)
	button.tooltip_text="%s · %s\n%s · 库存 %d\n%s"%[item.title(),LOCATIONS[gu.location],item.food_name,item.count,item.state]
	var caption:=UIStyle.label(item.title(),15,UIStyle.GOLD if item.vital else UIStyle.INK)
	var place:=UIStyle.label(LOCATIONS[gu.location],13,UIStyle.DIM)
	place.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var status:=UIStyle.label(item.state,14,item.color)
	var supply:=UIStyle.label(item.food_name.get_slice("（",0),14,UIStyle.DIM)
	var amount:=UIStyle.label("库存 %d"%item.count,14,UIStyle.RED if item.count==0 and item.needs_food() else UIStyle.DIM)
	amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	for label:Label in [caption,place,status,supply,amount]:
		button.add_child(label)
		label.set_anchors_preset(PRESET_TOP_WIDE)
		label.offset_left=52
		label.offset_right=-10
		label.offset_top=6 if label in [caption,place] else (28 if label==status else 49)
		if label==caption or label==supply:
			label.offset_right=-80
			label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	if item.dead: button.modulate=Color(0.75,0.75,0.75)
	return button

func _apply_filter(first: bool = false) -> void:
	var query:=search.text.strip_edges()
	var matches:=0
	var choice:=""
	for item in _supplies:
		var id:=item.gu.id
		var show_row:=item.matches(supply_filter.selected,query)
		rows[id].visible=show_row
		if not show_row: continue
		matches+=1
		if choice=="" or (not first and selected_id==id): choice=id
	results.text="%d / %d"%[matches,_supplies.size()]
	_empty.visible=matches==0
	_empty.text="尚无已炼化蛊。\n按 R 炼化背包中的蛊虫。" if _supplies.is_empty() else "没有匹配的蛊虫。\n试试其他关键词或切换至「全部」。"
	_show_selection(choice)
	if first:
		# 首个结果必在顶端。滚动条归零只会排队布局，若点击来自绘制帧末尾，
		# 下一次输入可能仍命中旧位置。在此同步列表与可视区，无需二次追踪选中行。
		scroll.scroll_vertical=0
		list.notification(Container.NOTIFICATION_SORT_CHILDREN)
		scroll.notification(Container.NOTIFICATION_SORT_CHILDREN)
		return
	# 新的行顺序和滚动范围在容器排版完成后才可用。
	if not list.sort_children.is_connected(_reveal_selection):
		list.sort_children.connect(_reveal_selection,CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	list.queue_sort()

func _reveal_selection() -> void:
	if rows.has(selected_id) and is_visible_in_tree(): scroll.ensure_control_visible(rows[selected_id])

func _show_selection(id: String) -> void:
	if rows.has(selected_id): UIStyle.selected(rows[selected_id],false)
	selected_id=id
	view.selected_id=id
	view.queue_redraw()
	if rows.has(id): UIStyle.selected(rows[id],true)
	var item:Supply=_by_id.get(id)
	var usable:=item!=null and not item.dead
	var selected:GuVirtual=item.gu if item else null
	bind_button.disabled=not usable or selected.location=="bag"
	target.disabled=bind_button.disabled
	locate_button.disabled=bind_button.disabled
	bind_button.tooltip_text="蛊虫需收入空窍或寄居身体后才能绑定。" if usable and selected.location=="bag" else ""
	for location in move_buttons:
		move_buttons[location].disabled=not usable or location==selected.location or (location=="body" and (not selected.can_reside_in_palm() or not game.player.body.has_arm()))
	move_buttons.body.tooltip_text="仅月光蛊和小光蛊可寄居掌心。" if game.player.body.has_arm() else "双臂失用，无法寄居掌心。"
	portrait.visible=item!=null
	ration.visible=usable and item.fullness>=0
	feed_button.disabled=true
	detail.scroll_to_line(0)
	feedback.add_theme_color_override("font_color",UIStyle.DIM)
	if item==null:
		identity.text="尚无已炼化蛊" if _supplies.is_empty() else "无匹配结果"
		residence.text=""
		risk.text=""
		food.text=""
		stock.text=""
		feed_button.text="未选择蛊虫"
		feedback.text=""
		detail.text="选择已炼化蛊查看供养与居处。\n\n体外携带的蛊仍需供养。收入空窍或寄居掌心后，按 1–9 催动，按 Z / X 翻页。"
		return
	portrait.texture=GuArt.texture(selected.template_id)
	identity.text=item.title()
	residence.text="%d 转 · %s"%[selected.rank,LOCATIONS[selected.location]]
	var slot:int=game.player.gu_bar.index_of(game.player,id)
	if usable and slot>=0:
		residence.text+=" · "+GuBar.label(slot)
		if GuBar.active(game.player,selected): residence.text+=" · 生效中"
	risk.text=item.state
	risk.add_theme_color_override("font_color",item.color)
	ration.value=maxf(0,item.fullness)
	ration.get_theme_stylebox("fill").bg_color=item.color
	food.text=item.food_name
	stock.text="库存 %d"%item.count
	stock.add_theme_color_override("font_color",UIStyle.RED if item.count==0 and usable else UIStyle.JADE)
	feedback.text="本命蛊饿死会反噬主人。" if item.vital else "喂养消耗背包中的专属食物。"
	if item.dead:
		feed_button.text="已死亡 · 无法喂养"
		feedback.text="无法复活、转移或催动。"
	elif item.fullness<0 or not FoodSystem.GRAINS.has(selected.preferred_food):
		feed_button.text="供养资料不全"
	elif item.fullness>=100: feed_button.text="口粮已满"
	elif item.count<=0: feed_button.text="没有对应食物"
	else:
		feed_button.disabled=false
		feed_button.text="喂养这只 · 消耗 1 份"
	var a:ApertureState=game.player.aperture
	var effect_text:=GameData.activation_hint(selected.template_id,a.stage,a.rank)
	if not GameData.GU[selected.template_id].has("hint"): effect_text=GuProgression.power(selected.template_id)+"\n"+effect_text
	var template:Dictionary=GameData.GU[selected.template_id]
	if a.at_limit():
		match template.skill.kind:
			"cultivation": effect_text="已达五转巅峰，无需再用此蛊加快温养。"
			"relic": effect_text="已达五转巅峰，无法使用舍利蛊。"
			"refine_essence": effect_text="酒虫只能精炼一转初阶、中阶与高阶的真元。"
		if selected.template_id=="moon_blade":
			effect_text=GuProgression.power(selected.template_id)+"\n每次消耗普通真元 %s 点。"%GameData.essence_cost_text(a.cost_at_stage(template.skill.cost))
	var origin:String=" · "+template.origin if template.has("origin") else ""
	detail.text="[color=#ebcc90]%s · %s%s[/color]\n%s"%[template.skill.name,GuProgression.rarity(selected.template_id),origin,effect_text]
