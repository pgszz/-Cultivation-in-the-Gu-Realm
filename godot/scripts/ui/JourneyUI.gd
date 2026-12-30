class_name JourneyUI
extends Control

const J = preload("res://scripts/world/MountainJourney.gd")
var game:Node
var layout:=HBoxContainer.new()
var reader:=Control.new()
var memory:=Control.new()
var replay:IceMemory
var branch:Label
var heading:Label
var body:RichTextLabel
var report:Label
var stamp:Label
var list:VBoxContainer
var scroll:ScrollContainer
var rows:Array[Button]=[]
var people:Dictionary={}
var read_button:Button
var watch_button:Button
var site_button:Button
var routes:=HBoxContainer.new()
var cave_button:Button
var contacts:Dictionary={}
var selected_event:=-1
var patrol_banner:=VBoxContainer.new()
var extra:=HBoxContainer.new()
var incident_button:Button
var board_button:Button
var ledger:RichTextLabel
var balance_label:Label
var trade_hint:Label
var offers:Dictionary={}
var board_markers:Array[Button]=[]
var fort_marker:Button
var patrol_time:Label
var patrol_buttons:Dictionary={}
var weather_page:=WeatherUI.new()
var weather_button:Button

func _ready() -> void:
	layout.add_theme_constant_override("separation",12)
	weather_page.game=game
	weather_page.back.connect(refresh)
	for layer in [layout,reader,memory,extra,weather_page]:
		add_child(layer)
		UIStyle.fill(layer)
	weather_page.hide()
	reader.hide()
	memory.hide()
	extra.hide()
	var history:=UIStyle.card(layout,206)
	history.get_parent().size_flags_horizontal=SIZE_FILL
	history.add_child(UIStyle.section("青茅纪事"))
	stamp=UIStyle.label("",14,UIStyle.JADE)
	history.add_child(stamp)
	weather_button=UIStyle.button("五域天气   T",show_weather)
	history.add_child(weather_button)
	scroll=ScrollContainer.new()
	scroll.size_flags_vertical=SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	history.add_child(scroll)
	list=VBoxContainer.new()
	list.size_flags_horizontal=SIZE_EXPAND_FILL
	scroll.add_child(list)
	for i in J.TIMES.size():
		var b:=UIStyle.button("",select.bind(i))
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size",13)
		rows.append(b)
		list.add_child(b)
	var extras:=HBoxContainer.new()
	history.add_child(extras)
	incident_button=UIStyle.button("变故",show_incidents)
	board_button=UIStyle.button("守寨双榜",open_board)
	for button in [incident_button,board_button]:
		button.size_flags_horizontal=SIZE_EXPAND_FILL
		extras.add_child(button)
	read_button=UIStyle.button("翻阅《人祖传》",read)
	UIStyle.primary(read_button)
	history.add_child(read_button)
	var page:=UIStyle.card(layout,336)
	var art:=TextureRect.new()
	art.texture=preload("res://assets/ui/moon_valley.png")
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.custom_minimum_size.y=86
	art.mouse_filter=MOUSE_FILTER_IGNORE
	page.add_child(art)
	var shade:=ColorRect.new()
	shade.color=Color(0.03,0.09,0.1,0.72)
	shade.mouse_filter=MOUSE_FILTER_IGNORE
	art.add_child(shade)
	UIStyle.fill(shade)
	shade.add_child(patrol_banner)
	UIStyle.fill(patrol_banner)
	patrol_time=UIStyle.label("",16,UIStyle.GOLD)
	patrol_time.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	patrol_time.size_flags_vertical=SIZE_EXPAND_FILL
	patrol_banner.add_child(patrol_time)
	var patrol_row:=HBoxContainer.new()
	patrol_row.size_flags_vertical=SIZE_EXPAND_FILL
	patrol_banner.add_child(patrol_row)
	for id in WolfTide.GUARDS:
		var guard:=UIStyle.button("",_mark_person.bind(id))
		guard.size_flags_horizontal=SIZE_EXPAND_FILL
		guard.add_theme_font_size_override("font_size",14)
		patrol_buttons[id]=guard
		patrol_row.add_child(guard)
	branch=UIStyle.label("",15,UIStyle.JADE)
	page.add_child(branch)
	heading=UIStyle.detail_title("")
	page.add_child(heading)
	body=UIStyle.rich(16)
	body.bbcode_enabled=false
	page.add_child(body)
	report=UIStyle.label("",14,UIStyle.JADE)
	report.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	page.add_child(report)
	page.add_child(routes)
	site_button=UIStyle.button("",_mark_site)
	watch_button=UIStyle.button("回看冰爆",watch)
	cave_button=UIStyle.button("标记后山密洞",_mark_cave)
	cave_button.tooltip_text="前往巨石缝隙，进洞后跟随标记找到枯藤。"
	for button in [site_button,watch_button,cave_button]:
		button.size_flags_horizontal=SIZE_EXPAND_FILL
		routes.add_child(button)
	for id in [J.SHU,J.BAI,J.ZHENG]:
		var button:=UIStyle.button("标记"+{J.SHU:"青书",J.BAI:"白凝冰",J.ZHENG:"方正"}[id],_mark_contact.bind(id))
		button.tooltip_text="仅标记行踪，需当面按 E 选择「"+str(J.INTERVENTIONS[id][0])+"」。"
		button.size_flags_horizontal=SIZE_EXPAND_FILL
		contacts[id]=button
		routes.add_child(button)
	var directory:=UIStyle.card(layout,222)
	directory.get_parent().size_flags_horizontal=SIZE_FILL
	directory.add_child(UIStyle.section("此刻行踪"))
	for id in CanonPeople.ORDER:
		var row:=HBoxContainer.new()
		row.size_flags_vertical=SIZE_EXPAND_FILL
		directory.add_child(row)
		var head:=GuArt.portrait(48)
		head.texture=NpcAppearance.portrait(id)
		row.add_child(head)
		var b:=UIStyle.button("",_mark_person.bind(id))
		b.size_flags_horizontal=SIZE_EXPAND_FILL
		b.size_flags_vertical=SIZE_EXPAND_FILL
		row.add_child(b)
		people[id]=b
	directory.add_child(UIStyle.label("点人名标记此刻位置",14,UIStyle.DIM))
	replay=IceMemory.new()
	memory.add_child(replay)
	UIStyle.fill(replay)
	memory.visibility_changed.connect(func(): layout.visible=not memory.visible and not reader.visible and not extra.visible)
	_build_board()

