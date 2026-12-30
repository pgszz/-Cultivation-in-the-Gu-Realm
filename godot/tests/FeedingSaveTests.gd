extends SceneTree

# 在 check_game.py 的隔离窗口副本内运行 --script res://tests/FeedingSaveTests.gd。
var test:=CanonTests.new()
var game:Node
var inv:Inventory
var hunger:HungerSystem
var food:FoodSystem
var gus:GuManager
var bag:InventoryUI
var aperture:ApertureUI
var events:Array=[]
var save_path:=""
var disk_at_signal:=""

func _initialize() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Gudao-QA-"):
		push_error("Feeding tests require an isolated character directory")
		quit(1)
		return
	_run.call_deferred()

func _run() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await game.wait_for_world()
	game.set_process(false)
	test.game=game
	var id:String=game.character_saves.create_character("供养"+Crypto.new().generate_random_bytes(4).hex_encode())
	game.start_game(id)
	if id.is_empty() or not game.running or game.character_id!=id:
		push_error("Cannot create isolated feeding character")
		quit(1)
		return
	print("FEEDINGSAVETEST ",root.size," ",OS.get_user_data_dir())
	CanonTests.prepare_cultivator(game)
	save_path=game.character_saves.path_for(id)
	inv=root.get_node("Inv")
	hunger=root.get_node("Hunger")
	food=root.get_node("Food")
	gus=root.get_node("Gus")
	bag=game.inventory_ui
	aperture=game.aperture_ui
	for template in ["moon_blade","moon_blade","white_jade","jade_skin"]:
		game.player.owned.append(template)
		gus.add_gu(template)
	game.player.vital_gu_id=gus.owned_gus[0].id
	game.player.skill_slots[0]=game.player.vital_gu_id
	gus.owned_gus[1].location="bag"
	hunger.gu_hunger_changed.connect(_hunger_changed)
	food.food_used.connect(func(item,target,amount): events.append(["food",item,target,amount]))
	inv.item_removed.connect(func(item,count): events.append(["remove",item,count]))
	inv.item_used.connect(func(item): events.append(["use",item]))
	inv.item_added.connect(func(item,count): events.append(["add",item,count]))
	_check_api()
	await _check_page(true)
	await _check_page(false)
	print("FEEDINGSAVETEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	quit(0 if test.failures.is_empty() else 1)

func _hunger_changed(id:String,value:float) -> void:
	disk_at_signal=FileAccess.get_sha256(save_path)
	events.append(["hunger",id,value])

func _check_api() -> void:
	var target:=gus.owned_gus[2]
	var data:HungerSystem.GuHungerData=hunger.gu_data[target.id]
	var old_count:=3
	inv.items={"bandage":2,"jade":old_count,"moon_petals":4}
	data.current_hunger=88.125
	test.expect(game.save_game(),"baseline for stack and rejection")
	var digest:=FileAccess.get_sha256(save_path)
	var rejected:={"ok":false,"save_failed":false}
	test.expect(inv.feed_and_save(game,"moon_petals",target.id)==rejected,"wrong diet")
	test.expect(inv.feed_and_save(game,"jade","unknown")==rejected,"missing registration")
	test.expect(inv.feed_and_save(game,"jade",gus.owned_gus[3].id)==rejected,"full target")
	target.dead=true
	test.expect(inv.feed_and_save(game,"jade",target.id)==rejected,"dead instance")
	target.dead=false
	test.expect(events.is_empty() and data.current_hunger==88.125 and inv.items.jade==old_count and inv.items.moon_petals==4 and FileAccess.get_sha256(save_path)==digest,"no rejected feed emits, spends or saves")
	food.set_block_signals(true)
	var blocked:=_block_write()
	if not blocked:
		food.set_block_signals(false)
		return
	var failed:=inv.feed_and_save(game,"jade",target.id)
	_unblock_write()
	test.expect(failed=={"ok":false,"save_failed":true} and events.is_empty(),"failed stack write returns a distinct error without notifications")
	test.expect(food.is_blocking_signals() and not inv.is_blocking_signals() and not hunger.is_blocking_signals(),"prior signal settings restored")
	food.set_block_signals(false)
	test.expect(inv.items.jade==old_count and data.current_hunger==88.125 and FileAccess.get_sha256(save_path)==digest,"failed partial stack and capped ration restored exactly")
	test.expect(inv.feed_and_save(game,"jade",target.id)=={"ok":true,"save_failed":false},"retry stack saves")
	test.expect(inv.items.jade==old_count-1 and data.current_hunger==100 and events==[["hunger",target.id,100.0],["food","jade",target.id,25.0],["remove","jade",1],["use","jade"]],"white jade caps at 100 but signal carries nominal 25")
	test.expect(disk_at_signal!=digest and disk_at_signal==FileAccess.get_sha256(save_path),"signals see committed snapshot")

func _block_write() -> bool:
	# 占用这名隔离角色的临时文件路径，实测 CharacterSaves._write 的失败分支。
	var made:=DirAccess.make_dir_absolute(save_path+".tmp")==OK
	test.expect(made,"create temporary write obstruction")
	return made

func _unblock_write() -> void:
	test.expect(DirAccess.remove_absolute(save_path+".tmp")==OK,"release own empty obstruction directory")

func _check_page(from_bag:bool) -> void:
	var page:="I" if from_bag else "Q"
	var target:=gus.owned_gus[1]
	var twin:=gus.owned_gus[0]
	var data:HungerSystem.GuHungerData=hunger.gu_data[target.id]
	data.current_hunger=0.0
	data.starving_seconds=123.375
	hunger.gu_data[twin.id].current_hunger=0.0
	hunger.gu_data[twin.id].starving_seconds=910.125
	inv.items={"timber":5,"moon_petals":1,"bandage":4,"jade":2}
	var original:=inv.items
	var items:=inv.items.duplicate()
	var records:=hunger.gu_data.duplicate()
	var hunger_before:=hunger.save_data()
	var instances:=gus.owned_gus.duplicate()
	var slots:Array=game.player.skill_slots.duplicate()
	gus.set_active_gu(twin)
	test.expect(game.save_game(),page+" saves both starving twins")
	var digest:=FileAccess.get_sha256(save_path)
	events.clear()
	await test.key(KEY_I if from_bag else KEY_Q)
	var button:=bag.detail_use if from_bag else aperture.feed_button
	if from_bag:
		await test.click(bag.category_buttons[InventoryUI.Category.FOOD])
		bag.search.text="月兰"
		bag.search.text_changed.emit(bag.search.text)
		await test.click(bag.slots[0])
		await test.click(bag.feed_target)
		var popup:=bag.feed_target.get_popup()
		await process_frame
		test.expect(popup.visible and popup.item_count==2,"I lists both same-name instances")
		await test.pointer(Vector2(popup.position)+Vector2(popup.size.x*0.5,popup.size.y-21),MOUSE_BUTTON_LEFT)
	else:
		aperture.supply_filter.select(ApertureUI.Filter.NEED)
		aperture.supply_filter.item_selected.emit(ApertureUI.Filter.NEED)
		await test.click(aperture.rows[target.id])
	await process_frame
	test.expect(button.is_visible_in_tree() and not button.disabled and gus.active_gu==target,page+" selects second twin through GUI")
	var display:=_display(from_bag)
	if not _block_write(): return
	await test.click(button)
	_unblock_write()
	var feedback:=bag.status_label.text if from_bag else aperture.feedback.text
	test.expect(feedback.contains("失败") and game.character_saves.last_error.contains("无法写入"),page+" reports actual write failure")
	test.expect(events.is_empty() and FileAccess.get_sha256(save_path)==digest,page+" failed feed leaves file and listeners untouched")
	test.expect(is_same(inv.items,original) and inv.items==items and inv.items.keys()==items.keys(),page+" inventory identity, counts and middle key order")
	test.expect(hunger.save_data()==hunger_before and hunger.gu_data.keys()==records.keys(),page+" exact rations, starvation clocks and registrations")
	test.expect(gus.owned_gus==instances and gus.active_gu==target and game.player.vital_gu_id==twin.id and game.player.skill_slots==slots,page+" same instances, active, vital and bindings")
	for id in records: test.expect(is_same(hunger.gu_data.get(id),records[id]),page+" retains hunger object "+id)
	test.expect(not button.disabled and _display(from_bag)==display,page+" selected instance, filter, stock and status ready for retry")
	await _shot(page+"_rollback",button)
	await test.click(button)
	test.expect(events==[["hunger",target.id,25.0],["food","moon_petals",target.id,25.0],["remove","moon_petals",1],["use","moon_petals"]],page+" exactly one ordered signal set on retry")
	test.expect(disk_at_signal!=digest and disk_at_signal==FileAccess.get_sha256(save_path),page+" new snapshot before first notification")
	test.expect(not inv.has_item("moon_petals") and data.current_hunger==25 and data.starving_seconds==0 and hunger.save_data()[twin.id]==hunger_before[twin.id],page+" last petal feeds only selected instance")
	if from_bag:
		test.expect(bag.selected_id=="" and bag.empty_label.visible and bag.detail_use.disabled,"I last portion leaves no hidden action")
	else:
		test.expect(aperture.selected_id==target.id and aperture.stock.text=="库存 0" and aperture.ration.value==25 and aperture.feed_button.disabled,"Q last portion updates correct row and ration")
	await _shot(page+"_retry",button)
	var committed:=FileAccess.get_sha256(save_path)
	var after_feed:=hunger.save_data()
	var notices:=events.duplicate()
	await test.click(button)
	test.expect(inv.feed_and_save(game,"moon_petals",target.id)=={"ok":false,"save_failed":false},page+" empty stock rejects another portion")
	test.expect(events==notices and hunger.save_data()==after_feed and FileAccess.get_sha256(save_path)==committed,page+" repeat click and empty stock leave both twins and disk untouched")
	await test.key(KEY_ESCAPE)
	test.expect(game._load_save() and not inv.has_item("moon_petals") and hunger.get_hunger(target.id)==25 and hunger.gu_data[target.id].starving_seconds==0,page+" disk reload retains single committed feed")
	test.expect(hunger.save_data()[twin.id]==hunger_before[twin.id] and game.player.vital_gu_id==twin.id and game.player.skill_slots==slots and gus.get_gu_by_id(target.id).location=="bag",page+" reload retains other twin and external residence")

func _display(from_bag:bool) -> Array:
	if from_bag:
		var target:=bag.feed_target
		return [bag.selected_id,bag.current_category,bag.search.text,bag.detail_info.text,bag.feed_summary.text,target.text,target.get_item_metadata(target.selected) if target.selected>=0 else ""]
	return [aperture.selected_id,aperture.supply_filter.selected,aperture.stock.text,aperture.ration.value,aperture.risk.text,aperture.travel_status.text,aperture.overview_status.text]

func _shot(label:String,button:Button) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	test.expect(root.get_visible_rect().encloses(button.get_global_rect()) and image.save_png("res://shot_feeding_%s_%d.png"%[label,image.get_width()])==OK,label+" visible and captured")
