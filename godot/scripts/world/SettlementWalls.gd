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
var towers:Array[StreetScenery]=[]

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
				var index:=GameData.surface_index(lane.x,lane.y)
				if world.map[index]==GameData.T_WATER: world.bridge_tiles[index]=true
				world.map[index]=GameData.T_DIRT
				world.road_tiles[index]=true
		for side in [-1,1]: towers.append(door+along*((half+1)*side))
	var bank:={"tiles":[],"towers":towers,"color":color,"west":a.x}
	for x in range(a.x,b.x+1):
		for y in [a.y,b.y]: _tile(world,bank,openings,Vector2i(x,y),false)
	for y in range(a.y+1,b.y):
		for x in [a.x,b.x]: _tile(world,bank,openings,Vector2i(x,y),true)
	_banks.append(bank)

func _tile(world:Node,bank:Dictionary,openings:Dictionary,q:Vector2i,vertical:bool) -> void:
	var index:=GameData.surface_index(q.x,q.y)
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

func mount(props:Node2D,nearby:ShaderMaterial) -> void:
	# 每寨只画一次矮墙。望楼单独按石脚排序，供日影、夜灯和近景淡出共用。
	towers.clear()
	for bank in _banks:
		var view:=Node2D.new()
		view.z_index=-2
		view.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		view.draw.connect(_draw_bank.bind(view,bank))
		props.add_child(view)
		for cell:Vector2i in bank.towers:
			if not cells.has(cell): continue
			var tower:=StreetScenery.new()
			tower.art=LandscapeArt.frame(LandscapeArt.FORT,0)
			tower.position=TerrainLayers.center(cell)+Vector2(0,16)
			tower.box=Rect2(-33,-97,66,97)
			tower.pennant=bank.color
			tower.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
			tower.material=nearby
			props.add_child(tower)
			towers.append(tower)
	_gate_view=Node2D.new()
	_gate_view.z_index=-1
	_gate_view.position=GATE
	_gate_view.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	_gate_view.draw.connect(_draw_gate)
	props.add_child(_gate_view)

func _draw_bank(view:Node2D,bank:Dictionary) -> void:
	var art:=LandscapeArt.FORT
	var slab:=LandscapeArt.frame(art,2).region
	var crown:=LandscapeArt.frame(LandscapeArt.CROSSING,0).region
	# 先合画地脚阴影，再连续提交同一张图集的墙片。花丛不再逐瓣提交。
	for cell:Vector2i in bank.tiles:
		var p:=TerrainLayers.center(cell)
		view.draw_rect(Rect2(p+Vector2(-15,-12),Vector2(35,34)),Color("172c2b6e"))
	for cell:Vector2i in bank.tiles:
		var p:=TerrainLayers.center(cell)
		var tone:=0.84+float(posmod(cell.x*7+cell.y*11,5))*0.028
		if cells[cell]:
			# 纵墙从上看见铺石甬道，雉堞朝外。只在豁口的断面露出垂直墙身。
			if not cells.has(cell+Vector2i.DOWN):
				view.draw_texture_rect_region(art,Rect2(p+Vector2(-15,-3),Vector2(30,19)),Rect2(slab.position+Vector2(5,36),Vector2(145,140)),Color("c4b8a6"))
		else:
			var half:=Rect2(slab.position+Vector2(5+143*posmod(cell.x,2),0),Vector2(143,179))
			view.draw_texture_rect_region(art,Rect2(p+Vector2(-16,-25),Vector2(32.4,41)),half,Color(tone,tone,tone))
	for cell:Vector2i in bank.tiles:
		if not cells[cell]: continue
		var p:=TerrainLayers.center(cell)
		var width:=-32. if cell.x==bank.west else 32.
		var from:=Rect2(crown.position+Vector2(0,2+138*posmod(cell.y,2)),Vector2(crown.size.x,138))
		view.draw_texture_rect_region(LandscapeArt.CROSSING,Rect2(p+Vector2(-16,-34),Vector2(width,32.4)),from,Color("dddeda"))
	for cell:Vector2i in bank.tiles:
		var v:=LandscapeArt.variety(cell)
		if v%5>1: continue
		var p:=TerrainLayers.center(cell)
		var width:=28.0+v%11
		var src:=Rect2(642,85,316,180) if v%3==0 else Rect2(324,86,309,176)
		view.draw_texture_rect_region(Understory.ATLAS,Rect2(p+Vector2(-width/2,-7),Vector2(width,23)),src,Color("b7c3a7"))

func _draw_gate() -> void:
	var v:=_gate_view
	var stakes:=LandscapeArt.frame(LandscapeArt.FORT,1)
	for side:int in [-1,1]:
		# 两段木栅守住通道两侧。耐久每少四分之一，靠路心的一截木桩倒下。
		var origin:=Vector2(-12 if side<0 else 18,-77 if side<0 else 68)
		for i in 4:
			var intact:=hp>MAX_HP*i/4.0
			var along:=Vector2(0.83,-side*0.59)
			var p:=origin+along*i*13.
			var base:=Rect2(0,-36,13.4,36)
			var slat:=Rect2(stakes.region.position+Vector2(i*72,0),Vector2(72,198))
			v.draw_set_transform_matrix(Transform2D(along,Vector2(-0.3,0.29),p))
			v.draw_texture_rect_region(stakes.atlas,base,slat,Color("0a140e58"))
			v.draw_set_transform_matrix(Transform2D(along,Vector2.DOWN if intact else Vector2(0.50,side*0.28),p))
			v.draw_texture_rect_region(stakes.atlas,base,slat,Color.WHITE if intact else Color("a18a6f"))
	v.draw_set_transform(Vector2.ZERO)
