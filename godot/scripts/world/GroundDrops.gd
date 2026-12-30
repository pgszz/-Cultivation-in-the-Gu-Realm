class_name GroundDrops
extends Node2D

## 每个场景按落点合堆。房间共用坐标，必须另外区分房屋 ID。
const REACH := 64.0
const MERGE_DISTANCE := 18.0
const CAMP_PACK := {"bandage":2,"bamboo_wine":1}
const BASE_HARVEST := 3
# 自由探索补给。首次载入旧角色或创建角色时放置一次，与营地、采集冷却无关。
const TRAIL_ITEMS := {
	"river_ford":{"timber":2}, "high_ridge":{"bandage":1},
	"cedar_pool":{"moon_petals":3}, "east_watch":{"rubble":2},
	"upper_ford":{"timber":2}, "cloud_pass":{"bandage":1},
	"cloud_bridge":{"bamboo_wine":1}, "south_islet":{"moon_petals":3},
	"white_stream":{"rubble":2}, "eagle_pass":{"bandage":1},
	"long_bridge":{"timber":2}, "south_watch":{"bamboo_wine":1},
}

var game: Node
var inv: Inventory
var areas := {}

func setup(main: Node) -> void:
	game=main
	inv=game.get_node("/root/Inv")
	z_index=6
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	game.add_child(self)

func area_id() -> String:
	if game.shang_city.active: return "shang"
	if game.world.in_interior: return "house:"+game.current_house_id
	return "layer:%d"%game.world.layer

func piles() -> Dictionary:
	return areas.get(area_id(),{})

func nearby() -> Array[Vector2]:
	var result:Array[Vector2]=[]
	var origin:Vector2=game.player.position
	for pos:Vector2 in piles():
		if origin.distance_squared_to(pos)>REACH*REACH or not game.fog.can_see(pos): continue
		if game.world.conversation_clear(origin,pos): result.append(pos)
	return result

func place(pos: Vector2, items: Dictionary, destination: String = "") -> void:
	if items.is_empty(): return
	var area:=area_id() if destination.is_empty() else destination
	if not areas.has(area): areas[area]={}
	var local:Dictionary=areas[area]
	for other:Vector2 in local:
		if area==area_id() and pos.distance_to(other)<=MERGE_DISTANCE and game.world.conversation_clear(pos,other):
			pos=other
			break
	if not local.has(pos): local[pos]={}
	for id in items:
		local[pos][id]=int(local[pos].get(id,0))+int(items[id])

# 从给定物品中分出能装下的份数，原字典只留余量。预览传入合计副本，不动背包和地面。
func _split_for_bag(source: Dictionary) -> Dictionary:
	var fits:={}
	for id in source.keys():
		var count:=mini(int(source[id]),inv.room_for(id))
		if count<=0: continue
		fits[id]=count
		source[id]-=count
		if source[id]==0: source.erase(id)
	return fits

func _transfer(source: Dictionary, taken: Dictionary) -> void:
	var fits:=_split_for_bag(source)
	for id in fits:
		inv.add_item(id,fits[id])
		taken[id]=int(taken.get(id,0))+int(fits[id])

func collect_field(items: Dictionary, quiet: bool = false) -> String:
	var left:=items.duplicate()
	var taken:={}
	_transfer(left,taken)
	var message:="已收取%s。"%game.materials_text(taken) if not quiet and not taken.is_empty() else ""
	if not left.is_empty():
		place(game.player.position,left)
		message+="已达同类携带上限，%s留在脚边。"%_summary(left,2)
	return message

func _commit(old_bag: Dictionary, old_piles: Dictionary) -> bool:
	if game.save_game(): return true
	inv.items=old_bag
	if old_piles.is_empty(): areas.erase(area_id())
	else: areas[area_id()]=old_piles
	game.inventory_ui.refresh_inventory()
	game._action_message("保存失败，背包和地面物品已恢复。")
	return false

# 调用方先登记踏查与领取状态，一次存档同时写入背包和满包时的地面余量。
func save_field_collection(items: Dictionary) -> Dictionary:
	if items.is_empty(): return {"ok":game.save_game(),"receipt":""}
	var old_bag:=inv.items.duplicate()
	var old_piles:=piles().duplicate(true)
	var receipt:=collect_field(items)
	var saved:=_commit(old_bag,old_piles)
	return {"ok":saved,"receipt":receipt if saved else ""}

func put_down(id: String, count: int) -> bool:
	if not game.running or game.player.dead or game.player.body.unconscious or game.shang_city.bout:
		game._action_message("当前无法放下物品。")
		return false
	if not Inventory.ordinary_item(id) or count<=0 or not inv.has_item(id,count):
		game._action_message("请选择持有的普通物品。")
		return false
	var old_bag:=inv.items.duplicate()
	var old_piles:=piles().duplicate(true)
	inv.remove_item(id,count)
	place(game.player.position,{id:count})
	if not _commit(old_bag,old_piles): return false
	game._action_message("已放下%s ×%d，关闭背包后按 G 拾回。"%[inv.get_item_name(id),count])
	return true

func pick_up() -> bool:
	if not game._can_act() or game.shang_city.bout: return false
	var positions:=nearby()
	if positions.is_empty():
		game._action_message("附近没有够得着的物品。")
		return false
	var old_bag:=inv.items.duplicate()
	var local:=piles()
	var old_piles:=local.duplicate(true)
	var taken:={}
	var remaining:=false
	for pos in positions:
		_transfer(local[pos],taken)
		if local[pos].is_empty(): local.erase(pos)
		else: remaining=true
	if taken.is_empty():
		game._action_message("这些物品已达携带上限，仍留在原地。")
		return false
	if not _commit(old_bag,old_piles): return false
	game._action_message("拾取了%s。"%_summary(taken,2)+("余量留在原地。" if remaining else ""))
	game.combat.collected(taken)
	return true