func show_weather() -> void:
	layout.hide()
	weather_page.show()
	weather_page.refresh()
	game.journal.footer.text="查看时停表。点选各地时刻，可查行路影响和避险办法。按 T 返回游戏，按 L 回到青茅纪事。"

func refresh() -> void:
	weather_page.hide()
	game.journal.footer.text=JournalUI.PAGE_HINTS.journey
	reader.hide()
	memory.hide()
	extra.hide()
	layout.show()
	var t:MountainJourney=game.timeline
	stamp.text="今  "+t.date_at(t.clock)
	incident_button.text="变故 %d"%t.incidents.size()
	incident_button.tooltip_text="查阅事件人物的死因、日期与影响"
	board_button.tooltip_text="东门修缮、守寨战功与物资兑换"
	branch.text="世界线  /  "+t.line_name()
	for i in rows.size():
		var status:="已记" if i<t.stage else ("当下" if i==t.stage else "预计")
		rows[i].text="%s    %s\n%s"%[status,t.title_at(i),t.date_at(t.due(i))]
		rows[i].add_theme_color_override("font_color",UIStyle.DIM if i>t.stage else UIStyle.INK)
	for id in people:
		var person:WorldPerson=game.population.actors.get(id)
		var b:Button=people[id]
		b.disabled=person==null or game.shang_city.active
		if person==null:
			b.text="行踪不明"
			b.tooltip_text=""
			continue
		var where:String=t.orders.get(id,{}).get("act",person.activity)
		b.tooltip_text="标记行踪 · 前往"+str(t.orders.get(id,{}).get("place","山间"))
		if person.dead:
			where="已故 · 遗体"
			b.tooltip_text="标记遗体位置，无法交谈。"
		elif person.ice_trapped():
			where="受困 · 冰隙"
			b.tooltip_text="标记被困位置，冰隙内无法交谈。"
		elif person.hostile:
			where="敌对 · 拒谈"
			b.tooltip_text="标记行踪，当前无法交谈。"
		elif person.flee_left>0 or game.population.valid_target(person,person.target):
			where="交战或避险中"
			b.tooltip_text="标记行踪，等对方脱身再交谈。"
		if game.shang_city.active: b.tooltip_text="返回地表后才能标记。"
		b.text=person.npc_name+"\n"+where
	select(t.stage)
	_scroll_latest.call_deferred()

