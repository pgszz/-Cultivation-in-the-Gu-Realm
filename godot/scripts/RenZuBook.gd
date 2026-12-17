class_name RenZuBook
extends HBoxContainer

## 按《蛊真人》各卷内节序标注出处。篇名和分篇为选读编排，正文为故事转述。
const CHAPTERS := [
	{
		"title":"困境怕什么",
		"source":"第一卷 · 第 5 节",
		"text":"　　荒野上有一种兽，叫作困境。独自生活在世上的第一个人，几乎每天都在逃避它们的追赶。\n\n　　后来，人祖拿少年岁月供养力量蛊，又把壮年给了智慧蛊。一双手有了力气，头脑也能记住从前吃过的亏。日子好过了一阵子，等他回过神来，自己已是个老人。两只蛊相继离去，兽群又围了上来。\n\n　　还剩一只蛊，小得像一点将熄的灯火。人祖舍不得再给它一年，哪怕一天。好在它只求一颗心。人祖应允，荒野上忽然亮如白昼。兽群慌忙逃散，人祖从它们的惊叫声中听见了这只蛊的名字。原来它叫希望。"
	},
	{
		"title":"山洞里的名字",
		"source":"第一卷 · 第 38 节",
		"text":"　　人祖想求寿蛊。希望蛊指点他去找一对能捕蛊的兄弟。进了山洞，他只听见声音，却连自己的手也看不清。那兄弟俩要他猜中各自的名字，才肯听他差遣。\n\n　　人祖猜了又猜，连说过哪些字也记不清了。洞中传来一个提议，留下希望蛊，就放他出去看最后一眼天光。他捂着胸口摇了摇头。那一点微光连脚下的路都照不见，却让他有力气再猜一次。\n\n　　还剩一天寿命，他猜中了矩。只剩最后一个小时，规字也脱口而出。黑暗散去，人祖这才看见，矩是方的，规是圆的。"
	},
	{
		"title":"一网收天地",
		"source":"第一卷 · 第 38、58 节",
		"text":"　　规蛊和矩蛊合力捕来一只寿蛊。百岁的人祖得了八十年寿，转眼又成了二十岁的青年。他满心欢喜，若每回衰老都能再求一次，岂不可以永远年轻？\n\n　　偏偏每请这对兄弟办一件事，就得添一条新规矩。头一条便是同一种蛊只捉一次。人祖想了个取巧的办法，趁着眼下还没有别的限制，索性把余下的蛊全要了。\n\n　　一方一圆铺开，罩住了天地。待网缩回掌中，他只掀开一点缝隙，万蛊便如决堤的水一般涌走。人祖慌忙收紧网口，再一数，掌心里只剩五只。"
	},
	{
		"title":"网里的问话",
		"source":"第一卷 · 第 58 节",
		"text":"　　留在网里的五只蛊中，竟有两位老相识。力量蛊要他的青年，人祖答应了。轮到智慧蛊来讨他的中年，人祖却不肯。他还记得，上一次做完这两笔买卖，他就老得走不动路了。\n\n　　智慧蛊换了个条件。只要人祖讲明自己是怎么把它捉住的，往后就白白替他出主意。人祖得意之余，顺口就报了规和矩的名字。\n\n　　话音刚落，网中一道光闪过。智慧蛊已经走了。人祖这才记起洞里那对兄弟的叮嘱。谁叫得出它们的名字，谁就能使唤它们。如今，网里的客人也知道了。"
	},
	{
		"title":"戴不住的面具",
		"source":"第一卷 · 第 59、87 节",
		"text":"　　网里还有相信蛊、怀疑蛊和态度蛊。人祖舍不得放走它们，三只蛊便和他打赌。让它们往三个方向飞，谁被人祖亲手捉回来，谁就留下。\n\n　　人祖松开网口。等他再摊开手，手里只剩一张面具。那是态度蛊。它很守信，答应让人祖戴上自己。可人祖一松手，面具就掉了下来。用绳子捆住，还是掉。\n\n　　人祖低头找绳结上的毛病，态度蛊却找到了另一处空缺。要把态度戴稳，得先有一颗心。很多年前，在困境的包围里，人祖已把那颗心交给了希望。"
	},
	{
		"title":"山头的长夜",
		"source":"第一卷 · 第 131 节",
		"text":"　　想再得一颗心，态度蛊教给人祖一个简单的法子。找一个看得见星星的夜晚，独坐山头，直到天亮，一句话也别说。\n\n　　从前忙于活命，人祖很少有闲暇看天。如今看着看着，他忽然想到，若自己明天就死去，谁会知道世上少了一个人？天地间有无数星辰，却再没有第二个人可以听他说这句话。天亮了，胸中的空处有了跳动。孤独之心让他痛苦得无法忍受。\n\n　　人祖失去了双眼。左眼化作长子太日阳莽，右眼化作女儿古月阴荒。他听见了两声呼唤。往后，有人会记得他，也有人能替他看一看这片天地了。"
	},
	{
		"title":"四方的酒",
		"source":"第二卷 · 第 14 节",
		"text":"　　太日阳莽为情所困，缠着智慧蛊讨个解法。智慧蛊让他走一趟东方。蜜桃猴的果酒把他的脸染得通红，他带着满口的甜味回来了。再往西走一遭，通灵猴的酒却把他的舌头苦得发黄。\n\n　　北方金刚猴酿的烈酒最合他的意。喝过一碗，又想要一坛。等他醉倒，浑身的热气都往头顶冲，一头金发竟烧了起来。醒来之后，他总算知道，即便是最喜欢的东西，也有该放手的时候。\n\n　　到了南方，天水猴端出清酒。太日阳莽这次只慢慢品尝。待智慧蛊再来问他，他摆了摆手。那桩催着他走遍四方的烦心事，已被他忘在杯外。"
	}
]

