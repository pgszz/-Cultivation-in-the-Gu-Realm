extends SceneTree

# 在隔离窗口副本中用 --script res://tests/TreatmentSaveTests.gd 运行。
var test:=CanonTests.new()
var game:Node
var player:Player
var body:BodyComponent
var inv:Inventory
var original:String

func _initialize() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Gudao-QA-"):
		push_error("Treatment tests require isolated user data")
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
	await test.start_character(false)
	player=game.player
	body=player.body
	inv=root.get_node("Inv")
	original=game.character_id
	_part()
	await _body_page()
	await _camp()
	_clinic()
	print("TREATMENTSAVETEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	quit(0 if test.failures.is_empty() else 1)

func _wounds(neck:bool) -> void:
	body.reset_full()
	body.parts.leg_l.hp=6.0
	body.blood=68.0
	body.recovery_delay=5.0
	player.hp=73.0
	player.crystals=9
	# 删除后再追加会改变背包格序，单独比对 keys。
	inv.items={"timber":3,"bandage":1,"bamboo_wine":2}
	if neck:
		body.parts.neck.hp=0.0
		body.parts.neck.destroyed=true
		body.neck_timer=1.75
	test.expect(body.part_bleed_rate("leg_l")>0 and game.save_game(),"save wounded character before treatment")

func _state() -> Array:
	return [body.save_data(),body.recovery_delay,player.hp,player.crystals,inv.items.duplicate(),inv.items.keys(),FileAccess.get_sha256(game.SAVE_PATH)]

func _fail_save() -> Array:
	var before:=_state()
	game.last_action_message=""
	game.character_id="missing_profile"
	return before

func _rollback(before:Array,label:String) -> void:
	game.character_id=original
	test.expect(game.last_action_message.contains("保存失败"),label+" reports the save failure")
	test.expect(not before.back().is_empty() and _state()==before,label+" preserves injuries, timers, blood, HP, payment, bag order and original save")

func _part() -> void:
	_wounds(false)
	var before:=_fail_save()
	test.expect(game.treat_part("leg_l")==false,"failed direct bandage returns false")
	_rollback(before,"direct bandage")
	test.expect(game.treat_part("leg_l") and not game.treat_part("leg_l") and not inv.has_item("bandage"),"retry consumes the last bandage once")
	test.expect(game._load_save() and body.parts.leg_l.hp==18 and body.parts.leg_l.bandaged and not inv.has_item("bandage"),"one 12-point repair and consumption persist")
	test.expect(body.total_bleed_rate()==0 and body.blood==68 and player.hp==73,"local dressing does not replenish blood or general HP")

func _check_vitals(stage:String) -> void:
	var ui:BodyUI=game.body_ui
	var hud:PlayerHUD=game.hud.player_panel
	var hp:Label=ui.hp_label
	var bar:ProgressBar=ui.hp_bar
	test.expect(hp.is_visible_in_tree() and bar.is_visible_in_tree() and hp.text=="73 / 100" and hp.text==hud.meter_labels.hp.text,stage+" body and HUD show the same HP")
	test.expect(is_equal_approx(bar.ratio,0.73) and is_equal_approx(bar.ratio,hud.meters.hp.ratio),stage+" both bars show current HP relative to maximum")
	test.expect(ui._vitals["血液余量"][0].text=="68%" and ui._vitals["血液余量"][1].value==68,stage+" circulating blood remains separately visible")

func _body_page() -> void:
	# 颈部也在出血，H 应尊重手点的左腿，不能改为营地的自动选择。
	_wounds(true)
	var ui:BodyUI=game.body_ui
	await process_frame
	await RenderingServer.frame_post_draw
	test.expect(root.get_texture().get_image().save_png("res://shot_treatment_hud.png")==OK,"capture HP before opening body")
	await test.key(KEY_B)
	_check_vitals("injured")
	await process_frame
	await RenderingServer.frame_post_draw
	test.expect(root.get_texture().get_image().save_png("res://shot_treatment_body.png")==OK,"capture separate HP and blood immediately after opening body")
	var diagram:=ui.diagram
	if diagram.hit_regions.has("leg_l"):
		await test.pointer(diagram.global_position+diagram.hit_regions.leg_l.get_center(),MOUSE_BUTTON_LEFT)
	test.expect(ui.is_visible_in_tree() and ui.selected_part=="leg_l" and not ui.treat_button.disabled,"B and a diagram click choose the left leg despite a neck emergency")
	var removed:=[]
	var record:=func(id:String,amount:int): removed.append([id,amount])
	inv.item_removed.connect(record)
	var before:=_fail_save()
	await test.key(KEY_H)
	_rollback(before,"body page H")
	_check_vitals("rollback")
	test.expect(removed.is_empty() and not ui.treat_button.disabled,"failed H sends no item removal and permits retry")
	var footer:Label=game.journal.footer
	test.expect(footer.is_visible_in_tree() and footer.text.contains("保存失败") and not ui.advice.text.contains("已止血"),"body page reports failure without a success receipt")
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	test.expect(image.save_png("res://shot_treatment_body_retry_%d.png"%image.get_width())==OK,"capture body page retry prompt")
	await test.key(KEY_H)
	inv.item_removed.disconnect(record)
	_check_vitals("bandaged")
	test.expect(removed==[["bandage",1]] and not inv.has_item("bandage") and ui.treat_button.disabled,"successful H notifies the bag exactly once")
	var change:="%s → %s"%[String.num(6,2),String.num(18,2)]
	test.expect(footer.text==JournalUI.PAGE_HINTS["body"] and ui.advice.text.contains("已止血") and ui.advice.text.contains(change),"retry restores the footer and reports the actual durability change")
	await test.key(KEY_ESCAPE)
	test.expect(game._load_save() and body.parts.leg_l.hp==18 and body.parts.leg_l.bandaged and body.neck_timer==1.75 and body.part_bleed_rate("neck")>0 and not inv.has_item("bandage"),"H saves just the selected wound and the last bandage")
	await process_frame
	await test.key(KEY_B)
	_check_vitals("reloaded")
	await test.key(KEY_ESCAPE)

func _camp() -> void:
	var ui:VillageUI=game.village_ui
	player.position=TerrainLayers.center(World.SouthWilds.SITES[2].pos)
	game.fog.reveal(player.position,game.fog.radius_world())
	game._update_camera(0)
	game.camera.reset_smoothing()
	game.camera.force_update_scroll()
	_wounds(true)
	await test.key(KEY_E)
	var ready:bool=ui.visible and ui.mode=="camp" and is_instance_valid(ui.camp_treat) and not ui.camp_treat.disabled
	test.expect(ready,"E opens a usable ferry camp dressing button")
	if not ready:
		ui.close()
		return
	var before:=_fail_save()
	test.expect(game.field_bandage()==false,"camp forwards a failed treatment")
	_rollback(before,"field bandage")
	before=_fail_save()
	await test.click(ui.camp_treat)
	_rollback(before,"camp click")
	test.expect(ui.message.is_visible_in_tree() and ui.message.text.contains("保存失败") and not ui.camp_treat.disabled,"camp explains the failure and permits another click")
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	test.expect(image.save_png("res://shot_treatment_camp_retry_%d.png"%image.get_width())==OK,"capture camp retry prompt")
	await test.click(ui.camp_treat)
	test.expect(ui.camp_treat.disabled and not inv.has_item("bandage") and not game.field_bandage(),"camp retry uses only the last bandage")
	ui.close()
	test.expect(game._load_save() and body.neck_timer==-1 and body.parts.neck.destroyed and body.parts.neck.bandaged and body.part_bleed_rate("neck")==0,"camp stops the neck timer and bleeding without regeneration")
	test.expect(body.parts.leg_l.hp==6 and body.part_bleed_rate("leg_l")>0 and body.blood==68 and player.hp==73 and not inv.has_item("bandage"),"camp prioritized the neck and saved only that treatment")

func _clinic() -> void:
	game.enter_house(World.HOUSE_DATA[0])
	_wounds(true)
	var before:=_fail_save()
	test.expect(game.clinic_heal()==false,"failed clinic payment returns false")
	_rollback(before,"clinic")
	test.expect(game.clinic_heal() and not game.clinic_heal() and player.crystals==7,"doctor charges two stones once for all bleeding")
	test.expect(game._load_save() and game.current_house_id=="clinic" and player.crystals==7 and inv.get_item_count("bandage")==1,"clinic payment persists without spending a bandage")
	test.expect(body.total_bleed_rate()==0 and body.neck_timer==-1 and body.parts.neck.destroyed and body.parts.leg_l.hp==6 and body.blood==68 and player.hp==73,"doctor stops both wounds without repairing parts or restoring HP and blood")