func _scroll_latest() -> void:
	await get_tree().process_frame
	if is_visible_in_tree(): scroll.ensure_control_visible(rows[game.timeline.stage])

func _clear_routes() -> void:
	for button in routes.get_children(): button.hide()
	routes.hide()

func _deadline(index:int) -> String:
	var t:MountainJourney=game.timeline
	return "%s 前  ·  余 %s（游玩分秒）"%[t.date_at(t.due(index)),J.stamp(ceilf(t.due(index)-t.clock))]

func _wine_note() -> String:
	var t:MountainJourney=game.timeline
	match t.wine:
		"yuan": return "方源已取走酒虫。你的青竹酒没有被消耗，密洞不再出产酒虫。"
		"player": return "你抢先取得了酒虫。狼潮及以后的山事推迟四个时辰（游玩一分钟）。"
		"late": return "你后来取得了酒虫。先前的山事与日期都没有改变。"
	if game.cave_gu_claimed: return "密洞里的酒虫已被取走。"
	var count:int=game.get_node("/root/Inv").get_item_count("bamboo_wine")
	var supply:="你有青竹酒 %d 坛。"%count if count>0 else "你没有青竹酒，可向行商或古月商铺求购。"
	var timing:="先取会推迟狼潮  ·  "+_deadline(2) if t.stage<2 else "抢先的时机已过。酒虫仍在，取走不会改动日期。"
	if t.stage<2 and t.alive(J.YUAN): timing+="\n若方源如期抵达，他会取走酒虫。"
	cave_button.visible=not game.shang_city.active
	return "可选  ·  后山巨石缝隙\n"+supply+"进洞靠近枯藤按 E，用一坛酒引出酒虫。\n"+timing

func _contact_open(id:String) -> bool:
	var t:MountainJourney=game.timeline
	if t.stage!=(3 if id==J.SHU else 6) or t.choices.has(id) or not t.alive(J.BAI) or not t.alive(id): return false
	var p:WorldPerson=game.population.actors[id]
	return not p.hostile and not p.ice_trapped()

func _choice_result(id:String) -> String:
	var t:MountainJourney=game.timeline
	if id==J.SHU:
		if not t.alive(id): return "你曾向青书示警。他后来身亡，已无法再带队。"
		if t.stage>=5: return "你曾向青书示警。他避开了东路交锋。"
		return "你已向青书示警，巡队改走古月药堂后路。"
	if id==J.BAI:
		if t.outcome=="ice": return "你曾向白凝冰指明南路。冰爆实际发生在"+t.ice_place()+"。"
		if not t.alive(id): return "你曾向白凝冰指路。他在冰爆前身亡，寒潮止息。"
		return "你已指明南路。白凝冰的目的地改为南麓竹坡，寒潮落点仍取决于他届时的位置。"
	var sent:="你已托方正传信。" if t.alive(id) else "方正已身亡，先前送出的口信仍然有效。"
	var survivors:=0
	var safe:=0
	for i in 4:
		var who:="guyue_civil_"+str(i)
		if not t.alive(who): continue
		survivors+=1
		var villager:WorldPerson=game.population.actors[who]
		var shelter:Vector2=t.orders.get(who,{}).get("point",J.REFUGE+Vector2(i*48,0))
		if villager.position.distance_to(shelter)<48: safe+=1
	return sent+"幸存寨民中，已有 %d / %d 人抵达西南山道。"%[safe,survivors] if survivors>0 else sent+"四名寨民均已身故。"

