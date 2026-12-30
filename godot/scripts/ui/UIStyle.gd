class_name UIStyle
extends RefCounted

const INK := Color("f1f2e9")
const DIM := Color("a6beb9")
const GOLD := Color("efd097")
const JADE := Color("87ddc1")
const RED := Color("ff9e90")
const BG := Color("142a2b")
const EDGE := Color("2b4546")
const SHADE := Color("030c10c4")
const HUD_BG := Color("081b1fee")
const HUD_EDGE := Color("47635f")
const SECTION_SIZE := 19
const DETAIL_SIZE := 22
static var _script_font: SystemFont

static func box(color: Color = BG, border: Color = EDGE, radius: int = 5) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(8)
	return s

static func label(text: String, font_size: int = 16, color: Color = INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func title(text: String, font_size: int = 28, color: Color = GOLD) -> Label:
	if _script_font==null:
		_script_font=SystemFont.new()
		_script_font.font_names=PackedStringArray(["KaiTi","STKaiti","Noto Serif CJK SC","SimSun"])
	var heading:=label(text,font_size,color)
	heading.add_theme_font_override("font",_script_font)
	heading.add_theme_color_override("font_shadow_color",Color("041115dc"))
	heading.add_theme_constant_override("shadow_offset_y",2)
	return heading

static func section(text: String) -> Label:
	return label(text,SECTION_SIZE,Color("e4ebe3"))

static func detail_title(text: String) -> Label:
	return label(text,DETAIL_SIZE,GOLD)

static func surface(padding: int = 14) -> StyleBoxFlat:
	var style:=box(Color("0b1c20"),Color("887d5d"),7)
	style.set_content_margin_all(padding)
	style.shadow_color=Color(0,0,0,0.52)
	style.shadow_size=12
	return style

static func header_band(parent: VBoxContainer) -> HBoxContainer:
	# 只在题头中段露出月色，两端为题字与余额留出暗底。
	var band:=TextureRect.new()
	band.texture=preload("res://assets/ui/moon_valley.png")
	band.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	band.custom_minimum_size.y=40
	band.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var ink:=ShaderMaterial.new()
	ink.shader=preload("res://assets/ui/journal_header.gdshader")
	band.material=ink
	band.resized.connect(func(): ink.set_shader_parameter("aspect",band.size.aspect()))
	parent.add_child(band)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",16)
	band.add_child(row)
	fill(row)
	return row

static func _button_theme(theme: Theme) -> void:
	# 共用样式，切换选择时只换主题类型，保留控件自己的禁用原因和伤势颜色。
	theme.set_type_variation("GameButton","Button")
	for kind in ["PrimaryButton","SelectedButton","QuietButton","DangerButton","CompactButton","JournalTab","CurrentTab"]:
		theme.set_type_variation(kind,"GameButton")
	var focus:=box(Color.TRANSPARENT,Color("aae1ecbd"),4)
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(1)
	theme.set_stylebox("focus","GameButton",focus)
	theme.set_stylebox("disabled","GameButton",box(Color("102224"),Color("263c3d"),4))
	theme.set_color("font_disabled_color","GameButton",Color("879f9d"))
	theme.set_font_size("font_size","GameButton",14)
	_button_face(theme,"GameButton",Color("203d3d"),Color("41615e"),INK)
	_button_face(theme,"CompactButton",Color("173235"),Color("203d3d"),INK)
	_button_face(theme,"QuietButton",Color("12292c"),Color("2d4949"),DIM)
	_button_face(theme,"PrimaryButton",Color("e6c384"),Color("ffe0a2"),Color("182322"))
	_button_face(theme,"DangerButton",Color("382626"),Color("8f554b"),RED)
	_button_face(theme,"SelectedButton",Color("204e49"),JADE,INK)
	_button_face(theme,"JournalTab",Color("102528"),Color("3e5655"),DIM)
	_button_face(theme,"CurrentTab",Color("3b372b"),GOLD,Color("ffe2ab"))

static func _button_face(theme: Theme, kind: String, bg: Color, edge: Color, text: Color) -> void:
	for state in ["normal","hover","pressed"]:
		var fill_color:=bg
		var border:=edge
		if state=="hover":
			fill_color=bg.lightened(0.10)
			border=edge.lightened(0.35)
		elif state=="pressed":
			fill_color=bg.darkened(0.12)
			border=edge.lightened(0.55)
		var style:=box(fill_color,border,4)
		if kind=="CompactButton":
			style.set_content_margin_all(3)
		elif kind=="SelectedButton":
			style.border_width_left=4
		elif kind in ["JournalTab","CurrentTab"]:
			style.set_corner_radius_all(2)
			style.set_border_width_all(0)
			style.border_width_bottom=3 if kind=="CurrentTab" else 1
		theme.set_stylebox(state,kind,style)
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
		theme.set_color(key,kind,INK if text==DIM and key!="font_color" else text)

static func field_theme() -> Theme:
	var theme:=Theme.new()
	_button_theme(theme)
	var rule:=StyleBoxLine.new()
	rule.color=Color("3a5351")
	theme.set_stylebox("separator","HSeparator",rule)
	for kind in ["LineEdit","OptionButton"]:
		var normal:=box(Color("091b1f"),Color("41615e"),4)
		normal.content_margin_top=5
		normal.content_margin_bottom=5
		theme.set_stylebox("normal",kind,normal)
		theme.set_stylebox("focus",kind,box(Color.TRANSPARENT,GOLD,4))
		theme.set_color("font_color",kind,INK)
		theme.set_font_size("font_size",kind,15)
	for state in ["hover","pressed"]:
		var active:StyleBoxFlat=theme.get_stylebox("normal","OptionButton").duplicate()
		active.bg_color=Color("203d3d")
		active.border_color=JADE
		theme.set_stylebox(state,"OptionButton",active)
	theme.set_color("font_placeholder_color","LineEdit",DIM)
	theme.set_stylebox("panel","PopupMenu",box(BG,JADE))
	theme.set_stylebox("hover","PopupMenu",box(Color("275049"),JADE))
	theme.set_stylebox("panel","TooltipPanel",box(Color("08191b"),Color("927e58")))
	theme.set_color("font_color","TooltipLabel",INK)
	for kind in ["VScrollBar","HScrollBar"]:
		for state in ["scroll","grabber","grabber_highlight","grabber_pressed"]:
			var tint:Color={"scroll":Color("0b1b1d"),"grabber":Color("537970"),"grabber_highlight":JADE,"grabber_pressed":GOLD}[state]
			var style:=box(tint,tint,4)
			style.set_content_margin_all(5)
			theme.set_stylebox(state,kind,style)
	return theme

# Keep keyboard traversal inside the foreground dialog, including Shift+Tab.
static func focus_loop(first: Control, last: Control) -> void:
	first.focus_previous=first.get_path_to(last)
	last.focus_next=last.get_path_to(first)

static func primary(b: Button, active: bool = true) -> void:
	b.theme_type_variation="PrimaryButton" if active else "GameButton"

static func selected(b: Button, active: bool) -> void:
	b.theme_type_variation="SelectedButton" if active else "GameButton"

static func current_tab(b: Button, active: bool) -> void:
	b.theme_type_variation="CurrentTab" if active else "JournalTab"

static func button(text: String, callback: Callable = Callable()) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 32
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.theme_type_variation="GameButton"
	if callback.is_valid():
		b.pressed.connect(callback)
	return b

static func quiet_button(text: String, callback: Callable = Callable()) -> Button:
	var b:=button(text,callback)
	b.theme_type_variation="QuietButton"
	return b

static func rich(font_size: int = 16) -> RichTextLabel:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("normal_font_size", font_size)
	l.add_theme_color_override("default_color", INK)
	l.scroll_active = true
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return l

static func card(parent: Node, min_width: float = 0.0) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", box())
	panel.custom_minimum_size.x = min_width
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	return v

static func fill(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

static func meter(value: float, maximum: float, color: Color) -> ProgressBar:
	var p := ProgressBar.new()
	p.custom_minimum_size.y = 9
	p.max_value = maximum
	p.value = value
	p.show_percentage = false
	for state in ["background","fill"]:
		var tint:=color if state=="fill" else Color("0b191a")
		var style:=box(tint,tint,3)
		style.set_content_margin_all(0)
		style.set_border_width_all(0)
		p.add_theme_stylebox_override(state,style)
	return p
