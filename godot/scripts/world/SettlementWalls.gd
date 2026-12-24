class_name SettlementWalls
extends RefCounted

## 寨墙占整格。门洞始终供人通行，东门守具的耐久只结算狼群冲击。
const GATE := Vector2(912,1136)
const MAX_HP := 120.0
const REPAIR := 30.0
const COST := {"timber":1,"rubble":1}
const ID := "guyue_east_gate"
var hp := MAX_HP
var cells:Dictionary={}
var gates:Dictionary={} # 门洞中心格 → 墙体延伸方向
var _banks:Array[Dictionary]=[]
var _gate_view:Node2D

func build(world:Node) -> void:
	cells.clear()
	gates.clear()
	_banks.clear()
	_ring(world,Rect2i(5,15,24,29),[Vector2i(5,31),Vector2i(28,35),Vector2i(16,15),Vector2i(17,43),Vector2i(28,20)],Color("aac898"))
	for district in SettlementData.DISTRICTS:
		var base:=Vector2i(district.pos/GameData.TILE)
		var bai:bool=district.id=="bai"
		_ring(world,Rect2i(base+Vector2i(-18,-20),Vector2i(36,48)),[
			base+Vector2i(-18,7 if bai else 2),base+Vector2i(17,-14 if bai else -3),
			base+Vector2i(-5 if bai else -11,-20),base+Vector2i(0,27)],district.color)

func _ring(world:Node,rect:Rect2i,doors:Array,color:Color) -> void:
	var a:=rect.position
	var b:=rect.end-Vector2i.ONE
	var openings:Dictionary={}
	var towers:=[a,b,Vector2i(a.x,b.y),Vector2i(b.x,a.y)]
	for door:Vector2i in doors:
		var along:=Vector2i.DOWN if door.x in [a.x,b.x] else Vector2i.RIGHT
		gates[door]=along
		var normal:=Vector2i(along.y,along.x)
		var half:=2 if TerrainLayers.center(door)==GATE else 1
		for i in range(-half,half+1):
			var q:=door+along*i
			openings[q]=true
			# 两侧都留出进出步幅，山体生成也会避开这几格。
			for depth in range(-2,3):
				var lane:=q+normal*depth
				var index:=lane.y*GameData.MAP_W+lane.x
				if world.map[index]==GameData.T_WATER: world.bridge_tiles[index]=true
				world.map[index]=GameData.T_DIRT
				world.road_tiles[index]=true
		for side in [-1,1]: towers.append(door+along*((half+1)*side))
	var bank:={"tiles":[],"towers":towers,"color":color}
	for x in range(a.x,b.x+1):
		for y in [a.y,b.y]: _tile(world,bank,openings,Vector2i(x,y),false)
	for y in range(a.y+1,b.y):
		for x in [a.x,b.x]: _tile(world,bank,openings,Vector2i(x,y),true)
	_banks.append(bank)

func _tile(world:Node,bank:Dictionary,openings:Dictionary,q:Vector2i,vertical:bool) -> void:
	var index:=q.y*GameData.MAP_W+q.x
	# 旧商路、栖息地支路、地穴入口各自保留豁口。
	if openings.has(q) or world.road_tiles.has(index): return
	cells[q]=vertical
	bank.tiles.append(q)
	world.map[index]=GameData.T_DIRT

func blocks(pos:Vector2,radius:float) -> bool:
	if radius<=0: return cells.has(TerrainLayers.cell_at(pos))
	var lo:=TerrainLayers.cell_at(pos-Vector2.ONE*radius)
	var hi:=TerrainLayers.cell_at(pos+Vector2.ONE*radius)
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			if cells.has(Vector2i(x,y)): return true
	return false

func draw_gate_marks(canvas:Control,fog:FogOfWar,frame:Rect2,region:Rect2) -> void:
	# 两柱间的空隙指示穿墙方向，未到访的格子不画标记。
	var units:=frame.size/region.size
	var separation:=clampf(units.x,3.5,11)
	var half:=clampf(units.x*0.26,1.25,3.0)
	for cell:Vector2i in gates:
		var q:=Vector2(cell)+Vector2.ONE*0.5
		if not region.has_point(q) or not fog.discovered_on(TerrainLayers.center(cell),0): continue
		var center:=frame.position+(q-region.position)*units
		if not frame.grow(-separation-half-1).has_point(center): continue
		for side in [-1,1]:
			var point:=center+Vector2(gates[cell])*separation*float(side)
			var column:=Rect2(point-Vector2.ONE*half,Vector2.ONE*half*2)
			canvas.draw_rect(column.grow(1),Color("192d27"))
			canvas.draw_rect(column,Color("ffdf90"))