func _contact_note(id:String) -> String:
	var t:MountainJourney=game.timeline
	if t.choices.has(id): return _choice_result(id)
	var start:=3 if id==J.SHU else 6
	var action:String={J.SHU:"向青书示警",J.BAI:"给白凝冰指路",J.ZHENG:"托方正传信"}[id]
	# 按当时的伤亡判断是否曾经有机会，避免用后来的冰爆或化树倒推此前不能交谈。
	for loss in t.incidents:
		if loss.id in [id,J.BAI] and int(loss.stage)<=start:
			var who:WorldPerson=game.population.actors[loss.id]
			return action+"  ·  "+who.npc_name+"已在"+t.date_at(loss.time)+"身故，无法介入。"
	if t.stage>start: return action+"  ·  已错过，截止于 "+t.date_at(t.due(start+1))+"。"
	if not t.alive(id) or not t.alive(J.BAI): return action+"  ·  相关人物已故，无法介入。"
	var place:String={J.SHU:"东山道",J.BAI:"古月东街",J.ZHENG:"寨外荒坡"}[id]
	if t.stage<start: return action+"  ·  预计在"+place+"附近\n"+t.date_at(t.due(start))+" 至 "+t.date_at(t.due(start+1))+"，届时须当面交谈。"
	var person:WorldPerson=game.population.actors[id]
	contacts[id].visible=_contact_open(id) and not game.shang_city.active
	var hint:="去向为"+str(t.orders.get(id,{}).get("place",place))+"，可按标记沿途寻找。"
	if person.hostile: return action+"  ·  对方与你敌对，拒绝交谈。"
	if game.world.on_surface():
		var blocker:String=game.person_talk_blocker(person)
		if blocker.is_empty(): return action+"  ·  你已在他身边。\n合上纪事按 E，选择「"+str(J.INTERVENTIONS[id][0])+"」。"
		if game.player.position.distance_to(person.position)<80 or person.flee_left>0 or game.population.valid_target(person,person.target): hint=blocker
	return action+"  ·  "+hint+"\n能交谈时按 E，选择「"+str(J.INTERVENTIONS[id][0])+"」。"

func _add_choices(i:int,lines:PackedStringArray) -> void:
	var t:MountainJourney=game.timeline
	if i<=2:
		if i!=2 or t.wine!="player": lines.append(_wine_note())
		return
	var group:Array=[J.SHU] if i<=5 else [J.BAI,J.ZHENG]
	for id in group: lines.append(_contact_note(id))
	if i==9 and t.stage==9:
		if t.choices.has(J.SHU): lines.append(_choice_result(J.SHU))
		if t.wine in ["player","late"]: lines.append(_wine_note())
		lines.append("本卷已记完。你仍可自由游历、修行。")

