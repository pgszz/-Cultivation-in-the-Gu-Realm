class_name JournalUI
extends Control

const PAGE_HINTS := {
	"pilgrimage":"P 返回游戏　·　地理见闻可随意翻阅。按 M 查看脚下的地图，按 L 查看山中实际发生的变化。",
	"journey":"翻阅时暂停。人物标记会随行踪移动，阵亡后指向遗体。时间与分歧为游戏改编。",
	"character":"点击状态明细查看增减来源和剩余时间。",
	"aperture":"已炼化的蛊可在空窍、身体和背包之间转移。快捷位 1 / 2 / 3 用于催动。",
	"body":"点选人像或部位名称查看伤势。左右以角色自身为准。按 H 包扎选中部位。",
	"inventory":"选择物品查看用途。放下的物品留在脚边，按 G 拾回。",
	"refinement":"合炼会消耗材料蛊。要炼化单只未炼化蛊，请返回游戏按 R。",
	"elements":"按蛊名或蛊术检索，查看消耗、效果和食性。",
	"map":"选择地点可设置标点。返回游戏后跟随方向提示前往。"
}

var game: Node
var pages: Dictionary={}
var tabs: Dictionary={}
var active_page:="character"
var header: Label
var footer: Label
var panel: PanelContainer

func _ready()->void:
	UIStyle.fill(self)
	mouse_filter=MOUSE_FILTER_STOP
	var dim:=ColorRect.new()
	dim.color=Color(0.015,0.04,0.04,0.73)
	UIStyle.fill(dim)
	add_child(dim)
	panel=PanelContainer.new()
	UIStyle.fill(panel)
	resized.connect(_layout_panel)
	_layout_panel()
	panel.add_theme_stylebox_override("panel",UIStyle.surface())
	add_child(panel)
	var layout:=VBoxContainer.new()
	layout.add_theme_constant_override("separation",8)
	panel.add_child(layout)
	var top:=HBoxContainer.new()
	layout.add_child(top)
	top.add_child(UIStyle.label("修 行 录",24,UIStyle.GOLD))
	header=UIStyle.label("",15,UIStyle.DIM)
	header.size_flags_horizontal=SIZE_EXPAND_FILL
	header.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(header)
	top.add_theme_constant_override("separation",18)
	var close_button:=UIStyle.button("返回  Esc",close)
	close_button.custom_minimum_size.x=112
	top.add_child(close_button)
	var nav:=HBoxContainer.new()
	nav.add_theme_constant_override("separation",8)
	layout.add_child(nav)
	for item in [["character","人物 / C"],["aperture","空窍 / Q"],["refinement","炼蛊"],["body","身体 / B"],["inventory","背包 / I"],["map","山志 / M"],["elements","蛊术 / V"],["journey","世界 / L"],["pilgrimage","见闻 / P"]]:
		var button:=UIStyle.button(item[1],open_page.bind(item[0]))
		button.size_flags_horizontal=SIZE_EXPAND_FILL
		nav.add_child(button)
		tabs[item[0]]=button
	var content:=Control.new()
	content.size_flags_vertical=SIZE_EXPAND_FILL
	layout.add_child(content)
	var character:=CharacterUI.new()
	character.player=game.player
	character.game=game
	var aperture:=ApertureUI.new()
	aperture.game=game
	var body:=BodyUI.new()
	body.player=game.player
	body.game=game
	var inventory:=InventoryUI.new()
	inventory.game=game
	var map:=MiniMapUI.new()
	map.game=game
	var elements:=ElementUI.new()
	elements.game=game
	var refinement:=RefinementUI.new()
	refinement.game=game
	pages={"aperture":aperture,"character":character,"body":body,"inventory":inventory,"map":map,"elements":elements,"refinement":refinement}
	var journey:=JourneyUI.new()
	journey.game=game
	pages.journey=journey
	var pilgrimage:=preload("res://scripts/ui/PilgrimageUI.gd").new()
	pilgrimage.game=game
	pages.pilgrimage=pilgrimage
	for key in pages:
		var page:Control=pages[key]
		page.visible=false
		content.add_child(page)
		UIStyle.fill(page)
	game.aperture_ui=aperture
	game.character_ui=character
	game.body_ui=body
	game.inventory_ui=inventory
	game.minimap_ui=map
	footer=UIStyle.label("",13,UIStyle.DIM)
	layout.add_child(footer)
	visible=false

func _layout_panel() -> void:
	if panel==null: return
	var limit:=Vector2(1080,580)
	if active_page in ["map","body","journey","pilgrimage"]: limit=Vector2(1232,680)
	elif active_page in ["aperture","elements"]: limit=Vector2(1160,680)
	var margin_x:=maxf(18,(size.x-limit.x)*0.5)
	var margin_y:=maxf(18,(size.y-limit.y)*0.5)
	panel.offset_left=margin_x
	panel.offset_right=-margin_x
	panel.offset_top=margin_y
	panel.offset_bottom=-margin_y

func open_page(key:String)->void:
	if key=="map" and game.shang_city!=null and game.shang_city.active:
		game.shang_city.ui.open("travel")
		return
	if not pages.has(key): return
	game._world_attack_held=false
	active_page=key
	footer.text="按 E 在地下溶洞的月兰花海引动希望蛊。" if key=="aperture" and not game.player.aperture.is_open() else PAGE_HINTS[key]
	_layout_panel()
	visible=true
	game.paused=true
	for name in pages:
		pages[name].visible=name==key
		UIStyle.selected(tabs[name],name==key)
	if pages[key].has_method("refresh"): pages[key].refresh()
	if key=="inventory": pages[key].refresh_inventory()

func close()->void:
	if not visible: return
	visible=false
	for page in pages.values(): page.visible=false
	if game.running and not game.player.dead: game.paused=false

func _process(_delta:float)->void:
	if not visible: return
	var p:Player=game.player
	header.text="%s    元石 %d" % [p.aperture.realm(),p.crystals]
