class_name Inventory
extends Node

## 背包系统 - 管理食物、材料、道具
## 整合所有食物类型

signal item_added(item_id: String, amount: int)
signal item_removed(item_id: String, amount: int)
signal item_used(item_id: String)

const MAX_STACK := 99
const SELL_PRICES := {"timber":1,"rubble":1,"rabbit_meat":1,"rabbit_skin":1,"deer_meat":2,"deer_horn":2,"wolf_meat":2,"wolf_fang":2,"bear_meat":3,"bear_gall":4,"boar_meat":2,"boar_tusk":3,"fox_pelt":3,"pheasant_meat":1,"pheasant_feather":1,"green_wolf_fur":5,"iron_back":6}

const ITEM_INFO := {
	"tide_eyes":{"name":"山道狼眼","desc":"一对狼眼。来自东南山口的狼潮，在古月寨战功榜前按 E 交验。"},
	"boar_meat":{"name":"野猪肉","desc":"野猪猎获，可出售。零散猎获不等于豕蛊供养所需的一整头成年猪份。"},
	"boar_tusk":{"name":"野猪獠牙","desc":"野猪猎获，可出售。"},
	"fox_pelt":{"name":"赤狐皮","desc":"赤狐猎获，可出售。"},
	"pheasant_meat":{"name":"雉肉","desc":"山雉猎获，可出售；烹饪尚未开放。"},
	"pheasant_feather":{"name":"雉羽","desc":"山雉猎获，可出售。"},
	"green_wolf_fur":{"name":"青狼妖毛皮","desc":"青狼妖猎获，可出售；不会增加修为。"},
	"iron_back":{"name":"铁背硬皮","desc":"铁背妖熊猎获，可出售；不能当作护身蛊。"},
	"bandage": {"name":"绷带","desc":"包扎身体页选中的伤口，止血并恢复少量耐久。不能修复毁损部位。"},
	"timber": {"name":"木料","desc":"拆解木制物件或野外采集取得。靠近受损建筑、家具按 F 修缮，也可出售或交付委托。"},
	"rubble": {"name":"碎石","desc":"破坏岩石、墙体或野外采集取得。靠近受损建筑按 F 修缮，也可出售或交付委托。"},
	"rabbit_meat": {"name":"兔肉","desc":"狩猎所得。不是当前已接入蛊虫的食物；烹饪尚未开放。"},
	"deer_meat": {"name":"鹿肉","desc":"狩猎所得。不是当前已接入蛊虫的食物；烹饪尚未开放。"},
	"wolf_meat": {"name":"狼肉","desc":"狩猎所得。不是当前已接入蛊虫的食物；烹饪尚未开放。"},
	"bear_meat": {"name":"熊肉","desc":"狩猎所得。不是当前已接入蛊虫的食物；烹饪尚未开放。"},
	"rabbit_skin": {"name":"兔皮","desc":"狩猎所得的兽皮。"},
	"deer_horn": {"name":"鹿角","desc":"狩猎所得的鹿角。"},
	"wolf_fang": {"name":"狼牙","desc":"狩猎所得的兽牙。"},
	"bear_gall": {"name":"熊胆","desc":"狩猎所得；目前不能直接用于治疗。"},
}


var items := {}  # item_id -> amount

static func ordinary_item(id: String) -> bool:
	return ITEM_INFO.has(id) or FoodSystem.GRAINS.has(id)

func room_for(item_id: String) -> int:
	return maxi(0,MAX_STACK*10-get_item_count(item_id))

func add_item(item_id: String, amount: int = 1) -> bool:
	var accepted:=mini(amount,room_for(item_id))
	if accepted<=0: return false
	items[item_id]=get_item_count(item_id)+accepted
	item_added.emit(item_id,accepted)
	return accepted==amount

func remove_item(item_id: String, amount: int = 1) -> bool:
	if amount<=0 or not has_item(item_id, amount):
		return false

	items[item_id] -= amount
	if items[item_id] <= 0:
		items.erase(item_id)

	item_removed.emit(item_id, amount)
	return true

