class_name CharacterUI
extends Control

var player: Player
var game: Node
var selected_slot_index := 0
var character_name: Label
var realm: Label
var overview: RichTextLabel
var portrait:PaintedPortrait
var guise:Label
var bars:Dictionary={}
var body_note:Label
var letter:Button
var acquaintances:=StreetJournal.new()
var contacts:Button
var heading:=HBoxContainer.new()
var attributes: RichTextLabel
var effects: RichTextLabel
var detail_scroll: ScrollContainer
var status_heading: Label
var refresh_time:=0.0
var status_scroll_pending:=false

func _ready() -> void:
	var cols:=HBoxContainer.new()
	UIStyle.fill(cols)
	cols.add_theme_constant_override("separation",12)
	add_child(cols)
	portrait=PaintedPortrait.new()
	portrait.custom_minimum_size.x=308
	portrait.highlight=true
	portrait.fade=0.40
	cols.add_child(portrait)
	var profile:=VBoxContainer.new()
	portrait.add_child(profile)
	profile.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	profile.offset_left=22
	profile.offset_right=-18
	profile.offset_top=-124
	profile.offset_bottom=-20
	profile.alignment=BoxContainer.ALIGNMENT_END
	character_name=UIStyle.title("",32,Color("ffe2a9"))
	character_name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	character_name.mouse_filter=MOUSE_FILTER_PASS
	profile.add_child(character_name)
	realm=UIStyle.label("",17,UIStyle.JADE)
	profile.add_child(realm)
	guise=UIStyle.label("",14,Color("d8d6be"))
	profile.add_child(guise)
	var left:=UIStyle.card(cols,242)
	left.get_parent().size_flags_horizontal=SIZE_FILL
	left.add_theme_constant_override("separation",7)
	left.add_child(UIStyle.title("气 脉",24))
	for item in [["hp",UIStyle.RED],["yuan",Color("79c6ea")],["stamina",UIStyle.GOLD]]:
		var bar:=UIStyle.meter(0,100,item[1])
		bar.step=0.01
		bar.custom_minimum_size.y=6
		var amount:=UIStyle.label("",15)
		left.add_child(amount)
		left.add_child(bar)
		bars[item[0]]=[bar,amount]
	left.add_child(HSeparator.new())
	body_note=UIStyle.label("",15,UIStyle.JADE)
	left.add_child(body_note)
	overview=UIStyle.rich(15)
	left.add_child(overview)
	letter=UIStyle.button("",_mark_letter)
	letter.name="MarkRecipient"
	left.add_child(letter)
	letter.hide()
	for entry in [["内视空窍","Q","aperture"],["随身行囊","I","inventory"],["查验伤势","B","body"]]:
		left.add_child(UIStyle.quiet_button("%s　·　%s"%[entry[0],entry[1]],func(): game.open_journal(entry[2])))
	var right:=UIStyle.card(cols,340)
	right.add_child(heading)
	var title:=UIStyle.title("身法与修为",24)
	title.size_flags_horizontal=SIZE_EXPAND_FILL
	heading.add_child(title)
	contacts=UIStyle.button("街坊往来",_show_acquaintances)
	heading.add_child(contacts)
	heading.add_child(UIStyle.button("增益 / 减益 ↓",show_status))
	right.add_child(acquaintances)
	acquaintances.closed.connect(_show_attributes)
	acquaintances.hide()
	detail_scroll=ScrollContainer.new()
	detail_scroll.size_flags_vertical=SIZE_EXPAND_FILL
	detail_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(detail_scroll)
	var detail:=VBoxContainer.new()
	detail.size_flags_horizontal=SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation",14)
	detail_scroll.add_child(detail)
	attributes=UIStyle.rich(15)
	attributes.add_theme_constant_override("table_h_separation",12)
	attributes.add_theme_constant_override("table_v_separation",6)
	attributes.fit_content=true
	attributes.scroll_active=false
	attributes.size_flags_vertical=SIZE_FILL
	detail.add_child(attributes)
	status_heading=UIStyle.section("状态明细")
	detail.add_child(status_heading)
	effects=UIStyle.rich(15)
	effects.fit_content=true
	effects.scroll_active=false
	effects.size_flags_vertical=SIZE_FILL
	detail.add_child(effects)
	visibility_changed.connect(func():
		if visible:
			_show_attributes()
			detail_scroll.scroll_vertical=0
			status_scroll_pending=false
		refresh())
	refresh()