static func valid(data:Variant) -> bool:
	if not data is Dictionary: return false
	if data.is_empty(): return true
	return typeof(data.get("hp")) in [TYPE_INT,TYPE_FLOAT] and is_finite(data.hp) and data.hp>=0 and data.hp<=MAX_HP

func save_data() -> Dictionary:
	return {"hp":hp}

func restore(data:Dictionary) -> void:
	hp=float(data.get("hp",MAX_HP)) if valid(data) else MAX_HP
	if is_instance_valid(_gate_view): _gate_view.queue_redraw()

func hit_gate(amount:float) -> float:
	if not is_finite(amount) or amount<=0: return 0.0
	var dealt:=minf(amount,hp)
	hp-=dealt
	if is_instance_valid(_gate_view): _gate_view.queue_redraw()
	return dealt

func within_reach(game:Node) -> bool:
	return game.world.on_surface() and game.player.position.distance_to(GATE)<=DestructionSystem.REACH and game.world.conversation_clear(game.player.position,GATE)

func unavailable(game:Node) -> String:
	if not game.running or game.player.dead or game.player.body.unconscious: return "当前无法修缮。"
	if not within_reach(game): return "请靠近古月寨东门。"
	if hp>=MAX_HP: return "东门完好，无需修缮。"
	var inv:Inventory=game.get_node("/root/Inv")
	for item in COST:
		if not inv.has_item(item,COST[item]): return "材料不足，需要"+game.materials_text(COST)+"。"
	return ""

func repair(game:Node) -> bool:
	var reason:=unavailable(game)
	if reason!="":
		game._action_message(reason)
		return false
	var inv:Inventory=game.get_node("/root/Inv")
	var tide:WolfTide=game.timeline.tide
	var previous:int=tide.repairs
	var before:=hp
	var stock:=inv.items.duplicate()
	for item in COST: inv.remove_item(item,COST[item])
	hp=minf(MAX_HP,hp+REPAIR)
	tide.credit_repair(hp-before)
	if not game.save_game():
		inv.items=stock
		hp=before
		tide.repairs=previous
		game._action_message("修缮未能保存，材料已退回。"+game.character_saves.last_error)
		return false
	if is_instance_valid(_gate_view): _gate_view.queue_redraw()
	game.fx.ring(GATE.x,GATE.y,UIStyle.JADE,12,48,0.5)
	game._action_message("古月东门修复 %.0f 点，消耗%s。"%[hp-before,game.materials_text(COST)])
	return true

func show_menu(game:Node) -> void:
	var ui:VillageUI=game.village_ui
	var inv:Inventory=game.get_node("/root/Inv")
	ui._prepare("destruction")
	ui.title.text="古月寨 · 东门"
	ui.description.text="守门木栅　%.0f / %.0f\n野狼冲到门前会撞击木栅。耐久耗尽，后续野狼可闯入寨中。门洞供行人往来。"%[hp,MAX_HP]
	ui.actions.add_child(UIStyle.meter(hp,MAX_HP,UIStyle.RED if hp<MAX_HP*0.3 else UIStyle.JADE))
	ui.actions.add_child(UIStyle.label("行囊　木料 %d / 碎石 %d"%[inv.get_item_count("timber"),inv.get_item_count("rubble")],15,UIStyle.INK))
	var reason:=unavailable(game)
	ui.repair_button=UIStyle.button("修补 %.0f 点 · "%minf(REPAIR,MAX_HP-hp)+game.materials_text(COST) if hp<MAX_HP else "木栅完好",func():
		game.repair_world_object(ID)
		var result:String=game.last_action_message
		show_menu(game)
		ui.message.text=result
	)
	ui.repair_button.disabled=reason!=""
	ui.repair_button.tooltip_text=reason
	ui.actions.add_child(ui.repair_button)
	if reason!="": ui.actions.add_child(UIStyle.label(reason,14,UIStyle.GOLD))
	ui.actions.add_child(UIStyle.button("检查附近其他地物",func(): ui.show_destruction()))

func mount(props:Node2D) -> void:
	# 每寨只生成一份静态绘制指令。东门受击仅刷新守具。
	for bank in _banks:
		var view:=Node2D.new()
		view.z_index=-2
		view.draw.connect(_draw_bank.bind(view,bank))
		props.add_child(view)
	_gate_view=Node2D.new()
	_gate_view.z_index=-1
	_gate_view.position=GATE
	_gate_view.draw.connect(_draw_gate)
	props.add_child(_gate_view)

