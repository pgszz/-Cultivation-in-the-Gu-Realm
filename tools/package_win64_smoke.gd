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
	await process_frame
	var screen = game.start_screen
	if not check(screen.is_visible_in_tree() and not game.running, "menu"): return
	if not restart:
		if not check(screen.selected_id.is_empty() and screen.start_button.disabled, "empty roster"): return
		await shot("01-menu")
		await click(screen.create_button)
		if not check(screen.new_overlay.visible and screen.name_input.has_focus(), "create dialog"): return
		screen.name_input.text = "青竹行客"
		await click(screen.create_confirm)
	if not check(screen.identity.text == "青竹行客" and not screen.start_button.disabled, "selected character"): return
	await shot("07-restart" if restart else "02-roster")
	var prior = game.character_saves.load_character(screen.selected_id)
	await click(screen.start_button)
	if not check(game.running and game.player.visible and game.player.aperture.rank == 0 and not game.player.aperture.is_open(), "play as mortal"): return
	var pos: Vector2 = game.player.position
	if restart:
		if not check(prior.play_time > 0 and pos.distance_to(Vector2(prior.position[0], prior.position[1])) < 1.0, "loaded last position " + str(pos)): return
		await shot("08-resume")
	else:
		await shot("03-world")
		await key(KEY_D, true)
		await create_timer(0.65).timeout
		await key(KEY_D, false)
		if not check(game.player.position.x > pos.x + 4.0, "walk D " + str(pos) + " -> " + str(game.player.position)): return
		await shot("04-walk")
		await tap(KEY_I)
		if not check(game.journal.visible and game.journal.active_page == "inventory", "inventory"): return
		await shot("05-bag")
		await tap(KEY_M)
		if not check(game.journal.visible and game.journal.active_page == "map", "map"): return
		await shot("06-map")
		await tap(KEY_ESCAPE)
		if not check(not game.journal.visible and not game.paused, "back to world"): return
	if not failed:
		print("WIN64_SMOKE ", args[2], " checked=", count, " failures=[]")
		root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