func has_item(item_id: String, amount: int = 1) -> bool:
	return items.get(item_id, 0) >= amount

func get_item_count(item_id: String) -> int:
	return items.get(item_id, 0)

func get_all_food_items() -> Array:
	var food_items = []

	for item_id in items:
		if is_food(item_id):
			food_items.append({
				"id": item_id,
				"amount": items[item_id]
			})

	return food_items

func is_food(item_id: String) -> bool:
	return FoodSystem.GRAINS.has(item_id)

func use_item(item_id: String, target: String = "") -> bool:
	if not has_item(item_id):
		return false

	if is_food(item_id) and target != "":
		# 喂食蛊虫
		var food_system = get_node_or_null("/root/Food")
		if food_system and food_system.feed_gu(target, item_id):
			remove_item(item_id, 1)
			item_used.emit(item_id)
			return true

	return false

func feed_and_save(game: Node, item_id: String, target_id: String) -> Dictionary:
	var rejected:={"ok":false,"save_failed":false}
	var food:FoodSystem=get_node_or_null("/root/Food")
	if game==null or food==null or food.hunger_system==null: return rejected
	var hunger:=food.hunger_system
	var data:HungerSystem.GuHungerData=hunger.gu_data.get(target_id)
	if data==null: return rejected
	var old_items:=items.duplicate()
	var old_hunger:=data.current_hunger
	var old_starving:=data.starving_seconds
	# use_item 同步发出四个信号。暂缓通知，避免最后一份被移除时界面提前丢失选择。
	var inv_blocked:=is_blocking_signals()
	var food_blocked:=food.is_blocking_signals()
	var hunger_blocked:=hunger.is_blocking_signals()
	set_block_signals(true)
	food.set_block_signals(true)
	hunger.set_block_signals(true)
	var fed:=use_item(item_id,target_id)
	hunger.set_block_signals(hunger_blocked)
	food.set_block_signals(food_blocked)
	set_block_signals(inv_blocked)
	if not fed: return rejected
	if not game.save_game():
		# 原位恢复字典及其插入顺序，保留其他蛊虫、口粮登记和所有现有引用。
		items.clear()
		items.merge(old_items)
		data.current_hunger=old_hunger
		data.starving_seconds=old_starving
		return {"ok":false,"save_failed":true}
	# 与 FoodSystem.feed_gu 一致，food_used 携带单份标称恢复量，即使实际饱腹已封顶。
	var gu:GuVirtual=get_node("/root/Gus").get_gu_by_id(target_id)
	var restore:=25.0 if item_id=="jade" and gu.template_id=="white_jade" else food.calculate_restore(item_id)
	hunger.gu_hunger_changed.emit(target_id,data.current_hunger)
	food.food_used.emit(item_id,target_id,restore)
	item_removed.emit(item_id,1)
	item_used.emit(item_id)
	return {"ok":true,"save_failed":false}

func save_data() -> Dictionary:
	return {"items": items}

func load_data(save_dict: Dictionary):
	items = save_dict.get("items", {})


func is_material(item_id: String) -> bool:
	return ITEM_INFO.has(item_id)


func get_item_name(item_id: String) -> String:
	if ITEM_INFO.has(item_id):
		return String(ITEM_INFO[item_id]["name"])
	var food := get_node_or_null("/root/Food")
	if food != null and is_food(item_id):
		return String(food.get_food_name(item_id))
	if GameData.GU.has(item_id):
		return String(GameData.GU[item_id]["name"])
	return item_id


func get_item_desc(item_id: String) -> String:
	if ITEM_INFO.has(item_id):
		return String(ITEM_INFO[item_id]["desc"])
	if is_food(item_id):
		return String(get_node("/root/Food").get_food_description(item_id))
	if GameData.GU.has(item_id):
		return "蛊虫"
	return ""