func _draw_bank(view:Node2D,bank:Dictionary) -> void:
	# 共用寨屋图集里的石脚、青瓦和木梁，静态裁片不需生成新贴图。
	var art:=PaintedArt.BUILDINGS
	for cell:Vector2i in bank.tiles:
		var p:=TerrainLayers.center(cell)
		var tone:=0.67+float((cell.x*7+cell.y*11)%5)*0.034
		view.draw_rect(Rect2(p+Vector2(-15,-12),Vector2(35,34)),Color("172c2b6e"))
		var stone:=Rect2(435+(cell.x+cell.y)%3*6,589,55,49)
		view.draw_texture_rect_region(art,Rect2(p+Vector2(-16,-19),Vector2(32,35)),stone,Color(tone,tone,tone))
		if cells[cell]:
			view.draw_texture_rect_region(art,Rect2(p+Vector2(-14,-16),Vector2(23,32)),Rect2(522,420,66,44),Color("c7c7b9"))
		else:
			view.draw_texture_rect_region(art,Rect2(p+Vector2(-16,-22),Vector2(32,13)),Rect2(522,430,76,46))
		var merlon:=Vector2(7,-13) if cells[cell] else Vector2(-14,-30)
		view.draw_texture_rect_region(art,Rect2(p+merlon,Vector2(12,15)),Rect2(789,608,30,34))
		if (cell.x*7+cell.y*13)%5 in [0,2]:
			view.draw_texture_rect_region(art,Rect2(p+Vector2(-15,-10),Vector2(28,30)),Rect2(404,582,36,64))
			for i in 4:
				var bud:=p+Vector2(i*3-8,8+sin(i+cell.x)*5)
				view.draw_circle(bud,1.9,Color("9b4354"),true,-1,true)
				view.draw_circle(bud+Vector2(-0.4,-1),1.1,Color("e6b382"),true,-1,true)
	for cell:Vector2i in bank.towers:
		if cells.has(cell): _tower(view,TerrainLayers.center(cell),bank.color)

func _tower(view:Node2D,p:Vector2,cloth:Color) -> void:
	var art:=PaintedArt.BUILDINGS
	view.draw_texture_rect_region(art,Rect2(p+Vector2(-24,-14),Vector2(48,33)),Rect2(423,585,86,60),Color("d2cdc3"))
	view.draw_texture_rect_region(art,Rect2(p+Vector2(-21,-52),Vector2(42,49)),Rect2(1198,146,94,137))
	view.draw_texture_rect_region(art,Rect2(p+Vector2(-36,-75),Vector2(72,36)),Rect2(1157,18,377,140))
	view.draw_line(p+Vector2(0,-69),p+Vector2(0,-102),Color("513929"),3)
	view.draw_line(p+Vector2(-1,-71),p+Vector2(-1,-101),Color("a68660"),1)
	view.draw_colored_polygon(PackedVector2Array([p+Vector2(1,-101),p+Vector2(22,-98),p+Vector2(16,-91),p+Vector2(22,-85),p+Vector2(1,-87)]),cloth.darkened(0.2))
	view.draw_line(p+Vector2(2,-100),p+Vector2(19,-98),Color("e9cb89"),1.5,true)

func _draw_gate() -> void:
	var v:=_gate_view
	var color:=UIStyle.RED if hp<MAX_HP*0.3 else UIStyle.JADE
	for side in [-1,1]:
		for i in 4:
			var p:=Vector2(0,side*(76-i*9))
			var intact:=hp>MAX_HP*i/4.0
			v.draw_line(p-Vector2(9,0),p+Vector2(9,-17 if intact else 4),Color("4b3729"),7)
			v.draw_line(p-Vector2(9,0),p+Vector2(9,-17 if intact else 4),Color("b0895d"),3)
	v.draw_rect(Rect2(-58,-51,116,29),Color("192b28ec"))
	v.draw_string(ThemeDB.fallback_font,Vector2(-58,-33),"东门 · F 修缮",HORIZONTAL_ALIGNMENT_CENTER,116,14,UIStyle.GOLD)
	v.draw_rect(Rect2(-53,-29,106,4),Color("665042"))
	v.draw_rect(Rect2(-53,-29,106*hp/MAX_HP,4),color)
