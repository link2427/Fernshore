class_name UILook extends RefCounted
## Every colour, size and style of the interface, and the one Theme made from them. Change the look here and nowhere else.
## Kinds of a control are theme type variations: Button -> ButtonMain, ButtonQuiet, ButtonDanger, ButtonIcon, Row, Slot...

# ---- colour
const INK := Color("f4efe0")
const QUIET := Color("a9b1a6")
const FAINT := Color("6f7a73")
const PAPER := Color("11191af0")        # windows
const RAISED := Color("1f2a2bff")       # cards and wells on a window
const LIFTED := Color("2c3a3aff")       # under the mouse
const GLASS := Color("0c1213b8")        # on top of the world
const EDGE := Color("f4efe01a")
const MOSS := Color("3f6358")
const FIRE := Color("c2742f")
const GOOD := Color("8cb85c")
const WARN := Color("e0a94a")
const BAD := Color("d4544a")
const COLD := Color("7fb6d9")
const METER := {"health": Color("d4544a"), "stamina": Color("a5c95f"), "energy": Color("e59b3c"), "water": Color("57a5d8"), "protein": Color("bd82b4"), "warmth": Color("e3784a"), "blood": Color("b5323a"), "sleep": Color("8d87cf")}

# ---- size
const SPACE := {"xs": 4, "s": 8, "m": 12, "l": 18, "xl": 28}
const TYPE := {"title": 25, "heading": 18, "body": 15, "small": 13, "tiny": 11, "huge": 44}
const ROUND := {"s": 4, "m": 7, "l": 12}
const SLOT := 52

# ---- motion
const FAST := 0.10
const EASY := 0.18

static var _theme: Theme
static var _fonts := {}

## weight 400 to 700
static func font(weight := 400) -> Font:
	if not _fonts.has(weight):
		var s := SystemFont.new()
		s.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Noto Sans", "DejaVu Sans", "sans-serif"])
		s.font_weight = weight
		s.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		s.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		var v := FontVariation.new()
		v.base_font = s
		v.variation_opentype = {"wght": weight}
		_fonts[weight] = v
	return _fonts[weight]