func select(i:int) -> void:
	var t:MountainJourney=game.timeline
	if i<0 or i>=rows.size(): return
	selected_event=i
	_clear_routes()
	for n in rows.size(): UIStyle.selected(rows[n],n==i)
	branch.text="世界线  /  "+t.line_name()+("     ·     预计" if i>t.stage else ("     ·     当下" if i==t.stage else "     ·     已记"))
	heading.text=t.title_at(i)+"   ·   "+t.date_at(t.due(i))
	var lines:=PackedStringArray([t.forecast(i) if i>t.stage else t.records[i]])
	if i>t.stage: lines.append("距此尚有 "+J.stamp(ceilf(t.due(i)-t.clock))+"（游玩分秒）")
	if i==0 and t.stage==0: lines.append("你可以自行修行或远游，山中人的行程照常推进。")
	_add_choices(i,lines)
	for n in range(t.incidents.size()-1,-1,-1):
		var item:Dictionary=t.incidents[n]
		if int(item.stage)==i:
			lines.append(_incident_text(item,true))
		elif i==t.stage and n==t.incidents.size()-1:
			lines.append("最近变故  ·  "+t.date_at(item.time)+"  "+t.loss_title(item)+"（详见变故）")
	var battle:bool=t.stage in [3,4,5] and i in [3,t.stage]
	patrol_banner.get_parent().visible=battle
	if battle:
		var w:=t.tide
		var forecast:="下批还有 "+J.stamp(ceilf(w.next_in())) if w.wave<WolfTide.WAVES.size() else "末批已至"
		if not w.running(): forecast="狼潮已退"
		patrol_time.text="东南山口    ·    在途 %d 匹    ·    %s"%[w.actors.size(),forecast]
		for id in patrol_buttons:
			var guard:WorldPerson=game.population.actors[id]
			var button:Button=patrol_buttons[id]
			button.text=guard.npc_name.trim_prefix("古月")+"   "+("已故" if guard.dead else "%d / %d"%[ceili(guard.hp),guard.max_hp])
			button.disabled=game.shang_city.active
			button.tooltip_text="标记"+guard.npc_name+("的遗体，无法包扎。" if guard.dead else " · "+guard.activity)
			button.add_theme_color_override("font_color",UIStyle.RED if guard.hp<=WolfTide.RETREAT_HP else UIStyle.JADE)
	if battle or (i==3 and t.stage>=3):
		lines.append(t.tide.summary())
		lines.append("古月东门  %d / 120　靠近按 F 修补。左侧可查阅守寨双榜。"%game.world.walls.hp)
		if t.tide.running():
			lines.append("可在山口迎战。战斗间歇，靠近受伤的巡卫按 E 可用绷带包扎。" if t.alive(WolfTide.GUARDS[0]) or t.alive(WolfTide.GUARDS[1]) else "两名巡卫均已身亡。山口无人接防，你仍可自行迎战。")
	body.text="\n\n".join(lines)
	body.scroll_to_line(0)
	report.text=("下则  "+t.date_at(t.due(t.stage+1))+"   ·   余 "+J.stamp(ceilf(t.due(t.stage+1)-t.clock))) if t.stage<9 else "青茅山  ·  本卷已记完"
	if i<t.stage: report.text="上方为当时的记录，人物与可选行动按此刻显示。"
	elif i>t.stage: report.text="预计行程会随你的选择与人物生死改变。"
	if contacts[J.SHU].visible or contacts[J.BAI].visible or contacts[J.ZHENG].visible:
		report.text="交谈时限  ·  "+_deadline(t.stage+1)
	if game.shang_city.active: report.text="回到青茅山后可标记人物与地点。"
	watch_button.visible=i==9 and t.outcome=="ice"
	site_button.visible=_site_available()
	site_button.text="标记狼潮防线" if t.tide.running() else ("标记冰川" if t.outcome=="ice" else "标记寒潮预计位置")
	routes.visible=routes.get_children().any(func(b): return b.visible)

