class_name StreetJournal
extends VBoxContainer

## 只整理这名玩家参与过的来往。邻居私下的见面、耳闻和生死不从远处写进本人手记。
signal closed
const PAGE:=6
var game:Node
var people:Array[Dictionary]=[]
var search:=LineEdit.new()
var scroll:=ScrollContainer.new()
var rows:=VBoxContainer.new()
var summary:=UIStyle.label("",14,UIStyle.DIM)
var previous:=UIStyle.quiet_button("上一页")
var following:=UIStyle.quiet_button("下一页")
var lookup:=UIStyle.button("寻访街坊")
var page:=0

func _ready() -> void:
	size_flags_vertical=SIZE_EXPAND_FILL
	add_theme_constant_override("separation",9)
	var top:=HBoxContainer.new()
	add_child(top)
	var heading:=UIStyle.title("街坊往来",26)
	heading.size_flags_horizontal=SIZE_EXPAND_FILL
	top.add_child(heading)
	top.add_child(lookup)
	lookup.pressed.connect(func(): game.minimap_ui.visit_neighbour())
	top.add_child(UIStyle.quiet_button("身法与修为",closed.emit))
	search.placeholder_text="查旧识的姓名、职业或街区"
	search.clear_button_enabled=true
	search.text_changed.connect(func(_term:String): _display(0))
	search.text_submitted.connect(func(_term:String): search.release_focus())
	add_child(search)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=SIZE_EXPAND_FILL
	scroll.follow_focus=true
	add_child(scroll)
	rows.size_flags_horizontal=SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation",8)
	scroll.add_child(rows)
	var foot:=HBoxContainer.new()
	add_child(foot)
	summary.size_flags_horizontal=SIZE_EXPAND_FILL
	foot.add_child(summary)
	foot.add_child(previous)
	foot.add_child(following)
	previous.pressed.connect(func(): _display(page-1))
	following.pressed.connect(func(): _display(page+1))

func present(main:Node) -> void:
	game=main
	show()
	people.clear()
	var life:StreetLife=game.population.streets
	for town:String in StreetFolk.LIST:
		for i in 7:
			var id:=StreetFolk.key(town,i)
			var person:Npc=game.population.actors[id] if i<4 else game.residents[id]
			var carrying:bool=life.mail.get("to","")==id
			var sent:=life.delivered.has(id)
			if not person.social.met and not carrying and not sent: continue
			var note:=StreetFolk.profile(id)
			var name_text:String=note.name+"  ·  "+note.job
			var caption:=StreetFolk.district(town)
			var lines:=PackedStringArray()
			var sort_time:=-1.0
			var history:=person.social.history
			var has_drink:=false
			for j in range(history.size()-1,-1,-1):
				var e:Dictionary=history[j]
				if e.actor!="player" and e.kind!="post": continue
				if e.kind=="meet" and lines.size()>0: continue
				# 小卡片为不同经历留位置。人物经历中仍保留每次真实点单。
				if e.kind=="drink":
					if has_drink: continue
					has_drink=true
				sort_time=maxf(sort_time,e.time)
				var text:=String(e.text)
				if e.kind=="talk" and text.contains("近来在忙什么"):
					text="你和"+note.name+"聊起了"+note.job+"的活计。"
					if note.resident: text=note.name+"给你讲了件店里的旧事。"
				if e.kind=="learn": text=text.replace("你教我","你教"+note.name).replace("你劝我","你劝"+note.name)
				if e.kind=="order": text=text.replace("你替我","你替"+note.name)
				if e.kind=="promise": text=note.name+text.replace("我想好了","自己拿了主意")
				if e.kind=="post": text="你把"+StreetFolk.profile(e.actor).get("name","故人")+"的信亲手交给了"+note.name+"。"
				if e.kind=="answer": text="你已把回音捎给了"+note.name+"。"
				if e.kind=="repaid": text=note.name+text
				if e.kind in StreetServices.DEALINGS: text=note.name+text
				if e.kind=="care": text="你曾停下脚步，替"+note.name+"包扎伤口。"
				if e.kind=="meet": text="在"+caption+"初识"+note.name+"。"
				if text in lines: continue
				lines.append(text)
				if lines.size()==2: break
			var letter:=""
			if carrying: letter="待送  ·  "+StreetFolk.profile(life.mail.sender).name+"托你带来的信"
			elif sent: letter="信已送至"+StreetFolk.profile(note.friend).name+"手里"
			if lines.is_empty() and letter=="": lines.append("曾与你在"+caption+"相识。")
			people.append({"id":id,"title":name_text,"district":caption,"notes":lines,"letter":letter,
				"stamp":sort_time,"carrying":carrying,"person":person})
	people.sort_custom(func(a:Dictionary,b:Dictionary):
		if a.carrying!=b.carrying: return a.carrying
		if a.stamp!=b.stamp: return a.stamp>b.stamp
		if a.notes.size()!=b.notes.size(): return a.notes.size()>b.notes.size()
		return a.id<b.id)
	lookup.disabled=game.shang_city.active
	lookup.tooltip_text="离开商家城后可查五域街坊。" if lookup.disabled else "打开五域全图中的街坊寻访。"
	search.clear()
	_display(0)

