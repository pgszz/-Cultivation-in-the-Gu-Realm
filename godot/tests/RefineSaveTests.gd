extends SceneTree

# 仅在隔离窗口副本中用 --script res://tests/RefineSaveTests.gd 运行。
var test:=CanonTests.new()
var game:Node
var player:Player
var gus:GuManager
var hunger:HungerSystem
var added:Array[String]=[]
var activated:Array[String]=[]

func _initialize() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Gudao-QA-"):
		push_error("Refinement tests require isolated user data")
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
	hunger=root.get_node("Hunger")
	gus.gu_added.connect(func(gu:GuVirtual): added.append(gu.id))
	gus.active_gu_changed.connect(func(gu:GuVirtual): activated.append(gu.id if gu!=null else ""))
	await _exercise(false)
	if test.failures.is_empty():
		for id in ["little_light","jade_skin","white_boar","black_boar","copper_skin","iron_skin","stone_skin","yellow_camel"]:
			var gu:=gus.add_gu(id)
			player.owned.append(id)
			player.skill_slots[gus.owned_gus.size()-1]=gu.id
		await _exercise(true)
	print("REFINESAVETEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	quit(0 if test.failures.is_empty() else 1)

func _row(index:int) -> Button:
	if index>=game.refine_list.get_child_count(): return null
	var row:Node=game.refine_list.get_child(index)
	for child in row.get_children():
		if child is Button: return child
	return null

func _roster() -> Array:
	var ids:Array[String]=[]
	for gu in gus.owned_gus: ids.append(gu.id)
	return [ids,player.owned.duplicate(),player.vital_gu_id,player.skill_slots.duplicate(),
		gus.active_gu.id if gus.active_gu!=null else "",hunger.gu_data.keys(),game.refined]

func _pending(progress:Array) -> bool:
	if player.captured.size()!=progress.size(): return false
	for i in progress.size():
		var c:Dictionary=player.captured[i]
		if c.id!="moon_blade" or int(c.rank)!=1 or c.quality!="normal" or not is_equal_approx(float(c.progress),float(progress[i])): return false
	return true

func _retry_button() -> Button:
	await process_frame
	await process_frame
	var button:=_row(1)
	if button==null or button.disabled or button.text!="重试入窍" or not button.is_visible_in_tree(): return null
	game.refine_scroll.ensure_control_visible(button)
	await process_frame
	if not game.refine_scroll.get_global_rect().grow(1).encloses(button.get_global_rect()): return null
	return button

func _click_now(button:Button) -> void:
	# 抬起鼠标后立即检查，期间不推进一帧，也不额外调用 _update_refine。
	var point:=button.get_global_rect().get_center()
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=point
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=pressed
		root.push_input(event,true)

func _exercise(full:bool) -> void:
	var label:="full" if full else "first"
	var sea:=player.aperture
	sea.essence=sea.capacity
	sea.refined_essence=0
	sea.stone_reserve=0
	player.captured.clear()
	for amount in [23.5,99.75,71.5]:
		player.captured.append({"id":"moon_blade","rank":1,"quality":"normal","progress":amount})
	var target:Dictionary=player.captured[1]
	var original:String=game.character_id
	var path:String=game.SAVE_PATH
	var old:=_roster()
	var expected_owned:=player.owned.duplicate()
	expected_owned.append("moon_blade")
	var old_slots:=player.skill_slots.duplicate()
	var vital:=player.vital_gu_id
	var count:int=game.refined
	var old_gu:=gus.owned_gus.duplicate()
	var expected_hunger:=hunger.save_data()
	for id in expected_hunger:
		expected_hunger[id].current_hunger-=hunger.gu_data[id].hunger_rate*0.5
	test.expect((full and old_gu.size()==GuBar.WIDTH and not old_slots.has("") and vital==old_gu[0].id) or (not full and old_gu.is_empty() and vital=="" and old_slots.count("")==GuBar.WIDTH),"initial bindings "+label)
	test.expect(game.save_game(),"persist three distinct unrefined rows "+label)
	var hash_before:=FileAccess.get_sha256(path)
	added.clear()
	activated.clear()
	await test.key(KEY_R)
	var inject:=_row(1)
	test.expect(inject!=null and not inject.disabled and game.refine_layer.visible,"middle row offers injection "+label)
	if inject==null: return
	await test.click(inject)
	test.expect(game.refining and game.refine_target==1 and game.refine_elapsed==99.75,"inject into the selected duplicate "+label)
	game.character_id="missing_profile"
	game._update_refine(0.5)
	game.character_id=original
	# 满海开始，不计自然恢复。其余两只在这半秒内各回退 0.06。
	var remaining:=sea.capacity-0.25
	test.expect(not game.refining and game.refine_target==-1 and _pending([23.44,100.0,71.44]) and is_same(player.captured[1],target),"failed completion keeps the middle Gu at 100 in place "+label)
	test.expect(player.aperture.total()==remaining and hunger.save_data()==expected_hunger,"only the final quarter point and half-second of upkeep are spent "+label)
	test.expect(_roster()==old and gus.owned_gus==old_gu and added.is_empty() and activated.is_empty(),"failure leaves instances, bindings, counters and signals untouched "+label)
	test.expect(not hash_before.is_empty() and FileAccess.get_sha256(path)==hash_before,"failed completion leaves the original file intact "+label)
	var retry:=await _retry_button()
	test.expect(retry!=null and _row(0)!=null and _row(2)!=null and _row(0).text!="重试入窍" and _row(2).text!="重试入窍","only the completed row offers retry "+label)
	if retry==null: return
	if full:
		await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		test.expect(image.save_png("res://shot_refine_save_retry_%d.png"%image.get_width())==OK,"capture retry between two identical templates")
	game.character_id="missing_profile"
	game.last_action_message=""
	_click_now(retry)
	game.character_id=original
	test.expect(game.last_action_message.contains("保存失败") and not game.refining and _pending([23.44,100.0,71.44]) and is_same(player.captured[1],target) and player.aperture.total()==remaining,"another failed click needs no frame and costs nothing "+label)
	test.expect(_roster()==old and hunger.save_data()==expected_hunger and added.is_empty() and activated.is_empty() and FileAccess.get_sha256(path)==hash_before,"a second failure creates no Gu, upkeep, signal or save "+label)
	retry=await _retry_button()
	test.expect(retry!=null,"can still retry a second time "+label)
	if retry==null: return
	_click_now(retry)
	test.expect(not game.refining and game.refined==count+1 and _pending([23.44,71.44]) and player.aperture.total()==remaining,"successful click completes immediately without another charge "+label)
	test.expect(gus.owned_gus.size()==old_gu.size()+1 and player.owned==expected_owned,"exactly one additional moon Gu "+label)
	if gus.owned_gus.size()!=old_gu.size()+1: return
	# 上一行控件要到帧末才释放，其旧回调不能误动如今排在中间的另一只月光蛊。
	if is_instance_valid(retry): retry.pressed.emit()
	test.expect(not game.refining and game.refined==count+1 and _pending([23.44,71.44]),"late duplicate signal cannot target the next Gu "+label)
	var gu:GuVirtual=gus.owned_gus.back()
	test.expect(gu.template_id=="moon_blade" and gu.location=="aperture" and not old[0].has(gu.id) and added==[gu.id],"one newly registered instance and signal "+label)
	test.expect((activated.is_empty() and gus.active_gu==old_gu[0]) if full else (activated==[gu.id] and gus.active_gu==gu),"activation occurs only for the first Gu "+label)
	if not full:
		vital=gu.id
		old_slots[0]=gu.id
	test.expect(player.vital_gu_id==vital and player.skill_slots==old_slots,"first binding or preserved full slots "+label)
	if full:
		test.expect(player.gu_bar.page_count()==2 and game.equipped_gu(GuBar.WIDTH)==gu,"tenth refined Gu automatically appears on the next page")
	expected_hunger[gu.id]={"current_hunger":100.0,"starving_seconds":0.0,"dead":false}
	test.expect(hunger.save_data()==expected_hunger and hunger.gu_data[gu.id].preferred_food=="moon_petals","one new supply record with the correct food "+label)
	var committed:=_roster()
	await test.key(KEY_R)
	test.expect(not game.refine_layer.visible and FileAccess.get_sha256(path)!=hash_before and game._load_save(),"read committed refinement from disk "+label)
	player=game.player
	test.expect(_roster()==committed and _pending([23.44,71.44]) and player.aperture.total()==remaining,"reload retains instance IDs, exact bindings, expense and unselected rows "+label)
	for id in expected_hunger:
		test.expect(hunger.gu_data.has(id) and is_equal_approx(hunger.get_hunger(id),float(expected_hunger[id].current_hunger)),"saved upkeep "+label+" "+id)