func save_data() -> Array:
	var rows:=[]
	for area in areas:
		for pos:Vector2 in areas[area]:
			rows.append({"area":area,"x":pos.x,"y":pos.y,"items":areas[area][pos].duplicate()})
	return rows

func _bounds(area: String) -> Rect2:
	if area=="shang": return Rect2(ShangCityData.ORIGIN,ShangCityData.SIZE)
	if area in ["layer:0","layer:1","layer:2"]:
		return TerrainLayers.bounds(int(area.right(1)))
	for house in World.HOUSE_DATA:
		if area=="house:"+house.id: return Rect2(HouseInterior.ORIGIN+HouseInterior.BOUNDS.position,HouseInterior.BOUNDS.size).grow(24)
	return Rect2()

func load_data(rows: Variant, source_width:int=GameData.MAP_W) -> void:
	areas.clear()
	if rows==null:
		areas["layer:0"]={}
		for site in World.EXPLORATION_SITES:
			if TRAIL_ITEMS.has(site.id):
				var pos:=TerrainLayers.center(site.pos)+Vector2(32,16)
				areas["layer:0"][pos]=TRAIL_ITEMS[site.id].duplicate()
		return
	if not rows is Array: return
	for row in rows:
		if not row is Dictionary or not row.get("area") is String or not row.get("items") is Dictionary: continue
		if typeof(row.get("x")) not in [TYPE_INT,TYPE_FLOAT] or typeof(row.get("y")) not in [TYPE_INT,TYPE_FLOAT]: continue
		var pos:=Vector2(row.x,row.y)
		if row.area.begins_with("house:"): pos.x+=HouseInterior.migration_offset(source_width)
		if not pos.is_finite() or not _bounds(row.area).has_point(pos): continue
		var items:={}
		for id in row.items:
			if not id is String or not Inventory.ordinary_item(id): continue
			var n:Variant=row.items[id]
			if typeof(n) in [TYPE_INT,TYPE_FLOAT] and n>=1 and n<=2147483647 and int(n)==n: items[id]=int(n)
		if items.is_empty(): continue
		if not areas.has(row.area): areas[row.area]={}
		areas[row.area][pos]=items

func _summary(items: Dictionary, limit: int) -> String:
	# 两侧内容长短不一时，先收起多品类清单，保留单一物品的名称。
	if limit==1 and items.size()>1: limit=0
	var names:=PackedStringArray()
	var count:=0
	for id in items:
		count+=int(items[id])
		if names.size()<limit:
			var label:=inv.get_item_name(id).get_slice("（",0)
			names.append("%s ×%d"%[label,items[id]])
	if names.size()==items.size(): return "、".join(names)
	var totals:="%d种共%d份"%[items.size(),count]
	return totals if names.is_empty() else "、".join(names)+" 等"+totals

func hint() -> String:
	if game.shang_city.bout or game.player.body.unconscious or game.player.impact.active: return ""
	var left:={}
	var local:=piles()
	for pos in nearby():
		for id in local[pos]: left[id]=int(left.get(id,0))+int(local[pos][id])
	if left.is_empty(): return ""
	# 同一种物品的多个落点共用一次背包余量。
	var fits:=_split_for_bag(left)
	var limit:=3 if left.is_empty() or fits.is_empty() else 2
	var line:=""
	# HUD 居中提示两侧另有日志和快捷位，给 392 像素面板留出 36 像素边距。
	while limit>=0:
		if fits.is_empty():
			line="已达携带上限  ·  %s  ·  I 整理背包"%_summary(left,limit)
		elif left.is_empty():
			line="G  全部拾取  ·  "+_summary(fits,limit)
		else:
			line="G  拾取部分  ·  %s  ·  留下 %s"%[_summary(fits,limit),_summary(left,limit)]
		if ThemeDB.fallback_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=356: break
		limit-=1
	return line

func _process(_delta: float) -> void:
	visible=game.running and not game.player.dead
	if visible: queue_redraw()

func _draw() -> void:
	var local:=piles()
	for pos:Vector2 in local:
		if not game.fog.can_see(pos): continue
		var items:Dictionary=local[pos]
		var icon:Texture2D
		for id in items:
			icon=ItemArt.texture(id)
			if icon!=null: break
		# 保留落点和角色脚下的轮廓，没有插画的皮毛等用系绳包裹表示。
		var center:=pos+Vector2(0,7)
		draw_set_transform(center,0,Vector2(1,0.45))
		draw_circle(Vector2.ZERO,17,Color("14221ac0"))
		draw_arc(Vector2.ZERO,16,0,TAU,28,UIStyle.GOLD,1.8,true)
		draw_set_transform(Vector2.ZERO)
		if icon!=null:
			draw_texture_rect(icon,Rect2(center-Vector2(14,21),Vector2(28,28)),false)
		else:
			draw_circle(center-Vector2(0,5),10,Color("54341f"))
			draw_circle(center-Vector2(0,6),8,Color("b58650"))
			draw_line(center+Vector2(-7,-9),center+Vector2(7,-4),UIStyle.GOLD,2,true)
			draw_line(center+Vector2(-5,1),center+Vector2(5,-13),UIStyle.GOLD,2,true)
		var glint:=center+Vector2(10,-18)
		draw_line(glint-Vector2(0,5),glint+Vector2(0,5),UIStyle.GOLD,2,true)
		draw_line(glint-Vector2(3,0),glint+Vector2(3,0),Color.WHITE,1.5,true)
