extends RefCounted

var game: Node
var test := CanonTests.new()

func capture(key: String, root: Node) -> void:
	print("UILAYOUT scene=",key)
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var viewport: Viewport = game.get_viewport()
	var bounds := viewport.get_visible_rect().grow(1)
	var outside: Array[String] = []
	for c in root.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree(): continue
		if not (c is BaseButton or c is LineEdit or c is ScrollContainer or c is RichTextLabel): continue
		var area: Rect2 = c.get_global_rect()
		var parent: Node = c.get_parent()
		while parent != root and parent is Control:
			if parent is ScrollContainer:
				area = area.intersection(parent.get_global_rect())
			parent = parent.get_parent()
		if area.has_area() and not bounds.encloses(area): outside.append(str(c.name, area))
	test.expect(outside.is_empty(), key + " controls outside viewport: " + str(outside))
	test.expect(viewport.get_texture().get_image().save_png("res://shot_ui_" + key + ".png") == OK, key + " capture")

func journal_bounds() -> Array[Rect2]:
	var ui:JournalUI=game.journal
	var bounds:Array[Rect2]=[ui.panel.get_global_rect(),ui.header.get_global_rect(),ui.pages[ui.active_page].get_global_rect()]
	for tab in ui.tabs.values():
		bounds.append(tab.get_global_rect())
	return bounds

func check_home(screen: StartScreen) -> void:
	var group:=screen.community
	var rect:=group.get_global_rect()
	test.expect(group.is_visible_in_tree() and group.text=="QQ 交流群：568395119", "QQ group on home screen")
	test.expect(screen.get_global_rect().encloses(rect) and rect.position.y > screen.create_button.get_global_rect().end.y, "QQ group fits below character actions")

func check_body() -> void:
	var ui:BodyUI=game.body_ui
	var diagram:=ui.diagram
	var body:BodyComponent=game.player.body
	var inv:Inventory=game.get_node("/root/Inv")
	var bandages:=inv.get_item_count("bandage")
	test.expect(ui.treat_button.disabled and ui.next_button.disabled,"Healthy body does not need treatment")
	test.expect(diagram.hit_regions.size()==15 and ui.rows.size()==15,"All fifteen body parts are shown")
	for id in BodyComponent.PARTS:
		var row:Button=ui.rows[id]
		test.expect(row.is_visible_in_tree() and diagram.get_global_rect().encloses(row.get_global_rect()),"Visible part label "+id)
		await test.pointer(diagram.global_position+diagram.hit_regions[id].get_center(),MOUSE_BUTTON_LEFT)
		test.expect(ui.selected_part==id and ui.part_name.text==body.parts[id].name,"Figure maps to "+id)
		ui.select_part("head" if id=="torso" else "torso")
		await test.click(row)
		test.expect(ui.selected_part==id and diagram.selected==id,"Label maps to "+id)
	test.expect(diagram.hit_regions.leg_l.position.x>diagram.hit_regions.leg_r.position.x,"Character left is viewer right")
	body.apply_hit("torso",39)
	body.apply_hit("hand_r",15)
	body.apply_hit("leg_l",32)
	body.apply_hit("eye_l",2)
	body.apply_hit("leg_r",6)
	ui.select_part("neck")
	await test.click(ui.next_button)
	test.expect(ui.selected_part=="leg_l" and not ui.treat_button.disabled and body.part_bleed_rate("leg_l")>0,"Find bleeding leg first")
	await capture("body_injured",game.journal)
	test.expect(diagram.is_processing() and body.part_bleed_rate("leg_r")==0,"Only bleeding wounds animate, light injury does not bleed")
	var blood_before:=body.blood
	var frame_before:=diagram._blood_clock
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	test.expect(diagram._blood_clock>frame_before and body.blood==blood_before,"Examining a wound animates the drawing without advancing blood loss")
	var hand_hp:float=body.parts.hand_r.hp
	await test.click(ui.treat_button)
	test.expect(body.part_bleed_rate("leg_l")==0 and body.parts.hand_r.hp==hand_hp and inv.get_item_count("bandage")==bandages-1,"Bandage treats only selected leg")
	await capture("body_bandaged",game.journal)
	test.expect(not diagram.is_processing() and ui._row_values.leg_l.text=="已包扎","Dressing replaces active blood on the figure and label")
	body.apply_hit("leg_l",20)
	ui.refresh()
	test.expect(diagram.is_processing() and not body.parts.leg_l.bandaged,"New injury can reopen a dressed wound")
	body.heal_all(100)
	ui.select_part("torso")
	test.expect(not diagram.is_processing() and ui.next_button.disabled,"Healed wounds clear all marks")
	await capture("body_healed",game.journal)
	body.apply_hit("hand_r",12)
	body.apply_hit("neck",100)
	ui.select_part("torso")
	test.expect(ui.treat_button.disabled and ui.summary.text.contains("颈部急救"),"Neck emergency does not enable other healthy parts")
	await test.click(ui.next_button)
	test.expect(ui.selected_part=="neck" and not ui.treat_button.disabled,"Find emergency neck wound")
	await test.key(KEY_H)
	ui.refresh()
	test.expect(body.neck_timer<0 and body.parts.neck.destroyed and ui.treat_button.disabled,"H stops bleeding without restoring lost part")
	var left:=inv.get_item_count("bandage")
	inv.remove_item("bandage",left)
	ui.select_part("hand_r")
	test.expect(ui.treat_button.disabled and ui.treat_button.text.contains("缺少绷带"),"No supplies disables bandage")
	inv.add_item("bandage",bandages)
	body.reset_full()
	ui.select_part("torso")

