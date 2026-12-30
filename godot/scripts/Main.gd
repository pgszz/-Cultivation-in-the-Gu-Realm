extends Node2D

## 青茅山 · Godot 4.3 可玩版主控。
## 初版包含：世界、玩家、敌人、弹道、元素反应、捕获、炼化、转数、存档。

var character_saves := CharacterSaves.new()
var character_id := ""
var character_name := ""
var awakening_ui: AwakeningUI
var SAVE_PATH: String:
	get: return character_saves.path_for(character_id)
var start_screen: StartScreen
var death_note: Label
var save_error_dialog: AcceptDialog
var death_persisted := false
var death_reason := "气血耗尽"
var dev_console: DevConsole
const TILE := GameData.TILE

signal world_ready
var world: World
var world_built:=false
var shang_city: ShangCity
var player: Player
var fx: Fx
var top: TopLayer
var vitals: WorldVitals
var hud: HUD
var camera: Camera2D
var weather_view: WeatherView
var weather_audio: WeatherAudio
var motion_audio: MotionAudio
var enemies_root: Node2D

var enemies: Array[Enemy] = []
var wildlife := WildlifeSystem.new()
var ground_drops: GroundDrops
var combat:=CombatFlow.new()
var population := PopulationSystem.new()
var projectiles: Array = []
var streams:=StreamCombat.new()
var pending_melee: Array = []

var running := false
var paused := false
var started := false
var quest_done := false
var timeline := MountainJourney.new()
var weather := WeatherSystem.new()
var wolf_signs: WolfSigns
var ren_zu_page := 0
var captures := 0
var refined := 0
var kills := 0
var logs: Array = []

var day_time := MountainJourney.START
var save_t := 0.0
var shake := 0.0
var _shake_phase:=0.0

var start_layer: CanvasLayer
var refine_layer: CanvasLayer
var death_layer: CanvasLayer
var pause_layer: CanvasLayer
var refine_list: VBoxContainer
var refine_scroll: ScrollContainer
var refine_absorb: Button
var refine_absorb_retry:=false
var refine_progress_bar: ProgressBar
var refine_progress_label: Label
var refining := false
var refine_target := -1
var refine_elapsed := 0.0

var ui_layer: CanvasLayer
var character_ui: CharacterUI
var inventory_ui: InventoryUI
var settings_ui: SettingsUI
var minimap_ui: MiniMapUI
var compendium_ui: CompendiumUI
var body_ui: BodyUI

var npc: Npc
var target_hint: Enemy
var last_zone := ""
var zone_banner_time := 0.0
var zone_banner_text := ""
var poi_cd := {}
var visited_sites := {}
var claimed_camps := {}
var commissions := CommissionLedger.new()
var low_quality := false
var fps_smooth := 60.0
var play_time := 0.0
var social_time := 0.0
var bubbles := NpcBubbles.new()
var low_fps_timer := 0.0
var fps_cap_30 := false
var performance_testing := false
var npc_quest_state := 0

var journal: JournalUI
var village_ui: VillageUI
var npc_inspect_ui: NpcInspectUI
var npc_sight_ui: NpcSightUI
var _world_attack_held := false
var _pointer_position:=Vector2.ZERO
var _pointer_frame:=-1
var fog: FogOfWar
var residents: Dictionary = {}
var zoom_level := 1.0
const ZOOM_SECONDS:=0.108
var _zoom_from:=1.0
var _zoom_elapsed:=ZOOM_SECONDS
var meditating := false
var meditation_seconds := 0.0
var reaction_events: Array = []
var aperture_ui: ApertureUI
var cave_gu_claimed := false
var jade_gu_purchased := false
var gu_shop_purchased := {}
var current_house_id := ""
var current_house_name := ""
var outdoor_return := Vector2.ZERO
var waypoint := Vector2.ZERO
var waypoint_name := ""
var waypoint_notified := false
var waypoint_layer := 0
var waypoint_counter := ""
var last_action_message := ""

var _rng := RandomNumberGenerator.new()
var _tone_cache := {}
var _sfx_pool: Array[AudioStreamPlayer] = []

func _set_layer_limits(value:int) -> void:
	var area:=TerrainLayers.bounds(value)
	camera.limit_left=int(area.position.x)
	camera.limit_top=int(area.position.y)
	camera.limit_right=int(area.end.x)
	camera.limit_bottom=int(area.end.y)

func wait_for_world() -> void:
	if not world_built: await world_ready

func _ready() -> void:
	set_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	combat.game=self
	get_tree().auto_accept_quit=false
	get_window().theme=UIStyle.field_theme()
	character_saves.import_legacy()
	_rng.randomize()
	y_sort_enabled = true
	ground_drops=GroundDrops.new()
	wolf_signs=WolfSigns.new()
	var overlay:=CanvasLayer.new()
	overlay.layer=115
	add_child(overlay)
	var travel:=WorldLoading.new()
	overlay.add_child(travel)
	motion_audio=MotionAudio.new()
	motion_audio.game=self
	add_child(motion_audio)
	world=await travel.prepare()
	add_child(world)
	_build_fx()
	_build_player()
	_build_enemies_root()
	wildlife.setup(self)
	population.setup(self)
	timeline.restore(self,{})
	_build_top()
	_build_npc()
	_build_camera()
	_build_hud()
	_build_weather()
	_build_fog()
	_build_ui_overlays()
	weather_audio=WeatherAudio.new()
	weather_audio.game=self
	add_child(weather_audio)
	shang_city=ShangCity.new()
	shang_city.setup(self)
	world.shang=shang_city
	ground_drops.setup(self)
	_build_menus()
	_update_camera(0.0)
	player.visible = false
	overlay.hide()
	overlay.queue_free()
	set_process(true)
	set_process_input(true)
	set_process_unhandled_input(true)
	process_mode = Node.PROCESS_MODE_ALWAYS
	world_built=true
	world_ready.emit()

	var args := OS.get_cmdline_user_args()
	if "--startup-report" in args: _report_startup_ready.call_deferred()
	if "--autostart" in args: start_game.call_deferred()


func _report_startup_ready() -> void:
	await RenderingServer.frame_post_draw
	if not is_instance_valid(start_screen) or not start_screen.is_visible_in_tree():
		push_error("Character selection did not become visible during startup.")
		return
	print("GUDAO_STARTUP_READY")
	if "--exit-after-report" in OS.get_cmdline_user_args(): get_tree().quit()


func _build_fx() -> void:
	fx = Fx.new()
	fx.name = "Fx"
	fx.game=self
	fx.z_index = 10
	add_child(fx)


func _build_player() -> void:
	player = Player.new()
	player.name = "Player"
	player.game = self
	add_child(player)
	player.position = Vector2((GameData.VILLAGE.x + 1) * TILE, (GameData.VILLAGE.y + 2) * TILE)
	player.reset_stats_for_rank(1)


func _build_enemies_root() -> void:
	enemies_root = Node2D.new()
	enemies_root.name = "Enemies"
	enemies_root.y_sort_enabled = true
	add_child(enemies_root)


func _build_top() -> void:
	wolf_signs.setup(self)
	WarPost.new().setup(self)
	for foreground in [false,true]:
		var signs:=MountainSigns.new()
		signs.game=self
		signs.foreground=foreground
		signs.z_index=8 if foreground else -3
		add_child(signs)
		var ice:=IceField.new()
		ice.game=self
		ice.foreground=foreground
		ice.z_index=9 if foreground else -2
		add_child(ice)
	top = TopLayer.new()
	top.name = "TopLayer"
	top.game = self
	# 发光的刃口、喷流、飘字保留原色。跟随世界相机，仍由上面的探索雾遮挡。
	var luminous:=CanvasLayer.new()
	luminous.name="SpellLight"
	luminous.layer=2
	luminous.follow_viewport_enabled=true
	add_child(luminous)
	luminous.add_child(top)


func _build_npc() -> void:
	npc = Npc.new()
	npc.game=self
	npc.name = "GuMasterAqing"
	npc.configure_combat()
	npc.position = GameData.BONFIRE + Vector2(186, 104)
	add_child(npc)
	var people:Array=[["clinic","药堂医者"],["shop","商铺伙计"],["archive","学堂执事"]]
	for house in SettlementData.HALLS+SettlementData.HOUSES+TravelSettlements.by_id().values():
		if house.resident!="": people.append([house.id,house.resident])
	for data in people:
		var person := Npc.new()
		person.game=self
		person.resident_id=data[0]
		person.npc_name=data[1]
		var info:=StreetFolk.profile(person.resident_id)
		if not info.is_empty():
			person.settlement_id=info.town
			person.npc_name=info.name
		person.configure_combat()
		person.position=HouseInterior.ORIGIN+Vector2(180,-160)
		person.visible=false
		add_child(person)
		residents[data[0]]=person
	for data in SettlementData.PEOPLE:
		var person:=Npc.new()
		person.game=self
		person.resident_id=data.id
		person.npc_name=data.name
		person.configure_combat()
		person.outdoors=true
		person.settlement_id=data.clan
		person.position=data.pos
		person.visible=false # 开始游玩后由 FogOfWar 按当前视野显示。
		add_child(person)
		residents[data.id]=person


func _build_camera() -> void:
	camera = Camera2D.new()
	camera.name = "Camera"
	_set_layer_limits(0)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	add_child(camera)
	camera.make_current()
	camera.position = player.position


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	hud = HUD.new()
	hud.theme=get_window().theme
	hud.game = self
	hud.name = "HUD"
	layer.add_child(hud)


func _build_weather() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	weather_view=WeatherView.new()
	weather_view.game=self
	weather_view.surface.game=self
	add_child(weather_view.surface)
	layer.add_child(weather_view)


# ------------------------------------------------------------------ UI

func _build_fog() -> void:
	var layer := CanvasLayer.new()
	layer.layer=3
	add_child(layer)
	vitals=WorldVitals.new()
	vitals.name="WorldVitals"
	vitals.game=self
	layer.add_child(vitals)
	fog=FogOfWar.new()
	fog.game=self
	layer.add_child(fog)


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _menu_layer(layer_index: int) -> CanvasLayer:
	var cl := CanvasLayer.new()
	cl.layer = layer_index
	add_child(cl)
	var bg := ColorRect.new()
	bg.color = UIStyle.SHADE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cl.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.theme=get_window().theme
	cl.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680 if layer_index in [6,9] else 470, 0)
	panel.add_theme_stylebox_override("panel", UIStyle.surface())
	center.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 34)
	margin.add_theme_constant_override("margin_right", 34)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	panel.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)
	cl.set_meta("vbox", vbox)
	return cl


func _build_ui_overlays() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 5
	add_child(ui_layer)
	npc_sight_ui=NpcSightUI.new()
	npc_sight_ui.theme=get_window().theme
	npc_sight_ui.game=self
	ui_layer.add_child(npc_sight_ui)
	journal = JournalUI.new()
	journal.game = self
	ui_layer.add_child(journal)
	settings_ui = _make_settings_ui()
	settings_ui.visible = false
	settings_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var settings_layer:=CanvasLayer.new()
	settings_layer.layer=20
	add_child(settings_layer)
	settings_layer.add_child(settings_ui)
	compendium_ui = CompendiumUI.new()
	compendium_ui.visible = false
	compendium_ui.player = player
	compendium_ui.close_requested.connect(func(): _toggle_ui(compendium_ui))
	compendium_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(compendium_ui)
	village_ui = VillageUI.new()
	village_ui.game = self
	ui_layer.add_child(village_ui)
	npc_inspect_ui = NpcInspectUI.new()
	npc_inspect_ui.game = self
	ui_layer.add_child(npc_inspect_ui)
	awakening_ui=AwakeningUI.new()
	awakening_ui.game=self
	ui_layer.add_child(awakening_ui)
	# Each CanvasLayer starts a separate control hierarchy.
	for overlay in [journal,settings_ui,compendium_ui,village_ui,npc_inspect_ui,awakening_ui]:
		overlay.theme=get_window().theme


func open_journal(page: String) -> void:
	if not running or player.dead: return
	if shang_city!=null and shang_city.active and page=="map":
		compendium_ui.hide()
		shang_city.ui.open("travel")
		return
	if shang_city!=null and shang_city.ui.visible: shang_city.ui.close()
	if awakening_ui!=null and awakening_ui.visible: return
	settings_ui.close()
	compendium_ui.visible = false
	journal.open_page(page)


func _toggle_ui(which: Control) -> void:
	if which==settings_ui:
		if settings_ui.visible: settings_ui.close()
		else: open_settings()
		return
	var key := ""
	if which == character_ui: key = "character"
	elif which == inventory_ui: key = "inventory"
	elif which == body_ui: key = "body"
	elif which == minimap_ui: key = "map"
	if key != "":
		if journal.visible and journal.active_page == key:
			journal.close()
		else:
			open_journal(key)
		return
	if which!=compendium_ui: return
	_world_attack_held=false
	journal.close()
	compendium_ui.visible=not compendium_ui.visible
	paused=compendium_ui.visible
	if compendium_ui.visible: compendium_ui.refresh()


func _make_settings_ui() -> SettingsUI:
	var ui := SettingsUI.new()
	ui.game=self
	return ui


func open_settings() -> void:
	settings_ui.open()


func _build_menus() -> void:
	start_layer = CanvasLayer.new()
	start_layer.layer = 6
	add_child(start_layer)
	start_screen = StartScreen.new()
	start_screen.game = self
	start_screen.theme=get_window().theme
	start_layer.add_child(start_screen)
	save_error_dialog=AcceptDialog.new()
	save_error_dialog.title="存档未能写入"
	save_error_dialog.dialog_autowrap=true
	add_child(save_error_dialog)

	# 炼化
	refine_layer = _menu_layer(7)
	refine_layer.visible = false
	var rv: VBoxContainer = refine_layer.get_meta("vbox")
	var rt := UIStyle.title("炼化 · 以真元磨去蛊虫意志")
	rt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(rt)
	refine_list = VBoxContainer.new()
	refine_list.add_theme_constant_override("separation", 8)
	refine_list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	refine_scroll=ScrollContainer.new()
	refine_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	refine_scroll.follow_focus=true
	refine_scroll.custom_minimum_size.y=60
	rv.add_child(refine_scroll)
	refine_scroll.add_child(refine_list)
	refine_absorb=UIStyle.button("",func():
		refine_absorb_retry=not absorb_primeval_stone() and stone_absorption_blocker().is_empty()
		_sync_refine_absorb()
	)
	rv.add_child(refine_absorb)
	refine_progress_label = _label("", 15, Color("#d8e6d2"))
	refine_progress_label.visible = false
	rv.add_child(refine_progress_label)
	refine_progress_bar = UIStyle.meter(0,100,UIStyle.JADE)
	refine_progress_bar.custom_minimum_size = Vector2(0, 16)
	refine_progress_bar.visible = false
	rv.add_child(refine_progress_bar)
	var close := UIStyle.quiet_button("关闭（R）")
	close.custom_minimum_size = Vector2(0, 40)
	close.pressed.connect(close_refine)
	rv.add_child(close)

	# 死亡
	death_layer = _menu_layer(8)
	death_layer.visible = false
	var dv: VBoxContainer = death_layer.get_meta("vbox")
	var dt := UIStyle.title("角色已陨落",28,UIStyle.RED)
	dt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dv.add_child(dt)
	death_note=_label("角色已永久陨落，不能继续读取。\n可返回角色列表查看记录、删除或新建角色。", 15, Color("#d8e6d2"))
	dv.add_child(death_note)
	var respawn_btn := UIStyle.button("返回角色选择")
	UIStyle.primary(respawn_btn)
	respawn_btn.name = "ReturnCharacters"
	respawn_btn.custom_minimum_size = Vector2(0, 40)
	respawn_btn.pressed.connect(respawn)
	dv.add_child(respawn_btn)

	# 暂停
	pause_layer = _menu_layer(9)
	pause_layer.visible = false
	var pv: VBoxContainer = pause_layer.get_meta("vbox")
	var pt := UIStyle.title("暂 停")
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(pt)
	var resume := UIStyle.button("继续")
	resume.custom_minimum_size = Vector2(0, 40)
	resume.pressed.connect(func(): toggle_pause(false))
	UIStyle.primary(resume)
	pv.add_child(resume)
	var settings_button:=UIStyle.button("设置",open_settings)
	settings_button.name="SettingsButton"
	settings_button.custom_minimum_size.y=40
	pv.add_child(settings_button)
	if OS.is_debug_build():
		dev_console=DevConsole.new()
		dev_console.game=self
		add_child(dev_console)
		var debug_button:=UIStyle.button("开发调试台    F12",dev_console.open)
		debug_button.name="DevConsoleButton"
		debug_button.custom_minimum_size.y=40
		pv.add_child(debug_button)
	var reset := UIStyle.quiet_button("保存并返回角色选择")
	reset.name = "ReturnCharacters"
	reset.custom_minimum_size = Vector2(0, 40)
	reset.pressed.connect(return_to_characters)
	pv.add_child(reset)


# ------------------------------------------------------------------ 开始

func start_game(id: String = "") -> void:
	if started or start_screen.loading.visible:
		return
	if id.is_empty():
		id=start_screen.selected_id
		# No-argument starts are used by isolated development/test entries.
		if id.is_empty() and character_saves.entries().is_empty(): id=character_saves.create_character("青茅游子")
	var data:=character_saves.load_character(id)
	if data.is_empty():
		start_screen.refresh()
		start_screen.note.text=character_saves.last_error
		return
	_select_character(id,data)
	if not _load_save(data): return
	_start_play(bool(data.get("fresh",false)))

func _select_character(id:String,data:Dictionary) -> void:
	character_id=id
	character_name=str(data.get("profile",{}).get("name","旧角色"))
	player.likeness=PortraitArt.safe(data.get("profile",{}).get("likeness"))
	hud.player_panel.refresh()
	character_saves.remember_selection(id)

func enter_character(id:String,data:Dictionary) -> void:
	# 角色页已在后台校验磁盘快照。整个恢复过程保持 running=false，不推进饥饿、纪事或自动保存。
	var loading:=start_screen.loading
	if started or not loading.visible: return
	_select_character(id,data)
	await loading.stage("正在恢复人物、行囊与空窍")
	world.preparing_arrival=true
	data=RegionMigration.snapshot(data)
	_restore_character(data)
	var fresh:=bool(data.get("fresh",false))
	if not fresh:
		await loading.stage("正在恢复山川与地貌")
		await world.bake_loaded_map()
	await loading.stage("正在铺设山路与商道")
	await population.prepare_navigation()
	await loading.stage("正在安置山中居民与生灵")
	if not fresh: _restore_location(data,true)
	else: population.initialize(true)
	await loading.stage("正在绘制落脚处的山水与街巷")
	_snap_camera()
	await world.prepare_arrival()
	await loading.finish()
	_start_play(fresh)