static func box(c: Color, pad := 8, round := ROUND.m, edge := Color.TRANSPARENT, line := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(round)
	s.set_content_margin_all(pad)
	s.corner_detail = 6
	if edge.a > 0.0:
		s.border_color = edge
		s.set_border_width_all(line)
	return s

static func wide(s: StyleBoxFlat, sides: int, ends: int) -> StyleBoxFlat:
	s.content_margin_left = sides
	s.content_margin_right = sides
	s.content_margin_top = ends
	s.content_margin_bottom = ends
	return s

static func shadowed(s: StyleBoxFlat, size := 14) -> StyleBoxFlat:
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = size
	s.shadow_offset = Vector2(0, 4)
	return s

static func svg(body: String, size := 20.0) -> Texture2D:
	var im := Image.new()
	im.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="0 0 %s %s">%s</svg>' % [size, size, size, size, body], 3.0)
	im.generate_mipmaps()
	var t := ImageTexture.create_from_image(im)
	t.set_size_override(Vector2i(int(size), int(size)))
	return t

static func _button(t: Theme, kind: String, c: Color, base := "Button", sides := 14, ends := 8) -> void:
	if kind != base: t.set_type_variation(kind, base)
	var lit := Color(1, 1, 1, 0.10)
	t.set_stylebox("normal", kind, wide(box(c, 9, ROUND.m, lit if c.a > 0.5 else Color.TRANSPARENT), sides, ends))
	t.set_stylebox("hover", kind, wide(box(c.lightened(0.10) if c.a > 0.5 else Color(LIFTED, 0.9), 9, ROUND.m, Color(1, 1, 1, 0.18)), sides, ends))
	t.set_stylebox("pressed", kind, wide(box(c.darkened(0.18) if c.a > 0.5 else Color(LIFTED, 1.0), 9, ROUND.m, lit), sides, ends))
	t.set_stylebox("hover_pressed", kind, wide(box(c.darkened(0.10) if c.a > 0.5 else Color(LIFTED, 1.0), 9, ROUND.m, lit), sides, ends))
	t.set_stylebox("disabled", kind, wide(box(Color(RAISED, 0.55), 9, ROUND.m), sides, ends))
	t.set_stylebox("focus", kind, _focus())

static func _focus() -> StyleBoxFlat:
	var f := box(Color.TRANSPARENT, 0, ROUND.m + 2, Color(INK, 0.75), 2)
	f.draw_center = false
	f.set_expand_margin_all(2)
	return f

static func theme() -> Theme:
	if _theme: return _theme
	var t := Theme.new()
	t.default_font = font(400)
	t.default_font_size = TYPE.body
	# text
	t.set_color("font_color", "Label", INK)
	for k: String in ["title", "heading", "small", "tiny", "huge"]:
		var v: String = "Text" + k.capitalize()
		t.set_type_variation(v, "Label")
		t.set_font_size("font_size", v, TYPE[k])
		if k in ["title", "heading", "huge"]: t.set_font("font", v, font(600))
	t.set_type_variation("OnWorld", "Label")      # text straight on the game world
	t.set_constant("outline_size", "OnWorld", 5)
	t.set_color("font_outline_color", "OnWorld", Color(0.03, 0.05, 0.05, 0.75))
	t.set_font("font", "OnWorld", font(600))
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_constant("line_separation", "RichTextLabel", 4)
	# panels
	t.set_stylebox("panel", "PanelContainer", shadowed(box(PAPER, SPACE.l, ROUND.l, EDGE)))
	t.set_stylebox("panel", "Panel", box(PAPER, SPACE.l, ROUND.l, EDGE))
	for p: Array in [["Card", box(RAISED, SPACE.m, ROUND.m, Color(1, 1, 1, 0.05))], ["Glass", box(GLASS, SPACE.s, ROUND.m, EDGE)], ["Chip", wide(box(Color(0, 0, 0, 0.35), 3, 20), 9, 3)], ["Plain", StyleBoxEmpty.new()],
			["Well", box(Color(0, 0, 0, 0.28), SPACE.s, ROUND.m)], ["KeyCap", _keycap()], ["Tip", shadowed(box(Color("0b1112f7"), SPACE.m, ROUND.m, Color(1, 1, 1, 0.14)), 8)]]:
		t.set_type_variation(p[0], "PanelContainer")
		t.set_stylebox("panel", p[0], p[1])
	t.set_stylebox("panel", "TooltipPanel", wide(box(Color("0b1112f7"), 8, ROUND.m, Color(1, 1, 1, 0.14)), 10, 6))
	t.set_color("font_color", "TooltipLabel", INK)
	t.set_font_size("font_size", "TooltipLabel", TYPE.small)
	# buttons
	for k: String in ["Button", "OptionButton", "MenuButton"]:
		_button(t, k, MOSS, k)
		for c: Array in [["font_color", INK], ["font_hover_color", Color.WHITE], ["font_pressed_color", INK], ["font_hover_pressed_color", Color.WHITE], ["font_focus_color", INK], ["font_disabled_color", Color(QUIET, 0.45)],
				["icon_normal_color", Color.WHITE], ["icon_disabled_color", Color(1, 1, 1, 0.35)]]: t.set_color(c[0], k, c[1])
		t.set_constant("h_separation", k, SPACE.s)
		t.set_constant("icon_max_width", k, 22)
	_button(t, "ButtonMain", FIRE)
	_button(t, "ButtonQuiet", Color(RAISED, 1.0))
	_button(t, "ButtonDanger", BAD.darkened(0.22))
	_button(t, "ButtonIcon", Color(0, 0, 0, 0), "Button", 7, 7)
	_button(t, "Row", Color(0, 0, 0, 0), "Button", 0, 0)
	_button(t, "RowOn", Color(FIRE, 0.30), "Button", 0, 0)
	t.set_stylebox("normal", "RowOn", box(Color(FIRE, 0.28), 0, ROUND.m, Color(FIRE, 0.8)))
	t.set_stylebox("hover", "RowOn", box(Color(FIRE, 0.36), 0, ROUND.m, Color(FIRE, 0.9)))
	_button(t, "Slot", RAISED, "Button", 4, 4)
	t.set_stylebox("normal", "Slot", box(Color("0d1415c8"), 4, ROUND.m, Color(1, 1, 1, 0.09)))
	t.set_stylebox("hover", "Slot", box(Color("2a3737e6"), 4, ROUND.m, Color(1, 1, 1, 0.28)))
	t.set_stylebox("disabled", "Slot", box(Color("0d141580"), 4, ROUND.m, Color(1, 1, 1, 0.05)))
	_button(t, "SlotOn", FIRE, "Button", 4, 4)
	t.set_stylebox("normal", "SlotOn", box(Color(FIRE.darkened(0.45), 0.92), 4, ROUND.m, FIRE.lightened(0.15), 2))
	t.set_stylebox("hover", "SlotOn", box(Color(FIRE.darkened(0.30), 0.95), 4, ROUND.m, FIRE.lightened(0.25), 2))
	# typing
	for k: String in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", k, wide(box(Color(0, 0, 0, 0.32), 9, ROUND.m, Color(1, 1, 1, 0.12)), 12, 8))
		t.set_stylebox("read_only", k, wide(box(Color(0, 0, 0, 0.18), 9, ROUND.m), 12, 8))
		var f := wide(box(Color(0, 0, 0, 0.40), 9, ROUND.m, FIRE.lightened(0.1), 2), 12, 8)
		f.draw_center = false
		t.set_stylebox("focus", k, f)
		t.set_color("font_color", k, INK)
		t.set_color("font_placeholder_color", k, FAINT)
		t.set_color("caret_color", k, INK)
		t.set_color("selection_color", k, Color(FIRE, 0.45))
	# meters, sliders and switches
	t.set_stylebox("background", "ProgressBar", box(Color(0, 0, 0, 0.42), 0, 5))
	t.set_stylebox("fill", "ProgressBar", box(GOOD, 0, 5))
	t.set_font_size("font_size", "ProgressBar", TYPE.tiny)
	var knob := '<circle cx="10" cy="10" r="7.500" fill="#f4efe0"/>'
	for k: String in ["HSlider", "VSlider"]:
		t.set_stylebox("slider", k, wide(box(Color(0, 0, 0, 0.45), 3, 4), 3, 3))
		t.set_stylebox("grabber_area", k, wide(box(FIRE, 3, 4), 3, 3))
		t.set_stylebox("grabber_area_highlight", k, wide(box(FIRE.lightened(0.15), 3, 4), 3, 3))
		t.set_icon("grabber", k, svg(knob))
		t.set_icon("grabber_highlight", k, svg('<circle cx="10" cy="10" r="9" fill="#ffffff"/>'))
		t.set_icon("grabber_disabled", k, svg('<circle cx="10" cy="10" r="7.500" fill="#6f7a73"/>'))
	var switch := func(on: bool, dim := false) -> Texture2D:
		return svg('<rect x="1" y="8" width="38" height="22" rx="11" fill="%s"/><circle cx="%d" cy="19" r="8" fill="%s"/>' % ["#c2742f" if on else "#000000", 28 if on else 12, "#6f7a73" if dim else "#f4efe0"], 40)
	for k: Array in [["checked", true, false], ["unchecked", false, false], ["checked_disabled", true, true], ["unchecked_disabled", false, true]]:
		t.set_icon(k[0], "CheckButton", switch.call(k[1], k[2]))
		t.set_icon(k[0], "CheckBox", svg('<rect x="1.500" y="1.500" width="17" height="17" rx="4" fill="%s" stroke="#ffffff" stroke-opacity="0.25"/>%s' % ["#c2742f" if k[1] else "#0d1415", '<path d="M5.500 10.500l3 3 6-7" fill="none" stroke="#f4efe0" stroke-width="2.200" stroke-linecap="round" stroke-linejoin="round"/>' if k[1] else ""]))
	for k: String in ["CheckButton", "CheckBox"]:
		t.set_constant("icon_max_width", k, 0)
		for s: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]: t.set_stylebox(s, k, wide(box(Color.TRANSPARENT, 0), 2, 0))
		t.set_stylebox("focus", k, _focus())
		t.set_color("font_color", k, INK)
	t.set_icon("arrow", "OptionButton", svg('<path d="M5 8l5 5 5-5" fill="none" stroke="#f4efe0" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>'))
	_button(t, "OptionButton", RAISED, "OptionButton", 12, 8)
	t.set_constant("arrow_margin", "OptionButton", 8)
	# lists that drop down
	t.set_stylebox("panel", "PopupMenu", shadowed(box(Color("0f1617fa"), 6, ROUND.m, Color(1, 1, 1, 0.14)), 8))
	t.set_stylebox("hover", "PopupMenu", box(LIFTED, 4, ROUND.s))
	t.set_color("font_color", "PopupMenu", INK)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_constant("v_separation", "PopupMenu", 8)
	t.set_constant("item_start_padding", "PopupMenu", 8)
	t.set_constant("item_end_padding", "PopupMenu", 12)
	t.set_icon("radio_checked", "PopupMenu", svg('<path d="M5 10.500l3 3 6-7" fill="none" stroke="#e59b3c" stroke-width="2.200" stroke-linecap="round" stroke-linejoin="round"/>'))
	t.set_icon("radio_unchecked", "PopupMenu", svg(''))
	# tabs
	for k: String in ["TabContainer", "TabBar"]:
		var line := wide(box(Color.TRANSPARENT, 8, 0), 14, 9)
		t.set_stylebox("tab_unselected", k, line)
		t.set_stylebox("tab_hovered", k, wide(box(Color(1, 1, 1, 0.05), 8, 0), 14, 9))
		var on := wide(box(Color.TRANSPARENT, 8, 0, FIRE.lightened(0.1)), 14, 9)
		on.set_border_width_all(0)
		on.border_width_bottom = 3
		t.set_stylebox("tab_selected", k, on)
		t.set_stylebox("tab_focus", k, _focus())
		t.set_stylebox("tab_disabled", k, line)
		t.set_color("font_selected_color", k, INK)
		t.set_color("font_unselected_color", k, QUIET)
		t.set_color("font_hovered_color", k, INK)
		t.set_font("font", k, font(600))
	t.set_stylebox("panel", "TabContainer", wide(box(Color.TRANSPARENT, 0, 0), 0, SPACE.m))
	var bar_line := box(Color.TRANSPARENT, 0, 0, Color(1, 1, 1, 0.10))
	bar_line.set_border_width_all(0)
	bar_line.border_width_bottom = 1
	t.set_stylebox("tabbar_background", "TabContainer", bar_line)
	t.set_constant("side_margin", "TabContainer", 0)
	# scrolling and lines
	for k: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", k, wide(box(Color(0, 0, 0, 0.0), 3, 4), 3, 3))
		for g: Array in [["grabber", 0.22], ["grabber_highlight", 0.40], ["grabber_pressed", 0.55]]: t.set_stylebox(g[0], k, wide(box(Color(INK, g[1]), 3, 4), 3, 3))
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	for k: String in ["HSeparator", "VSeparator"]:
		var l := StyleBoxLine.new()
		l.color = Color(1, 1, 1, 0.10)
		l.vertical = k == "VSeparator"
		t.set_stylebox("separator", k, l)
	for k: String in ["VBoxContainer", "HBoxContainer"]: t.set_constant("separation", k, SPACE.s)
	for k: String in ["h_separation", "v_separation"]:
		t.set_constant(k, "GridContainer", SPACE.s)
		t.set_constant(k, "HFlowContainer", SPACE.s)
	for k: String in ["ItemList", "Tree"]:
		t.set_stylebox("panel", k, box(Color(0, 0, 0, 0.28), SPACE.s, ROUND.m))
		t.set_stylebox("focus", k, _focus())
		t.set_stylebox("selected", k, box(Color(FIRE, 0.35), 4, ROUND.s))
		t.set_stylebox("selected_focus", k, box(Color(FIRE, 0.45), 4, ROUND.s))
		t.set_color("font_color", k, INK)
	_theme = t
	return t

static func _keycap() -> StyleBoxFlat:
	var s := wide(box(Color("f4efe0"), 0, ROUND.s, Color("b9b19a")), 7, 1)
	s.set_border_width_all(0)
	s.border_width_bottom = 3
	return s