func run(main: Node) -> void:
	game = main
	test.game = game
	var screen: StartScreen = game.start_screen
	await capture("start", screen)
	check_home(screen)
	await test.click(screen.create_button)
	await capture("create", screen.new_overlay)
	screen.create_cancel.grab_focus()
	await test.key(KEY_TAB)
	test.expect(screen.name_input.has_focus(), "Tab wraps inside create dialog")
	await test.key(KEY_TAB)
	test.expect(screen.create_confirm.has_focus(), "Tab moves directly from the name to creation")
	await test.key(KEY_ESCAPE)
	test.expect(not screen.new_overlay.visible and screen.create_button.has_focus(), "Esc returns to the new character button")
	await test.click(screen.create_button)
	screen.name_input.text = "烟雨行舟"
	await test.click(screen.create_confirm)
	await capture("roster", screen)
	check_home(screen)
	screen.create_button.grab_focus()
	await test.key(KEY_TAB)
	test.expect(screen.delete_button.has_focus(), "Tab goes directly from create to delete in the roster")
	await test.click(screen.delete_button)
	screen.delete_confirm.grab_focus()
	await test.key(KEY_TAB)
	test.expect(screen.delete_cancel.has_focus(), "Tab wraps inside delete confirmation")
	await test.key(KEY_ESCAPE)
	test.expect(not screen.delete_overlay.visible and screen.delete_button.has_focus(), "Cancel returns focus without deleting")
	await test.click(screen.settings_button)
	await test.key(KEY_TAB)
	test.expect(game.settings_ui.is_ancestor_of(game.get_viewport().gui_get_focus_owner()), "Tab stays in settings")
	await test.key(KEY_ESCAPE)
	test.expect(not game.settings_ui.visible and not game.running and screen.settings_button.has_focus(), "Settings returns to selection")
	await test.click(screen.start_button)
	test.expect(game.running, "Start button enters the selected character")
	await capture("world", game.hud)
	# 路标与附近人物必须同时出现。随机出生的山路上不一定有人。
	game.player.position=GameData.BONFIRE+Vector2(0,96)
	game.fog.reveal(game.player.position,game.fog.radius_world())
	game._update_camera(0)
	game.camera.reset_smoothing()
	game.set_waypoint(game.player.position+Vector2(900,400),"远山营地",false)
	await capture("waypoint", game.hud)
	var sight:NpcSightUI=game.npc_sight_ui
	test.expect(sight.visible and not sight.get_global_rect().intersects(game.hud.waypoint_banner()), "Waypoint clears sight cards")
	test.expect(not sight.get_global_rect().intersects(game.hud.player_panel.get_global_rect()), "Sight cards clear portrait")
	game.clear_waypoint(false)
	await test.key(KEY_I)
	var bag:InventoryUI=game.inventory_ui
	await test.click(bag.slots[0])
	test.expect(not bag.scroll.get_v_scroll_bar().visible, "Starter bag has no scrolling past empty cells")
	test.expect(bag.selected_id=="currency" and bag.detail_use.disabled, "Mortal cannot absorb stones")
	await test.click(bag.category_buttons[InventoryUI.Category.GU])
	test.expect(bag.selected_id=="" and bag.detail_drop.disabled and bag.detail_use.disabled, "No hidden selection in empty category")
	await test.click(bag.category_buttons[InventoryUI.Category.ALL])
	await test.key(KEY_ESCAPE)
	await test.key(KEY_Q)
	await capture("mortal",game.journal)
	var frame:=journal_bounds()
	var tab_size:Vector2=game.journal.tabs.character.size
	await test.key(KEY_ESCAPE)
	CanonTests.prepare_cultivator(game)
	await test.key(KEY_Q)
	var aperture:ApertureUI=game.aperture_ui
	test.expect(aperture.absorb_button.disabled and aperture.bind_button.disabled and aperture.move_buttons.bag.disabled, "Full sea and empty Gu list disable unavailable actions")
	game.get_node("/root/Gus").add_gu("moon_blade")
	await test.key(KEY_C)
	for key in ["character", "aperture", "body", "refinement", "inventory", "elements", "journey", "pilgrimage", "map"]:
		await test.click(game.journal.tabs[key])
		test.expect(game.paused and game.journal.active_page==key, "Activate " + key)
		await capture(key,game.journal)
		test.expect(journal_bounds()==frame, "Journal panel, header, content and tabs stay in place on " + key)
		test.expect(game.journal.tabs[key].size==tab_size, "Uniform journal tab size on " + key)
		var current:Array=game.journal.tabs.values().filter(func(tab:Button): return tab.theme_type_variation=="CurrentTab")
		test.expect(current==[game.journal.tabs[key]], "Only the open page is highlighted on " + key)
		test.expect(game.journal.footer.get_line_count()==1 and game.journal.panel.get_global_rect().encloses(game.journal.footer.get_global_rect()), "Page hint fits on " + key)
		if key=="body": await check_body()
		if key=="aperture":
			test.expect(not aperture.bind_button.disabled and aperture.move_buttons.aperture.disabled, "Only valid destinations and bindings are enabled")
			await test.click(aperture.move_buttons.bag)
			test.expect(aperture.bind_button.disabled and not aperture.move_buttons.aperture.disabled, "Carried Gu cannot be bound")
			await test.click(aperture.move_buttons.aperture)
			test.expect(not aperture.bind_button.disabled, "Returning Gu restores binding")
		if key=="elements":
			var skills:ElementUI=game.journal.pages.elements
			skills.search.text="月光蛊"
			skills.search.text_changed.emit(skills.search.text)
			test.expect(skills.cards.moon_blade.visible and not skills.cards.copper_skin.visible, "Skill keyword filters the list")
			skills.search.clear()
			skills.search.text_changed.emit("")
			test.expect(skills.cards.copper_skin.visible, "Clearing restores the list")
		if key=="inventory":
			await test.click(bag.slots[0])
			test.expect(bag.detail_use.disabled and bag.detail_use.text=="真元已满", "Full sea prevents stone use")
			game.player.aperture.essence-=5.0
			bag.refresh_inventory()
			test.expect(not bag.detail_use.disabled, "Awakened character with missing essence can use stones")
			await capture("item",bag)
			await test.click(bag.detail_use)
			test.expect(bag.detail_use.disabled and game.player.aperture.stone_reserve>0, "Pending stone prevents duplicate use")
	await test.click(game.minimap_ui.nav_buttons.world)
	await capture("regions",game.journal)
	test.expect(game.minimap_ui.world_atlas.is_visible_in_tree() and game.minimap_ui.nav_buttons.world.theme_type_variation=="SelectedButton", "World atlas marks the selected map view")
	var region_info:String=game.minimap_ui.info.get_parsed_text()
	test.expect(region_info.begins_with(WorldLore.REGIONS[game.minimap_ui.world_atlas.selected].name+"\n\n") and not region_info.contains("\\n"), "Region name and description occupy separate paragraphs")
	var atlas:WorldAtlas=game.minimap_ui.world_atlas
	await test.pointer(atlas.global_position+atlas.regions.east.get_center(),MOUSE_BUTTON_LEFT)
	test.expect(atlas.selected=="east" and game.minimap_ui.eastern.is_visible_in_tree(), "East label opens the sea chart")
	await capture("east",game.journal)
	await test.click(game.minimap_ui.eastern.world_button)
	test.expect(atlas.is_visible_in_tree() and game.minimap_ui.info.get_parsed_text().begins_with("东海"), "Returning from the chart preserves the east heading")
	await test.pointer(atlas.global_position+atlas.regions.south.get_center(),MOUSE_BUTTON_LEFT)
	test.expect(game.minimap_ui.southern.is_visible_in_tree(), "South label opens the regional atlas")
	game.minimap_ui.set_mode("local")
	await test.click(game.minimap_ui.south_button)
	test.expect(game.minimap_ui.southern.is_visible_in_tree(), "Southern border map opens")
	await capture("south",game.journal)
	await test.key(KEY_ESCAPE)
	await test.key(KEY_K)
	await capture("compendium",game.compendium_ui)
	test.expect(game.compendium_ui.detail.text.count("开窍消耗")==1, "Ritual description has one heading")
	await test.click(game.compendium_ui.close_button)
	test.expect(not game.compendium_ui.visible and game._can_act(), "Compendium close resumes play")
	await test.key(KEY_K)
	await test.key(KEY_ESCAPE)
	test.expect(not game.compendium_ui.visible and game._can_act(), "Compendium Esc resumes play")
	await test.key(KEY_R)
	test.expect(game.refine_layer.visible and game.paused,"R opens refinement")
	test.expect(game.refine_absorb.disabled and game.refine_absorb.visible, "Refinement also shows pending stone status")
	await capture("refine",game.refine_layer)
	await test.key(KEY_ESCAPE)
	await test.key(KEY_ESCAPE)
	test.expect(game.pause_layer.visible and not game.refine_layer.visible, "Esc toggles pause after refinement closes")
	await capture("pause",game.pause_layer)
	await test.key(KEY_O)
	await capture("settings",game.settings_ui)
	await test.key(KEY_ESCAPE)
	test.expect(game.pause_layer.visible and game.paused and not game.settings_ui.visible, "Settings restores pause")
	await test.key(KEY_ESCAPE)
	game.village_ui.show_service("shop")
	await capture("shop",game.village_ui)
	test.expect(game.village_ui.visible and not game.hud.player_panel.is_visible_in_tree(),"Shop hides player HUD")
	game.village_ui.close()
	print("UILAYOUTTEST checked=%d failures=%s" % [test.checked,str(test.failures)])
	game.get_tree().quit()