func _start_play(fresh:bool) -> void:
	started = true
	running = true
	paused = false
	start_layer.visible = false
	player.visible = true
	_snap_camera()
	_spawn_initial_enemies()
	population.initialize()
	timeline.plan()
	hud.player_panel.refresh()
	if shang_city.active: population.set_visible(false)
	if fog.explored.is_empty(): fog.reveal(player.position,fog.radius_world())
	last_zone = world.zone_at(player.position)
	zone_banner_text = world.zone_name(last_zone)
	zone_banner_time = 2.4
	if fresh:
		var birthplace:=world.exploration_at(player.position)
		add_log("你在「%s」附近醒来。按 M 查看山川地表。"%birthplace.get("name",zone_banner_text),UIStyle.GOLD)
	add_log("近战时朝敌人按右键架招，临近命中可破招，立刻用左键反击。",UIStyle.JADE)
	if not player.aperture.is_open():
		add_log("按 Q 寻找古月山寨的开窍花海，也可自由探索。", UIStyle.GOLD)
	save_game()


func _spawn_initial_enemies() -> void:
	wildlife.initialize()
	# 月光蛊是家族培育，不进入野生掉落池。酒虫由隐蔽遗藏事件取得。


func _make_host(id: String, pos: Vector2) -> Enemy:
	if not WildlifeSystem.SPECIES.has(id): return null
	var e:=Enemy.new()
	e.world=world
	e.setup_custom(WildlifeSystem.species_data(id))
	e.set_meta("monster_id" if e.is_monster else "animal_id",id)
	e.position=pos
	return e


func random_spawn() -> void:
	wildlife.try_spawns()


# ------------------------------------------------------------------ 输入

# 一个地点只修改本次踏查和对应的领取标志或冷却。失败不能抹掉此前的踏查。
func _settle_site(id:String, visits:Dictionary, items:Dictionary, records:Dictionary={}, value:Variant=null) -> Dictionary:
	var known:=visits.has(id)
	var had_record:=records.has(id)
	var previous:Variant=records.get(id)
	if not known: visits[id]=true
	if value!=null: records[id]=value
	var result:=ground_drops.save_field_collection(items)
	if not result.ok:
		if not known: visits.erase(id)
		if value!=null:
			if had_record: records[id]=previous
			else: records.erase(id)
		_action_message("保存失败，原有记录和物资已保留，可在原地重试。")
	return result

func _try_poi_interact() -> bool:
	if not world.on_surface(): return false
	var site:=world.exploration_at(player.position)
	if not site.is_empty():
		if site.kind=="city":
			var known:=visited_sites.has(site.id)
			visited_sites[site.id]=true
			if not shang_city.enter() and not known: visited_sites.erase(site.id)
			return true
		var message:String=site.text
		var items:={}
		if site.kind in ["timber","rubble"]:
			if float(poi_cd.get(site.id,0))>0:
				message="这附近暂时没有散落材料，约 %d 秒后再来。" % ceili(float(poi_cd[site.id]))
			else:
				items[site.kind]=GroundDrops.BASE_HARVEST+player.utility_gu.harvest_bonus(String(site.kind))
		var result:=_settle_site(site.id,visited_sites,items,poi_cd,null if items.is_empty() else 180.0)
		if site.kind=="camp":
			village_ui.show_camp(site)
			if not result.ok: village_ui.message.text=last_action_message
		elif result.ok:
			if site.kind in ["timber","rubble"]:
				if not items.is_empty(): message=String(result.receipt)
				if site.has("south_hint"): message+=" "+site.south_hint
				if NorthernPlainsData.SITES.has(site.id) or site.has("region"): message+=" "+site.text
			_action_message(site.name+" · "+message)
		return true
	var lm := world.poi_at(player.position,110.0)
	if lm.is_empty(): return false
	match String(lm.type):
		"garden": _action_message("月兰花田属于家族。花瓣可在寨中购买，不能无偿反复领取。")
		"pond": _action_message("支瀑冲刷着巨石。往东走几步，能看见石间的缝隙。")
		"bai_falls": _action_message("后山大瀑布直落深潭，南边就是白家寨北门。沿北岭的溪流往西，可寻巨石支瀑。")
		"ruin": _action_message("走近巨石缝隙按 E，进入后山密洞。")
		"marsh": _action_message("山腰梯田。这里是寨民耕作的地方。")
		"gate": _action_message("青茅山山道，通往三家山寨。当前地形是地点关系的缩尺表现。")
	return true


func _input(event: InputEvent) -> void:
	if dev_console!=null and dev_console.route_input(event):
		streams.clear(self)
		return
	if event is InputEventKey and not event.pressed and not event.echo and event.keycode>=KEY_1 and event.keycode<=KEY_9:
		streams.release(self,event.keycode-KEY_1)
	if event is InputEventMouse:
		_pointer_frame=Engine.get_process_frames()
		_pointer_position=event.position
	if awakening_ui!=null and awakening_ui.visible:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
			awakening_ui.close()
			get_viewport().set_input_as_handled()
		return
	# Explicit world inspection takes priority over compact HUD cards covering
	# that pixel in a small window. Ordinary card clicks still use the GUI.
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed and event.alt_pressed and _can_act():
		_world_attack_held=false
		var selected:=person_at_screen(event.position)
		if selected!=null: inspect_person(selected)
		get_viewport().set_input_as_handled()
		return
	# Release is observed even when a GUI control consumes the mouse event.
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		_world_attack_held=false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_F11:
			_toggle_fullscreen()
			get_viewport().set_input_as_handled()
			return
		if settings_ui.visible:
			if event.keycode in [KEY_ESCAPE,KEY_O]:
				settings_ui.close()
				get_viewport().set_input_as_handled()
			return
	# Tab must precede the default GUI focus-navigation handler.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_TAB:
		if running and not player.dead and not shang_city.ui.visible and not npc_inspect_ui.visible and not village_ui.visible and not pause_layer.visible and not refine_layer.visible:
			if journal.visible: journal.close()
			else: open_journal("character")
			get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if dev_console!=null and dev_console.is_open():
		get_viewport().set_input_as_handled()
		return
	if shang_city!=null and shang_city.ui.visible:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE: shang_city.ui.close()
		get_viewport().set_input_as_handled()
		return
	if awakening_ui!=null and awakening_ui.visible:
		get_viewport().set_input_as_handled()
		return
	if settings_ui.visible:
		get_viewport().set_input_as_handled()
		return
	if npc_inspect_ui.visible:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
			npc_inspect_ui.close()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT and _can_act():
		combat.begin_guard(get_viewport().get_canvas_transform().affine_inverse()*event.position)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and _can_act():
		var person:=person_at_screen(event.position)
		if event.alt_pressed:
			_world_attack_held=false
			if person!=null: inspect_person(person)
		else:
			_world_attack_held=true
			basic_attack(get_viewport().get_canvas_transform().affine_inverse()*event.position,event.shift_pressed)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and _can_act():
		set_camera_zoom(zoom_level+(0.1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -0.1),true)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if village_ui.visible:
			if event.keycode == KEY_ESCAPE or (event.keycode==KEY_F and village_ui.mode in ["destruction","block"]): village_ui.close()
			return
		if running and not player.dead and not refine_layer.visible and not pause_layer.visible:
			# 输入法组字时可能只收到物理按键，没有可打印字符。查人、查物时不要切换修行录。
			if journal.visible and event.keycode>=KEY_A and event.keycode<=KEY_Z and get_viewport().gui_get_focus_owner() is LineEdit:
				get_viewport().set_input_as_handled()
				return
			if event.keycode==KEY_T:
				if journal.visible and journal.active_page=="journey" and journal.pages.journey.weather_page.visible:
					journal.close()
				else:
					open_weather()
				get_viewport().set_input_as_handled()
				return
			var page_keys := {KEY_C:"character",KEY_B:"body",KEY_I:"inventory",KEY_M:"map",KEY_V:"elements",KEY_Q:"aperture",KEY_L:"journey",KEY_P:"pilgrimage",KEY_TAB:"character"}
			if page_keys.has(event.keycode):
				var page: String = page_keys[event.keycode]
				if page=="journey" and journal.visible and journal.active_page=="journey" and journal.pages.journey.weather_page.visible:
					journal.pages.journey.refresh()
				elif journal.visible and (journal.active_page == page or event.keycode == KEY_TAB):
					journal.close()
				else:
					open_journal(page)
				get_viewport().set_input_as_handled()
				return
			if journal.visible:
				if event.keycode == KEY_ESCAPE: journal.close()
				elif event.keycode == KEY_H and journal.active_page == "body": treat_part(body_ui.selected_part)
				return
			if compendium_ui.visible:
				if event.keycode in [KEY_ESCAPE,KEY_K]: _toggle_ui(compendium_ui)
				get_viewport().set_input_as_handled()
				return
	if event is InputEventKey and event.pressed and not event.echo:
		if refine_layer != null and refine_layer.visible:
			if event.keycode == KEY_R or event.keycode == KEY_ESCAPE:
				close_refine()
			return
		match event.keycode:
			KEY_ESCAPE:
				if running and not player.dead:
					toggle_pause()
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9:
				if _can_act():
					streams.press(self,player.gu_bar.page*GuBar.WIDTH+event.keycode-KEY_1,event.shift_pressed)
			KEY_0:
				if _can_act(): player.gu_bar.page=0
			KEY_Z,KEY_X:
				if _can_act() and player.aperture.is_open():
					turn_gu_page(1 if event.keycode==KEY_X else -1)
			KEY_J:
				if _can_act(): toggle_meditation()
			KEY_SPACE:
				if _can_act():
					do_dash()
			KEY_R:
				if _can_act():
					open_refine()
			KEY_G:
				combat.pickup()
			KEY_F:
				if _can_act():
					stop_meditation("")
					if world.walls.within_reach(self):
						world.walls.show_menu(self)
						return
					var block:=world.aimed_block(player.position,get_global_mouse_position(),64)
					var nearby:=world.destruction.nearby(player.position,current_house_id if world.in_interior else "")
					if not block.is_empty() and (world.layer>0 or block.height>0 or nearby.is_empty()): village_ui.show_block(block)
					else: village_ui.show_destruction()
			KEY_E:
				if _can_act():
					if _try_layer_interact():
						pass
					elif _try_marked_person():
						pass
					elif timeline.tide.at_post():
						open_journal("journey")
						journal.pages.journey.open_board()
					elif _try_house_interact():
						pass
					elif _try_marked_site():
						pass
					elif _try_settlement_talk():
						pass
					elif world.on_surface() and npc != null and not npc.dead and not npc.hostile and player.position.distance_to(npc.position) < 80.0:
						talk_to_person(npc)
					else:
						_try_poi_interact()
			KEY_M:
				if _can_act() and minimap_ui != null:
					_toggle_ui(minimap_ui)
			KEY_C:
				if _can_act() and character_ui != null:
					_toggle_ui(character_ui)
			KEY_I:
				if _can_act() and inventory_ui != null:
					_toggle_ui(inventory_ui)
			KEY_O:
				if not running and (start_screen.new_overlay.visible or start_screen.delete_overlay.visible): return
				if _can_act() or not running or pause_layer.visible:
					open_settings()
			KEY_K:
				if _can_act() and compendium_ui != null:
					_toggle_ui(compendium_ui)
			KEY_F1:
				if _can_act():
					hud.minimal=not hud.minimal
					save_game()
			KEY_F2:
				_toggle_quality()
			KEY_F3:
				_toggle_vsync()
			KEY_F4:
				_toggle_fps_cap()
			KEY_F11:
				_toggle_fullscreen()
			KEY_B:
				if _can_act() and body_ui != null:
					_toggle_ui(body_ui)
			KEY_H:
				if _can_act():
					_use_bandage()


func _toggle_fps_cap() -> void:
	fps_cap_30 = not fps_cap_30
	Engine.max_fps = 30 if fps_cap_30 else 0
	add_log("帧率上限：%s" % ("30（稳定优先）" if fps_cap_30 else "不限制"), Color("#8fa38a"))


func _toggle_vsync() -> void:
	var mode := DisplayServer.window_get_vsync_mode()
	if mode == DisplayServer.VSYNC_ENABLED:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		add_log("垂直同步：关（更跟手，可能撕裂）。", Color("#8fa38a"))
	else:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
		add_log("垂直同步：开。", Color("#8fa38a"))


func _toggle_fullscreen() -> void:
	await settings_ui.toggle_fullscreen()


func _toggle_quality() -> void:
	low_quality = not low_quality
	if fx != null:
		fx.low_quality = low_quality
	Enemy.low_detail = low_quality
	if low_quality:
		add_log("低画质：减少粒子与细节。", Color("#8fa38a"))
	else:
		add_log("标准画质。", Color("#8fa38a"))


func _can_act() -> bool:
	if player.body != null and player.body.unconscious:
		return false
	return running and not paused and not player.dead and not player.impact.active


# ------------------------------------------------------------------ 主循环

func _process(delta: float) -> void:
	if character_saves.periodic_ready():
		if not character_saves.finish_periodic(player.dead or in_debug_sandbox()): _action_message(character_saves.last_error)
	if (paused or not running or player.dead or (dev_console!=null and dev_console.is_open())) and (streams.slot>=0 or streams.rival!=null or streams.bandit!=null): streams.clear(self)
	fps_smooth = lerpf(fps_smooth, float(Engine.get_frames_per_second()), 0.06)
	if dev_console!=null and dev_console.is_open(): return
	if running and not player.dead:
		if not paused or refining: play_time += delta
		if not performance_testing and play_time > 6.0 and not low_quality and fps_smooth < 45.0:
			low_fps_timer += delta
			if low_fps_timer > 2.5:
				low_fps_timer = 0.0
				_toggle_quality()
				add_log("检测到帧率偏低，已自动切换低画质（F2 可恢复）。", Color("#f0a080"))
		elif fps_smooth >= 45.0:
			low_fps_timer = maxf(0.0, low_fps_timer - delta)
	if refining:
		_update_refine(delta)
	if npc != null and player != null:
		npc.player_pos = player.position
	if not running or paused or player.dead:
		return

	# 一帧跨过预报交界时，前后分别结算，避免把整帧都记在毒雨或冰雹里。
	# 仍只由 timeline.tick 推进青茅历，界面与炼化计时只处理一遍。
	if not is_finite(delta) or delta<0: return
	while delta>0:
		var step:=minf(delta,maxf(weather.remaining(),0.000001))
		_step_world(step)
		delta-=step
		if not running or paused or player.dead: return


func _step_world(delta:float) -> void:
	combat.tick(delta)
	social_time+=delta
	commissions.tick(delta)
	if not world.in_interior and not shang_city.active:
		var zone_now := world.zone_at(player.position)
		if zone_now != last_zone:
			last_zone = zone_now
			zone_banner_text = world.zone_name(zone_now)
			zone_banner_time = 2.4
			if started:
				add_log("进入 %s" % zone_banner_text, world.zone_color(zone_now))
		zone_banner_time = max(0.0, zone_banner_time - delta)
		if world.on_surface():
			for k in poi_cd.keys(): poi_cd[k] = max(0.0, float(poi_cd[k]) - delta)
		_update_target_hint()

	player.atk_cd = max(0.0, player.atk_cd - delta)
	if player.combo_left>0:
		player.combo_left-=delta
		if player.combo_left<=0: player.reset_combo()
	player.dash_cd = max(0.0, player.dash_cd - delta)
	player.iframes = max(0.0, player.iframes - delta)
	player.cast_flash = max(0.0, player.cast_flash - delta)

	weather.apply(self,delta)
	player.tick_status(delta, self)
	if player.dead: return
	if player.buff_time > 0.0:
		player.buff_time = max(0.0, player.buff_time - delta)
		if player.buff_time <= 0.0:
			player.atk_bonus = 0.0
			player.def_bonus = 0.0
			player.spd_bonus = 0.0

	if _world_attack_held and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		basic_attack(Vector2.INF,Input.is_key_pressed(KEY_SHIFT))

	world.environment.tick(delta,self)
	_update_player(delta)
	_update_waypoint()
	_update_pending_melee(delta)
	if world.on_surface():
		_update_enemies(delta)
		_update_spawn(delta)
	timeline.tick(delta)
	shang_city.tick(delta)
	var nearby_people:=active_npcs()
	for person in nearby_people:
		person.player_pos=player.position
		if not person is WorldPerson and person.impact.active:
			person.impact.advance(person,self,delta)
		else:
			person.tick(delta,self)
		person.social_tick(delta)
	bubbles.tick(self,nearby_people)
	streams.tick(self,delta)
	_update_projectiles(delta)
	_update_hazards(delta)
	_update_meditation(delta)
	_update_reaction_events(delta)
	if world.in_interior and not HouseInterior.BOUNDS.grow(24).has_point(player.position-HouseInterior.ORIGIN): exit_house()
	_update_camera(delta)
	_update_night(delta)

	if world.on_surface() and not player.impact.active and Input.is_key_pressed(KEY_E):
		try_capture(delta)
	else:
		player.capture_progress = 0.0
		player.capture_target = null

	# 自动存档
	save_t += delta
	if save_t > 12.0:
		save_t = 0.0
		if started and not player.dead and not in_debug_sandbox():
			if not character_saves.begin_periodic(character_id,_snapshot(false)): _action_message(character_saves.last_error)


func _update_target_hint() -> void:
	target_hint = null
	if player == null or player.dead:
		return
	if is_instance_valid(player.capture_target) and player.capture_target is Enemy and not player.capture_target.dead and world.attack_clear(player.position,player.capture_target.position):
		target_hint = player.capture_target
		return
	var aim := (get_global_mouse_position() - player.position).angle()
	var best := 220.0
	for e in active_enemies():
		if e.dead:
			continue
		var d := player.position.distance_to(e.position)
		if d > best or not fog.can_see(e.position):
			continue
		var da := wrapf((e.position - player.position).angle() - aim, -PI, PI)
		if abs(da) > 1.0 or not world.attack_clear(player.position,e.position):
			continue
		best = d
		target_hint = e


func _update_player(delta: float) -> void:
	player.aperture.recover(delta)
	_update_owned_gu(delta)
	if player.impact.active:
		player.impact.advance(player,self,delta)
		update_water_state()
		return
	if player.body != null and player.body.unconscious:
		return
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		v.y += 1.0

	var spd:float=PlayerStatus.movement(self,v).value
	if combat.guard_left>0: spd*=0.45
	if v.length() > 0.0:
		stop_meditation("移动打断打坐。")
		v = v.normalized()
		var before := player.position
		world.move_body(player, v.x * spd * delta, v.y * spd * delta, player.radius)
		var moved := player.position - before
		player.dir = moved.angle() if moved.length_squared() > 0.0001 else v.angle()
	if combat.guard_left>0: player.dir=combat.facing.angle()
	update_water_state()
	player.dash_t = max(0.0, player.dash_t - delta)


# 跨层、开局和进出房间没有行走过程。让相机、地表缓存和当帧刷新的视野同步。
func _snap_camera() -> void:
	shake=0.0
	_zoom_elapsed=ZOOM_SECONDS
	_update_camera(0)
	camera.reset_smoothing()
	camera.force_update_scroll()
	world.camera_pos=camera.get_screen_center_position()-world.view_size*0.5
	_update_night(0)

