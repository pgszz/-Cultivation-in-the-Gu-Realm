class_name WeatherUI
extends VBoxContainer

signal back
const COLUMNS:=5
var game:Node
var current:Label
var clock:=WeatherClock.new()
var caption:Label
var status:Label
var timing:Label
var info_icon:=WeatherIcon.new(52)
var detail_name:Label
var effects:Label
var tip:Label
var return_button:Button
var grid:GridContainer
var cells:Dictionary={}
var headers:Array[Label]=[]
var places:Dictionary={}
var chosen:Button

func _ready() -> void:
	add_theme_constant_override("separation",10)
	var title:=HBoxContainer.new()
	title.add_theme_constant_override("separation",18)
	add_child(title)
	title.add_child(UIStyle.title("五域天气",26))
	current=UIStyle.label("",16,UIStyle.JADE)
	current.size_flags_horizontal=SIZE_EXPAND_FILL
	title.add_child(current)
	return_button=UIStyle.quiet_button("返回纪事   L",func(): back.emit())
	title.add_child(return_button)
	var body:=HBoxContainer.new()
	body.add_theme_constant_override("separation",12)
	body.size_flags_vertical=SIZE_EXPAND_FILL
	add_child(body)
	var local:=UIStyle.card(body,350)
	local.get_parent().size_flags_horizontal=SIZE_FILL
	caption=UIStyle.section("")
	local.add_child(caption)
	local.add_child(clock)
	local.add_child(HSeparator.new())
	status=UIStyle.label("",15,UIStyle.JADE)
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	local.add_child(status)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	local.add_child(row)
	row.add_child(info_icon)
	var details:=VBoxContainer.new()
	row.add_child(details)
	timing=UIStyle.label("",14,UIStyle.DIM)
	details.add_child(timing)
	detail_name=UIStyle.detail_title("")
	details.add_child(detail_name)
	effects=UIStyle.label("",15,UIStyle.JADE)
	effects.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	local.add_child(effects)
	tip=UIStyle.label("",16)
	tip.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	local.add_child(tip)
	var panel:=UIStyle.card(body,560)
	var intro:=HBoxContainer.new()
	panel.add_child(intro)
	var heading:=UIStyle.section("各地预报")
	heading.size_flags_horizontal=SIZE_EXPAND_FILL
	intro.add_child(heading)
	intro.add_child(UIStyle.label("点选天气查看详情    ·    红字提示险情",14,UIStyle.DIM))
	grid=GridContainer.new()
	grid.columns=COLUMNS+1
	grid.size_flags_vertical=SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",6)
	panel.add_child(grid)
	grid.add_child(UIStyle.label("所在地域",14,UIStyle.DIM))
	for i in COLUMNS:
		var moment:=UIStyle.label("",14,UIStyle.JADE if i==0 else UIStyle.DIM)
		moment.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		headers.append(moment)
		grid.add_child(moment)
	for area:String in WeatherData.REGIONS:
		var nameplate:=UIStyle.label("",16)
		nameplate.custom_minimum_size.x=72
		nameplate.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		places[area]=nameplate
		grid.add_child(nameplate)
		cells[area]=[]
		for i in COLUMNS:
			var b:=UIStyle.button("",select.bind(area,i))
			b.size_flags_horizontal=SIZE_EXPAND_FILL
			b.size_flags_vertical=SIZE_EXPAND_FILL
			var pair:=HBoxContainer.new()
			pair.alignment=BoxContainer.ALIGNMENT_CENTER
			pair.mouse_filter=MOUSE_FILTER_IGNORE
			b.add_child(pair)
			UIStyle.fill(pair)
			var emblem:=WeatherIcon.new(30)
			emblem.size_flags_vertical=SIZE_SHRINK_CENTER
			pair.add_child(emblem)
			var text:=UIStyle.label("",16)
			text.custom_minimum_size.x=50
			text.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			text.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			pair.add_child(text)
			cells[area].append({"button":b,"icon":emblem,"label":text})
			grid.add_child(b)
	panel.add_child(UIStyle.label("每四小时更新一次。屋内、地下、山洞顶下和商家城可避开天气影响。",14,UIStyle.DIM))

func refresh() -> void:
	var w:WeatherSystem=game.weather
	clock.absolute=w.now
	clock.queue_redraw()
	var date:String=game.timeline.date_at(game.timeline.clock)
	current.text="青茅历  %s    ·    %s季    ·    %s"%[date,MountainJourney.season(w.now),w.period]
	caption.text="%s   ·   %s    %s"%[WorldLore.REGIONS[w.region].name,date.right(5),w.title()]
	var cover:=w.protection()
	var vision:=roundi((1-w.sight_factor())*100)
	status.text=(cover+"，" if cover!="" else "")+("视野缩短 %d%%。"%vision if vision else "此刻视野如常。")
	status.text+="  %d 秒后更新。"%ceili(w.remaining())
	for i in COLUMNS:
		var next:float=(w.slot+i)*WeatherData.SLOT
		var tomorrow:=floori(next/MountainJourney.DAY)>floori(w.now/MountainJourney.DAY)
		var stamp:=MountainJourney.calendar(next,0).right(5)
		headers[i].text="现在" if i==0 else ("明日 " if tomorrow else "今日 ")+stamp
		for area:String in WeatherData.REGIONS:
			var entry:Dictionary=cells[area][i]
			var id:=w.forecast(area,i)
			var spec:Dictionary=WeatherData.TYPES[id]
			var active:=area==w.region
			places[area].text=("◆ " if active else "    ")+String(WorldLore.REGIONS[area].name)
			places[area].add_theme_color_override("font_color",UIStyle.GOLD if active else UIStyle.INK)
			entry.label.text=spec.name
			entry.label.add_theme_color_override("font_color",UIStyle.RED if spec.get("danger",false) else UIStyle.INK)
			entry.icon.set_sky(id,MountainJourney.moon_up(w.now if i==0 else next))
	select(w.region,0)

func select(area:String,index:int) -> void:
	if chosen!=null: UIStyle.selected(chosen,false)
	chosen=cells[area][index].button
	UIStyle.selected(chosen,true)
	var w:WeatherSystem=game.weather
	var id:=w.forecast(area,index)
	var spec:Dictionary=WeatherData.TYPES[id]
	var when:=w.now if index==0 else (w.slot+index)*WeatherData.SLOT
	info_icon.set_sky(id,MountainJourney.moon_up(when))
	timing.text="%s   ·   %s   ·   %s"%[WorldLore.REGIONS[area].name,headers[index].text,MountainJourney.period(when)]
	detail_name.text=spec.name
	detail_name.add_theme_color_override("font_color",UIStyle.RED if spec.get("danger",false) else UIStyle.GOLD)
	effects.text=WeatherData.description(id)
	tip.text=spec.tip