func refresh() -> void:
	if overview==null or player==null: return
	var mail:Dictionary=game.population.streets.mail
	letter.visible=not mail.is_empty()
	if letter.visible:
		var why:=StreetServices.availability(game,mail.to)
		var target:String=StreetFolk.profile(mail.to).name
		letter.text="捎信  ·  寻访"+target if why=="" else "收信人"+why+"  ·  找驿站"
		letter.tooltip_text=StreetFolk.profile(mail.sender).name+" → "+target+"  ·  "+("按 E 交付，可在任意驿站交还。" if why=="" else "点此标记可交还信件的驿站。")
	var b:=player.body
	portrait.texture=PortraitArt.hero(player.likeness)
	var guise_data:Array=PortraitArt.HERO[player.likeness]
	guise.text=guise_data[0]+"　·　"+guise_data[1]
	character_name.text=game.character_name
	character_name.tooltip_text=game.character_name
	var opened:=player.aperture.is_open()
	realm.text="%s · %s资质"%[player.aperture.realm(),player.aperture.aptitude()] if opened else "凡人 · 资质未觉醒"
	var health:="气血 "+VitalBar.amount(player.hp,player.max_hp)
	bars.hp[0].value=100.0*player.hp/maxf(1,player.max_hp)
	bars.hp[1].text=health
	bars.yuan[0].value=player.aperture.fill_ratio()*100.0
	bars.yuan[1].text="真元 "+(player.aperture.amount_text() if opened else "尚未开窍")
	bars.stamina[0].value=player.gu_effects.stamina
	bars.stamina[1].text="体力 %.1f / 100"%player.gu_effects.stamina
	var hurt:=0
	for part in b.parts.values():
		if part.hp<part.max_hp: hurt+=1
	body_note.text="经脉平稳" if hurt==0 else "%d 处伤势"%hurt
	if b.total_bleed_rate()>0: body_note.text+="　·　出血中"
	body_note.modulate=Color.WHITE
	body_note.add_theme_color_override("font_color",UIStyle.RED if hurt else UIStyle.JADE)
	var info:="血液余量 %.1f%%\n疼痛 %.1f · 意识 %.1f\n\n"%[b.blood,b.pain,b.consciousness]
	info+=("空窍容量 %.0f%% · 温养 %.1f%%"%[player.max_yuan,player.xiuwei] if opened else "借花海中的希望蛊开窍")
	info+="\n随身元石 %d\n外部未炼化蛊 %d"%[player.crystals,player.captured.size()]
	if overview.text!=info: overview.text=info
	var data:=PlayerStatus.snapshot(game)
	var text:=PlayerStatus.attributes_text(data)
	text+="\n\n[color=#a6beb9]移速随位置与朝向变化。各项倍率依次计算，括号内为实际增减。精准度最低 15%%。[/color]\n疾步：%s · 催蛊：%s"%["可用" if b.can_dash() and not player.dead else "伤势或意识受限","可用" if b.can_cast() and not player.dead else "意识或生命状态受限"]
	var training:=player.boar_cultivation
	text+="\n\n体力恢复 +8 / 秒 · 蛮力负担 %.1f / 100（超过 65 继续用力可拉伤）\n真元自然恢复 +%.3f / 秒\n[color=#d8bc7c]豕蛊养力[/color] 永久进度 %.0f%% · 攻击 +%.1f\n本日养力 %.1f / 15 秒 · %s"%[player.gu_effects.strain,player.aperture.recovery_rate(),training.progress*100,training.attack_bonus(),training.daily_used,"正在养力" if training.active_id!="" else "已收功"]
	text+="\n\n[color=#93a99f]升转改变真元品质，不自动增加肉身攻击、防御或修复伤势。攻击数值为基础威力；护体减伤和护盾容量见下方状态。耗元按当前阶普通真元折算，精炼真元优先以双倍效力抵扣。菜单内时间暂停。[/color]"
	if not player.aperture.is_open(): text=text.replace("催蛊：可用","催蛊：尚未开窍")
	if attributes.text!=text: attributes.text=text
	var status_text:=PlayerStatus.effects_text(data)
	if effects.text!=status_text: effects.text=status_text

func _mark_letter() -> void:
	var mail:Dictionary=game.population.streets.mail
	if not mail.is_empty():
		var result:=StreetServices.mark_letter(game)
		game._action_message(result)
		letter.tooltip_text=result

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	if status_scroll_pending and status_heading.position.y>0 and detail_scroll.get_v_scroll_bar().max_value>detail_scroll.size.y:
		detail_scroll.scroll_vertical=int(status_heading.position.y)
		status_scroll_pending=false
	refresh_time+=delta
	if refresh_time>=0.2:
		refresh_time=0
		refresh()

func show_status() -> void:
	# Rich text reflows after the page becomes visible. Apply on a laid-out frame.
	_show_attributes()
	status_scroll_pending=true

func _show_acquaintances() -> void:
	heading.hide()
	detail_scroll.hide()
	acquaintances.present(game)

func _show_attributes() -> void:
	acquaintances.hide()
	heading.show()
	detail_scroll.show()

func select_gu(index: int) -> void:
	selected_slot_index=index
	var gu: GuVirtual=game.equipped_gu(index)
	if gu: game.aperture_ui.select_gu(gu.id)