func _update_camera(delta: float) -> void:
	camera.position = HouseInterior.ORIGIN if world.in_interior else player.position
	if shake > 0.2:
		_shake_phase+=delta*TAU
		var jitter:=Vector2(sin(_shake_phase*12.7)+0.25*sin(_shake_phase*21.1),cos(_shake_phase*10.9)*0.82)
		camera.offset = jitter*shake*0.72
		shake *= exp(-9.05*delta)
	else:
		_shake_phase=0.0
		camera.offset = Vector2.ZERO

	_zoom_elapsed=minf(_zoom_elapsed+delta,ZOOM_SECONDS)
	var shown:=lerpf(_zoom_from,zoom_level,smoothstep(0.,ZOOM_SECONDS,_zoom_elapsed)) if _zoom_elapsed<ZOOM_SECONDS else zoom_level
	if camera.zoom.x!=shown: camera.zoom=Vector2.ONE*shown
	var vp := get_viewport_rect().size/shown
	world.view_size = vp
	world.camera_pos = camera.get_screen_center_position() - vp * 0.5
	world.player_pos = player.position


func _update_night(delta: float) -> void:
	if delta<=0: weather.sync(self)
	weather_view.refresh(delta)

func open_weather() -> void:
	open_journal("journey")
	if journal.visible and journal.active_page=="journey": journal.pages.journey.show_weather()


func _update_spawn(delta: float) -> void:
	wildlife.tick(delta)


# ------------------------------------------------------------------ 战斗

func basic_attack(aim_position: Vector2 = Vector2.INF, precise: bool = false) -> void:
	if combat.guard_left>0 or player.atk_cd > 0.0 or player.dead or paused or player.impact.active or player.body.unconscious:
		return
	if not player.body.has_arm():
		_world_attack_held=false
		_action_message("双臂失用，无法出拳。仍可催动不依赖手臂的蛊。")
		return
	if streams.slot>=0: streams.stop(self)
	stop_meditation("攻击打断打坐。")
	player.body_gu.interrupt()
	player.utility_gu.break_veil()
	stop_gu_training("")
	player.atk_cd = player.melee_interval()
	var acc := player.body.get_accuracy() if player.body != null else 1.0
	var aim:Vector2=skill_aim() if not aim_position.is_finite() else aim_position
	var focus:=combat.limb_aim(aim) if precise else {}
	if not focus.is_empty(): aim=focus.target
	var a := (aim - player.position).angle()
	player.dir = a
	player.animation.play("strike",a,minf(player.atk_cd,0.5))
	var direction:=Vector2.from_angle(a)
	var physical:=player.melee_attack()
	var finisher:=player.combo_hits==2
	var damage:=physical+(player.atk if finisher else 0.0)
	var hit:=false
	var riposte:=false
	# 先判活体，再判地物。连拳只由真正命中的活体推进，不能拿墙蓄力。
	for target in active_enemies()+active_npcs():
		if target.dead or target.hp<=0 or (target is WorldPerson and target.ice_trapped()): continue
		var offset:Vector2=target.position-player.position
		if offset.length()>42.0+target.radius or offset.normalized().dot(direction)<cos(0.85): continue
		if not world.attack_clear(player.position,target.position): continue
		if acc<1.0 and _rng.randf()>acc: continue
		var before:float=target.hp
		var counter:bool=combat.counter_left>0 and combat.opponent==target
		var amount:=damage+(CombatBalance.COUNTER_BONUS if counter else 0.0)
		if target is Enemy: damage_enemy(target,amount,"none")
		else: hit_person(target,amount,"none",direction,focus)
		if target.hp>=before: continue
		if counter: riposte=true
		hit=true
		var point:Vector2=target.position-Vector2(0,17)
		fx.gu.emit("punch",point,"",0.26,{"angle":a,"strong":finisher or counter})
		if finisher or counter:
			fx.impact_mark(point,direction,false)
			fx.text(point.x-28,point.y-55,"破招重击" if counter else "三连重拳",UIStyle.GOLD,15)
	combat.clear_counter()
	var block:=world.aimed_block(player.position,aim,64)
	var hits:=strike_world(player.position,64,physical,"none",direction,cos(0.85),false)
	if not hit and hits.is_empty():
		if world.in_interior: hit_plank(player.position+(aim-player.position).limit_length(64),physical,"none")
		elif not block.is_empty(): hit_terrain(block.cell,physical,direction,block.lateral)
	if hit:
		player.combo_hits=(player.combo_hits+1)%3
		player.combo_left=CombatBalance.COMBO_WINDOW
		shake=minf(9,shake+(6.0 if riposte else (3.6 if finisher else 1.1)))
		combat.hit(riposte,finisher)
	else:
		player.reset_combo()
		if hits.is_empty(): combat.sound("swing")
	fx.gu.emit("melee",player.position,"brute_longhorn" if player.gu_effects.brute_left>0 else "white_boar",0.2,{"angle":a,"strong":player.gu_effects.brute_left>0,"beat":player.animation.beat})


func damage_enemy(e: Enemy, dmg: float, el: String, varied: bool = true) -> void:
	if e.dead:
		return
	var final:float=maxf(0,dmg) if not varied else maxf(1.0,round(dmg*_rng.randf_range(0.92,1.08)))
	if final>0 and fog.can_see(e.position): combat.engage()
	var was_furious:=e.furious()
	e.hp -= final
	if not was_furious and e.furious() and fog.can_see(e.position):
		fx.text(e.position.x-32,e.position.y-72,"狂怒 · 猛扑",UIStyle.RED,15)
		combat.sound("warn")
	e.flash = 0.12
	e.state = "chase"
	e.threat_time=12.0
	e.calm_seconds=0.0
	e.cultivating=false
	if e.wildlife_animation!=null and (final>=CombatBalance.INTERRUPT or e.wildlife_animation.action!="attack"):
		e.wildlife_animation.play_hurt(e.position-player.position)
		e.wildlife_animation.sync_pose(e.radius)
	var col := GameData.el_color(el) if el != "none" else Color("#f0e8d0")
	fx.text(e.position.x + _rng.randf_range(-6, 6), e.position.y - 18, str(final), col)
	fx.burst(e.position.x, e.position.y, GameData.el_color(el) if el != "none" else e.color, 5, 90.0, 0.3)
	if e.hp <= 0.0:
		kill_enemy(e)


func kill_enemy(e: Enemy) -> void:
	if e.dead: return
	e.dead=true
	if not e.tide_id.is_empty(): timeline.tide.player_kill(e)
	wildlife.died(e)
	var loot:={}
	if e.is_creature():
		for id in e.data.get("drops",[]):
			if Inventory.ordinary_item(id): loot[id]=int(loot.get(id,0))+1
		if not e.tide_id.is_empty(): loot["tide_eyes"]=1
		elif e.is_monster and e.growth_ratio()>=1:
			for id in loot.keys():
				if id in ["wolf_meat","bear_meat"]: loot[id]+=1+e.cultivation_stage
				elif e.cultivation_stage==3 and id in ["green_wolf_fur","iron_back"]: loot[id]+=1
		ground_drops.place(e.position,loot,"layer:0" if not e.tide_id.is_empty() else "")
	kills+=1
	combat.defeat(e.display_name,materials_text(loot))
	fx.burst(e.position.x,e.position.y,e.color,12,120,0.4)
	add_log("击倒%s。"%e.display_name+("掉落%s，靠近按 G 拾取。"%materials_text(loot) if not loot.is_empty() else ""),UIStyle.DIM)
	enemies.erase(e)
	if target_hint==e: target_hint=null
	if player.capture_target==e: player.capture_target=null
	if e.wildlife_animation!=null: wildlife.retire(e)
	else: e.queue_free()
	save_game()


func hit_person(person: Npc, amount: float, element: String, push: Vector2, focus: Dictionary = {}, blade: bool = false) -> void:
	var before:=person.hp
	var preparing:bool=person.preparing_attack()
	var limb:=CombatFlow.exposed_arm(person,push) if blade else ""
	if focus.get("who")==person.get_instance_id(): limb=focus.limb
	person.take_damage(amount,self,element,limb,blade)
	var dealt:=before-person.hp
	if person.resists_hit(dealt): return
	person.impact.launch(person,self,push,dealt,true)
	if preparing and person.hp>0 and dealt>=CombatBalance.INTERRUPT:
		fx.text(person.position.x-14,person.position.y-84,"打断",UIStyle.GOLD,15)


func damage_player(dmg: float, element: String = "none", push: Vector2 = Vector2.ZERO, blade: bool = false) -> void:
	if in_debug_sandbox() and dev_console.commands.guard: return
	if player.dead or player.iframes > 0.0:
		return
	stop_meditation("受到攻击，打坐中断。")
	stop_gu_training("受到攻击，养力中断。")
	player.body_gu.interrupt(true)
	dmg=player.utility_gu.absorb(dmg,self,element)
	var before_guard:float=dmg
	var guard_template:String=String(fx.gu.snapshot(self).get("guard",""))
	dmg=player.gu_effects.absorb_damage(dmg,player,get_node("/root/Gus"))
	if player.jade_guard and player.aperture.spend(dmg*0.35):
		dmg*=0.4
	elif player.jade_guard:
		player.jade_guard=false
	if guard_template!="":
		var blocked:=maxf(0,before_guard-dmg)
		fx.gu.guard_hit(player.position,guard_template,blocked,blocked<=0,-push)
		fx.text(player.position.x-28,player.position.y-58,"护体 -%.1f"%blocked if blocked>0 else "真元不足 · 护体消退",GuVfx.tint(guard_template),11)
	var had_shield := player.shield > 0.0
	if had_shield:
		var absorbed := min(player.shield, dmg)
		player.shield -= absorbed
		dmg -= absorbed
		fx.text(player.position.x, player.position.y - 20, "盾 -%d" % int(absorbed), Color("#b08a4f"))
	if dmg <= 0.0:
		return
	var part_mult := 0.5 if had_shield else 1.0
	var res: Dictionary = player.take_body_hit(dmg * part_mult, element,"",blade)
	var hp_loss:=maxf(1.0,roundf(dmg))
	combat.hurt(minf(player.hp,hp_loss))
	player.hp=maxf(0,player.hp-hp_loss)
	player.reset_combo()
	player.iframes = 0.35
	player.hurt_flash = 0.2
	player.animation.play("hurt",player.dir,0.28)
	shake = min(12.0, shake + 5.0)
	fx.burst(player.position.x, player.position.y, Color("#d9534f"), 8, 100.0, 0.35)
	if not res.is_empty():
		var pname := String(res.get("name", ""))
		var pdmg := int(res.get("part_damage", 0.0))
		fx.text(player.position.x + _rng.randf_range(-8, 8), player.position.y - 34,
			"%s -%d" % [pname, pdmg], Color("#f0a080"), 12)
		if bool(res.get("destroyed", false)):
			shake = 12.0
			_play_tone(140.0, 0.25, 0.18)
			if res.severed:
				var label:String=BodyComponent.LIMB_NAMES[res.part]+"离断"
				add_log(label+"！按 H 包扎止血，按 B 查看伤势。",UIStyle.RED)
				fx.text(player.position.x-34,player.position.y-78,label,UIStyle.RED,17)
			else: add_log("%s 毁坏！" % pname, Color("#d9534f"))
			if player.body != null and player.body.unconscious:
				add_log("疼痛/意识崩溃，你陷入了昏迷。", Color("#d9534f"))
	if player.hp <= 0.0:
		player_death()
	elif not player.dead:
		player.impact.launch(player,self,push,hp_loss)
		if res.get("severed",false): save_game()


func player_death(reason: String = "气血耗尽") -> void:
	if player.dead:
		return
	meditating=false
	player.dead = true
	streams.clear(self,false)
	combat.reset()
	player.impact.clear()
	player.utility_gu.clear_active()
	player.body_gu.clear_active()
	fx.gu.clear(player.position)
	player.animation.play("death",player.dir)
	player.hp = 0.0
	death_reason=reason
	# Persist before animation, menus, or another close event can run.
	_persist_death()
	shake = 12.0
	_play_tone(110.0, 0.50, 0.20)
	fx.burst(player.position.x, player.position.y, Color("#d9534f"), 30, 160.0, 0.9)
	# Freeze gameplay immediately; show the modal after the short visual fall.
	death_layer.visible = false
	paused = true


func respawn() -> void:
	return_to_characters()

func _persist_death() -> bool:
	if in_debug_sandbox():
		dev_console.end_on_death()
		death_note.text="本次沙盒演练结束。正式角色仍可继续。\n返回角色选择后可读取进入沙盒前的进度。"
		return true
	death_persisted=character_saves.mark_dead(character_id,_snapshot(),death_reason)
	death_note.text=("「%s」已永久陨落，不能继续读取。\n返回角色列表后可查看记录、删除或新建角色。" % character_name) if death_persisted else "死亡记录写入失败。请检查磁盘空间和权限，\n再点返回重试；当前角色仍已陨落。"
	return death_persisted

func _save_before_leaving() -> bool:
	if not started or in_debug_sandbox(): return true
	if player.dead:
		if death_persisted or _persist_death(): return true
	else:
		if save_game(true): return true
	save_error_dialog.dialog_text=character_saves.last_error+"\n当前进度仍保留在窗口中，请排除写入问题后重试。"
	save_error_dialog.popup_centered(Vector2i(500,180))
	return false

func _exit_tree() -> void:
	# 同步存档、进入沙盒前的保存以及陨落/删除标记会撤销旧结果。
	# 直接退出场景树时，仍让最后一份有效的周期快照校验并落盘。
	if not character_saves.finish_periodic(): push_warning(character_saves.last_error)

func return_to_characters() -> void:
	if not _save_before_leaving(): return
	get_tree().reload_current_scene()

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT and world_built and streams!=null: streams.clear(self)
	if what==NOTIFICATION_WM_CLOSE_REQUEST and _save_before_leaving(): get_tree().quit()


func check_rank_up() -> void:
	pass # 击杀、捕获、炼化均不增长修为。温养完成后在空窍页主动冲关。


func skill_aim() -> Vector2:
	# 同帧移动鼠标和出拳、催蛊使用窗口收到的坐标，避免操作系统光标轮询滞后。
	if _pointer_frame==Engine.get_process_frames():
		return get_viewport().get_canvas_transform().affine_inverse()*_pointer_position
	return get_global_mouse_position()