func _display(index:int) -> void:
	for row in rows.get_children():
		rows.remove_child(row)
		row.queue_free()
	var term:=search.text.strip_edges()
	var tokens:=term.replace("　"," ").split(" ",false)
	var filtered:=people.filter(func(e:Dictionary):
		var fields:String=e.title+" "+e.district
		for word in tokens:
			if not fields.contains(word): return false
		return true)
	var total:=filtered.size()
	var pages:=maxi(1,ceili(float(total)/PAGE))
	page=clampi(index,0,pages-1)
	previous.visible=pages>1
	following.visible=pages>1
	previous.disabled=page<=0
	following.disabled=page>=pages-1
	summary.text="共 %d 人"%total+("　·　%d / %d 页"%[page+1,pages] if pages>1 else "　·　按最近往来排列")
	if total==0:
		var text:="还没结识这里的街坊。\n\n去古月山寨找阿箬，听她说说那只总扎手的篓子。也可以从驿站捎一封信。"
		if term!="": text="没在旧识里找到这个人。到「寻访街坊」查一查？"
		var hint:=UIStyle.label(text,16,UIStyle.DIM)
		hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		rows.add_child(hint)
	for i in range(page*PAGE,mini(total,(page+1)*PAGE)): _row(filtered[i])
	scroll.scroll_vertical=0

func _row(e:Dictionary) -> void:
	var card:=PanelContainer.new()
	card.add_theme_stylebox_override("panel",UIStyle.box(Color("0d2023"),Color("876b40") if e.carrying else Color("284743"),4))
	rows.add_child(card)
	var line:=HBoxContainer.new()
	line.add_theme_constant_override("separation",14)
	card.add_child(line)
	var face:=PaintedPortrait.new()
	face.custom_minimum_size=Vector2(80,80)
	face.size_flags_vertical=SIZE_SHRINK_BEGIN
	face.texture=PortraitArt.icon(e.person)
	face.highlight=e.carrying
	line.add_child(face)
	var words:=VBoxContainer.new()
	words.size_flags_horizontal=SIZE_EXPAND_FILL
	line.add_child(words)
	var bar:=HBoxContainer.new()
	words.add_child(bar)
	var title:=UIStyle.label(e.title,17,UIStyle.GOLD)
	title.size_flags_horizontal=SIZE_EXPAND_FILL
	bar.add_child(title)
	var visit:=UIStyle.quiet_button(e.district+"  ›",game.minimap_ui.visit_neighbour.bind(e.id))
	visit.name="Visit_"+e.id
	visit.disabled=lookup.disabled
	visit.tooltip_text="离开商家城后可查五域街坊。" if visit.disabled else "查看当地驿站或柜台的位置。"
	bar.add_child(visit)
	if e.letter!="": words.add_child(UIStyle.label(e.letter,15,UIStyle.JADE))
	for i in e.notes.size():
		var note:=UIStyle.label(e.notes[i],15,UIStyle.INK if i==0 else UIStyle.DIM)
		note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		words.add_child(note)
