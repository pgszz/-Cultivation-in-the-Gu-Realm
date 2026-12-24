class_name UIStyle
extends RefCounted

const INK := Color("f1efe1")
const DIM := Color("aec4bc")
const GOLD := Color("ebcc90")
const JADE := Color("89d6bd")
const RED := Color("ffa195")
const BG := Color("142c2c")

static func box(color: Color = BG, border: Color = Color("36564f"), radius: int = 5) -> StyleBoxFlat:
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

static func surface() -> StyleBoxFlat:
	var style:=box(Color("0e2123"),Color("887d5d"),8)
	style.set_content_margin_all(14)
	style.shadow_color=Color(0,0,0,0.4)
	style.shadow_size=12
	return style

static func field_theme() -> Theme:
	var theme:=Theme.new()
	for kind in ["LineEdit","OptionButton"]:
		var normal:=box(Color("0c1e20"),Color("46655e"),4)
		normal.content_margin_top=5
		normal.content_margin_bottom=5
		theme.set_stylebox("normal",kind,normal)
		theme.set_stylebox("focus",kind,box(Color.TRANSPARENT,GOLD,4))
		theme.set_color("font_color",kind,INK)
		theme.set_font_size("font_size",kind,15)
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
	if not active:
		b.add_theme_stylebox_override("normal",box(Color("1d3a37"),Color("45635b")))
		b.add_theme_stylebox_override("hover",box(Color("2d5048"),JADE))
		b.add_theme_color_override("font_color",INK)
		b.add_theme_color_override("font_hover_color",INK)
		b.add_theme_color_override("font_focus_color",INK)
		return
	b.add_theme_stylebox_override("normal",box(Color("e6c88f"),Color("f9e1b3")))
	b.add_theme_stylebox_override("hover",box(Color("f7dfb2"),Color("fff0c9")))
	for state in ["font_color","font_hover_color","font_focus_color"]:
		b.add_theme_color_override(state,Color("192721"))

static func selected(b: Button, active: bool) -> void:
	if b.get_meta("highlighted",false)==active: return
	b.set_meta("highlighted",active)
	if active:
		var style:=box(Color("264940"),Color("ab9969"))
		style.border_width_left=3
		b.add_theme_stylebox_override("normal",style)
		b.add_theme_color_override("font_color",GOLD)
	else:
		b.add_theme_stylebox_override("normal",box(Color("1d3a37"),Color("45635b")))
		b.add_theme_color_override("font_color",INK)

static func button(text: String, callback: Callable = Callable()) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 32
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_disabled_color", Color("839a91"))
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_stylebox_override("normal", box(Color("1d3a37"),Color("45635b")))
	b.add_theme_stylebox_override("hover", box(Color("305548"), JADE))
	b.add_theme_stylebox_override("pressed", box(Color("385b48"), GOLD))
	b.add_theme_stylebox_override("disabled", box(Color("1a2c2a"), Color("2a3e37")))
	var focus:=box(Color.TRANSPARENT,GOLD)
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus",focus)
	if callback.is_valid():
		b.pressed.connect(callback)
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