func cast_skill(slot: int, aim_position: Vector2 = Vector2.INF, precise: bool = false) -> void:
	if combat.guard_left>0 or player.impact.active: return
	if not player.aperture.is_open():
		_action_message("凡人尚无真元；需先借希望蛊开窍。")
		return
	stop_meditation("催蛊打断打坐。")
	var gu := equipped_gu(slot)
	if gu==null:
		_action_message("此位没有可用蛊虫。Q 选蛊，Z / X 翻页，0 回常用页。")
		return
	var id: String = gu.template_id
	if gu.rank>player.aperture.rank:
		_action_message("%s为%d转蛊，本版需达到对应修为再催动；可在 Q 空窍页打坐冲窍。" % [gu.name,gu.rank])
		return
	var data: Dictionary = GameData.GU[id]
	var sk: Dictionary = data.skill.duplicate(true)
	sk["gu_id"]=id
	sk["target"]=aim_position if aim_position.is_finite() else skill_aim()
	if not player.body.can_cast(): return
	if gu.cast_left>0:
		_action_message("%s还需 %.1f 秒恢复。"%[gu.name,gu.cast_left])
		return
	if precise and id in BodyComponent.BLADES:
		var precise_target:=combat.limb_aim(sk.target)
		if not precise_target.is_empty():
			sk.target=precise_target.target
			sk.focus={"who":precise_target.who,"limb":precise_target.limb}
	if float(sk.get("dmg",0))>0: player.body_gu.interrupt()
	if sk.kind=="boar_training":
		if player.boar_cultivation.active_id==gu.id:
			stop_gu_training("已收功，增长的力量保留在身体中。")
		elif not player.boar_cultivation.available():
			_action_message("已达到一猪之力。" if player.boar_cultivation.progress>=1 else "今日身体已达安全承受量，请明日再练。")
		elif not can_meditate() or not player.aperture.can_spend(1):
			_action_message("养力需要真元，并在远离威胁、止血后的静处进行。")
		else:
			player.boar_cultivation.active_id=gu.id
			player.animation.cast(id,player.dir,0.38)
			_action_message("开始以%s改造身体；移动、攻击或受伤会停止。" % gu.name)
		gu.cast_left=0.3
		return
	stop_gu_training("")
	if sk.kind=="light_support":
		player.light_support_id="" if player.light_support_id==gu.id else gu.id
		if player.light_support_id!="": player.animation.cast(id,player.dir,0.32)
		gu.cast_left=0.3
		_action_message("辅光已开启：催月刃时同时耗元，伤害与大小翻倍。" if player.light_support_id!="" else "已关闭辅光。")
		return
	if player.gu_effects.cast(self,gu,sk.target): return
	if player.body_gu.cast(self,gu): return
	if player.utility_gu.cast(self,gu,sk.target,sk.get("focus",{})): return
	if sk.kind=="refine_essence":
		var success:=player.aperture.refine_essence()
		_action_message("消耗两成真元，得到半成高一小阶真元。" if success else "需要两成未精炼的一转真元；巅峰或二转真元不适用。")
		if success:
			gu.cast_left=0.8
			player.animation.cast(id,player.dir,0.38)
			fx.gu.emit("refine",player.position,id,1.0)
		return
	if sk.kind=="jade_guard":
		if player.jade_guard_id!=gu.id and not player.aperture.can_spend(1):
			_action_message("真元不足以维持玉皮。")
			return
		player.jade_guard=player.jade_guard_id!=gu.id
		if player.jade_guard: player.jade_guard_id=gu.id
		if player.jade_guard: player.animation.cast(id,player.dir,0.32)
		if player.jade_guard: player.gu_effects.guard_id=""
		if player.jade_guard: player.utility_gu.active.erase("shell")
		if player.jade_guard: player.gu_effects.cancel(player.gu_effects.ward_id)
		_action_message("正在持续灌注真元，维持玉皮。" if player.jade_guard else "已停止玉皮防御。")
		return
	if id=="moon_blade" and active_light_gu()!=null:
		sk.cost=float(sk.cost)+float(GameData.GU.little_light.skill.cost)
		sk.dmg=float(sk.dmg)*2.0
		sk["projectile_radius"]=12.0
		sk["name"]="辅光月刃"
		sk["art"]=player.utility_gu.ready_art(self,id)
		sk["color"]=Color("d4e9ef")
	if not player.aperture.spend(float(sk.cost)):
		_action_message("真元不足。")
		return
	gu.cast_left = sk["cd"]
	if sk.has("art"): fx.text(player.position.x-36,player.position.y-75,sk.art,UIStyle.GOLD,16)
	if float(sk.get("dmg",0))>0: player.utility_gu.break_veil()
	player.cast_flash = 0.25
	_play_tone(520.0, 0.10, 0.10)
	var aim := (Vector2(sk.target) - player.position).angle()
	player.dir = aim
	player.animation.cast(id,aim,0.38)
	if id in ["moon_blade","moon_glow"]: fx.gu.emit("moon_cast",player.position,id,0.32,{"angle":aim,"strong":id=="moon_glow" or active_light_gu()!=null})
	if sk["kind"] in ["aoe","chain","instant","dash","melee"]:
		var reach := float(sk.get("range",120.0))
		strike_world(player.position,reach,float(sk.dmg),String(sk.element),Vector2.from_angle(aim) if sk["kind"] in ["melee","dash","instant"] else Vector2.ZERO,cos(1.0))

	match sk["kind"]:
		"proj":
			spawn_projectile(player.position, Vector2(cos(aim), sin(aim)) * sk["speed"],
				sk["dmg"], sk["element"], "player", sk)
		"melee3":
			for i in 3:
				pending_melee.append({"time": i * 0.11, "dmg": sk["dmg"], "element": sk["element"], "burn": sk["burn"]})
		"shield":
			player.shield += sk["shield"]
			fx.ring(player.position.x, player.position.y, sk["color"], 8.0, 40.0, 0.5)
			fx.text(player.position.x, player.position.y - 24, "护盾 +%d" % int(sk["shield"]), sk["color"])
		"dash":
			var start := player.position
			var moved := 0.0
			var step := 8.0
			while moved < sk["distance"]:
				var nx := player.position + Vector2(cos(aim), sin(aim)) * step
				if world.collides(nx.x, nx.y, player.radius, true):
					break
				player.position = nx
				moved += step
			player.iframes = 0.25
			for e in active_enemies():
				if not e.dead and start.distance_to(e.position) < 70.0 + e.radius:
					damage_enemy(e, sk["dmg"], sk["element"])
			fx.burst(player.position.x, player.position.y, sk["color"], 14, 160.0)
		"chain":
			var cur: Enemy = null
			var best := 160.0 * 160.0
			for e in active_enemies():
				if e.dead:
					continue
				var d2 := player.position.distance_squared_to(e.position)
				if d2 < best:
					best = d2
					cur = e
			if cur == null:
				add_log("附近没有目标。", Color("#d9534f"))
				return
			var hit_set: Array = []
			var from := player.position
			for j in int(sk["jumps"]):
				if cur == null:
					break
				fx.ring(from.x, from.y, sk["color"], 4.0, 40.0, 0.2)
				damage_enemy(cur, sk["dmg"], sk["element"])
				apply_status(cur, sk["element"])
				hit_set.append(cur)
				from = cur.position
				var next: Enemy = null
				var nd := float(sk["range"]) * float(sk["range"])
				for e in active_enemies():
					if e.dead or e in hit_set:
						continue
					var d2 := from.distance_squared_to(e.position)
					if d2 < nd:
						nd = d2
						next = e
				cur = next
		"aoe":
			var rng := float(sk.get("range", 120.0))
			for e in active_enemies():
				if e.dead:
					continue
				if player.position.distance_to(e.position) < rng + e.radius:
					damage_enemy(e, sk["dmg"], sk["element"])
					apply_status(e, sk["element"])
			fx.ring(player.position.x, player.position.y, sk["color"], 8.0, rng, 0.4)
		"multi":
			var count := int(sk.get("count", 3))
			for i in count:
				var angle := aim + (i - count / 2.0) * 0.3
				spawn_projectile(player.position, Vector2(cos(angle), sin(angle)) * sk["speed"],
					sk["dmg"], sk["element"], "player", sk)
		"instant":
			var tgt: Enemy = null
			var best := float(sk.get("range", 200.0)) * float(sk.get("range", 200.0))
			for e in active_enemies():
				if e.dead:
					continue
				var d2 := player.position.distance_squared_to(e.position)
				if d2 < best:
					best = d2
					tgt = e
			if tgt:
				damage_enemy(tgt, sk["dmg"], sk["element"])
				fx.ring(tgt.position.x, tgt.position.y, sk["color"], 4.0, 30.0, 0.3)
		"buff":
			var dur := float(sk.get("duration", 5.0))
			player.buff_time = max(player.buff_time, dur)
			if sk.has("atk_bonus"):
				player.atk_bonus += float(sk["atk_bonus"])
			if sk.has("def_bonus"):
				player.def_bonus += float(sk["def_bonus"])
			if sk.has("spd_bonus"):
				player.spd_bonus += float(sk["spd_bonus"])
			fx.text(player.position.x, player.position.y - 24, "强化！", sk["color"])
		"bind":
			var rng := float(sk.get("range", 150.0))
			var dur := float(sk.get("duration", 2.0))
			for e in active_enemies():
				if e.dead:
					continue
				if player.position.distance_to(e.position) < rng + e.radius:
					e.status["bind"] = max(e.status.get("bind", 0.0), dur)
					fx.ring(e.position.x, e.position.y, sk["color"], 4.0, 20.0, 0.3)
		"melee":
			var rng := float(sk.get("range", 64.0))
			for e in active_enemies():
				if e.dead:
					continue
				if player.position.distance_to(e.position) < rng + e.radius:
					var da := wrapf((e.position - player.position).angle() - aim, -PI, PI)
					if abs(da) < 1.2:
						damage_enemy(e, sk["dmg"], sk["element"])
						apply_status(e, sk["element"])
			fx.burst(player.position.x + cos(aim) * 40.0, player.position.y + sin(aim) * 40.0, sk["color"], 8, 120.0)
		"summon":
			add_log("召唤技能暂未实装", Color("#f0ad4e"))
		"slow":
			var rng := float(sk.get("range", 120.0))
			var dur := float(sk.get("duration", 3.0))
			for e in active_enemies():
				if e.dead:
					continue
				if player.position.distance_to(e.position) < rng + e.radius:
					e.status["slow"] = max(e.status.get("slow", 0.0), dur)
			fx.ring(player.position.x, player.position.y, sk["color"], 6.0, rng, 0.4)
		"reflect":
			var dur := float(sk.get("duration", 4.0))
			player.status["reflect"] = dur
			fx.ring(player.position.x, player.position.y, sk["color"], 8.0, 50.0, 0.5)
		"heal":
			var amt := float(sk.get("amount", 50.0))
			player.hp = min(player.hp + amt, player.max_hp)
			fx.text(player.position.x, player.position.y - 24, "+%.0f" % amt, Color("#5cb85c"))
		"debuff":
			var rng := float(sk.get("range", 150.0))
			var dur := float(sk.get("duration", 4.0))
			for e in active_enemies():
				if e.dead:
					continue
				if player.position.distance_to(e.position) < rng + e.radius:
					if sk.has("atk_down"):
						e.status["atk_down"] = dur
					if sk.has("def_down"):
						e.status["def_down"] = dur
			fx.ring(player.position.x, player.position.y, sk["color"], 6.0, rng, 0.4)
	add_log("催动【%s】" % sk["name"], Color("#d9c46a"))

# ------------------------------------------------------------------ 补齐（用户重写 Main 时遗漏的运行函数）

func _update_pending_melee(delta: float) -> void:
	for i in range(pending_melee.size() - 1, -1, -1):
		var m: Dictionary = pending_melee[i]
		m["time"] -= delta
		if m["time"] <= 0.0:
			var aim := (get_global_mouse_position() - player.position).angle()
			for e in active_enemies():
				if e.dead:
					continue
				if player.position.distance_to(e.position) < 64.0 + e.radius:
					var da := wrapf((e.position - player.position).angle() - aim, -PI, PI)
					if abs(da) < 1.0 and world.attack_clear(player.position,e.position):
						damage_enemy(e, m["dmg"], m["element"])
						apply_status(e, m["element"])
						if float(m.get("burn", 0.0)) > 0.0:
							e.status["burn"] = max(e.status.get("burn", 0.0), float(m["burn"]))
			strike_world(player.position,68,float(m.dmg),String(m.element),Vector2.from_angle(aim),cos(1.0))
			fx.burst(player.position.x + cos(aim) * 30.0, player.position.y + sin(aim) * 30.0,
				GameData.el_color(m["element"]), 6, 100.0)
			pending_melee.remove_at(i)


func _update_enemies(delta: float) -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var e := enemies[i]
		if e.dead:
			enemies.remove_at(i)
			continue
		if not e.tide_id.is_empty(): continue # 地表以外也由纪事统一推进。
		update_enemy(e, delta)


func tick_enemy_status(e: Enemy, delta: float) -> void:
	e.player_pos=player.position
	if not e.wildlife_slot.is_empty(): wildlife.tick_life(e,delta)
	e.flash = max(0.0, e.flash - delta)
	if e.stun>0 and e.wildlife_animation!=null and e.wildlife_animation.action=="attack":
		e.wildlife_animation.play_hurt(-e.wildlife_animation.attack_direction)
	e.stun = max(0.0, e.stun - delta)
	e.atk_cd -= delta
	e.gu_cast_cd -= delta
	weather.soak(world,e.position,e.status)

	for k in ["burn", "poison", "wet", "shock", "slow", "bleed","bind","frozen"]:
		if float(e.status.get(k, 0.0)) > 0.0:
			if k=="poison":
				e.status["poison_tick"]=float(e.status.get("poison_tick",0))+minf(delta,float(e.status[k]))
			e.status[k] = max(0.0, float(e.status[k]) - delta)
			if k == "burn" and _rng.randf() < delta * 3.0:
				damage_enemy(e, 3.0, "fire")
			if k=="poison" and (float(e.status.poison_tick)>=1 or e.status[k]<=0):
				var poison_damage:float=e.status.poison_tick*4.0
				e.status.poison_tick=0.0
				damage_enemy(e,poison_damage,"wood",false)
			if k == "bleed" and _rng.randf() < delta * 2.5:
				damage_enemy(e, 2.0, "metal")

func update_enemy(e: Enemy, delta: float) -> void:
	tick_enemy_status(e,delta)
	if e.dead:
		return
	if float(e.status.get("frozen",0))>0: return
	if not e.wildlife_slot.is_empty():
		wildlife.animate_actor(e,delta)
		return
	if e.stun > 0.0: return

	var d := e.position.distance_to(player.position)
	var safe := player.position.distance_to(GameData.BONFIRE) < 120.0
	var can_see := d < 300.0 and not player.dead and not safe

	if can_see and not e.carried_gu.is_empty() and e.gu_cast_cd <= 0.0:
		e.gu_cast_cd = _rng.randf_range(2.4, 3.8)
		_host_cast_gu(e)

	if e.state == "flee" or (e.ai == "flee" and e.hp < e.max_hp * 0.45):
		if can_see and d < 260.0:
			var a := (e.position - player.position).angle()
			world.move_body(e, cos(a) * e.spd * 1.15 * delta, sin(a) * e.spd * 1.15 * delta, e.radius)
			e.dir = a
		else:
			_wander(e, delta)
		return

	if can_see:
		e.state = "chase"
		var a := (player.position - e.position).angle()
		e.dir = a
		if d > e.radius + player.radius + 14.0:
			var sp := e.spd
			if float(e.status.get("slow", 0.0)) > 0.0 or float(e.status.get("bind", 0.0)) > 0.0:
				sp *= 0.55
			world.move_body(e, cos(a) * sp * delta, sin(a) * sp * delta, e.radius)
		elif e.atk_cd <= 0.0:
			e.atk_cd = _rng.randf_range(1.2, 2.0)
			_enemy_attack(e)
	else:
		_wander(e, delta)


func _wander(e: Enemy, delta: float) -> void:
	e.wander_t -= delta
	if e.wander_t <= 0.0:
		e.wander_t = _rng.randf_range(1.2, 3.0)
		e.dir = _rng.randf() * TAU
		e.moving = _rng.randf() < 0.6
	if e.moving:
		world.move_body(e, cos(e.dir) * e.spd * 0.35 * delta, sin(e.dir) * e.spd * 0.35 * delta, e.radius)


func _host_cast_gu(e: Enemy) -> void:
	if e.carried_gu.is_empty() or player.dead:
		return
	var gid := String(e.carried_gu[_rng.randi_range(0, e.carried_gu.size() - 1)])
	if not GameData.GU.has(gid):
		return
	var sk: Dictionary = GameData.GU[gid]["skill"].duplicate()
	sk["gu_id"]=gid
	var el := String(sk["element"])
	var dmg := e.atk * 0.8 + float(sk["dmg"]) * 0.25
	var aim := (player.position - e.position).angle()
	fx.ring(e.position.x, e.position.y, sk["color"], 3.0, 34.0, 0.3)
	fx.text(e.position.x, e.position.y - e.radius - 10, String(sk["name"]), sk["color"], 10)
	match String(sk["kind"]):
		"proj", "chain", "instant":
			spawn_projectile(e.position, Vector2(cos(aim), sin(aim)) * 300.0, dmg, el, "enemy", sk)
		"multi":
			for i in int(sk.get("count", 3)):
				var a := aim + (float(i) - 1.0) * 0.22
				spawn_projectile(e.position, Vector2(cos(a), sin(a)) * 300.0, dmg, el, "enemy", sk)
		"aoe":
			var rng := float(sk.get("range", 120.0))
			if e.position.distance_to(player.position) < rng + player.radius and world.attack_clear(e.position,player.position):
				damage_player(dmg,el,player.position-e.position)
				fx.ring(player.position.x, player.position.y, sk["color"], 4.0, rng, 0.4)
		"heal":
			e.hp = min(e.max_hp, e.hp + float(sk.get("amount", 40.0)))
			fx.text(e.position.x, e.position.y - e.radius, "+%d" % int(sk.get("amount", 40.0)), Color("#5fbf6a"), 11)
		"shield":
			e.shield += float(sk.get("shield", 30.0))
		"dash":
			world.move_body(e, cos(aim) * 46.0, sin(aim) * 46.0, e.radius)
		"buff":
			e.atk *= 1.12
		"reflect":
			e.shield += 25.0
		_:
			damage_player(dmg*0.6,el,player.position-e.position)
			apply_status_player(el)


func _enemy_attack(e: Enemy) -> void:
	if e.wildlife_animation!=null:
		wildlife.begin_attack(e)
		return
	if e.position.distance_to(player.position) > 90.0:
		return
	if e.kind == "green_snake" or e.kind == "leiwen":
		var a := (player.position - e.position).angle()
		spawn_projectile(e.position, Vector2(cos(a), sin(a)) * 300.0,
			e.atk + 3.0, e.element, "enemy",
			{"color": GameData.el_color(e.element), "pierce": 0})
	else:
		if e.position.distance_to(player.position) < e.radius + player.radius + 18.0 and world.attack_clear(e.position,player.position):
			var connected:=combat.receive(e,e.atk+_rng.randf_range(0.0,3.0),e.element,player.position-e.position)
			if connected and e.element in ["fire","wood"]:
				apply_status_player(e.element)


func spawn_projectile(pos: Vector2, vel: Vector2, dmg: float, el: String, owner: String, sk: Dictionary) -> void:
	var id:=String(sk.get("gu_id",""))
	projectiles.append({
		"school":GuClash.school(id,el),"force":GuClash.force(id,sk.has("art")),"art":sk.get("art",""),"weakened":false,
		"pos": pos, "vel": vel, "dmg": dmg, "el": el, "owner": owner,
		"life": 1.2, "max_life": 1.2, "r": float(sk.get("projectile_radius",7.0 if int(sk.get("pierce", 0)) > 0 else 6.0)),
		"color": sk.get("color", GameData.el_color(el)), "pierce": int(sk.get("pierce", 0)),
		"hit_set": [], "poison": float(sk.get("poison", 0.0)), "burn": float(sk.get("burn", 0.0)),
		"wet":float(sk.get("wet",0)), "slow":float(sk.get("slow",0)), "bind":float(sk.get("bind",0)),
		"reaction":String(sk.get("reaction","")), "terrain_damage":float(sk.get("terrain_damage",dmg)),
		"gu_id":String(sk.get("gu_id","")), "trail":[pos],"focus":sk.get("focus",{}),
		"travel":0.0, "ground_range":minf(pos.distance_to(Vector2(sk.target)),vel.length()*1.2) if sk.has("target") and owner=="player" else -1.0,
		"height":world.blocks.walk_height(TerrainLayers.cell_at(pos)) if world.on_surface() else 0,
	})


func _update_projectiles(delta: float) -> void:
	# 以双方的连续轨迹求出交点，再推进到该时刻。途中已落地、撞墙、命中或到期的弹道不再对波。
	if projectiles.is_empty(): return
	var contacts:Array[Dictionary]=[]
	for j in projectiles.size():
		var a:Dictionary=projectiles[j]
		for k in range(j+1,projectiles.size()):
			var b:Dictionary=projectiles[k]
			if a.owner==b.owner or a.height!=b.height: continue
			var time:=GuClash.crossing(a.pos-b.pos,a.vel*delta,b.vel*delta,a.r+b.r)
			if time!=INF: contacts.append({"a":a,"b":b,"time":time*delta})
	contacts.sort_custom(func(x,y): return x.time<y.time)
	var elapsed:=0.0
	for contact in contacts:
		var a:Dictionary=contact.a
		var b:Dictionary=contact.b
		if a.life<=0 or b.life<=0: continue
		if contact.time>elapsed:
			_advance_projectiles(contact.time-elapsed)
			elapsed=contact.time
		if a.life<=0 or b.life<=0: continue
		var point:Vector2=a.pos.lerp(b.pos,a.r/(a.r+b.r))
		if not world.attack_clear(a.pos,b.pos): continue
		var result:=GuClash.outcome(a.school,a.force,b.school,b.force)
		var title:=GuClash.title(a.school,b.school,result)
		fx.clashes.add({"pos":point,"axis":(Vector2(a.vel).normalized()-Vector2(b.vel).normalized()).normalized(),
			"colors":[a.color,b.color],"result":result,"title":title},self)
		fx.text(point.x-39,point.y-80,title,UIStyle.GOLD,14)
		if result<=0: a.life=0.0
		if result>=0: b.life=0.0
		if result!=0:
			var winner:=a if result>0 else b
			winner.force-=1
			winner.dmg*=0.5
			winner.terrain_damage*=0.5
			winner.weakened=true
			winner.pierce=0
			winner.poison=0
			winner.color=Color(winner.color).darkened(0.20)
	_advance_projectiles(maxf(0,delta-elapsed))

