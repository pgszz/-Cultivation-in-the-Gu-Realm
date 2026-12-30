extends SceneTree

# 在隔离窗口副本中用 --script res://tests/StoneSaveTests.gd 运行。
var test:=CanonTests.new()
var game:Node
var player:Player
var ui:ApertureUI
var sea:ApertureState

func _initialize() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("Gudao-QA-"):
		push_error("Stone absorption tests require isolated user data")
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
	ui=game.aperture_ui
	sea=player.aperture
	await _restrictions()
	await _retry()
	await _refine_retry()
	print("STONESAVETEST checked=%d failures=%s"%[test.checked,str(test.failures)])
	quit(0 if test.failures.is_empty() else 1)

func _restrictions() -> void:
	player.crystals=4
	await test.key(KEY_Q)
	var mortal:=sea.save_data()
	test.expect(not sea.is_open() and ui.mortal_panel.is_visible_in_tree() and not ui.absorb_button.is_visible_in_tree(),"Q hides absorption before awakening")
	test.expect(game.absorb_primeval_stone()==false and player.crystals==4 and sea.save_data()==mortal,"mortal cannot spend a stone")
	await test.key(KEY_ESCAPE)
	CanonTests.prepare_cultivator(game)
	# 精炼真元也计入总量，单看普通真元会错误放行。
	sea.essence=sea.capacity-4
	sea.refined_essence=4
	sea.wall_progress=17.5
	var full:=sea.save_data()
	await test.key(KEY_Q)
	test.expect(ui.absorb_button.is_visible_in_tree() and ui.absorb_button.disabled and sea.total()==sea.capacity,"full mixed essence disables absorption")
	test.expect(game.absorb_primeval_stone()==false and player.crystals==4 and sea.save_data()==full,"a full sea cannot be charged")
	await test.key(KEY_ESCAPE)

func _retry() -> void:
	sea.essence=11
	var before:=sea.save_data()
	test.expect(game.save_game(),"save a partly depleted sea")
	var original:String=game.character_id
	var saved:=FileAccess.get_sha256(game.SAVE_PATH)
	game.character_id="missing_profile"
	test.expect(game.absorb_primeval_stone()==false and player.crystals==4 and sea.save_data()==before,"failed absorption returns false and refunds the original state")
	game.character_id=original
	await test.key(KEY_Q)
	await process_frame
	await process_frame
	var button:=ui.absorb_button
	var scroll:ScrollContainer=button.get_parent().get_parent().get_parent()
	scroll.ensure_control_visible(button)
	await process_frame
	test.expect(not button.disabled and scroll.get_global_rect().grow(1).encloses(button.get_global_rect()),"Q exposes an enabled absorption button in the small window")
	game.character_id="missing_profile"
	await test.click(button)
	game.character_id=original
	test.expect(player.crystals==4 and sea.stone_reserve==0 and sea.save_data()==before,"save failure restores stones, reserve, both essence pools and wall progress")
	test.expect(not saved.is_empty() and FileAccess.get_sha256(game.SAVE_PATH)==saved,"original character file is unchanged")
	test.expect(game.journal.active_page=="aperture" and button.is_visible_in_tree() and not button.disabled and game.paused,"failed click leaves Q open for retry")
	var footer:Label=game.journal.footer
	test.expect(footer.is_visible_in_tree() and footer.text.contains("保存失败"),"Q explains the failed save")
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	test.expect(image.save_png("res://shot_stone_retry_%d.png"%image.get_width())==OK,"capture the Q retry message")
	await test.click(button)
	var expected:=before.duplicate()
	expected.stone_reserve=100.0
	test.expect(player.crystals==3 and sea.save_data()==expected,"retry spends one stone and queues 100 points without instant recovery")
	test.expect(button.disabled and not footer.text.contains("保存失败"),"retry clears the failure and disables further absorption")
	await test.click(button)
	test.expect(player.crystals==3 and sea.save_data()==expected,"a second click cannot stack reserves")
	await test.key(KEY_ESCAPE)
	var loaded:bool=game._load_save()
	# 读档会重建空窍，后续检查和下一场景须使用玩家当前持有的实例。
	sea=player.aperture
	test.expect(loaded and player.crystals==3 and sea.save_data()==expected,"one charge and the reserve survive reload")
	test.expect(game.absorb_primeval_stone()==false and player.crystals==3 and sea.save_data()==expected,"loaded reserve blocks duplicate spending")

func _refine_retry() -> void:
	# 单独布置待炼化月光蛊，不启动注入，让已有磨合进度可核对。
	sea.stone_reserve=0.0
	player.captured=[{"id":"moon_blade","rank":1,"quality":"normal","progress":23.5}]
	var pending:=player.captured.duplicate(true)
	var before:=sea.save_data()
	var stones:=player.crystals
	test.expect(game.save_game(),"save the unrefined Gu and partial progress")
	var saved:=FileAccess.get_sha256(game.SAVE_PATH)
	var original:String=game.character_id
	await test.key(KEY_R)
	await process_frame
	var button:Button=game.refine_absorb
	test.expect(game.refine_layer.visible and game.paused and not game.refining and game.refine_list.get_child_count()==1 and button.is_visible_in_tree() and not button.disabled,"R opens absorption for a pending Gu before essence injection")
	game.character_id="missing_profile"
	await test.click(button)
	game.character_id=original
	await process_frame
	await RenderingServer.frame_post_draw
	test.expect(player.crystals==stones and sea.save_data()==before and player.captured==pending and not game.refining,"failed R absorption preserves stones, sea and pending Gu progress")
	test.expect(not saved.is_empty() and FileAccess.get_sha256(game.SAVE_PATH)==saved,"failed R absorption leaves the saved character unchanged")
	var width:=button.get_theme_font("font").get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,button.get_theme_font_size("font_size")).x
	test.expect(game.refine_layer.visible and game.paused and button.is_visible_in_tree() and not button.disabled and button.text.contains("保存失败"),"R leaves an actionable failure message on the same button")
	test.expect(root.get_visible_rect().encloses(button.get_global_rect()) and width+button.get_theme_stylebox("normal").get_minimum_size().x<=button.size.x,"entire retry message fits inside the R button and viewport")
	var image:=root.get_texture().get_image()
	test.expect(image.save_png("res://shot_stone_refine_retry_%d.png"%image.get_width())==OK,"capture the R retry button")
	await test.click(button)
	var expected:=before.duplicate()
	expected.stone_reserve=100.0
	test.expect(player.crystals==stones-1 and sea.save_data()==expected and button.disabled and not button.text.contains("保存失败"),"R retry charges once and replaces the failure with the pending reserve")
	await test.click(button)
	test.expect(player.crystals==stones-1 and player.captured==pending and not game.refining,"repeated R click cannot double charge or advance refinement")
	await test.key(KEY_R)
	test.expect(not game.refine_layer.visible and not game.paused and game._load_save() and player.crystals==stones-1 and player.aperture.save_data()==expected and player.captured==pending,"R closes and reload restores one charge, 100 reserve and unchanged Gu progress")
