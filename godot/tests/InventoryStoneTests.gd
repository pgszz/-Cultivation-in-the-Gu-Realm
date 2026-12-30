extends SceneTree

# 仅在 check_game.py 的隔离窗口副本中运行，全部吸收操作都通过 I 页按钮。
var test:=CanonTests.new()
var game:Node
var player:Player
var sea:ApertureState
var bag:InventoryUI

func _initialize() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Gudao-QA-"):
		push_error("Inventory stone tests require isolated user data")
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
	var id:String=game.character_saves.create_character("钱袋"+Crypto.new().generate_random_bytes(4).hex_encode())
	game.start_game(id)
	if id.is_empty() or not game.running or game.character_id!=id:
		push_error("Cannot start isolated inventory stone character")
		quit(1)
		return
	print("INVENTORYSTONETEST ",root.size," ",OS.get_user_data_dir())
	player=game.player
	sea=player.aperture
	bag=game.inventory_ui
	player.crystals=4
	await _blocked("开窍后")
	CanonTests.prepare_cultivator(game)
	sea.essence=sea.capacity-4
	sea.refined_essence=4
	sea.wall_progress=17.5
	await _blocked("真元已满")
	sea.essence=11
	player.crystals=0
	await _blocked("元石不足")
	player.crystals=4
	await _retry()
	print("INVENTORYSTONETEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	quit(0 if test.failures.is_empty() else 1)

func _select_stone() -> void:
	await test.key(KEY_I)
	await test.click(bag.slots[0])
	await process_frame
	test.expect(game.journal.active_page=="inventory" and game.paused and bag.is_visible_in_tree(),"I opens inventory")
	test.expect(bag.selected_id=="currency" and bag.detail_name.text.contains("元石") and _balance_visible(player.crystals),"select the stone in the grid and show its balance")
	test.expect(_visible(bag.detail_use) and bag.detail_drop.disabled and bag.drop_all.disabled,"stone action fits and wallet cannot be dropped")

func _visible(control:Control) -> bool:
	var rect:=control.get_global_rect()
	return control.is_visible_in_tree() and rect.has_area() and bag.get_global_rect().grow(1).encloses(rect) and root.get_visible_rect().encloses(rect)

func _balance_visible(count:int) -> bool:
	return bag.slot_counts[0].text=="×%d"%count and bag.detail_info.get_parsed_text().contains("持有 %d 块"%count) and game.journal.header.text.ends_with("元石 %d"%count)

func _blocked(reason:String) -> void:
	var stones:=player.crystals
	var before:=sea.save_data()
	await _select_stone()
	test.expect(bag.detail_use.disabled and bag.detail_use.text.contains(reason),"I explains blocker "+reason)
	await test.click(bag.detail_use)
	test.expect(player.crystals==stones and sea.save_data()==before,"blocked click changes nothing "+reason)
	await test.key(KEY_ESCAPE)

func _retry() -> void:
	var before:=sea.save_data()
	var items:=bag.inventory.items.duplicate()
	test.expect(game.save_game(),"save partly depleted sea with mixed essence")
	var id:String=game.character_id
	var path:String=game.SAVE_PATH
	var digest:=FileAccess.get_sha256(path)
	var saved_items:Dictionary=game.character_saves.load_character(id).inventory
	await _select_stone()
	var button:=bag.detail_use
	test.expect(not button.disabled and button.text.contains("吸收一块元石"),"stone is ready to absorb")
	# 选中后才切到无效角色，确保点击真的走到保存失败退款分支。
	game.character_id="missing_profile"
	await test.click(button)
	game.character_id=id
	await process_frame
	test.expect(game.character_saves.last_error.contains("不存在"),"invalid character reaches save rejection")
	test.expect(not digest.is_empty() and FileAccess.get_sha256(path)==digest,"original save unchanged after rejection")
	test.expect(player.crystals==4 and sea.save_data()==before and bag.inventory.items==items,"refund restores wallet, reserve, both essence pools, wall and bag")
	test.expect(game.paused and bag.selected_id=="currency" and _balance_visible(4) and _visible(button) and not button.disabled,"same selected stone can be retried without reopening I")
	await _feedback("refund","保存失败","元石已保留")
	await test.click(button)
	await process_frame
	var expected:=before.duplicate()
	expected.stone_reserve=100.0
	var committed:=FileAccess.get_sha256(path)
	test.expect(player.crystals==3 and sea.save_data()==expected and bag.inventory.items==items,"one stone queues 100 points without immediate recovery")
	test.expect(not committed.is_empty() and committed!=digest and game.character_saves.last_error.is_empty(),"retry writes a new character snapshot")
	test.expect(bag.selected_id=="currency" and _balance_visible(3) and button.disabled and button.text.contains("余量"),"all counts update and further absorption is disabled")
	test.expect(not bag.status_label.text.contains("失败"),"retry clears stale failure")
	await _feedback("success","开始吸收元石","逐步补充真元")
	await test.click(button)
	test.expect(player.crystals==3 and sea.save_data()==expected and FileAccess.get_sha256(path)==committed,"double click cannot pay twice or rewrite the save")
	await test.key(KEY_ESCAPE)
	# 破坏内存中的测试值，防止原地未变的数据掩盖漏存字段。
	player.crystals=0
	sea.stone_reserve=0
	var loaded:bool=game._load_save()
	sea=player.aperture
	test.expect(loaded and player.crystals==3 and sea.save_data()==expected,"reload restores committed wallet and 100-point reserve")
	# JSON 读回的数量为浮点数。对照吸收前的存档做整表比较，再逐项核对新角色的原始整数数量。
	test.expect(bag.inventory.items==saved_items and bag.inventory.items.size()==items.size(),"unchanged saved inventory after absorbing one stone")
	for item_id in items:
		test.expect(bag.inventory.items.get(item_id)==items[item_id],"reload preserves exact count of "+item_id)
	print("INVENTORYSTONE reload stones=",player.crystals," reserve=",sea.stone_reserve)
	await _blocked("余量")
	sea.recover(2.5)
	var amount:=sea.essence
	test.expect(sea.stone_reserve==97.5 and amount>before.essence and game.save_game(),"save partially absorbed stone")
	sea.stone_reserve=0
	loaded=game._load_save()
	sea=player.aperture
	test.expect(loaded and sea.stone_reserve==97.5 and is_equal_approx(sea.essence,amount) and player.crystals==3,"partial reserve also survives reload")
	print("INVENTORYSTONE partial reload stones=",player.crystals," reserve=",sea.stone_reserve)
	await _blocked("余量")

func _feedback(tag:String,message:String,detail:String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var label:=bag.status_label
	test.expect(_visible(label) and label.get_visible_line_count()>=label.get_line_count() and label.text.contains(message) and label.text.contains(detail),tag+" feedback is visible in full")
	var image:=root.get_texture().get_image()
	var path:="res://shot_inventory_stone_%s_%d.png"%[tag,image.get_width()]
	test.expect(image.get_size()==root.size and image.save_png(path)==OK,tag+" capture at window size")
	print("INVENTORYSTONE ",tag," stones=",player.crystals," reserve=",sea.stone_reserve," button=",bag.detail_use.text," status=",label.text)
