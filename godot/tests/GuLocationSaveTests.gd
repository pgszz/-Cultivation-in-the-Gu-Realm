extends SceneTree

# 在隔离窗口副本中用 --script res://tests/GuLocationSaveTests.gd 运行。
var test:=CanonTests.new()
var game:Node
var player:Player
var gus:GuManager
var ui:ApertureUI
var bag:InventoryUI
var first:String
var chosen:String
var vital:String
var original:String

func _initialize() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Gudao-QA-"):
		push_error("Gu location tests require isolated user data")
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
	await test.start_character()
	player=game.player
	gus=root.get_node("Gus")
	ui=game.aperture_ui
	bag=game.inventory_ui
	original=game.character_id
	first=gus.add_gu("little_light").id
	chosen=gus.add_gu("little_light").id
	vital=gus.add_gu("moon_blade").id
	player.owned.assign(["little_light","little_light","moon_blade"])
	player.captured.clear()
	player.vital_gu_id=vital
	for i in 3:
		player.skill_slots[i]=[first,chosen,vital][i]
		gus.owned_gus[i].cast_left=[0.15,1.25,2.75][i]
	test.expect(first!=chosen and game.save_game(),"save two separately bound little lights and a vital moon Gu")
	await _bind_and_move()
	await _take_out()
	await _put_back()
	print("GULOCATIONSAVETEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	quit(0 if test.failures.is_empty() else 1)

func _cooldowns() -> Array:
	return gus.owned_gus.map(func(g:GuVirtual): return g.cast_left)

func _state() -> Array:
	return [gus.save_data(),gus.active_gu.id if gus.active_gu!=null else "",player.owned,player.vital_gu_id,
		player.skill_slots,_cooldowns(),player.light_support_id,player.aperture.save_data(),
		root.get_node("Hunger").save_data(),FileAccess.get_sha256(game.SAVE_PATH)].duplicate(true)

func _capture(label:String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	test.expect(image.save_png("res://shot_gu_location_%s_%d.png"%[label,image.get_width()])==OK,"capture "+label+" failure")

func _open_selected() -> void:
	await test.key(KEY_Q)
	await process_frame
	ui.scroll.ensure_control_visible(ui.rows[chosen])
	await test.click(ui.rows[chosen])
	test.expect(game.journal.active_page=="aperture" and ui.selected_id==chosen and ui.view.selected_id==chosen and ui.rows.has(first),"select the second of two identical Gu in Q")

func _fail_q(button:Button,label:String) -> void:
	var before:=_state()
	game.character_id="missing_profile"
	await test.click(button)
	game.character_id=original
	test.expect(not before.back().is_empty() and _state()==before,label+" preserves instances, locations, slots, cooldowns, effects and the original file")
	test.expect(game.paused and game.journal.active_page=="aperture" and ui.feedback.is_visible_in_tree() and ui.feedback.text.contains("保存失败"),label+" explains the failure on Q")
	test.expect(ui.selected_id==chosen and ui.view.selected_id==chosen and not button.disabled and button.is_visible_in_tree(),label+" permits retry on the same instance")

func _locations(a:String,b:String) -> bool:
	var other:=gus.get_gu_by_id(first)
	var target:=gus.get_gu_by_id(chosen)
	return other!=null and target!=null and gus.owned_gus.size()==3 and other.location==a and target.location==b and player.vital_gu_id==vital

func _bind_and_move() -> void:
	var before:=_state()
	game.character_id="missing_profile"
	test.expect(game.equip_gu(chosen,0)==false and game.move_gu(chosen,"body")==false,"both operations report a failed write")
	game.character_id=original
	test.expect(_state()==before,"direct failures preserve the original bindings and cooldowns")
	await _open_selected()
	await _fail_q(ui.bind_button,"binding")
	await test.click(ui.bind_button)
	test.expect(player.skill_slots.slice(0,3)==[chosen,"",vital] and player.skill_slots.count("")==GuBar.WIDTH-2 and _cooldowns()==[0.15,1.25,2.75] and not ui.feedback.text.contains("保存失败"),"retry replaces slot one, releases slot two and retains the longer instance cooldown")
	await _fail_q(ui.move_buttons.body,"palm")
	await test.click(ui.move_buttons.body)
	test.expect(_locations("aperture","body") and ui.move_buttons.body.disabled and ui.selected_id==chosen and not ui.feedback.text.contains("保存失败"),"only the selected little light moves to the palm")
	await test.key(KEY_ESCAPE)
	test.expect(game._load_save() and _locations("aperture","body") and player.skill_slots.slice(0,3)==[chosen,"",vital] and player.skill_slots.count("")==GuBar.WIDTH-2 and game.equipped_gu(0)==gus.get_gu_by_id(chosen),"palm and binding survive reload")

func _take_out() -> void:
	# 主循环在测试中暂停，显式让绑定冷却结束，再从实际快捷键启动辅光。
	game.equipped_gu(0).cast_left=0.0
	await test.key(KEY_1)
	test.expect(player.light_support_id==chosen and game.active_light_gu()==gus.get_gu_by_id(chosen),"the selected palm Gu supplies active light")
	await _open_selected()
	await _fail_q(ui.move_buttons.bag,"take out")
	test.expect(_locations("aperture","body") and game.active_light_gu()==gus.get_gu_by_id(chosen) and game.equipped_gu(0)==game.active_light_gu(),"failed withdrawal preserves active light and its binding")
	await _capture("aperture")
	await test.click(ui.move_buttons.bag)
	test.expect(_locations("aperture","bag") and player.skill_slots[2]==vital and player.skill_slots.count("")==GuBar.WIDTH-1 and player.light_support_id.is_empty() and game.active_light_gu()==null,"only successful withdrawal cancels support and releases its slot")
	test.expect(ui.bind_button.disabled and ui.move_buttons.bag.disabled and not ui.feedback.text.contains("保存失败"),"Q reflects the new external location")
	await test.key(KEY_ESCAPE)
	test.expect(game._load_save() and _locations("aperture","bag") and player.skill_slots[2]==vital and player.skill_slots.count("")==GuBar.WIDTH-1,"withdrawal and empty slots persist")

func _bag_slot(id:String) -> int:
	for i in bag._entries.size():
		if bag._entries[i].id=="owned:"+id: return i
	return -1

func _put_back() -> void:
	test.expect(game.move_gu(first,"bag") and _locations("bag","bag"),"carry both identical Gu outside for an unambiguous instance test")
	await test.key(KEY_I)
	await test.click(bag.category_buttons[InventoryUI.Category.GU])
	var index:=_bag_slot(chosen)
	test.expect(index>=0 and _bag_slot(first)>=0 and _bag_slot(first)!=index,"I lists both external Gu independently")
	if index<0: return
	bag.scroll.ensure_control_visible(bag.slots[index])
	await test.click(bag.slots[index])
	var before:=_state()
	game.character_id="missing_profile"
	await test.click(bag.detail_use)
	game.character_id=original
	test.expect(not before.back().is_empty() and _state()==before and _locations("bag","bag"),"failed return preserves both Gu, cooldowns and save")
	test.expect(game.paused and game.journal.active_page=="inventory" and bag.status_label.is_visible_in_tree() and bag.status_label.text.contains("保存失败"),"I displays failed return on the original page")
	test.expect(bag.current_category==InventoryUI.Category.GU and bag.selected_id=="owned:"+chosen and _bag_slot(chosen)==index and not bag.detail_use.disabled,"the same external instance remains selected and usable")
	await _capture("inventory")
	await test.click(bag.detail_use)
	test.expect(_locations("bag","aperture") and _bag_slot(first)>=0 and _bag_slot(chosen)==-1 and not bag.status_label.text.contains("保存失败"),"retry returns only the chosen Gu and removes its bag entry")
	await test.key(KEY_ESCAPE)
	test.expect(game._load_save() and _locations("bag","aperture") and player.skill_slots[2]==vital and player.skill_slots.count("")==GuBar.WIDTH-1 and game.active_light_gu()==null,"reload keeps the other Gu outside without auto-binding or reactivating either")
