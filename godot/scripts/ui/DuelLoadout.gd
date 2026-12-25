class_name DuelLoadout
extends RefCounted

## 开战前的临时副本。点击确认才写入本场，任何操作都不改动正式快捷位。
const GOLD:=Color("ffdb94")
const INK:=Color("eaf6eb")
const DIM:=Color("aec9c4")
const JADE:=Color("83f1cc")
const RED:=Color("ffab90")
const SIZE:=Vector2(1136,636)
var open:=false
var picks:Array=[]
var side:=0
var slot:=0
var group:=0
var notice:=""
var buttons:Array[Dictionary]=[]
var hover:=""
var origin:Vector2

func show(duel:DuelRules) -> void:
	open=true
	picks=[duel.fighters[0].slots.duplicate(),duel.fighters[1].slots.duplicate()]
	side=0
	slot=0
	group=0
	notice=""
	hover=""

func _select(id:String) -> void:
	var row:Array=picks[side]
	if id!="" and id in row: row[row.find(id)]=row[slot]
	row[slot]=id
	slot=(slot+1)%GuBar.WIDTH
	notice=""

func _import(game:Node) -> void:
	var row:=DuelGu.row([])
	for j in GuBar.WIDTH:
		var gu:GuVirtual=game.equipped_gu(j)
		if gu!=null and gu.rank<=game.player.rank and gu.template_id in DuelGu.book and gu.template_id not in row:
			row[j]=gu.template_id
	picks[0]=row
	side=0
	slot=0
	notice="已读取可用的战斗蛊，空位可点选补齐。"

func input(event:InputEvent,game:Node,duel:DuelRules) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: open=false
			KEY_ENTER,KEY_KP_ENTER,KEY_G: _confirm(duel)
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9: slot=event.keycode-KEY_1
			KEY_Q: _import(game)
		return
	if not event is InputEventMouse: return
	var point:Vector2=event.position-origin
	hover=""
	for b in buttons:
		if not b.rect.has_point(point): continue
		if b.kind=="gu": hover=b.value
		elif b.kind=="slot": hover=picks[int(b.value/float(GuBar.WIDTH))][b.value%GuBar.WIDTH]
		if not event is InputEventMouseButton or event.button_index!=MOUSE_BUTTON_LEFT or not event.pressed: return
		notice=""
		match b.kind:
			"slot":
				side=int(b.value/float(GuBar.WIDTH))
				slot=b.value%GuBar.WIDTH
			"set": picks[side]=DuelGu.row(DuelGu.SETS[b.value])
			"gu": _select(b.value)
			"group": group=b.value
			"load": _import(game)
			"confirm": _confirm(duel)
			"cancel": open=false
			"clear": _select("")
		return

func _confirm(duel:DuelRules) -> void:
	for i in 2:
		if "little_light" in picks[i] and "moon_blade" not in picks[i]:
			notice=("我方" if i==0 else "陪练")+"的小光蛊需要搭配月光蛊。"
			return
	for i in 2:
		if not duel.equip(i,picks[i]): return
	open=false