func _incident_text(item:Dictionary,inline_record:bool=false) -> String:
	var t:MountainJourney=game.timeline
	var detail:=t.loss_detail(item)
	var stage:=int(item.stage)
	var source:="  ·  非你所杀" if item.cause=="other" else ""
	var title:=t.date_at(item.time)+"  ·  "+t.title_at(stage)+"\n"+t.loss_title(item)+source
	if inline_record and item.cause in ["ice","duel"]: return title
	if item.id==J.ZHENG and stage<9 and t.choices.has(J.ZHENG):
		if inline_record: return title
		detail=_choice_result(J.ZHENG)
	elif item.id==J.YUAN and stage<2 and t.stage>=3:
		detail="方源没能取得酒虫。"+("酒虫随后由你取得。" if t.wine=="late" else ("酒虫已归你。" if t.wine=="player" else "密洞仍可探访。"))
	elif item.id==J.BAI and item.cause!="ice" and stage<5 and not t.alive(J.SHU):
		detail="东路交锋已取消。白凝冰未能引发寒潮，冰爆不会发生。"
	return title+"\n"+detail

func show_incidents() -> void:
	var t:MountainJourney=game.timeline
	selected_event=-1
	_clear_routes()
	for button in rows: UIStyle.selected(button,false)
	patrol_banner.get_parent().hide()
	branch.text="世界线  /  "+t.line_name()
	heading.text="人物变故   ·   共 %d 则"%t.incidents.size()
	var lines:=PackedStringArray()
	for i in range(t.incidents.size()-1,-1,-1):
		var item:Dictionary=t.incidents[i]
		lines.append(_incident_text(item))
	body.text="当前还没有记下人物伤亡。\n\n事件人物身故后，这里会记下死因和影响。" if lines.is_empty() else "\n\n".join(lines)
	body.scroll_to_line(0)
	report.text="点左侧日期回看当时的山事。右侧已故人物可标记遗体。"
	if game.shang_city.active: report.text="返回地表后才能标记遗体位置。"

func _build_board() -> void:
	extra.add_theme_constant_override("separation",12)
	var left:=UIStyle.card(extra,382)
	left.add_child(UIStyle.section("古月寨 · 战功榜"))
	ledger=UIStyle.rich(15)
	left.add_child(ledger)
	var bar:=HBoxContainer.new()
	left.add_child(bar)
	for pair in [["返回纪事",refresh],["标记东门",_mark_post.bind(WolfTide.GATE,"古月东门")],["标记双榜",_mark_post.bind(WolfTide.SQUARE,"古月寨双榜")],["标记竹楼",_mark_post.bind(J.house("home").pos,"守寨竹楼")]]:
		var b:=UIStyle.button(pair[0],pair[1])
		if pair[0]!="返回纪事": board_markers.append(b)
		if pair[0]=="标记竹楼": fort_marker=b
		b.size_flags_horizontal=SIZE_EXPAND_FILL
		bar.add_child(b)
	var right:=UIStyle.card(extra,350)
	right.add_child(UIStyle.section("物资榜"))
	balance_label=UIStyle.label("",15,UIStyle.JADE)
	right.add_child(balance_label)
	for id in ["tide_eyes"]+WolfTide.SUPPLIES.keys():
		var b:=UIStyle.button("",_trade.bind(id))
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.name="Offer_"+id
		if GameData.GU.has(id): GuArt.decorate(b,id,48)
		elif id=="bandage": ItemArt.decorate(b,id)
		b.size_flags_vertical=SIZE_EXPAND_FILL
		offers[id]=b
		right.add_child(b)
	trade_hint=UIStyle.label("",14,UIStyle.GOLD)
	trade_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	right.add_child(trade_hint)

func _mark_post(where:Vector2,title:String) -> void:
	if game.set_waypoint(where,title): game.journal.close()

func _trade(id:String) -> void:
	var result:String=game.timeline.tide.trade(id)
	open_board()
	trade_hint.text=result