func _advance_projectiles(delta:float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var pr: Dictionary = projectiles[i]
		var frame_time:=minf(delta,float(pr.life))
		# Keep fast projectiles from stepping over thin interior walls.
		var steps := maxi(3,ceili(Vector2(pr.vel).length()*frame_time/4.0))
		for s in steps:
			if pr["life"] <= 0.0:
				break
			var step_distance:=Vector2(pr.vel).length()*frame_time/steps
			if float(pr.ground_range)>=0: step_distance=minf(step_distance,maxf(0,pr.ground_range-pr.travel))
			pr["pos"]+=Vector2(pr.vel).normalized()*step_distance
			pr.travel+=step_distance
			if Vector2(pr.pos).distance_to(pr.trail[-1])>=6:
				pr.trail.append(pr.pos)
				while pr.trail.size()>(8 if low_quality else 16): pr.trail.pop_front()
			var obstacle:=world.attack_obstacle(pr.pos,int(pr.get("height",0)),float(pr.r))
			if not obstacle.is_empty():
				if pr["owner"]=="player":
					projectile_terrain_hit(pr,obstacle)
				fx.gu.impact(pr,true)
				pr["life"] = 0.0
				break
			if pr["owner"] == "player":
				for person in active_npcs():
					if person.dead or person in pr.hit_set: continue
					if pr.pos.distance_to(person.position)<person.radius+float(pr.r):
						hit_person(person,float(pr.dmg),String(pr.el),pr.vel,pr.get("focus",{}),pr.get("gu_id") in BodyComponent.BLADES)
						if not pr.weakened: world.environment.react_actor(self,person,pr)
						fx.gu.impact(pr)
						pr.hit_set.append(person)
						if int(pr.pierce)>0: pr.pierce-=1
						else: pr.life=0.0
						break
				if pr.life<=0: break
				for e in active_enemies():
					if e.dead or e in pr["hit_set"]:
						continue
					if pr["pos"].distance_to(e.position) < e.radius + pr["r"]:
						damage_enemy(e, pr["dmg"], pr["el"])
						fx.gu.impact(pr)
						apply_status(e, pr["el"])
						if not pr.weakened: world.environment.react_actor(self,e,pr)
						if pr["poison"] > 0.0:
							e.status["poison"] = max(float(e.status.get("poison", 0.0)), pr["poison"])
						pr["hit_set"].append(e)
						if pr["pierce"] > 0:
							pr["pierce"] -= 1
						else:
							pr["life"] = 0.0
						break
			else:
				if not player.dead and pr["pos"].distance_to(player.position) < player.radius + pr["r"]:
					damage_player(pr.dmg,pr.el,pr.vel,pr.get("gu_id") in BodyComponent.BLADES)
					apply_status_player(pr["el"])
					fx.gu.impact(pr)
					pr["life"] = 0.0
			if pr.life>0 and float(pr.ground_range)>=0 and pr.travel>=pr.ground_range-0.01:
				projectile_terrain_hit(pr)
				fx.gu.impact(pr,true)
				pr.life=0.0
		pr.life-=frame_time
		if pr["life"] <= 0.0:
			projectiles.remove_at(i)


func hit_plank(point: Vector2, damage: float, element: String) -> void:
	var id:String=world.interior.plank_at(point)
	if id!="": strike_world(point,0,damage,element,Vector2.ZERO,-1,false,id)

func projectile_terrain_hit(pr: Dictionary, obstacle: Dictionary = {}, persist:bool=true) -> void:
	if world.in_interior and obstacle.is_empty():
		hit_plank(pr.pos,float(pr.get("terrain_damage",pr.dmg)),String(pr.el))
		return
	if shang_city.active and not String(obstacle.get("id","")).begins_with("shang:"): return
	var cell:Vector2i=obstacle.get("cell",TerrainLayers.cell_at(pr.pos))
	if not obstacle.is_empty() and not bool(obstacle.get("block",false)) and world.destruction.objects.has(String(obstacle.id)):
		var obj:Dictionary=world.destruction.objects[String(obstacle.id)]
		var material_pos:Vector2=obj.rect.get_center()
		if obj.kind=="house":
			var contact:Dictionary=obj.structure.contact(obj.rect,pr.pos,18,Vector2.ZERO,-1)
			if not contact.is_empty(): material_pos=HouseStructure.bay(obj.rect,contact.bay).get_center()
		cell=TerrainLayers.cell_at(material_pos)
	var bonus:=0.0 if pr.get("weakened",false) else world.environment.react_cell(self,cell,pr,obstacle)
	if not obstacle.is_empty() and not bool(obstacle.get("block",false)):
		strike_world(pr.pos,18,float(pr.get("terrain_damage",pr.dmg))+bonus,String(pr.el),Vector2.ZERO,-1,false,String(obstacle.id),false,pr.get("vel",Vector2.ZERO))
	else:
		hit_terrain(cell,float(pr.get("terrain_damage",pr.dmg))+bonus,Vector2(pr.vel).normalized(),obstacle.get("lateral",false),false)
	if world.water_at(pr.pos):
		fx.ring(pr.pos.x,pr.pos.y,Color("a5e0e5"),4,30,0.5)
		fx.burst(pr.pos.x,pr.pos.y,Color("b4e6ec"),8,75,0.4)
	# Reactions can change water without damaging a solid block.
	if persist: save_game()

func update_water_state(feedback: bool = true) -> void:
	var was_swimming:=player.swimming
	player.swimming=world.swimming_at(player.position)
	if player.swimming:
		# 船上没有浸水，不凭登舟清除燃烧、反复刷新附着。已有湿身仍按游戏时间自然结束。
		if not world.sailing_at(player.position):
			if player.status.burn>0 and feedback: world.environment.reaction(self,player.position,"入水灭火",Color("afdfe6"))
			player.status.burn=0.0
			player.status.wet=5.0
		stop_meditation("")
	if feedback and player.swimming!=was_swimming:
		fx.ring(player.position.x,player.position.y,Color("b9e8ed"),8,38,0.6)
		fx.burst(player.position.x,player.position.y,Color("8ac8d3"),12,60,0.45)
		if world.sailing_at(player.position): _action_message("东海起帆 · WASD 控制航向，靠岸自动收帆。沿浮标能到下一处岛礁。")
		else: _action_message("进入水中 · 浅水涉行，深水游动减速；可沿岸直接上岸。" if player.swimming else "已离开水面。")

func apply_status(_target: Enemy, _el: String) -> void:
	pass # 道途不等于元素标签；附加状态只由具体蛊术写入。


func apply_status_player(_el: String) -> void:
	pass


func try_capture(delta: float) -> void:
	if player.dead:
		return
	var target: Enemy = null
	var best := 80.0 * 80.0
	for e in active_enemies():
		if e.dead:
			continue
		if e.is_creature():
			if e.carried_gu.is_empty():
				continue
		elif not GameData.GU.has(e.kind):
			continue
		if e.hp / e.max_hp > 0.35:
			continue
		var d2 := player.position.distance_squared_to(e.position)
		if d2 < best and world.attack_clear(player.position,e.position):
			best = d2
			target = e
	if target == null:
		player.capture_target = null
		player.capture_progress = 0.0
		return
	if player.capture_target != target:
		player.capture_target = target
		player.capture_progress = 0.0
	player.capture_progress += delta
	if player.capture_progress >= 1.2:
		var ratio := target.hp / target.max_hp
		var chance := clampf(0.6 + (1.0 - ratio) * 0.35, 0.55, 0.95)
		if _rng.randf() < chance:
			if target.is_creature():
				_capture_host_gu(target)
			else:
				_capture_success(target)
		else:
			add_log("%s 挣脱了！" % target.display_name, Color("#d9534f"))
			target.state = "flee"
			target.stun = 0.8
			fx.burst(target.position.x, target.position.y, Color("#d9534f"), 10, 120.0)
		player.capture_progress = 0.0
		player.capture_target = null


func _capture_host_gu(e: Enemy) -> void:
	if e.carried_gu.is_empty():
		return
	var idx := _rng.randi_range(0, e.carried_gu.size() - 1)
	var gid := String(e.carried_gu[idx])
	e.carried_gu.remove_at(idx)
	var gd: Dictionary = GameData.GU[gid]
	var quality: String = "normal"
	player.captured.append({
		"id": gid, "rank": int(gd["rank"]), "quality": quality,
	})
	captures += 1
	if not player.discovered.has(gid):
		player.discovered.append(gid)

	_play_tone(880.0, 0.20, 0.14)
	fx.burst(e.position.x, e.position.y, gd["color"], 22, 200.0, 0.7)
	fx.ring(e.position.x, e.position.y, gd["color"], 4.0, 60.0, 0.6)
	add_log("从 %s 身上收走 %s！按 R 就地炼化。" % [e.display_name, gd["name"]], Color("#5fbf6a"))
	e.state = "flee"
	e.stun = 0.8
	_update_quest()
	check_rank_up()
	save_game()


func _capture_success(e: Enemy) -> void:
	e.dead = true
	player.captured.append({
		"id": e.kind, "rank": e.rank,
		"quality": "normal",
	})
	captures += 1
	if not player.discovered.has(e.kind):
		player.discovered.append(e.kind)

	_play_tone(880.0, 0.20, 0.14)
	fx.burst(e.position.x, e.position.y, Color("#d9c46a"), 24, 220.0, 0.7)
	fx.ring(e.position.x, e.position.y, Color("#d9c46a"), 4.0, 60.0, 0.6)
	add_log("捕获 %s！按 R 就地炼化。" % GameData.GU[e.kind]["name"], Color("#5fbf6a"))
	enemies.erase(e)
	e.queue_free()
	_update_quest()
	check_rank_up()
	save_game()


func open_refine() -> void:
	if not player.aperture.is_open():
		_action_message("凡人无法注入真元炼化。按 Q 查看希望蛊开窍指引。")
		return
	if player.dead:
		return
	if paused and not refine_layer.visible:
		return
	paused = true
	_rebuild_refine()
	refine_layer.visible = true


func close_refine() -> void:
	if refining:
		add_log("炼化被打断，蛊虫保住了。", Color("#d9534f"))
		refining = false
		refine_target = -1
		refine_progress_bar.visible = false
		refine_progress_label.visible = false
	paused = false
	refine_layer.visible = false


func _update_refine(delta: float) -> void:
	if not player.aperture.is_open(): return
	if not refining or refine_target<0 or refine_target>=player.captured.size(): return
	player.aperture.recover(delta)
	var c: Dictionary=player.captured[refine_target]
	var difficulty:=2.0 if c.id=="jiu_chong" else 1.0
	var available:float=(player.aperture.essence+player.aperture.refined_essence*2.0)/player.aperture.cost_at_stage(1.0)
	var progress:=clampf(float(c.get("progress",0)),0,100)
	var remaining:=(100.0-progress)*difficulty
	var spent:=minf(remaining,minf(available,delta))
	player.aperture.spend(spent)
	_update_owned_gu(delta)
	c["progress"]=100.0 if spent>=remaining else maxf(0,progress+spent/difficulty-(delta-spent)*0.12)
	refine_elapsed=float(c.progress)
	refine_progress_bar.value=refine_elapsed
	var hint:="真元不足，意志反抗中" if spent<delta and spent<remaining else "中断后意志会反抗"
	refine_progress_label.text="磨去意志 %.1f%% · 真元 %s · %s" % [refine_elapsed,player.aperture.amount_text(),hint]
	_sync_refine_absorb()
	if refine_elapsed>=100: _finish_refine()


func register_refined_gu(gu: GuVirtual) -> void:
	player.owned.append(gu.template_id)
	if player.vital_gu_id=="": player.vital_gu_id=gu.id
	for n in player.skill_slots.size():
		if player.skill_slots[n]=="":
			player.skill_slots[n]=gu.id
			break
	refined+=1

func _finish_refine() -> void:
	if not player.aperture.is_open(): return
	var i:=refine_target
	refining=false
	refine_target=-1
	refine_progress_bar.visible=false
	refine_progress_label.visible=false
	if i<0 or i>=player.captured.size(): return
	var c: Dictionary=player.captured[i]
	if float(c.get("progress",0))<100: return
	# 磨合已经完成。只在入窍写盘成功后通知界面，避免失败时留下幽灵实例。
	var gus:GuManager=get_node("/root/Gus")
	var previous_active:=gus.active_gu
	var previous_vital:=player.vital_gu_id
	var previous_slots:=player.skill_slots.duplicate()
	var blocked:=gus.is_blocking_signals()
	gus.set_block_signals(true)
	var gu:=gus.add_gu(String(c.id))
	gus.set_block_signals(blocked)
	if gu==null: return
	player.captured.remove_at(i)
	register_refined_gu(gu)
	if not save_game():
		gus.set_block_signals(true)
		gus.remove_gu(gu.id)
		gus.active_gu=previous_active
		gus.set_block_signals(blocked)
		player.captured.insert(i,c)
		player.owned.pop_back()
		player.vital_gu_id=previous_vital
		player.skill_slots.assign(previous_slots)
		refined-=1
		_action_message("保存失败，蛊虫仍在行囊。重试入窍无需再耗真元。")
		_rebuild_refine()
		return
	gus.gu_added.emit(gu)
	if previous_active==null: gus.active_gu_changed.emit(gu)
	var bar:=player.gu_bar
	bar.rebuild(player,gus)
	_action_message("炼化成功，%s已收入空窍。%s，Z / X 翻页。"%[gu.name,GuBar.label(bar.index_of(player,gu.id))])
	_rebuild_refine()


func _sync_refine_absorb() -> void:
	var blocker:=stone_absorption_blocker()
	refine_absorb.disabled=not blocker.is_empty()
	if refine_absorb.disabled:
		refine_absorb_retry=false
		refine_absorb.text=blocker
	elif refine_absorb_retry:
		refine_absorb.text="保存失败，元石已保留 · 点击重试"
	else:
		refine_absorb.text="吸收一块元石补充真元"

func _rebuild_refine() -> void:
	refine_absorb_retry=false
	refine_absorb.visible=not player.captured.is_empty()
	_sync_refine_absorb()
	refine_scroll.custom_minimum_size.y=clampf(player.captured.size()*50,50,300)
	for c in refine_list.get_children():
		refine_list.remove_child(c)
		c.queue_free()
	if player.captured.is_empty():
		refine_list.add_child(_label("外部行囊中没有待炼化的蛊虫。",14,UIStyle.DIM))
		return
	for i in player.captured.size():
		var c: Dictionary=player.captured[i]
		var row:=HBoxContainer.new()
		var picture:=GuArt.portrait(42)
		picture.texture=GuArt.texture(c.id)
		row.add_child(picture)
		var state:="正在炼化" if refining and refine_target==i else "未炼化 · 意志磨合 %.1f%%" % float(c.get("progress",0))
		var pending:=float(c.get("progress",0))>=100.0
		if pending: state="保存失败 · 磨合已满，重试不耗真元"
		var label:=_label("%s · %s" % [GuProgression.title(c.id),state],13,UIStyle.INK)
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var b:=UIStyle.button("重试入窍" if pending else "注入真元",_refine_at.bind(i,c))
		b.disabled=refining
		row.add_child(b)
		refine_list.add_child(row)


func _refine_at(i: int, expected: Dictionary = {}) -> void:
	if not player.aperture.is_open(): return
	if refining or i<0 or i>=player.captured.size(): return
	if not expected.is_empty() and not is_same(expected,player.captured[i]): return
	if float(player.captured[i].get("progress",0))>=100.0:
		refine_target=i
		_finish_refine()
		return
	refining=true
	refine_target=i
	refine_elapsed=float(player.captured[i].get("progress",0))
	refine_progress_bar.max_value=100
	refine_progress_bar.value=refine_elapsed
	refine_progress_bar.visible=true
	refine_progress_label.visible=true
	_rebuild_refine()


func _update_quest() -> void:
	pass


func in_debug_sandbox() -> bool:
	return dev_console!=null and dev_console.commands.sandbox

func save_game(reconcile:bool=false) -> bool:
	if not started or player == null or player.dead:
		return false
	# 沙盒中的事务照常完成，但不生成角色快照。退出只允许重建场景。
	if in_debug_sandbox(): return true
	var saved:=character_saves.save_character(character_id,_snapshot(reconcile))
	if not saved: _action_message(character_saves.last_error)
	return saved

func _snapshot(reconcile:bool=true) -> Dictionary:
	var data := {
		"shang_city":shang_city.save_data(),
		"version":8,
		"play_time":play_time,
		"day_time":day_time,
		"social_time":social_time,
		"gu_physical":player.gu_effects.save_data(),
		"utility_gu":player.utility_gu.save_data(),
		"body_gu":player.body_gu.save_data(),
		"boar_cultivation":player.boar_cultivation.save_data(),
		"gu_shop_purchased":gu_shop_purchased,
		"wildlife":wildlife.save_data(),
		"ground_drops":ground_drops.save_data(),
		"population":population.save_data(),
		"commissions":commissions.save_data(),
		"map_version":GameData.MAP_VERSION,
		"map_width":GameData.MAP_W,
		"map_height":GameData.MAP_H,
		"world_layer":world.layer,
		"terrain_layers":world.blocks.save_data(),
		"environment":world.environment.save_data(),
		"layer_explored":fog.save_layers(),
		"position":[player.position.x,player.position.y],
		"house_id":current_house_id if world.in_interior else "",
		"visited_sites":visited_sites,
		"claimed_camps":claimed_camps,
		"poi_cd":poi_cd,
		"hud_hidden":hud.minimal,
		"aperture":player.aperture.save_data(),
		"skill_slots":player.skill_slots,
		"vital_gu_id":player.vital_gu_id,
		"cave_gu_claimed":cave_gu_claimed,
		"jade_gu_purchased":jade_gu_purchased,
		"structure_version":DestructionSystem.STRUCTURE_VERSION,
		"world_damage":world.destruction.save_data(reconcile),
		"house_sections":world.destruction.save_sections(),
		"wood_impacts":world.destruction.wood_impacts.duplicate(),
		"world_salvaged":world.destruction.salvaged.keys(),
		"camera_zoom":zoom_level,
		"npcs":npc_save_data(),
		"body": player.body.save_data(),
		"hp": player.hp,
		"yuan": player.yuan,
		"rank": player.rank,
		"xiuwei": player.xiuwei,
		"crystals": player.crystals,
		"materials": player.materials,
		"owned": player.owned,
		"captured": player.captured,
		"discovered": player.discovered,
		"npc_quest": npc_quest_state,
		"captures": captures,
		"refined": refined,
		"quest_done": quest_done,
		"timeline":timeline.save_data(),
		"ren_zu_page":ren_zu_page,
		"kills": kills,
	}
	var inv := get_node_or_null("/root/Inv")
	if inv != null:
		data["inventory"] = inv.items
	var gus := get_node_or_null("/root/Gus")
	var hunger := get_node_or_null("/root/Hunger")
	if gus != null: data["gus"] = gus.save_data()
	if hunger != null: data["hunger"] = hunger.save_data()
	data["waypoint"] = [waypoint.x,waypoint.y]
	data["waypoint_name"] = waypoint_name
	data["waypoint_layer"] = waypoint_layer
	if not waypoint_counter.is_empty(): data["waypoint_counter"]=waypoint_counter
	fog.save_surface(data)
	data["map_pins"] = minimap_ui.save_pins()
	return data


func _load_save(snapshot: Dictionary = {}) -> bool:
	var d:Dictionary=snapshot if not snapshot.is_empty() else character_saves.load_character(character_id)
	if d.is_empty() or character_saves.is_dead(character_id): return false
	d=RegionMigration.snapshot(d)
	_restore_character(d)
	if not bool(d.get("fresh",false)):
		world._bake_textures()
		_restore_location(d)
	return true

func _restore_character(d:Dictionary) -> void:
	clear_impacts()
	weather.reset(character_id)
	if shang_city.active:
		shang_city.bout=false
		if is_instance_valid(shang_city.opponent): shang_city.opponent.queue_free()
		shang_city.opponent=null
		shang_city.leave(false)
	shang_city.load_data(d.get("shang_city",{}))
	ground_drops.load_data(d.get("ground_drops"),int(d.get("map_width",GameData.MAP_W)))
	ren_zu_page=clampi(int(d.get("ren_zu_page",0)),0,RenZuBook.CHAPTERS.size()-1)
	fx.clear_transients()
	get_node("/root/Gus").active_gu=null
	player.gu_bar=GuBar.new()
	if bool(d.get("fresh",false)):
		minimap_ui.load_pins([])
		cave_gu_claimed=false
		timeline.restore(self,{})
		player.reset_stats_for_rank(0)
		player.aperture.load_data(d.get("aperture",{"rank":0,"potential":44}))
		if world.in_interior: exit_house(false)
		world.layer=0
		fog.load_data([])
		fog.load_layers({})
		visited_sites={}
		claimed_camps={}
		poi_cd={}
		clear_waypoint(false)
		change_layer(0,world.random_spawn_position(character_id.hash()),false)
		var inv:=get_node("/root/Inv")
		inv.items.clear()
		inv.add_item("moon_petals",10)
		inv.add_item("bandage",3)
		inv.add_item("bamboo_wine",1)
		player.captured.clear()
		player.owned.clear()
		player.skill_slots.fill("")
		player.vital_gu_id=""
		player.discovered.assign(["hope_gu"])
		get_node("/root/Gus").owned_gus.clear()
		get_node("/root/Hunger").gu_data.clear()
		return
	play_time=maxf(0,float(d.get("play_time",0)))
	day_time=float(d.get("day_time",40))
	social_time=maxf(0,float(d.get("social_time",maxf(0,day_time-40))))
	bubbles=NpcBubbles.new()
	var source_map_version:=int(d.get("map_version",1))
	player.reset_stats_for_rank(character_saves.effective_rank(d))
	player.aperture.load_data(d.get("aperture",{}))
	cave_gu_claimed=bool(d.get("cave_gu_claimed",false))
	jade_gu_purchased=bool(d.get("jade_gu_purchased",false))
	gu_shop_purchased=d.get("gu_shop_purchased",{})
	if jade_gu_purchased and int(gu_shop_purchased.get("jade_skin",0))<1: gu_shop_purchased["jade_skin"]=1
	player.boar_cultivation.load_data(d.get("boar_cultivation",{}))
	player.gu_effects.load_data(d.get("gu_physical",{}))
	player.utility_gu.load_data(d.get("utility_gu",{}))
	player.body_gu.load_data(d.get("body_gu",{}))
	player.jade_guard=false
	player.light_support_id=""
	player.crystals = int(d.get("crystals", 60))
	player.materials = int(d.get("materials", 0))
	player.owned.clear()
	player.captured.clear()
	player.discovered.clear()
	var owned_raw = d.get("owned", [])
	for x in owned_raw:
		if GameData.GU.has(String(x)):
			player.owned.append(String(x))
	var cap_raw = d.get("captured", [])
	for x in cap_raw:
		if x is Dictionary and GameData.GU.has(String(x.get("id",""))):
			player.captured.append({
				"id": String(x.get("id", "moon_blade")),
				"rank": int(x.get("rank", 1)),
				"quality": "normal",
				"progress":float(x.get("progress",0)),
			})
	captures = int(d.get("captures", 0))
	refined = int(d.get("refined", 0))
	quest_done = bool(d.get("quest_done", false))
	kills = int(d.get("kills", 0))
	var inv := get_node_or_null("/root/Inv")
	if inv != null:
		inv.items = d.get("inventory", {}).duplicate()
	var disc_raw = d.get("discovered", [])
	for x in disc_raw:
		player.discovered.append(String(x))
	npc_quest_state = int(d.get("npc_quest", 0))
	player.hp = clampf(float(d.get("hp",player.max_hp)),1,player.max_hp)
	# 真元由 aperture 字段恢复，不能用旧 yuan 总量覆盖精炼层。
	player.body.load_data(d.get("body",{}))
	var gus := get_node_or_null("/root/Gus")
	var hunger := get_node_or_null("/root/Hunger")
	if gus != null:
		hunger.gu_data.clear()
		gus.load_data(d.get("gus",[]))
		# 独立实例带有本命、居处和口粮身份。旧档只有模板列表时才据此补建。
		if not gus.owned_gus.is_empty():
			player.owned.clear()
			for gu in gus.owned_gus: player.owned.append(gu.template_id)
	player.skill_slots.fill("")
	_sync_owned_gus()
	player.recall_palm_gu()
	if hunger != null and d.has("hunger"): hunger.load_data(d.hunger)
	# 只有缺少快捷位记录的旧档沿用自动分配。玩家手动留下的空位也要保留。
	if d.has("skill_slots") or not player.aperture.is_open():
		player.skill_slots.fill("")
		if player.aperture.is_open():
			var slots: Array=d.get("skill_slots",[])
			for i in mini(GuBar.WIDTH,slots.size()):
				if player.skill_slots.has(slots[i]): continue
				player.skill_slots[i]=String(slots[i])
				if equipped_gu(i)==null: player.skill_slots[i]=""
			# 三键老档原位保留（含留空），只补上新开放的六个键。
			if slots.size()==3:
				var next:=3
				for gu in gus.owned_gus:
					if next>=GuBar.WIDTH: break
					if gu.can_channel() and not player.skill_slots.has(gu.id):
						player.skill_slots[next]=gu.id
						next+=1
	player.gu_bar.rebuild(player,gus)
	player.vital_gu_id=String(d.get("vital_gu_id",""))
	var mark = d.get("waypoint",[0,0])
	clear_waypoint(false)
	if mark is Array and mark.size()==2:
		var destination:=Vector2(float(mark[0]),float(mark[1]))
		if int(d.get("waypoint_layer",0))==0: destination=World.migrate_outdoor_position(destination,source_map_version)
		set_waypoint(destination,String(d.get("waypoint_name","自定标记")),false,clampi(int(d.get("waypoint_layer",0)),0,2))
		var counter:Variant=d.get("waypoint_counter","")
		if counter is String and counter in CommissionLedger.COUNTERS and waypoint_layer==0:
			var house:=MountainJourney.house(counter)
			if waypoint_name==house.name and waypoint==house.pos+Vector2(0,40):
				waypoint_counter=counter
	world.layer=0
	fog.set_layer(0)
	world.destruction.load_data(d.get("world_damage",{}),d.get("world_salvaged",[]),d.get("house_sections",{}),d.get("wood_impacts",{}),false,int(d.get("structure_version",1)))
	world.travel_guide.reset()
	world.blocks.load_data(d.get("terrain_layers",{}),d.get("world_damage",{}))
	world.environment.load_data(d.get("environment",{}))

func _restore_location(d:Dictionary,navigation_ready:bool=false) -> void:
	var source_map_version:=int(d.get("map_version",1))
	fog.load_surface(d)
	fog.load_layers(d.get("layer_explored",{}))
	minimap_ui.load_pins(d.get("map_pins",[]))
	visited_sites=d.get("visited_sites",{}).duplicate()
	claimed_camps=d.get("claimed_camps",{}).duplicate()
	commissions.load_data(d.get("commissions",{}))
	poi_cd=d.get("poi_cd",{}).duplicate()
	hud.minimal=bool(d.get("hud_hidden",false))
	set_camera_zoom(float(d.get("camera_zoom",1.0)))
	var npcs: Dictionary=d.get("npcs",{})
	npc.load_data(npcs.get("aqing",{}))
	for id in residents: residents[id].load_data(npcs.get(id,{}))
	if world.in_interior: exit_house(false)
	var saved_pos: Array=d.get("position",[512,1040])
	var resume:=Vector2(float(saved_pos[0]),float(saved_pos[1])) if saved_pos.size()==2 else Vector2(512,1040)
	var house_id:=String(d.get("house_id",""))
	if house_id!="":
		# Indoor coordinates live beyond the map; retain room-local positions after expansion.
		var source_width:=int(d.get("map_width",80))
		resume.x+=HouseInterior.migration_offset(source_width)
		for house in World.HOUSE_DATA:
			if house.id!=house_id: continue
			player.position=world.safe_outdoor_position(house.pos+Vector2(0,50))
			if world.entrance_open(house_id):
				enter_house(house)
				if HouseInterior.BOUNDS.has_point(resume-HouseInterior.ORIGIN) and not world.collides(resume.x,resume.y,12): player.position=resume
			break
	else: player.position=world.safe_position(World.migrate_outdoor_position(resume,source_map_version),true)
	wildlife.load_data(d.get("wildlife"))
	population.load_data(d.get("population"),navigation_ready)
	timeline.restore(self,d.get("timeline",{}),day_time if d.has("day_time") else population.day_clock/MountainJourney.MINUTES_PER_SECOND)
	var saved_layer:=clampi(int(d.get("world_layer",0)),0,2)
	if house_id=="": change_layer(saved_layer,resume if saved_layer>0 else player.position,false)
	if bool(d.get("shang_city",{}).get("active",false)):
		world.layer=0
		shang_city.enter(true,resume)
	_update_night(0)



func add_log(text: String, color: Color) -> void:
	if dev_console!=null: dev_console.record("游戏",text)
	logs.append({"text": text, "color": color, "time":Time.get_ticks_msec()})
	while logs.size() > 8:
		logs.pop_front()


func toggle_pause(force = null) -> void:
	if not running or player.dead:
		return
	if force == null:
		paused = not paused
	else:
		paused = bool(force)
	if paused: streams.clear(self)
	pause_layer.visible = paused


func _use_bandage() -> void:
	var id := body_ui.selected_part if body_ui != null and body_ui.visible else ""
	if id == "":
		if player.body.neck_timer>=0:
			treat_part("neck")
			return
		id="torso"
		for part in player.body.parts:
			if player.body.part_bleed_rate(part)>player.body.part_bleed_rate(id): id=part
	treat_part(id)


func needs_bandage(id: String) -> bool:
	var b:=player.body
	if not b.parts.has(id): return false
	var part:Dictionary=b.parts[id]
	return b.part_bleed_rate(id)>0 or (id=="neck" and b.neck_timer>=0) or (not part.destroyed and part.hp<part.max_hp)

func treat_part(id: String) -> bool:
	if player.dead or player.body.dead or not player.body.parts.has(id): return false
	var b := player.body
	var p: Dictionary = b.parts[id]
	if not needs_bandage(id):
		_action_message("此部位无需包扎。毁损部位需要有明确再生能力的蛊术。")
		return false
	var inv:Inventory=get_node("/root/Inv")
	if not inv.has_item("bandage"):
		_action_message("需要一份绷带，可在古月药堂或商铺购买。")
		return false
	var old_hp:float=p.hp
	var old_loss:=b.total_bleed_rate()
	if not _save_treatment(id): return false
	if p.destroyed: _action_message("%s已止血，无法恢复%s部位。"%[p.name,b.part_status(id)])
	else: _action_message("已处理%s，恢复可修复的部位耐久。" % p.name)
	body_ui.show_treatment(id,old_hp,old_loss)
	return true


# 营地、身体页、街坊和药堂共用一次写入。保存成功后才通知背包与伤势界面。
func _save_treatment(id: String, helper:WorldPerson=null) -> bool:
	var clinic:=id.is_empty()
	if helper!=null and (clinic or population.streets.offered_dressing(helper)!=id): return false
	var inv:Inventory=get_node("/root/Inv")
	var b:=player.body
	var wounds:=b.save_data()
	var old_items:Dictionary={}
	var old_social:Dictionary={}
	var blocked:=b.is_blocking_signals()
	if clinic:
		player.crystals-=2
	elif helper!=null:
		old_items=helper.carried_items.duplicate()
		old_social=helper.social.save_data(helper)
		helper.carried_items.bandage-=1
		if helper.carried_items.bandage==0: helper.carried_items.erase("bandage")
		helper.social.bandage_due=false
		helper.social.record(helper,"repaid","用自己的一条绷带替你包扎了%s。"%b.parts[id].name,"player")
	else:
		old_items=inv.items.duplicate()
		var bag_blocked:=inv.is_blocking_signals()
		inv.set_block_signals(true)
		var consumed:=inv.remove_item("bandage",1)
		inv.set_block_signals(bag_blocked)
		if not consumed: return false
	b.set_block_signals(true)
	b.stop_bleed(id)
	if not clinic: b.heal_part(id,12)
	var saved:=save_game()
	if not saved:
		b.load_data(wounds)
		if clinic: player.crystals+=2
		elif helper!=null:
			helper.carried_items=old_items
			helper.social.load_data(helper,old_social)
		else:
			inv.items.clear()
			inv.items.merge(old_items)
	b.set_block_signals(blocked)
	if not saved:
		_action_message("保存失败，伤势未改变，未收取元石。" if clinic else "保存失败，伤势未改变，绷带已保留。")
		if body_ui.is_visible_in_tree(): journal.footer.text=last_action_message
		return false
	if not clinic and helper==null: inv.item_removed.emit("bandage",1)
	b.state_changed.emit()
	return true


func _action_message(message: String) -> void:
	last_action_message=message
	add_log(message,UIStyle.JADE)


func _sync_owned_gus() -> void:
	var gus := get_node_or_null("/root/Gus")
	if gus == null: return
	var ordered: Array[GuVirtual] = []
	for id in player.owned:
		var found: GuVirtual = null
		for gu in gus.owned_gus:
			if gu.template_id==id and not ordered.has(gu):
				found=gu
				break
		if found == null:
			found=gus.add_gu(id)
		if found != null: ordered.append(found)
	for gu in gus.owned_gus:
		if not ordered.has(gu): get_node("/root/Hunger").unregister_gu(gu.id)
	gus.owned_gus=ordered
	if not ordered.is_empty():
		gus.set_active_gu(ordered[0])
		for i in mini(3,ordered.size()):
			if player.skill_slots[i]=="" and ordered[i].location!="bag" and not ordered[i].dead: player.skill_slots[i]=ordered[i].id
	else: gus.active_gu=null


func _tracked_actor() -> WorldPerson:
	if waypoint_layer!=0 or not waypoint_name.ends_with(" · 行踪"): return null
	var who:=waypoint_name.trim_suffix(" · 行踪")
	var local:String=population.streets.people_by_name.get(who,"")
	if local!="": return population.actors.get(local)
	for id in CanonPeople.ORDER+WolfTide.GUARDS:
		var person:WorldPerson=population.actors.get(id)
		if person!=null and who==person.npc_name: return person
	return null

func _try_marked_person() -> bool:
	if not world.on_surface(): return false
	var person:=_tracked_actor()
	if person==null or not person_talk_blocker(person).is_empty(): return false
	talk_to_person(person)
	return true

func site_has_priority() -> bool:
	if not world.on_surface(): return false
	var site:=world.exploration_at(player.position)
	if site.is_empty(): return false
	# 站在新街区地标中心时，路过的街坊不能抢走踏查/补给键。
	if (site.has("region") or FiveRegions.TOWNS.has(site.id)) and TerrainLayers.center(site.pos).distance_to(player.position)<=32.0: return true
	return waypoint_layer==0 and waypoint!=Vector2.ZERO and not visited_sites.has(site.id) and MountainJourney.surface_point(site).distance_to(waypoint)<76

func _try_marked_site() -> bool:
	return site_has_priority() and _try_poi_interact()

func _try_house_interact() -> bool:
	if shang_city.active: return shang_city.interact()
	if world.in_interior:
		var action := world.interior.interaction_at(player.position)
		match action:
			"exit": exit_house()
			"rest": rest_at_bed()
			"storage": open_journal("inventory")
			"flower_cave": _claim_cave_gu()
			"spring_cave": open_awakening()
			"ancestral": village_ui.show_service(action)
			"clinic","shop","archive","home":
				if service_available(action): village_ui.show_service(action)
				else: _action_message("这里的住民已死亡或与你敌对，无法提供服务。")
			_:
				var building:=SettlementData.building(action)
				if not building.is_empty():
					if building.service=="spring" or service_available(action): village_ui.show_service(action)
					else: _action_message("这里的住民已死亡或与你敌对，无法提供服务。")
		return action!=""
	var h := world.house_at(player.position)
	if h.is_empty(): return false
	enter_house(h)
	return true


func enter_house(h: Dictionary) -> void:
	if world.layer>0 or world.in_interior or not world.entrance_open(h.id): return
	stop_meditation("")
	clear_impacts()
	outdoor_return=h.pos+Vector2(0,50)
	current_house_id=h.id
	player.utility_gu.clear_active()
	player.body_gu.clear_active()
	current_house_name=h.name
	world.in_interior=true
	world.visible=false
	world.props.visible=false
	enemies_root.visible=false
	population.set_visible(false)
	npc.visible=false
	for id in residents: residents[id].visible=not residents[id].outdoors and id==current_house_id
	projectiles.clear()
	pending_melee.clear()
	fx.clear_transients()
	target_hint=null
	player.capture_target=null
	player.capture_progress=0
	if world.interior == null:
		world.interior=HouseInterior.new()
		world.interior.game=self
		add_child(world.interior)
	world.interior.house_id=h.id
	world.interior.house_name=h.name
	world.interior.visible=true
	world.interior.queue_redraw()
	player.position=HouseInterior.ORIGIN+Vector2(0,135)
	camera.limit_left=int(HouseInterior.ORIGIN.x)-1100
	camera.limit_right=int(HouseInterior.ORIGIN.x)+1100
	camera.limit_top=int(HouseInterior.ORIGIN.y)-1000
	camera.limit_bottom=int(HouseInterior.ORIGIN.y)+1000
	_snap_camera()
	zone_banner_text=h.name
	zone_banner_time=2.0
	_action_message("进入%s。走近人物或家具按 E 交互。" % h.name)


func exit_house(should_save: bool = true) -> void:
	if not world.in_interior: return
	clear_impacts()
	player.utility_gu.clear_active()
	player.body_gu.clear_active()
	world.in_interior=false
	world.visible=true
	world.props.visible=true
	enemies_root.visible=true
	population.set_visible(true)
	npc.visible=true
	for person in residents.values(): person.visible=person.outdoors
	world.interior.visible=false
	projectiles.clear()
	pending_melee.clear()
	fx.clear_transients()
	stop_meditation("")
	player.position=outdoor_return
	current_house_id=""
	current_house_name=""
	_set_layer_limits(0)
	_snap_camera()
	if should_save: save_game()
	_action_message("回到"+world.zone_name(world.zone_at(player.position))+"。")


func buy_supply(id: String, cost: int) -> bool:
	if not world.in_interior or not service_available(current_house_id): return false
	var stock:=SettlementData.stock(current_house_id)
	if not stock.has(id) or cost!=int(stock[id]): return false
	var inv:Inventory=get_node("/root/Inv")
	var count:=SettlementData.supply_count(id)
	if inv.room_for(id)<count:
		_action_message("%s还可携带 %d 份，装不下整批 %d 份。未扣元石。" % [inv.get_item_name(id),inv.room_for(id),count])
		return false
	if player.crystals<cost:
		_action_message("元石不足，还需要 %d 元石。" % (cost-player.crystals))
		return false
	var old_bag:=inv.items.duplicate()
	player.crystals-=cost
	inv.add_item(id,count)
	if not save_game():
		player.crystals+=cost
		inv.items=old_bag
		inventory_ui.refresh_inventory()
		_action_message("保存失败，已取消购买并退还元石。")
		return false
	_action_message("购得%s ×%d，花费 %d 元石。" % [inv.get_item_name(id),count,cost])
	return true


func buy_jade_gu() -> bool:
	return buy_gu("jade_skin")

func gu_shop_remaining(id: String) -> int:
	var bought:=int(gu_shop_purchased.get(id,0))
	if id=="jade_skin" and jade_gu_purchased: bought=maxi(1,bought)
	return maxi(0,int(GuProgression.SHOP_LIMITS.get(id,1))-bought)

func buy_gu(id: String) -> bool:
	if not world.in_interior or not service_available(current_house_id): return false
	if not GameData.shop_gu_ids(current_house_id).has(id): return false
	var data:Dictionary=GameData.GU[id]
	if gu_shop_remaining(id)<=0:
		_action_message("%s已经售出。" % data.name)
		return false
	var price:int=GameData.GU_SHOP[id]
	if player.crystals<price:
		_action_message("%s售价 %d 元石，钱袋不足。" % [data.name,price])
		return false
	var old_stock:=gu_shop_purchased.duplicate()
	var old_jade:=jade_gu_purchased
	var new_discovery:=not player.discovered.has(id)
	player.crystals-=price
	gu_shop_purchased[id]=int(GuProgression.SHOP_LIMITS.get(id,1))-gu_shop_remaining(id)+1
	if id=="jade_skin": jade_gu_purchased=true
	player.captured.append({"id":id,"rank":int(data.rank),"quality":"normal","progress":0.0})
	if new_discovery: player.discovered.append(id)
	if not save_game():
		player.crystals+=price
		gu_shop_purchased=old_stock
		jade_gu_purchased=old_jade
		player.captured.pop_back()
		if new_discovery: player.discovered.erase(id)
		_action_message("保存失败，已恢复蛊虫库存并退还元石。")
		return false
	_action_message("%s已放入外部行囊，尚未炼化。" % data.name)
	return true


func sell_supply(id: String) -> bool:
	if not world.in_interior or not SettlementData.can_sell(current_house_id,id) or not service_available(current_house_id): return false
	var price:int=Inventory.SELL_PRICES.get(id,0)
	var inv:Inventory=get_node("/root/Inv")
	var old_bag:=inv.items.duplicate()
	if price<=0 or not inv.remove_item(id,1): return false
	player.crystals+=price
	if not save_game():
		player.crystals-=price
		inv.items=old_bag
		inventory_ui.refresh_inventory()
		_action_message("保存失败，已取消出售并返还物品。")
		return false
	_action_message("售出%s ×1，得到 %d 元石。" % [inv.get_item_name(id),price])
	return true


func clinic_heal() -> bool:
	if player.dead or player.body.dead: return false
	if not world.in_interior or SettlementData.service(current_house_id)!="clinic" or not service_available(current_house_id): return false
	var b:=player.body
	if b.total_bleed_rate()<=0:
		_action_message("普通医者只能包扎止血。没有已接入的再生蛊术，不能修复断肢、毁眼。")
		return false
	if player.crystals<2:
		_action_message("包扎需要两块元石。")
		return false
	if not _save_treatment(""): return false
	_action_message("伤口已经包扎止血；缺失部位没有再生。")
	return true


func rest_at_bed() -> void:
	_action_message("床榻供休息。真元按资质自然恢复；J 可温养窍壁，休息不会瞬间治愈。")


func do_dash() -> void:
	if combat.guard_left>0 or player.impact.active: return
	stop_meditation("疾步打断打坐。")
	stop_gu_training("")
	if player.dash_cd > 0.0 or player.dead:
		return
	if player.body != null and not player.body.can_dash():
		add_log("腿部伤势太重，无法疾步。", Color("#d9534f"))
		return
	player.dash_cd = 2.4
	if not player.gu_effects.spend_stamina(25):
		player.dash_cd=0
		_action_message("体力不足以疾步，稍作休息；黄骆天牛蛊可减少消耗。")
		return
	player.dash_t = 0.13
	# 普通疾跑不提供无敌。
	fx.burst(player.position.x, player.position.y, Color("#cfd8cf"), 8, 100.0, 0.3)


# ------------------------------------------------------------------ 音效（程序生成，无需素材）

func _play_tone(freq: float, duration: float, volume: float = 0.18) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var key := "%d_%.3f_%.3f" % [int(freq), duration, volume]
	var stream: AudioStreamWAV = _tone_cache.get(key)
	if stream == null:
		var rate := 16000
		var count := int(rate * duration)
		var data := PackedByteArray()
		data.resize(count * 2)
		for i in count:
			var env := 1.0 - float(i) / float(count)
			var sample := sin(TAU * freq * float(i) / float(rate)) * volume * env
			data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
		stream = AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = rate
		stream.stereo = false
		stream.data = data
		_tone_cache[key] = stream
	_play_sfx(stream)

func _play_sfx(stream:AudioStreamWAV) -> void:
	var player: AudioStreamPlayer = null
	for p in _sfx_pool:
		if not p.playing:
			player = p
			break
	if player == null:
		if _sfx_pool.size() >= 10:
			return
		player = AudioStreamPlayer.new()
		add_child(player)
		_sfx_pool.append(player)
	player.stream = stream
	player.bus = "SFX"
	player.play()


func set_camera_zoom(value:float,ease_wheel:bool=false) -> void:
	var target:=clampf(value,0.65,1.75)
	if ease_wheel and target==zoom_level: return
	_zoom_from=camera.zoom.x
	_zoom_elapsed=0.0 if ease_wheel else ZOOM_SECONDS
	zoom_level=target
	if not ease_wheel: camera.zoom=Vector2.ONE*zoom_level

func destruction_power() -> float:
	return 1.0 # 破坏由实际攻击与材料硬度结算；升转不会凭空强化肉身。


func clear_impacts() -> void:
	streams.clear(self,false)
	combat.reset()
	player.impact.clear()
	player.reset_combo()
	for person in active_npcs():
		person.impact.clear()
		person.cancel_attack()


func active_npcs() -> Array:
	if shang_city!=null and shang_city.active:
		return [shang_city.opponent] if is_instance_valid(shang_city.opponent) and shang_city.bout else []
	if world.layer>0: return []
	if world.in_interior:
		return [residents[current_house_id]] if residents.has(current_house_id) else []
	var people:Array=[npc]
	for person in residents.values():
		if person.outdoors: people.append(person)
	people.append_array(population.actors.values())
	return people

func active_enemies() -> Array:
	return enemies if world.on_surface() else []

func change_layer(value: int, arrival: Vector2, persist: bool = true) -> void:
	if value not in [0,1,2]: return
	clear_impacts()
	if world.in_interior: exit_house(false)
	stop_meditation("")
	stop_gu_training("")
	world.layer=value
	player.utility_gu.clear_active()
	player.body_gu.clear_active()
	world.visible=true
	world.props.visible=value==0
	enemies_root.visible=value==0
	population.set_visible(value==0)
	npc.visible=value==0
	for person in residents.values(): person.visible=value==0 and person.outdoors
	projectiles.clear()
	pending_melee.clear()
	fx.clear_transients()
	_world_attack_held=false
	target_hint=null
	player.capture_target=null
	player.capture_progress=0
	player.position=world.safe_position(arrival,true)
	update_water_state(false)
	fog.set_layer(value)
	weather.sync(self)
	fog.reveal(player.position,fog.radius_world())
	_set_layer_limits(value)
	_snap_camera()
	world.queue_redraw()
	minimap_ui.view_layer(value)
	last_zone=""
	if persist:
		_action_message("来到"+TerrainLayers.NAMES[value]+"。E 使用石阶，M 查看分层地图。")
		save_game()

func _try_layer_interact() -> bool:
	if shang_city.active: return false
	if world.in_interior: return false
	var portal:=world.blocks.portal_at(player.position,world.layer)
	if not portal.is_empty() and world.attack_clear(player.position,portal.pos):
		change_layer(int(portal.to_layer),portal.to_pos)
		return true
	var site:=world.blocks.site_at(player.position,world.layer)
	if site.is_empty() or not world.attack_clear(player.position,site.pos): return false
	var detail:String=site.text
	var claimed:=world.blocks.claimed.has(site.id)
	var result:=_settle_site(site.id,world.blocks.visited,{} if claimed else site.loot,world.blocks.claimed,true)
	if not result.ok: return true
	if not site.loot.is_empty():
		detail+=" 此处补给已取走。" if claimed else " "+String(result.receipt)
	_action_message(detail)
	world.queue_redraw()
	return true

func hit_terrain(cell: Vector2i, amount: float, direction: Vector2, lateral: bool = false, persist: bool = true) -> Dictionary:
	if shang_city.active: return {}
	if world.in_interior: return {}
	var result:=world.blocks.hit(cell,world.layer,amount,lateral)
	if result.is_empty(): return result
	var message:="%s · %.0f / %.0f"%[result.name,result.hp,result.max_hp]
	if result.kind==0 and result.destroyed:
		message="浅坑 · 通行减速"
		_play_tone(104,0.11,0.10)
	if result.destroyed and result.lateral:
		message="凿开山洞 · 可通行" if world.blocks.tunnel_at(cell) else "山岩击穿 · 可通行"
		_play_tone(85,0.16,0.15)
	fx.text(result.pos.x,result.pos.y-22,message,UIStyle.GOLD,12)
	if result.destroyed:
		if result.kind!=0: world.environment.clear_rock(cell,world.layer)
		if result.kind==0:
			fx.burst(result.pos.x,result.pos.y,Color("bd996c"),14,66,0.48)
			fx.eject_blocks(result.pos,direction,18,Color("8d6846"))
		else: fx.eject_blocks(result.pos,direction,amount,world.blocks.color_at(cell,world.layer))
		if not result.loot.is_empty():
			var receipt:=ground_drops.collect_field(result.loot,true)
			if not receipt.is_empty(): _action_message(receipt)
	else:
		fx.burst(result.pos.x,result.pos.y,Color("aba58e"),4,55,0.25)
	if result.damage>0:
		motion_audio.rock(result.pos,result.destroyed)
		fx.impact_mark(result.pos,direction,result.destroyed)
		shake=maxf(shake,2.0 if result.destroyed else 0.6)
		if persist: save_game()
	return result

func _try_settlement_talk() -> bool:
	if not world.on_surface(): return false
	var nearest:Npc=null
	var accessible:Npc=null
	var talk_distance:=80.0
	var distance:=80.0
	for person:Npc in active_npcs():
		if not person.outdoors: continue
		var current:=player.position.distance_to(person.position)
		if current<distance:
			nearest=person
			distance=current
		if current<talk_distance and person_talk_blocker(person)=="":
			accessible=person
			talk_distance=current
	if accessible!=null: nearest=accessible
	if nearest==null: return false
	var blocker:=person_talk_blocker(nearest)
	if blocker!="": _action_message(blocker)
	else: talk_to_person(nearest)
	return true

func person_at_screen(screen_position: Vector2) -> Npc:
	var selected: Npc=null
	for person: Npc in active_npcs():
		if not is_instance_valid(person) or not person.is_visible_in_tree() or not fog.can_see(person.position): continue
		var local:Vector2=get_viewport().get_canvas_transform().affine_inverse()*screen_position-person.visual_position()
		if person.inspection_rect().has_point(local):
			if selected==null or person.position.y>selected.position.y: selected=person
	return selected

func inspect_person(person: Npc) -> void:
	if not _can_act() or not is_instance_valid(person) or not active_npcs().has(person): return
	if not person.is_visible_in_tree() or not fog.can_see(person.position): return
	npc_inspect_ui.show_person(person)

func person_talk_blocker(person: Npc, across_counter:bool=false) -> String:
	if not is_instance_valid(person) or not active_npcs().has(person): return "人物已不在当前场景。"
	if person.dead: return "已死亡，无法交谈或提供服务。"
	if person is WorldPerson and person.ice_trapped(): return "冰隙封闭，听不见里面的回应。"
	if person is WorldPerson and timeline.tide.guard_busy(person): return "巡卫正在抵挡狼群，等他脱身再交谈。"
	if person.hostile: return "与你敌对，拒绝交谈与服务。"
	if person is WorldPerson and (population.valid_target(person,person.target) or person.flee_left>0): return "此人正在交战或避险，暂时无法交谈。"
	if person.resident_id!="aqing" and not person.outdoors and not service_available(person.resident_id): return "所在建筑已毁损，暂时无法提供服务。"
	# 柜台双方可以说话。人物物品、包扎、地表互动仍须在普通近身范围内。
	if across_counter and world.in_interior and world.interior!=null and residents.get(current_house_id)==person:
		var desk:=HouseInterior.ORIGIN+HouseInterior.DESK_FOCUS
		if world.interior.house_id==current_house_id and not world.interior.broken("desk") and world.interior.interaction_at(player.position)==current_house_id and player.position.distance_to(desk)<105 and person.position.distance_to(desk)<105:
			return ""
	if player.position.distance_to(person.position)>=80: return "距离较远，请靠近人物后再交谈。"
	if not world.conversation_clear(player.position,person.position): return "中间有遮挡，请绕到人物身边再交谈。"
	return ""

func talk_to_person(person: Npc) -> void:
	if not _can_act() or person_talk_blocker(person,true)!="": return
	village_ui.show_conversation(person)

func service_available(id: String) -> bool:
	if id=="home": return not world.destruction.broken("house:home")
	return residents.has(id) and not residents[id].dead and not residents[id].hostile and not world.destruction.broken("house:"+id)

func npc_save_data() -> Dictionary:
	var data := {"aqing":npc.save_data()}
	for id in residents: data[id]=residents[id].save_data()
	return data

func strike_world(center: Vector2, radius: float, damage: float, element: String, direction: Vector2 = Vector2.ZERO, cone: float = -1.0, include_people: bool = true, only_id: String = "", persist: bool = true, impact_dir: Vector2 = Vector2.ZERO) -> Array:
	# Snapshot visibility before destruction: a single swing cannot break through a wall and hit behind it.
	var people:Array=[]
	if include_people:
		for person in active_npcs():
			if person.dead: continue
			var offset:Vector2=person.position-center
			if offset.length()<=radius+person.radius and (direction==Vector2.ZERO or offset.normalized().dot(direction)>=cone) and world.attack_clear(center,person.position):
				people.append(person)
	var hits := world.destruction.hit_area(center,radius,damage,destruction_power(),current_house_id if world.in_interior else "",direction,cone,only_id,element,impact_dir)
	var damaged:=false
	for hit in hits:
		if hit.blocked:
			fx.burst(hit.pos.x,hit.pos.y,Color("aeb9bd"),3,45,0.2)
			fx.text(hit.pos.x,hit.pos.y-25,"过于坚硬 · 未造成破坏",UIStyle.DIM,12)
			continue
		damaged=true
		var wood:bool=hit.kind in ["tree","bamboo","house","furniture","bonfire","plank"]
		fx.burst(hit.pos.x,hit.pos.y,Color("ba9765") if wood else Color("a6b2b3"),18 if hit.destroyed else 5,110 if hit.destroyed else 70,0.5 if hit.destroyed else 0.3)
		if hit.section>=0:
			var part:String=world.destruction.objects[hit.id].structure.section_name(hit.section)
			var feedback:=part+"破开" if hit.breach else "%s -%.1f"%[part,hit.damage]
			fx.text(hit.pos.x-60,hit.pos.y-86,("墙体坍塌" if hit.kind=="wall" else "梁架断裂") if hit.destroyed else feedback,UIStyle.GOLD,13)
			if hit.breach and hit.id.begins_with("house:"):
				population.refresh_navigation(world.destruction.objects[hit.id].rect.grow(16))
			if hit.breach and not hit.destroyed: _play_tone(173,0.12,0.11)
		else:
			var feedback:="%s -%.1f / 耐久 %.0f"%[world.destruction.object_name(hit.id),hit.damage,hit.hp]
			if hit.destroyed: feedback=world.destruction.object_name(hit.id)+"毁损"
			fx.text(hit.pos.x-60,hit.pos.y-86 if hit.kind=="furniture" else hit.pos.y-25,feedback,UIStyle.GOLD,11)
		if hit.destroyed:
			if hit.kind=="plank":
				_play_tone(155,0.12,0.12)
				_action_message("木板断裂，经过时减速。按 F 用木料修缮。")
				continue
			if hit.kind not in ["house","wall","tree","bamboo","furniture"]:
				fx.eject_blocks(hit.pos,(hit.pos-player.position).normalized(),damage,Color("b48b58") if wood else Color("a6b2b3"))
				fx.impact_mark(hit.pos,(hit.pos-player.position).normalized(),true)
			var receipt:=ground_drops.collect_field(hit.loot) if not hit.loot.is_empty() else "可回收材料已取尽。"
			_action_message("%s已毁损。%s"%[world.destruction.object_name(hit.id),receipt])
			_play_tone(130 if wood else 85,0.16,0.15)
	for person in people:
		var push:Vector2=person.position-center
		hit_person(person,damage,element,push if not push.is_zero_approx() else direction)
	if damaged and persist: save_game()
	return hits


func materials_text(items: Dictionary) -> String:
	var parts:=PackedStringArray()
	var inv:Inventory=get_node("/root/Inv")
	for item in items: parts.append("%s ×%d"%[inv.get_item_name(item),int(items[item])])
	return " / ".join(parts)


func repair_unavailable_reason(id: String) -> String:
	if id==SettlementWalls.ID: return world.walls.unavailable(self)
	var destruct:DestructionSystem=world.destruction
	if not running or player.dead or player.body.unconscious: return "当前无法修缮。"
	if not destruct.within_reach(id,player.position,current_house_id if world.in_interior else ""):
		return "请靠近该物件，在同一地点修缮。"
	if not destruct.repairable(id): return "自然地物暂不能修复或再生。"
	var cost:=destruct.repair_cost(id)
	if cost.is_empty(): return "物件完好，无需修缮。"
	var obj:Dictionary=destruct.objects[id]
	if (destruct.broken(id) and obj.kind!="plank") or (obj.has("structure") and obj.structure.breached()):
		var rect:Rect2=obj.rect
		var people:Array=[player]
		people.append_array(active_npcs())
		if not world.in_interior: people.append_array(enemies)
		for person in people:
			if not is_instance_valid(person) or person.dead: continue
			if rect.grow(float(person.radius)+2).has_point(person.position):
				return "原址有人占据，请先离开原址再重建。"
	var inv:Inventory=get_node("/root/Inv")
	for item in cost:
		if not inv.has_item(item,int(cost[item])): return "材料不足，需要："+materials_text(cost)+"。"
	return ""


func repair_world_object(id: String) -> bool:
	if id==SettlementWalls.ID: return world.walls.repair(self)
	var reason:=repair_unavailable_reason(id)
	if reason!="":
		_action_message(reason)
		return false
	var destruct:DestructionSystem=world.destruction
	var cost:=destruct.repair_cost(id)
	if not destruct.repair(id,get_node("/root/Inv")): return false
	if id.begins_with("house:"): population.refresh_navigation(destruct.objects[id].rect.grow(16))
	var pos:Vector2=destruct.objects[id].rect.get_center()
	fx.ring(pos.x,pos.y,UIStyle.JADE,12,48,0.5)
	_action_message("%s已修复，消耗%s。"%[destruct.object_name(id),materials_text(cost)])
	save_game()
	return true

func toggle_meditation() -> void:
	if not player.aperture.is_open():
		_action_message("尚未开窍，没有可温养的窍壁；按 Q 查看希望蛊指引。")
		return
	if meditating:
		stop_meditation("冲窍中断，已耗真元不返还。" if player.aperture.crossing else "收功，保留窍壁温养进度。")
		save_game()
		return
	if player.aperture.at_limit():
		_action_message("已达五转巅峰，无需再温养窍壁。")
		return
	if player.aperture.wall_progress>=100:
		_action_message("窍壁温养完成，请在 Q 空窍页冲关。")
		return
	if not can_meditate():
		_action_message("需远离敌人、停止受击并处理出血或中毒后才能打坐。")
		return
	meditating=true
	stop_gu_training("")
	meditation_seconds=0.0
	player.capture_target=null
	player.capture_progress=0.0
	_action_message("开始打坐。J 收功；移动、攻击或受伤会中断。")

func can_meditate() -> bool:
	if world.swimming_at(player.position): return false
	if player.dead or player.body.unconscious or player.body.total_bleed_rate()>0 or player.body.recovery_delay>0:
		return false
	if float(player.status.get("burn",0))>0 or float(player.status.get("poison",0))>0: return false
	if not world.in_interior:
		for enemy in active_enemies():
			if not enemy.dead and enemy.position.distance_to(player.position)<260: return false
	for person in active_npcs():
		if person.hostile and not person.dead and person.position.distance_to(player.position)<260: return false
	return true

func _update_meditation(delta: float) -> void:
	if not meditating or paused: return
	if player.aperture.at_limit():
		stop_meditation("已达五转巅峰，无需再温养窍壁。")
		return
	if not can_meditate():
		stop_meditation("无法继续集中精神，打坐中断。")
		return
	meditation_seconds+=delta
	if player.aperture.crossing:
		if player.aperture.advance_crossing(delta):
			stop_meditation("冲窍成功，进入%d转初阶；已解锁对应转数蛊的催动。"%player.aperture.rank)
			save_game()
		elif not player.aperture.crossing:
			stop_meditation("真元中断，冲窍停止；已消耗的真元不返还。")
		return
	player.aperture.cultivate(delta*player.utility_gu.cultivation_multiplier())
	if player.aperture.wall_progress>=100:
		stop_meditation("窍壁温养完成，请在 Q 空窍页冲关。")


func stop_meditation(message: String) -> void:
	player.aperture.cancel_crossing()
	if not meditating: return
	meditating=false
	if message!="": _action_message(message)

func record_reaction(title: String) -> void:
	reaction_events.append({"title":title,"time":2.5})
	while reaction_events.size()>3: reaction_events.pop_front()


func _update_reaction_events(delta: float) -> void:
	for i in range(reaction_events.size()-1,-1,-1):
		reaction_events[i].time-=delta
		if reaction_events[i].time<=0: reaction_events.remove_at(i)

func _update_hazards(delta: float) -> void:
	for hazard in fx.hazards:
		hazard["tick"]=float(hazard.get("tick",0))+delta
		if hazard.tick<0.5: continue
		hazard.tick-=0.5
		for enemy in active_enemies().duplicate():
			if not enemy.dead and enemy.position.distance_to(hazard.pos)<float(hazard.r):
				damage_enemy(enemy,float(hazard.dps)*0.5,String(hazard.element))
		for person in active_npcs():
			if not person.dead and person.position.distance_to(hazard.pos)<float(hazard.r):
				person.take_damage(float(hazard.dps)*0.5,self,String(hazard.element))

func turn_gu_page(step: int) -> void:
	var bar:=player.gu_bar
	var old:=bar.page
	bar.rebuild(player,get_node("/root/Gus"))
	# 旧末页消失时，下一页回常用，上一页到新的末页。
	if old>=bar.page_count():
		bar.page=0 if step>0 else bar.page_count()-1
	else:
		bar.page=posmod(old+step,bar.page_count())
	if bar.page_count()==1:
		_action_message("已在常用页。其余未绑定的蛊收入空窍后会自动分页。")

func equipped_gu(slot: int) -> GuVirtual:
	var id:=player.gu_bar.id_at(player,slot)
	if id.is_empty(): return null
	var gu:GuVirtual=get_node("/root/Gus").get_gu_by_id(id)
	return gu if gu!=null and gu.can_channel() else null

func equip_gu(id: String, slot: int) -> bool:
	if not player.aperture.is_open():
		_action_message("尚未开窍，无法绑定催蛊快捷位。")
		return false
	var gu: GuVirtual=get_node("/root/Gus").get_gu_by_id(id)
	if gu==null or not gu.can_channel() or slot<0 or slot>=GuBar.WIDTH:
		_action_message("请选择空窍或身体内的一只存活蛊虫，再绑定快捷位。")
		return false
	var previous:=player.skill_slots.duplicate()
	for i in player.skill_slots.size():
		if player.skill_slots[i]==id: player.skill_slots[i]=""
	player.skill_slots[slot]=id
	if not save_game():
		player.skill_slots.assign(previous)
		_action_message("保存失败，快捷位未变更。可重新绑定。")
		return false
	gu.cast_left=maxf(gu.cast_left,0.8)
	player.gu_bar.rebuild(player,get_node("/root/Gus"))
	player.gu_bar.page=0
	return true

func move_gu(id: String, location: String) -> bool:
	if not player.aperture.is_open() and location!="bag":
		_action_message("凡人尚无空窍，蛊虫只能在外部携带。")
		return false
	var gu: GuVirtual=get_node("/root/Gus").get_gu_by_id(id)
	if gu==null or gu.dead or location not in ["bag","aperture","body"]:
		_action_message("请选择存活的蛊虫和有效的寄居位置。")
		return false
	if location=="body" and not gu.can_reside_in_palm():
		_action_message("这只蛊虫暂不支持寄居掌心，可收入空窍或外部携带。")
		return false
	if location=="body" and not player.body.has_arm():
		_action_message("双臂失用，不能寄居掌心。可收入空窍。")
		return false
	var original:=gu.location
	var previous:=player.skill_slots.duplicate()
	gu.location=location
	if location=="bag":
		for i in player.skill_slots.size():
			if player.skill_slots[i]==id: player.skill_slots[i]=""
	if not save_game():
		gu.location=original
		player.skill_slots.assign(previous)
		_action_message("保存失败，蛊虫位置和快捷位未变。可重试。")
		return false
	# 只保存居处和快捷位。外携成功后再中止临时蛊效，失败时不打断正在进行的养力。
	if location=="bag":
		player.gu_effects.cancel(id)
		player.utility_gu.cancel(id)
		player.body_gu.cancel(id)
		if player.jade_guard_id==id: player.jade_guard=false
		if player.light_support_id==id: player.light_support_id=""
		if player.boar_cultivation.active_id==id: stop_gu_training("")
	player.gu_bar.rebuild(player,get_node("/root/Gus"))
	return true

func stone_absorption_blocker() -> String:
	var a:=player.aperture
	if not a.is_open(): return "开窍后可吸收元石"
	if a.stone_reserve>0: return "尚有元石余量，暂不需补充"
	if a.total()>=a.capacity: return "真元已满"
	if player.crystals<=0: return "元石不足"
	return ""

func absorb_primeval_stone() -> bool:
	var blocker:=stone_absorption_blocker()
	if not blocker.is_empty():
		_action_message(blocker)
		return false
	var a:=player.aperture
	var previous:=a.stone_reserve
	player.crystals-=1
	a.stone_reserve=100.0 # 每块储量为模拟参数，不作为原文固定数值。
	if not save_game():
		a.stone_reserve=previous
		player.crystals+=1
		_action_message("保存失败，元石已保留，可重新吸收。")
		if journal.visible and journal.active_page=="aperture": journal.footer.text=last_action_message
		return false
	_action_message("开始吸收元石，逐步补充真元。")
	if journal.visible and journal.active_page=="aperture": journal.footer.text=last_action_message
	return true

func breakthrough_blocker() -> String:
	var a:=player.aperture
	if not a.is_open(): return "需先借希望蛊开窍，之后才能温养与冲关。"
	if a.at_limit(): return "已达五转巅峰，修为已满。"
	if a.crossing: return "正在冲窍，关闭修行录后继续"
	if a.wall_progress<100: return "温养至 100% 后可冲关"
	if a.stage==3:
		if not can_meditate(): return "请到安全处调息、止血后再冲窍"
		if a.essence<a.crossing_cost(): return "冲窍需 %.1f 点普通真元，请先回元" % a.crossing_cost()
	return ""

func attempt_breakthrough() -> void:
	var a:=player.aperture
	var blocker:=breakthrough_blocker()
	if not blocker.is_empty():
		_action_message(blocker)
		return
	if a.stage==3:
		if not a.begin_crossing(): return
		journal.close()
		stop_gu_training("")
		meditating=true
		meditation_seconds=0
		_action_message("开始冲窍：持续 30 秒，共耗当前普通真元 %.1f 点；移动、攻击、受伤或 J 收功会中断。"%a.crossing_cost())
		return
	stop_meditation("")
	_action_message(player.aperture.breakthrough())
	save_game()
	aperture_ui.refresh()

func _update_owned_gu(delta: float) -> void:
	var previous_guard:String=String(fx.gu.snapshot(self).get("guard",""))
	var hunger:=get_node("/root/Hunger")
	hunger.update(delta)
	for gu in get_node("/root/Gus").owned_gus:
		if not paused: gu.cast_left=maxf(0,gu.cast_left-delta)
		if not gu.dead and hunger.gu_data.has(gu.id) and hunger.gu_data[gu.id].dead:
			gu.dead=true
			player.gu_bar.vacate(gu.id)
			for i in player.skill_slots.size():
				if player.skill_slots[i]==gu.id: player.skill_slots[i]=""
			if gu.id==player.vital_gu_id:
				player.hp=maxf(1,player.hp-player.max_hp*0.5)
				player.body.consciousness=maxf(1,player.body.consciousness-40)
				_action_message("本命蛊饿死，你遭受重创。")
	if player.jade_guard:
		var jade:GuVirtual=get_node("/root/Gus").get_gu_by_id(player.jade_guard_id)
		if jade==null or not jade.can_channel() or not player.aperture.spend(1.0*delta): player.jade_guard=false
	if active_light_gu()==null: player.light_support_id=""
	player.gu_effects.tick(delta,player,get_node("/root/Gus"))
	player.utility_gu.tick(delta,self)
	player.body_gu.tick(delta,self)
	if previous_guard!="" and not fx.gu.snapshot(self).has("guard"):
		fx.gu.guard_hit(player.position,previous_guard,0,true)
	var training:=player.boar_cultivation
	var training_gu:GuVirtual=get_node("/root/Gus").get_gu_by_id(training.active_id)
	var usable:bool=training_gu!=null and not training_gu.dead and training_gu.location!="bag"
	var moving:=false
	for key in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
		if Input.is_key_pressed(key): moving=true
	var was_training:bool=training.active_id!=""
	training.tick(delta,player.aperture,usable and not moving and not refining and not meditating and can_meditate())
	if was_training and training.active_id=="":
		_action_message("养力已停止，永久力量 %.0f%%；本游戏日已练 %.1f / 15 秒。" % [training.progress*100,training.daily_used])
	for c in player.captured:
		if refining and refine_target>=0 and refine_target<player.captured.size() and is_same(c,player.captured[refine_target]): continue
		if float(c.get("progress",0))>=100.0: continue # 入窍写盘待重试，意志已磨尽。
		c["progress"]=maxf(0,float(c.get("progress",0))-delta*0.12)

func active_light_gu() -> GuVirtual:
	var gu:GuVirtual=get_node("/root/Gus").get_gu_by_id(player.light_support_id)
	if gu==null or gu.dead or gu.location=="bag" or gu.template_id!="little_light": return null
	return gu

func stop_gu_training(message: String) -> void:
	if player.boar_cultivation.active_id=="": return
	player.boar_cultivation.active_id=""
	if message!="": _action_message(message)

func set_waypoint(pos: Vector2, title: String, persist: bool = true, target_layer: int = 0) -> bool:
	var valid:=target_layer in [0,1,2] and pos.is_finite() and pos!=Vector2.ZERO
	if not valid or not TerrainLayers.bounds(target_layer).has_point(pos):
		if persist: _action_message("该地点无法标记，请重新选择。")
		return false
	return _replace_waypoint(pos,title if not title.is_empty() else "自定标记",target_layer,persist)

func clear_waypoint(persist: bool = true) -> bool:
	return _replace_waypoint(Vector2.ZERO,"",0,persist)

func mark_commission_counter(id: String, persist: bool = true) -> bool:
	if id not in CommissionLedger.COUNTERS or not service_available(id):
		_action_message("该柜台已停办，请重新查看委托。")
		return false
	var house:=MountainJourney.house(id)
	return _replace_waypoint(house.pos+Vector2(0,40),house.name,0,persist,id)

func _replace_waypoint(pos: Vector2, title: String, target_layer: int, persist: bool, counter: String = "") -> bool:
	var previous_pos:=waypoint
	var previous_name:=waypoint_name
	var previous_layer:=waypoint_layer
	var previous_notified:=waypoint_notified
	var previous_counter:=waypoint_counter
	waypoint=pos
	waypoint_name=title
	waypoint_notified=false
	waypoint_layer=target_layer
	waypoint_counter=counter
	if not persist or save_game():
		if pos==Vector2.ZERO: world.travel_guide.clear()
		return true
	waypoint=previous_pos
	waypoint_name=previous_name
	waypoint_layer=previous_layer
	waypoint_notified=previous_notified
	waypoint_counter=previous_counter
	_action_message("标点保存失败，已保留原来的导航。")
	return false

func waypoint_guidance() -> Dictionary:
	if shang_city.active: return {}
	if waypoint==Vector2.ZERO: return {}
	var target:=HouseInterior.ORIGIN+Vector2(0,184) if world.in_interior else waypoint
	var cave:=MountainJourney.cave_target(self)
	var indoor_label:=cave
	if not cave.is_empty(): target=HouseInterior.ORIGIN+HouseInterior.CAVE_FOCUS
	if world.in_interior and current_house_id=="home" and waypoint_layer==0 and waypoint_name=="守寨竹楼" and waypoint==MountainJourney.house("home").pos and timeline.tide.fort_active():
		target=HouseInterior.ORIGIN+HouseInterior.DESK_FOCUS
		indoor_label="竹楼案桌"
	var transition:=""
	if not world.in_interior and world.layer!=waypoint_layer:
		var portal:=world.blocks.navigation_portal(player.position,world.layer,waypoint_layer,waypoint)
		if not portal.is_empty(): target=portal.pos; transition=portal.name
	var delta:Vector2=target-player.position
	var directions:=["东","东南","南","西南","西","西北","北","东北"]
	var direction:String=directions[posmod(roundi(delta.angle()/(PI/4)),8)]
	var arrived:=not world.in_interior and world.layer==waypoint_layer and delta.length()<=48
	if not indoor_label.is_empty(): arrived=world.interior.interaction_at(player.position)==current_house_id
	var route:Dictionary=world.travel_guide.details(player.position) if world.travel_guide.update(self) else {}
	return {"target":target,"delta":delta,"route":route,"steps":delta.length()/TILE,"direction":direction,"arrived":arrived,"indoors":world.in_interior,"transition":transition,"cave":cave,"indoor_label":indoor_label}

func _update_waypoint() -> void:
	# 仅委托页的柜台标记随营业状态调整。玩家自己标在相同门口的旗标保持原位。
	if not waypoint_counter.is_empty() and not service_available(waypoint_counter):
		var previous:=waypoint_name
		var next:=commissions.next_counter(self)
		if next.is_empty():
			clear_waypoint(false)
			_action_message("两处委托柜台均已停办，已取消柜台标点。委托进度保留。")
		else:
			mark_commission_counter(next.id,false)
			_action_message("%s已停办，委托柜台改标至%s。"%[previous,waypoint_name])
	var tracked:=_tracked_actor()
	if tracked!=null:
		waypoint=tracked.position
		if tracked.dead: waypoint_name=tracked.npc_name+" · 遗体"
	if waypoint_name=="寒潮将至":
		if timeline.outcome=="quiet" or not timeline.alive(MountainJourney.BAI) and timeline.outcome!="ice":
			clear_waypoint(false)
		elif timeline.stage>=8:
			waypoint=timeline.ice_center()
			if timeline.outcome=="ice": waypoint_name="青茅冰川"
	if waypoint_name==WolfTide.FRONT and not timeline.tide.running(): clear_waypoint(false)
	if waypoint==Vector2.ZERO or shang_city.active or world.in_interior or world.layer!=waypoint_layer or waypoint_notified: return
	if player.position.distance_to(waypoint)<=48:
		waypoint_notified=true
		add_log("已到达「%s」附近 · M 查看或取消标点"%waypoint_name,UIStyle.GOLD)

func _claim_cave_gu() -> void:
	if current_house_id!="flower_cave": return
	if cave_gu_claimed:
		_action_message("枯藤下只剩酒香。方源已经带走酒虫。" if timeline.wine=="yuan" else "遗藏中的酒虫已经取走，不会再次出现。")
	elif get_node("/root/Inv").remove_item("bamboo_wine",1):
		cave_gu_claimed=true
		timeline.wine="player" if timeline.stage<2 else "late"
		player.captured.append({"id":"jiu_chong","rank":1,"quality":"normal","progress":0.0})
		var discovered:=player.discovered.has("jiu_chong")
		if not discovered: player.discovered.append("jiu_chong")
		if not save_game():
			player.captured.pop_back()
			if not discovered: player.discovered.erase("jiu_chong")
			cave_gu_claimed=false
			timeline.wine=""
			get_node("/root/Inv").add_item("bamboo_wine",1)
			_action_message("密洞进度未能保存，青竹酒已退回，可再次尝试。")
			return
		timeline.plan()
		world.interior.queue_redraw()
		_action_message("以青竹酒诱来酒虫，趁其醉后收起。它仍在外部行囊中，尚未炼化。")
	else: _action_message("先准备一坛青竹酒，才能引出酒虫。")

func claim_camp_supplies(id: String) -> bool:
	var site:=world.exploration_at(player.position)
	if not world.on_surface() or site.is_empty() or site.id!=id or site.kind!="camp":
		_action_message("需在营地附近领取补给。")
		return false
	if claimed_camps.has(id):
		_action_message("这里的补给已经取空。")
		return false
	var result:=_settle_site(id,visited_sites,GroundDrops.CAMP_PACK,claimed_camps,true)
	if not result.ok: return false
	_action_message(result.receipt)
	world.queue_redraw()
	return true

func field_bandage() -> bool:
	var site:=world.exploration_at(player.position)
	if not world.on_surface() or site.is_empty() or site.kind!="camp": return false
	var chosen:=urgent_wound()
	if chosen=="":
		_action_message("当前没有需要包扎的伤口。")
		return false
	return treat_part(chosen)

func urgent_wound() -> String:
	var chosen:=""
	var urgency:=-1.0
	for id in player.body.parts:
		var part:Dictionary=player.body.parts[id]
		var bleed:float=player.body.part_bleed_rate(id)
		if (part.destroyed or part.hp>=part.max_hp) and bleed<=0: continue
		var score:float=bleed*100.0+(1.0-float(part.hp)/float(part.max_hp))
		if score>urgency:
			urgency=score
			chosen=id
	return chosen

func guide_awakening() -> void:
	if world.in_interior and current_house_id=="spring_cave" and world.interior.interaction_at(player.position)=="spring_cave":
		open_awakening()
		return
	for house in World.HOUSE_DATA:
		if house.id=="spring_cave":
			if not set_waypoint(house.pos,MountainJourney.GROTTO,true,0):
				if journal.visible: journal.footer.text=last_action_message
				if village_ui.visible: village_ui.message.text=last_action_message
				return
			journal.close()
			village_ui.close()
			_action_message("已标记地下溶洞；到洞口按 E 进入，走近花海与灵泉再按 E。")
			return

func open_awakening() -> void:
	if not running or player.dead: return
	journal.close()
	village_ui.close()
	awakening_ui.open()