var _game: Node
var _choices: Array[Button]=[]
var _title: Label
var _source: Label
var _body: RichTextLabel
var _previous: Button
var _next: Button
var _counter: Label

static func build(game: Node, parent: Control, size: Vector2) -> void:
	var book:=parent.get_node_or_null("RenZuBook") as RenZuBook
	if book==null:
		book=RenZuBook.new()
		book.name="RenZuBook"
		book._game=game
		parent.add_child(book)
		UIStyle.fill(book)
		book._build_reader(size)
	book._select(game.ren_zu_page)

func _build_reader(available: Vector2) -> void:
	add_theme_constant_override("separation",14)
	var index:=UIStyle.card(self,218)
	index.get_parent().size_flags_horizontal=Control.SIZE_FILL
	index.add_child(UIStyle.label("《人祖传》选读",21,UIStyle.GOLD))
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.follow_focus=true
	index.add_child(scroll)
	var choices:=VBoxContainer.new()
	choices.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	choices.add_theme_constant_override("separation",5)
	scroll.add_child(choices)
	for i in CHAPTERS.size():
		var button:=UIStyle.button("%02d    %s"%[i+1,CHAPTERS[i].title],_select.bind(i))
		button.name="Chapter%d"%i
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		choices.add_child(button)
		_choices.append(button)
	var back:=UIStyle.button("返回世界",func(): _game.journal.open_page("journey"))
	back.name="Back"
	index.add_child(back)
	var page:=UIStyle.card(self)
	var top:=HBoxContainer.new()
	page.add_child(top)
	_title=UIStyle.label("",23,UIStyle.GOLD)
	_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	_counter=UIStyle.label("",15,UIStyle.JADE)
	top.add_child(_counter)
	_source=UIStyle.label("",14,UIStyle.DIM)
	page.add_child(_source)
	page.add_child(HSeparator.new())
	_body=UIStyle.rich(17 if available.y<415 else 18)
	_body.name="Body"
	_body.bbcode_enabled=false
	_body.add_theme_constant_override("line_separation",5)
	page.add_child(_body)
	var bottom:=HBoxContainer.new()
	page.add_child(bottom)
	_previous=UIStyle.button("上一篇",func(): _select(_game.ren_zu_page-1))
	_previous.name="Previous"
	_previous.custom_minimum_size.x=100
	bottom.add_child(_previous)
	var bookmark:=UIStyle.label("随角色存档记住本篇",13,UIStyle.DIM)
	bookmark.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bookmark.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	bottom.add_child(bookmark)
	_next=UIStyle.button("下一篇",func(): _select(_game.ren_zu_page+1))
	_next.name="Next"
	_next.custom_minimum_size.x=100
	bottom.add_child(_next)
	visibility_changed.connect(_restore_bookmark)

func _restore_bookmark() -> void:
	if is_visible_in_tree(): _select(_game.ren_zu_page)

func _select(index: int) -> void:
	var i:=clampi(index,0,CHAPTERS.size()-1)
	_game.ren_zu_page=i
	var chapter:Dictionary=CHAPTERS[i]
	_title.text=chapter.title
	_source.text="故事转述    ·    据《蛊真人》"+chapter.source
	_body.text=chapter.text
	_body.get_v_scroll_bar().value=0
	_counter.text="第 %d 篇  /  共 %d 篇"%[i+1,CHAPTERS.size()]
	_previous.disabled=i==0
	_next.disabled=i==CHAPTERS.size()-1
	for j in _choices.size(): UIStyle.selected(_choices[j],j==i)