func open_board() -> void:
	layout.hide()
	extra.show()
	var t:MountainJourney=game.timeline
	var w:=t.tide
	for b in board_markers: b.disabled=game.shang_city.active
	fort_marker.disabled=game.shang_city.active or not w.fort_active()
	fort_marker.tooltip_text="到竹楼案桌查看工料" if w.fort_active() else "守寨竹楼暂未开放或已损毁。"
	var lines:=PackedStringArray(["[color=#89d6bd]东门耐久   %d / 120      修缮量   %d / 240[/color]"%[game.world.walls.hp,w.repairs]])
	var n:=0
	var score:=-1
	var rank:=0
	for item in w.standings():
		n+=1
		if item.score!=score: rank=n
		score=item.score
		lines.append("[color=#ebcc90]第 %d 名[/color]    %s     击退 %d     战功 %d"%[rank,item.who,item.kills,item.score])
	lines.append("")
	for i in WolfTide.WAVES.size():
		lines.append("第 %d 批   %s    %s"%[i+1,t.date_at(t.due(3)+WolfTide.WAVES[i]),"已至" if w.wave>i else "预计"])
	lines.append("\n亲手击倒山道野狼，按 G 拾取狼眼。每交一对记 20 战功。巡卫击退当场记功。")
	lines.append("狼潮中靠近东门按 F，每次耗木料、碎石各 1。每实修 6 点记 1 战功，最多 40 战功。")
	if w.fort_active(): lines.append("[color=#89d6bd]守寨竹楼 · 每批狼来时可在案桌处领一份修缮工料。[/color]")
	if w.count("legacy")>0 or w.count("guard")>w.sentries.size(): lines.append("旧战报中没有署名的击退不计入个人名次。")
	ledger.text="\n".join(lines)
	ledger.scroll_to_line(0)
	balance_label.text="可用战功  %d      已验狼眼  %d 对      兑换不降排名"%[w.balance(),w.turned_in]
	for id in offers:
		var b:Button=offers[id]
		var reason:=w.trade_blocker(id)
		b.disabled=reason!=""
		b.tooltip_text=reason
		if id=="tide_eyes":
			b.text="交验山道狼眼    ·    行囊中 %d 对"%game.get_node("/root/Inv").get_item_count(id)
		else:
			var spec:Dictionary=WolfTide.SUPPLIES[id]
			b.text="%s    ·    %d 战功    ·    余 %d"%[spec.name,spec.cost,spec.limit-int(w.purchases.get(id,0))]
	trade_hint.text="首批狼来前，古月寨会在广场上张起双幡。" if t.stage<3 else ("蛊虫领到后需要自行炼化。远睛蛊可探查他人持蛊。" if w.at_post() else "到古月寨广场双幡下按 E 交验、兑换。")

func read() -> void:
	layout.hide()
	reader.show()
	RenZuBook.build(game,reader,size)

func watch() -> void:
	if game.timeline.outcome!="ice": return
	replay.low=game.low_quality
	memory.show()

func _mark_person(id:String) -> void:
	if game.shang_city.active: return
	var p:WorldPerson=game.population.actors.get(id)
	if p!=null and game.set_waypoint(p.position,p.npc_name+(" · 遗体" if p.dead else " · 行踪")): game.journal.close()

func _mark_contact(id:String) -> void:
	if not _contact_open(id) or game.shang_city.active:
		refresh()
		return
	_mark_person(id)

func _mark_cave() -> void:
	if game.cave_gu_claimed or game.timeline.wine!="" or game.shang_city.active: return
	if game.set_waypoint(J.house("flower_cave").pos,J.SECRET): game.journal.close()

func _site_available() -> bool:
	if game.shang_city.active: return false
	var t:MountainJourney=game.timeline
	if selected_event in [3,4,5]: return t.tide.running()
	if selected_event not in [7,8,9]: return false
	return (t.stage in [7,8] and t.alive(J.BAI)) or t.outcome=="ice"

func _mark_site() -> void:
	if not _site_available(): return
	var t:MountainJourney=game.timeline
	if t.tide.running():
		if game.set_waypoint(t.tide.post,WolfTide.FRONT): game.journal.close()
		return
	var pos:Vector2=t.center if t.outcome=="ice" else (t.ice_center() if t.stage==8 else t.destination())
	if game.set_waypoint(pos,"青茅冰川" if t.outcome=="ice" else "寒潮将至"): game.journal.close()
