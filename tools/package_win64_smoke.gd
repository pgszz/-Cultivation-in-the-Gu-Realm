extends SceneTree

# Standalone window check. Loaded externally by the extracted release, never shipped.
var game
var output: String
var count := 0
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> bool:
	count += 1
	if not ok:
		failed = true
		push_error(label)
		quit(1)
	else:
		print("PASS ", label)
	return ok

func shot(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	check(img != null and img.save_png(output.path_join(label + ".png")) == OK, "screenshot " + label)

func click(button: Control) -> void:
	await process_frame
	await process_frame
	var center := button.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = center
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
	await process_frame
	if game.start_screen.loading.visible:
		await game.start_screen.loading.finished
	await process_frame

func key(code: int, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	await process_frame
	await process_frame

func tap(code: int) -> void:
	await key(code, true)
	await key(code, false)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not check(args.size() == 3 and OS.get_user_data_dir().replace("\\", "/").to_lower() == args[1].to_lower(), "isolated user directory"): return
	output = args[0]
	var restart := args[2] == "restart"
	if not check(OS.has_feature("release") and not OS.has_feature("editor") and OS.has_feature("x86_64"), "release x86_64"): return
	game = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(game)
	current_scene = game
	await process_frame
	if not restart: await shot("00-loading")
	await game.wait_for_world()
	await process_frame
	await process_frame
	var screen = game.start_screen
	if not check(screen.is_visible_in_tree() and not game.running, "menu"): return
	if not restart:
		if not check(screen.selected_id.is_empty() and screen.start_button.disabled, "empty roster"): return
		await shot("01-menu")
		await click(screen.create_button)
		if not check(screen.new_overlay.visible and screen.name_input.has_focus(), "create dialog"): return
		if not check(screen.choices.size() == 12 and screen.choices.has("straw"), "twelve portrait options"): return
		await click(screen.choices.straw.get_parent())
		if not check(screen.guise == "straw" and screen.walking.likeness == "straw" and screen.sketch.texture != null, "choose rain cloak and matching preview"): return
		await shot("01b-portrait")
		screen.name_input.text = "青竹行客"
		await click(screen.create_confirm)
	if not check(screen.identity.text == "青竹行客" and not screen.start_button.disabled, "selected character"): return
	await shot("07-restart" if restart else "02-roster")
	var prior = game.character_saves.load_character(screen.selected_id)
	await click(screen.start_button)
	if not check(game.running and game.player.visible and game.player.aperture.rank == 0 and not game.player.aperture.is_open(), "play as mortal"): return
	if not check(prior.profile.get("likeness") == "straw" and game.player.likeness == "straw" and game.player.attire == "parts1/6/7/1/12/1", "selected look on disk and in the world"): return
	if not check(game.population.actors.size() == 111 and game.population.locals.size() == 76 and game.population.streets.stations.size() == 76, "travellers and new neighbours"): return
	if not check(game.wildlife.slots.size() == 102, "wildlife slots in five regions"): return
	var pos: Vector2 = game.player.position
	if restart:
		if not check(prior.play_time > 0 and pos.distance_to(Vector2(prior.position[0], prior.position[1])) < 1.0, "loaded last position " + str(pos)): return
		if not check(game.weather.now >= prior.day_time and game.weather.now == game.day_time and game.weather.forecast(game.weather.region) == game.weather.kind, "calendar and live weather restored"): return
		if not check(game.waypoint_name == "归帆埠" and game.waypoint_layer == 0 and game.world.travel_guide.update(game), "saved route and flag restored"): return
		await shot("08-resume")
		var life = game.population.streets
		var worker = game.population.actors.neighbor_e_lantern_0
		var partner = life.friend_of(worker)
		var item: Dictionary = life.keepsakes.plans.get(worker.resident_id, {})
		if not check(item.get("thanks", false) and item.get("own", false) and item.get("choice", -1) == 0, "private reason and design after restarting the executable"): return
		if not check(item.progress >= 1.99999 and item.day == -1 and life.keepsakes.design_for(partner).is_empty(), "unfinished work saved without telling the recipient"): return
		if not check(not worker.social.met and not partner.social.met and not partner.carried_items.has("bandage"), "independent care and bandage cost survive reopening"): return
	else:
		await shot("03-world")
		if not check(game.weather.period == "早晨" and game.weather.kind == "clear" and game.hud.player_panel.weather_button.is_visible_in_tree(), "clear morning on the HUD"): return
		await tap(KEY_T)
		var forecast = game.journal.pages.journey.weather_page
		var stopped: float = game.day_time
		var seen = game.fog.explored_on(0).keys()
		if not check(game.paused and forecast.is_visible_in_tree() and forecast.cells.size() == 5, "open five-region weather forecast"): return
		await click(forecast.cells.east[4].button)
		if not check(forecast.timing.text.contains("东海") and game.day_time == stopped, "sample future weather without advancing date"): return
		await shot("03b-weather")
		if not check(pos == game.player.position and seen == game.fog.explored_on(0).keys(), "forecast leaves exploration unchanged"): return
		await tap(KEY_T)
		if not check(not game.paused and not game.journal.visible and game.weather.now == game.day_time, "resume from weather forecast"): return
		# New characters start beside a randomly selected site. Test a walkable direction.
		var moved := false
		for move in [[KEY_D, Vector2.RIGHT], [KEY_A, Vector2.LEFT], [KEY_S, Vector2.DOWN], [KEY_W, Vector2.UP]]:
			var goal: Vector2 = pos + move[1] * 24
			if game.world.collides(goal.x, goal.y, game.player.radius): continue
			await key(move[0], true)
			await create_timer(0.45).timeout
			await key(move[0], false)
			var delta: Vector2 = game.player.position - pos
			moved = delta.dot(move[1]) > 4.0
			if moved: break
		if not check(moved, "walk WASD " + str(pos) + " -> " + str(game.player.position)): return
		# Let the last walking step reach the normal 0.15 s sight refresh before pausing.
		var stopped_at: Vector2 = game.player.position
		await create_timer(0.25).timeout
		if not check(stopped_at == game.player.position, "stationary before taking exploration baseline"): return
		await shot("04-walk")
		await tap(KEY_C)
		if not check(game.journal.active_page == "character" and game.character_ui.visible and game.character_ui.guise.text.contains("山雨") and game.character_ui.portrait.texture == game.hud.player_panel.portrait.texture, "C page and HUD retain portrait"): return
		await shot("04b-character")
		await tap(KEY_I)
		if not check(game.journal.visible and game.journal.active_page == "inventory", "inventory"): return
		await shot("05-bag")
		await tap(KEY_M)
		if not check(game.journal.visible and game.journal.active_page == "map", "map"): return
		await shot("06-map")
		var atlas = game.minimap_ui
		var standing: Vector2 = game.player.position
		var kept = game.fog.explored_on(0).keys()
		await click(atlas.nav_buttons.world)
		if not check(atlas.mode == "world" and atlas.world_atlas.region_counts.size() == 5 and atlas.world_directory.entries.size() >= 203, "five regions and directory"): return
		if not check(atlas.world_atlas.painted and atlas.world_atlas.regions.size() == 5, "opens on the painted map with five regions"): return
		await shot("06b1-painting")
		await click(atlas.art_button)
		if not check(not atlas.world_atlas.painted and atlas.world_atlas.regions.size() == 5 and not atlas.world_atlas.hit_points.is_empty(), "switch to terrain map with five regions and real sites"): return
		await shot("06b-atlas")
		await click(atlas.art_button)
		if not check(atlas.world_atlas.painted and atlas.world_atlas.regions.size() == 5 and standing == game.player.position, "return to scroll without moving"): return
		var directory = atlas.world_directory
		var field = directory.search
		var neighbours := -1
		for i in directory.category.item_count:
			if directory.category.get_item_text(i) == "街坊寻访": neighbours = i
		if not check(neighbours >= 0, "visiting filter available"): return
		directory.category.select(neighbours)
		directory.category.item_selected.emit(neighbours)
		if not check(directory.folk_doors.size() == 133 and atlas.world_atlas.matches.size() == 57, "133 neighbours in 19 districts"): return
		for lookup in [["西漠 修井匠","韩逐砂","house:road_w_han_post"],["阿箬","阿箬","house:road_guyue_post"]]:
			field.grab_focus()
			field.text = lookup[0]
			field.text_changed.emit(field.text)
			await tap(KEY_ENTER)
			if not check(atlas.world_atlas.chosen.get("id") == lookup[2] and atlas.info.text.contains(lookup[1]) and atlas.site_art.visible and atlas.site_art.texture != null and atlas.site_mark.text == "标记驿站", "person and postal desk " + lookup[1]): return
		await shot("06b1-visitor")
		directory.category.select(0)
		directory.category.item_selected.emit(0)
		field.grab_focus()
		field.text = "阿箬"
		field.text_changed.emit(field.text)
		await tap(KEY_ENTER)
		if not check(atlas.world_atlas.chosen.get("id") == "house:road_guyue_post" and atlas.info.text.contains("林正青、阿箬、古月小苓、古月平川"), "street roster through global search"): return
		field.grab_focus()
		field.text = "赌石坊"
		field.text_changed.emit(field.text)
		await tap(KEY_ENTER)
		if not check(atlas.world_atlas.chosen.get("id") == "shangliang" and atlas.site_street.text == "商区街图", "search city service and approach"): return
		await click(atlas.site_street)
		if not check(game.shang_city.ui.visible and game.shang_city.ui.street_map.targets.size() == 6 and not game.shang_city.active and standing == game.player.position, "preview five shops and south gate without travelling"): return
		await shot("06b1-city")
		await tap(KEY_ESCAPE)
		if not check(not game.shang_city.ui.visible, "close city preview"): return
		if not game.journal.visible: await tap(KEY_M)
		if atlas.mode != "world": await click(atlas.nav_buttons.world)
		if not check(game.journal.visible and atlas.mode == "world", "return to atlas"): return
		directory.set_scope("")
		var supply_index := -1
		for i in directory.category.item_count:
			if directory.category.get_item_text(i) == "在售补给": supply_index = i
		if not check(supply_index >= 0, "shop filter available"): return
		directory.category.select(supply_index)
		directory.category.item_selected.emit(supply_index)
		field.grab_focus()
		field.text = "月兰花瓣"
		field.text_changed.emit(field.text)
		await tap(KEY_ENTER)
		if not check(directory.offers.size() == 17 and directory.offers.has(atlas.world_atlas.chosen.get("id")), "seventeen matching merchants and selected door"): return
		if not check(atlas.site_art.texture != null and atlas.info.text.contains("月兰花瓣 ×10 · 1 元石") and atlas.site_mark.is_visible_in_tree(), "counter illustration and price per pack"): return
		await shot("06b2-supplies")
		var counter: Vector2 = atlas.world_atlas.chosen.target
		# Very close goals use a direct heading. A southern start can never be next to an eastern shop.
		if standing.distance_to(counter) < 384:
			directory.set_scope("east")
			field.grab_focus()
			await tap(KEY_ENTER)
			if not check(directory.offers.size() == 4 and directory.offers.has(atlas.world_atlas.chosen.get("id")), "select a distant eastern offer"): return
			counter = atlas.world_atlas.chosen.target
		await click(atlas.site_mark)
		if not check(atlas.mode == "local" and game.waypoint == counter and game.world.travel_guide.update(game), "mark and plan route to a seller"): return
		await click(atlas.nav_buttons.world)
		directory.set_scope("")
		directory.category.select(0)
		field.grab_focus()
		field.text = "归帆埠"
		field.text_changed.emit(field.text)
		await tap(KEY_ENTER)
		if not check(atlas.world_atlas.chosen.get("id") == "e_sail" and atlas.site_mark.is_visible_in_tree(), "find Eastern Sea port"): return
		await shot("06c-port")
		if not check(atlas.site_street.is_visible_in_tree(), "available street chart"): return
		await click(atlas.site_street)
		await shot("06c1-street")
		if not check(atlas.world_atlas.streets.texture != null, "street terrain rendered"): return
		field.grab_focus()
		field.text = "归帆埠草药屋"
		field.text_changed.emit(field.text)
		await tap(KEY_ENTER)
		if not check(atlas.world_atlas.chosen.get("id") == "house:road_e_sail_clinic" and atlas.site_art.visible and atlas.site_art.texture != null, "clinic door and illustration"): return
		await shot("06c2-clinic")
		var door: Vector2 = atlas.world_atlas.chosen.target
		await click(atlas.site_mark)
		if not check(atlas.mode == "local" and game.waypoint == door and game.world.travel_guide.update(game), "route to clinic doorstep"): return
		await click(atlas.nav_buttons.world)
		atlas.world_directory.category.select(0)
		field.grab_focus()
		field.text = "归帆埠"
		field.text_changed.emit(field.text)
		await tap(KEY_ENTER)
		if not check(atlas.world_atlas.chosen.get("id") == "e_sail", "return to harbour"): return
		await click(atlas.site_mark)
		if not check(atlas.mode == "local" and game.waypoint_name == "归帆埠" and game.world.travel_guide.update(game), "mark port and plan a real route"): return
		if not check(standing == game.player.position and kept == game.fog.explored_on(0).keys(), "no teleport or fog disclosure"): return
		await click(atlas.nav_buttons.world)
		await click(atlas.chart_fit)
		await shot("06d-route")
		await tap(KEY_ESCAPE)
		if not check(not game.journal.visible and not game.paused, "back to world"): return
		# Isolated release fixture. Only the two distant neighbours move to their work location.
		# The actual player position, calendar, waypoint and exploration record are untouched.
		var life = game.population.streets
		var worker = game.population.actors.neighbor_e_lantern_0
		var partner = life.friend_of(worker)
		worker.position = worker.route[3]
		worker.route_index = 3
		partner.position = worker.position + Vector2(20, 0)
		worker.hp = worker.max_hp * 0.55
		partner.ensure_possessions()
		partner.carried_items.bandage = 1
		if not check(life._aid(partner, worker, 0.2) and not partner.carried_items.has("bandage"), "one neighbour spends a bandage on the other"): return
		var old_clock: float = game.population.day_clock
		game.population.day_clock = 490.0
		for i in 10: life.keepsakes.work(worker, partner, 0.2)
		game.population.day_clock = old_clock
		if not check(life.keepsakes.working(worker) and life.keepsakes.design_for(worker)[1] == "摇尾鱼灯", "autonomous thank-you gift in progress"): return
		if not check(life.keepsakes.design_for(partner).is_empty() and not worker.social.met and not partner.social.met, "no private intentions or player acquaintance invented"): return
		if not check(standing == game.player.position and game.waypoint_name == "归帆埠", "work fixture preserves the player and route"): return
	if not failed:
		print("WIN64_SMOKE ", args[2], " checked=", count, " failures=[]")
		root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