func _label(c:Control,x:float,y:float,w:float,value:String,px:int,col:Color,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	c.draw_string(c.get_theme_default_font(),Vector2(x,y),value,align,w,px,col)

func _button(c:Control,r:Rect2,kind:String,value:Variant,title:String,active:=false,id:="",tint:=GOLD) -> void:
	buttons.append({"rect":r,"kind":kind,"value":value})
	var hot:=r.has_point(c.get_local_mouse_position()-origin)
	c.draw_rect(r,Color(tint,0.19 if active else (0.13 if hot else 0.045)))
	c.draw_rect(r,Color(tint,0.92 if active or hot else 0.23),false,2 if active else 1)
	var color:=tint if active or hot else INK
	if kind=="slot":
		if id!="": c.draw_texture_rect(GuArt.texture(id),GuArt.fitted_rect(id,Rect2(r.position+Vector2(12,3),Vector2(39,41))),false)
		_label(c,r.position.x+3,r.position.y+17,14,title,15,color)
		return
	if id!="":
		var box:=Rect2(r.position+Vector2(3,2),Vector2.ONE*(r.size.y-4))
		c.draw_texture_rect(GuArt.texture(id),GuArt.fitted_rect(id,box),false)
		_label(c,r.position.x+r.size.y+3,r.get_center().y+6,r.size.x-r.size.y-5,title,16,color)
	else:
		_label(c,r.position.x,r.get_center().y+6,r.size.x,title,16,color,HORIZONTAL_ALIGNMENT_CENTER)

func draw(c:Control) -> void:
	buttons.clear()
	origin=(c.size-SIZE)*0.5
	c.draw_rect(Rect2(Vector2.ZERO,c.size),Color("020c12ce"))
	c.draw_set_transform(origin)
	c.draw_rect(Rect2(Vector2.ZERO,SIZE),Color("0a2024"))
	c.draw_rect(Rect2(Vector2.ZERO,SIZE),Color("d7b479"),false,2)
	_label(c,26,38,220,"演武场  ·  配蛊",24,GOLD)
	_label(c,246,36,670,"点选任一方的槽位，再选单蛊或整套。仅本场试用，不消耗携带蛊。",16,DIM)
	_button(c,Rect2(934,12,176,36),"load",0,"Q   读取我的首页")
	for i in 2:
		var x:=26+i*558
		var tint:=JADE if i==0 else RED
		_label(c,x,77,72,"我方" if i==0 else "陪练",18,tint)
		var chain:=DuelGu.combo(picks[i],picks[i][slot] if side==i else "")
		if chain=="": chain=DuelGu.combo(picks[i])
		_label(c,x+66,77,460,chain if chain!="" else "自由组合",15,GOLD if chain!="" else DIM)
		for j in GuBar.WIDTH:
			var id:String=picks[i][j]
			_button(c,Rect2(x+j*59,89,54,48),"slot",GuBar.WIDTH*i+j,str(j+1),i==side and j==slot,id,tint)
	_label(c,26,171,1080,"三蛊预设  ·  替换整排   /   "+("我方" if side==0 else "陪练"),16,JADE if side==0 else RED)
	var index:=0
	for title in DuelGu.SETS:
		_button(c,Rect2(26+index*109,182,102,34),"set",title,title,picks[side]==DuelGu.row(DuelGu.SETS[title]))
		index+=1
	for j in 4: _button(c,Rect2(26+j*112,234,104,35),"group",j,DuelGu.GROUPS[j],group==j,"",JADE)
	_label(c,500,258,465,"悬停看效果与克制   ·   同一蛊再选可调换位置",15,DIM)
	_button(c,Rect2(988,234,122,35),"clear",0,"清空此槽")
	index=0
	for id in DuelGu.book:
		if DuelGu.book[id].group!=group: continue
		var equipped:bool=id in picks[side]
		var title:=DuelGu.name_of(id)
		if equipped: title+="  %d"%(1+picks[side].find(id))
		if id in DuelGu.SHOTS: title+="    "+GuClash.LABEL[GuClash.school(id)]
		_button(c,Rect2(26+index%5*218,279+int(index/5.0)*47,211,42),"gu",id,title,equipped,id,JADE if side==0 else RED)
		index+=1
	c.draw_line(Vector2(26,516),Vector2(1110,516),Color("4e6d68"),1)
	var shown:String=hover if hover!="" else picks[side][slot]
	var comparison:=""
	if shown!="":
		var item:Dictionary=DuelGu.book[shown]
		var desc:="%s    %d 真元   %d 体力   ·   起手 %.2f 秒   冷却 %.1f 秒     %s"%[DuelGu.name_of(shown),item.price,item.cost,item.wind/60.0,item.cd/60.0,item.detail]
		if item.duration>0: desc+=" %.1f 秒"%(item.duration/60.0)
		_label(c,26,548,1085,desc,17,INK)
		if item.shot:
			var school:=GuClash.school(shown)
			var wins:=PackedStringArray()
			var losses:=PackedStringArray()
			for other in picks[1-side]:
				if other not in DuelGu.SHOTS: continue
				var result:=GuClash.outcome(school,GuClash.force(shown,false),GuClash.school(other),GuClash.force(other,false))
				if result>0: wins.append(DuelGu.name_of(other))
				elif result<0: losses.append(DuelGu.name_of(other))
			if not wins.is_empty(): comparison+="可破  "+"、".join(wins.slice(0,2))+"    "
			if not losses.is_empty(): comparison+="当心  "+"、".join(losses.slice(0,2))
			if comparison!="": comparison="对方单蛊    "+comparison
			var beats:=PackedStringArray()
			var weak:=PackedStringArray()
			for other in GuClash.BEATS:
				if GuClash.edge(school,other)>0: beats.append(GuClash.LABEL[other])
				if GuClash.edge(school,other)<0: weak.append(GuClash.LABEL[other])
			_label(c,26,578,744,"%s系对波    克制 %s    受制于 %s    ·    同势相消，胜者剩半伤"%[GuClash.LABEL[school],"、".join(beats),"、".join(weak)],16,GOLD)
		else:
			_label(c,26,578,744,"同类护体互斥。架招可以挡下弹道附带的异常状态。",16,GOLD)
	var note:="双方各 60 真元，开战后锁定配蛊。合催需在 3 秒内完成，湿身冻足需命中。"
	if comparison!="": note=comparison
	_label(c,26,609,744,notice if notice!="" else note,15,RED if notice!="" else DIM)
	_button(c,Rect2(800,571,128,44),"cancel",0,"Esc   放弃")
	_button(c,Rect2(941,571,169,44),"confirm",0,"确认配蛊   ↵",true,"",JADE)
	c.draw_set_transform(Vector2.ZERO)
