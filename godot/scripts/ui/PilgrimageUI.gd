extends Control

const RECORDS := preload("res://scripts/data/PilgrimageRecords.gd").ENTRIES
const HINTS := {
	"dufu":"从人烟山北上，经中洲驿路抵风柳滩，往东北可找到腐毒草原的雪柳。",
	"yueya":"按 M 选五域全图，点北原可标记月牙湖行营。沿岸东行能到石林。",
	"yutian":"从碧龙江北上，经中洲驿路可到玉田草场。向西去葱谷，东行往草府。",
	"wangting":"北原中央可步行到王庭外原。王庭福地与真阳楼只供查阅。",
	"qingmao":"寨外可向南走竹林古道，也可向东翻越云脊。主地图以 M 打开。",
	"huanglong":"从低地竹湾南下到渡口营。上游、江心洲和下游都有桥，可沿任一岸折返。",
	"baigu":"从熊家寨经山脚望溪台南下，穿过石峡。也能沿黄龙江东岸绕入枯松坳。",
	"sancha":"从杉林驿棚沿东线南下，或从白骨山东石门往东。三脊间有多条山道。",
	"shang":"从南疆地图标记商量山。走到山道按 E 进商区，也可随商队前往。"
}
var game:Node
var atlas:=preload("res://scripts/ui/PilgrimageMap.gd").new()
var page_index:=0
var prev_button:Button
var next_button:Button
var now_button:Button
var heading:Label
var progress:Label
var section:Label
var text:RichTextLabel
var guide:Label
var caption:Label
var nav:HBoxContainer
var holder:Control
var note:Label

func _ready() -> void:
	var row:=HBoxContainer.new()
	UIStyle.fill(row)
	row.add_theme_constant_override("separation",12)
	add_child(row)
	var left:=VBoxContainer.new()
	left.size_flags_horizontal=SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio=1.70
	left.add_theme_constant_override("separation",8)
	row.add_child(left)
	var top:=HBoxContainer.new()
	left.add_child(top)
	heading=UIStyle.section("")
	heading.size_flags_horizontal=SIZE_EXPAND_FILL
	top.add_child(heading)
	progress=UIStyle.label("",15,UIStyle.JADE)
	top.add_child(progress)
	holder=Control.new()
	holder.size_flags_vertical=SIZE_EXPAND_FILL
	left.add_child(holder)
	holder.add_child(atlas)
	UIStyle.fill(atlas)
	atlas.picked.connect(select_site)
	note=UIStyle.label("",15,UIStyle.DIM)
	note.clip_text=true
	left.add_child(note)
	var card:=UIStyle.card(row,340)
	nav=HBoxContainer.new()
	card.add_child(nav)
	prev_button=UIStyle.button("上一则",_step.bind(-1))
	now_button=UIStyle.button("回到当时",_locate)
	next_button=UIStyle.button("下一则",_step.bind(1))
	for button in [prev_button,now_button,next_button]:
		button.size_flags_horizontal=SIZE_EXPAND_FILL
		nav.add_child(button)
	section=UIStyle.label("",14,UIStyle.DIM)
	card.add_child(section)
	caption=UIStyle.detail_title("")
	caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	card.add_child(caption)
	text=UIStyle.rich(16)
	card.add_child(text)
	card.add_child(HSeparator.new())
	guide=UIStyle.label("",15,UIStyle.JADE)
	guide.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	card.add_child(guide)
	visibility_changed.connect(_reset)

# 只读青茅时钟，当前书签与实际山中分歧互不干涉。
static func bookmark(timeline:MountainJourney) -> int:
	if timeline.stage>=9:
		return mini(RECORDS.size()-1,3+floori(maxf(0,timeline.clock-timeline.due(9))/45.0))
	if timeline.stage>=8: return 2
	return 1 if timeline.stage>=1 else 0

func _reset() -> void:
	if is_visible_in_tree(): _locate()

func _locate() -> void:
	page_index=bookmark(game.timeline)
	refresh()

func _step(delta:int) -> void:
	page_index=clampi(page_index+delta,0,RECORDS.size()-1)
	refresh()

func select_site(site:String) -> void:
	for i in RECORDS.size():
		if RECORDS[i].site==site:
			page_index=i
			refresh()
			return

func refresh() -> void:
	var entry:Dictionary=RECORDS[page_index]
	var site:String=entry.site
	var place:=""
	for stop in atlas.STOPS:
		if stop[0]==site: place=stop[1]
	atlas.display(site)
	prev_button.disabled=page_index==0
	next_button.disabled=page_index+1==RECORDS.size()
	now_button.text="当世 · %02d"%(bookmark(game.timeline)+1)
	now_button.tooltip_text="查看与青茅历相近的纪年。翻页不改变时间或角色经历。"
	heading.text="三域见闻"
	progress.text="南疆  ·  中洲  ·  北原"
	section.text="纪年 %02d / %d    %s"%[page_index+1,RECORDS.size(),entry.chapter]
	caption.text=place+" · "+entry.title
	text.text="[color=#99d7c4]%s[/color]\n%s\n\n[color=#ebcc90]蛊虫[/color]　%s\n[color=#ebcc90]物产与遗物[/color]　%s"%[entry.period,entry.event,entry.gu,entry.goods]
	text.scroll_to_line(0)
	guide.text=HINTS.get(site,"此地目前仅收录见闻，尚无可步行的地形。")
	note.text="各地见闻仅供查阅。行走、采集与发现机缘都在实际地图中进行。"
